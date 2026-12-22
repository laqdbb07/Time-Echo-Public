extends Node
## 每關自己的音效播放器，播放、暫停與釋放都跟隨場景。

signal cue_played(cue: StringName, source: Node)

const BARRIER := preload("res://door_barrier.gd")
const TIMED := preload("res://timed_door.gd")
const PLATE := preload("res://pressure_plate.gd")
const BOX := preload("res://box.gd")
const SCORE := preload("res://audio/afterimage.gd")
const MONITOR := preload("res://cinema/lab_display.gd")
const LINES := {
	&"calibrated": preload("res://cinema/sound/calibrated.ogg"),
	&"lockdown": preload("res://cinema/sound/lockdown.ogg"),
	&"unstable": preload("res://cinema/sound/unstable.ogg"),
}
const SFX_DB := -4.0
const CUES := [
	&"pulse", &"pulse_high", &"power", &"lift", &"shut", &"land", &"jam",
	&"warning1", &"warning2", &"warning_high1", &"warning_high2",
	&"record", &"rewind", &"spawn", &"leave",
	&"plate_down", &"plate_up", &"slide", &"stop", &"select",
]

var voices: Dictionary[StringName, AudioStreamPlayer] = {}
var last_tick: Dictionary[StringName, int] = {}
var music: SCORE
var broadcast := AudioStreamPlayer.new()
var announcement: StringName
var live_echoes := 0
var finished := false
var lethal_tick := -1
var sliding: Array[BOX] = []
var friction: Tween

@onready var high_tone_door := get_node_or_null("../TimedDoor2") as TIMED
@onready var flow := get_node("../LevelFlow")


func _ready() -> void:
	var room := get_parent()
	broadcast.name = "Broadcast"
	broadcast.bus = &"Voice"
	add_child(broadcast)
	for cue in CUES:
		var voice := AudioStreamPlayer.new()
		voice.name = cue
		voice.stream = load("res://audio/sfx/%s.wav" % cue)
		voice.max_polyphony = 2
		voice.bus = &"SFX"
		voice.volume_db = SFX_DB
		add_child(voice)
		voices[cue] = voice
	for door in room.timed_doors:
		door.warning_pulse.connect(on_warning.bind(door))
		door.countdown_reset.connect(clear_warning.bind(door))
	for door in room.plate_doors + room.timed_doors:
		door.moved.connect(on_door_moved.bind(door))
	for node in room.get_children():
		if node is PLATE:
			node.power_changed.connect(on_plate.bind(node))
		elif node is BOX:
			node.sliding_changed.connect(on_box.bind(node))
	room.slot_changed.connect(play.bind(&"select", room))
	room.recording_changed.connect(on_recording)
	room.echo_spawned.connect(on_spawn)
	room.mechanisms_reset.connect(reset_mechanisms)
	flow.result_shown.connect(on_result)
	process_physics_priority = 120
	start_score.call_deferred(room.scene_file_path.get_file().get_basename())


func start_score(track: String) -> void:
	if not is_inside_tree() or not SCORE.TRACKS.has(track):
		return
	music = get_tree().get_first_node_in_group(&"retry_score") as SCORE
	if music:
		music.remove_from_group(&"retry_score")
		if music.track != track:
			music.queue_free()
			music = null
	if track == SCORE.FINAL or track == "first_echo":
		var screen := MONITOR.new()
		screen.audio = self
		screen.final_room = track == SCORE.FINAL
		screen.retry = music != null
		get_parent().add_child(screen)
	if not music:
		music = SCORE.new()
		get_tree().root.add_child(music)
		music.begin(track)
	flow.listening_changed.connect(music.listen)


func announce(cue: StringName) -> void:
	if finished or announcement == cue:
		return
	announcement = cue
	broadcast.stream = LINES[cue]
	broadcast.volume_db = -12.0 if music and music.ducked else 0.0
	broadcast.play()


func _exit_tree() -> void:
	if not is_instance_valid(music):
		return
	if flow.restarting and not flow.level_completed:
		music.reset_for_retry()
		music.add_to_group(&"retry_score")
	else:
		music.stop()
		music.queue_free()


func on_result(success: bool) -> void:
	finished = true
	broadcast.stop()
	reset_mechanisms()
	if success and music:
		music.finish()
	elif not success:
		if music:
			music.listen(&"failed")
		# 關門夾死本體會先暫停物理，再完成門板狀態更新。
		lethal_tick = Engine.get_physics_frames()


func on_recording(active: bool) -> void:
	play(&"record" if active else &"rewind", get_parent())


func on_spawn(echo: EchoCharacter) -> void:
	echo.tree_exiting.connect(on_departure.bind(echo), CONNECT_ONE_SHOT)
	live_echoes += 1
	play(&"spawn", echo)


func on_departure(echo: EchoCharacter) -> void:
	if finished or get_tree().current_scene != get_parent():
		return
	live_echoes -= 1
	play(&"leave", echo)


func reset_mechanisms() -> void:
	if friction:
		friction.kill()
	sliding.clear()
	for voice in voices.values():
		voice.stop()
	last_tick.clear()
	if music:
		music.set_warning(false)
		broadcast.volume_db = 0.0


func on_plate(active: bool, plate: PLATE) -> void:
	play(&"plate_down" if active else &"plate_up", plate)


func on_box(moving: bool, box: BOX) -> void:
	var slide := voices[&"slide"]
	if moving:
		sliding.append(box)
		if sliding.size() > 1:
			return
		if friction:
			friction.kill()
		if not slide.playing:
			slide.volume_linear = 0
			play(&"slide", box)
		friction = create_tween()
		friction.tween_property(slide, "volume_linear", db_to_linear(SFX_DB), 0.035)
	else:
		sliding.erase(box)
		if sliding.is_empty():
			if friction:
				friction.kill()
			friction = create_tween()
			# 同一次推動若短暫失去接觸，等摩擦聲淡完才敲落定音。
			friction.tween_property(slide, "volume_linear", 0.0, 0.075)
			friction.tween_callback(slide.stop)
			friction.tween_callback(play.bind(&"stop", box))
		else:
			play(&"stop", box)


func _physics_process(_delta: float) -> void:
	if music and music.ducked:
		for door in get_parent().timed_doors:
			if door.is_warning():
				return
		music.set_warning(false)
		broadcast.volume_db = 0.0


func play(cue: StringName, source: Node) -> void:
	var tick := Engine.get_physics_frames()
	if last_tick.get(cue, -1) == tick:
		return
	if finished:
		if lethal_tick != tick or cue not in [&"shut", &"jam", &"land"]:
			return
		lethal_tick = -1
		voices[cue].process_mode = Node.PROCESS_MODE_ALWAYS
	last_tick[cue] = tick
	if cue in [&"shut", &"land"]:
		var lockdown := announcement == &"lockdown" and broadcast.playing
		voices[cue].volume_db = SFX_DB - 6.0 if lockdown else SFX_DB
	voices[cue].play()
	cue_played.emit(cue, source)


func on_door_moved(previous: BARRIER.State, current: BARRIER.State, door: BARRIER) -> void:
	match current:
		BARRIER.State.OPEN:
			if door is TIMED:
				play(&"pulse_high" if door == high_tone_door else &"pulse", door)
			else:
				play(&"power", door)
			play(&"lift", door)
		BARRIER.State.JAMMED:
			play(&"jam", door)
		BARRIER.State.CLOSED:
			play(&"land" if previous == BARRIER.State.JAMMED else &"shut", door)


func on_warning(index: int, door: TIMED) -> void:
	if music:
		music.set_warning(true)
		broadcast.volume_db = -12.0
	var high := door == high_tone_door
	var cue := warning_cue(high, index)
	var other := warning_cue(not high, index)
	# T2 比 T1 高五個半音。同幀時兩門各分一半功率，避免音量突增。
	voices[cue].volume_db = SFX_DB
	if last_tick.get(other, -1) == Engine.get_physics_frames():
		voices[cue].volume_linear *= sqrt(0.5)
		voices[other].volume_linear = voices[cue].volume_linear
	play(cue, door)


func clear_warning(door: TIMED) -> void:
	for index in [1, 2]:
		voices[warning_cue(door == high_tone_door, index)].stop()


func warning_cue(high: bool, index: int) -> StringName:
	var prefix := "warning_high" if high else "warning"
	return StringName(prefix + str(index))
