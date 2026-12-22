extends AudioStreamPlayer
## 每關一條固定配樂。同關重試沿用播放器，機關與廣播由房間各自管理。

const FINAL := "final_echo"
const TRACKS := {
	"calibration": -8.7,
	"first_echo": -10.0,
	"double_echo": -7.3,
	"shoulder_switch": -13.8,
	FINAL: -10.7,
}
const EXITS := {"first_echo": "01", "double_echo": "02", "shoulder_switch": "03"}
const DUCK_DB := -4.15
const GLASS := &"MusicGlass"
const RECOVERY := 0.4
const LOW_PASS := 770.0

static func clear_handoffs(tree: SceneTree) -> void:
	for cue in tree.get_nodes_in_group(&"exit_music"):
		cue.stop()
		cue.queue_free()


var track: String
var track_db: float
var ducked := false
var ending := false
var filter_amount := 0.0
var warning_gain := 0.0
var scene_gain := 0.0
var pause_gain := 0.0
var dip: Tween
var atmosphere: Tween
var low_pass: AudioEffectLowPassFilter
var space: AudioEffectReverb


func begin(key: String) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bus = &"Music"
	track = key
	track_db = TRACKS[key]
	volume_db = track_db
	stream = load("res://audio/music/%s.ogg" % key)
	play()


func refresh_gain() -> void:
	if not ending:
		volume_db = track_db + scene_gain + warning_gain + pause_gain


func set_warning(active: bool) -> void:
	if ducked == active or ending:
		return
	ducked = active
	if dip:
		dip.kill()
	dip = create_tween().set_trans(Tween.TRANS_SINE)
	dip.tween_method(set_warning_gain, warning_gain, DUCK_DB if active else 0.0,
		0.045 if active else 0.32)


func set_warning_gain(value: float) -> void:
	warning_gain = value
	refresh_gain()


func set_calibration_gain(value: float) -> void:
	scene_gain = value
	refresh_gain()


func ensure_glass_bus() -> void:
	# 僅房間的配樂通過濾波，最終仍由玩家的 Music 滑桿控制。
	var index := AudioServer.get_bus_index(GLASS)
	if index < 0:
		index = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(index, GLASS)
		AudioServer.set_bus_send(index, &"Music")
		var effect := AudioEffectLowPassFilter.new()
		effect.resonance = 0.12
		AudioServer.add_bus_effect(index, effect)
		var reverb := AudioEffectReverb.new()
		reverb.room_size = 0.78
		reverb.damping = 0.7
		AudioServer.add_bus_effect(index, reverb)
	low_pass = AudioServer.get_bus_effect(index, 0)
	space = AudioServer.get_bus_effect(index, 1)


func set_filter(amount: float) -> void:
	filter_amount = amount
	if amount > 0.0:
		if not low_pass:
			ensure_glass_bus()
		low_pass.cutoff_hz = 20000.0 * pow(LOW_PASS / 20000.0, amount)
		space.wet = 0.28 * amount
		space.dry = 1.0 - 0.13 * amount
		bus = GLASS
	else:
		bus = &"Music"


func set_pause_gain(value: float) -> void:
	pause_gain = value
	refresh_gain()


func listen(mode: StringName) -> void:
	if ending:
		return
	var target := 0.0
	match mode:
		&"pause": target = -5.25
		&"overview": target = -5.0
		&"failed": target = -7.6
	var through_glass := mode == &"pause" or mode == &"failed"
	var seconds := RECOVERY if mode == &"play" else 0.22
	if atmosphere:
		atmosphere.kill()
	atmosphere = create_tween().set_trans(Tween.TRANS_SINE).set_parallel()
	atmosphere.tween_method(set_pause_gain, pause_gain, target, seconds)
	atmosphere.tween_method(set_filter, filter_amount, 1.0 if through_glass else 0.0, seconds)


func reset_for_retry() -> void:
	if dip:
		dip.kill()
	ducked = false
	scene_gain = 0.0
	set_warning_gain(0.0)
	listen(&"play")


func finish() -> void:
	if ending:
		return
	ending = true
	if dip:
		dip.kill()
	if atmosphere:
		atmosphere.kill()
	set_filter(0.0)
	var fade := create_tween().set_trans(Tween.TRANS_SINE)
	fade.tween_property(self, "volume_linear", 0.0, 1.19 if track == FINAL else 0.60)
	fade.tween_callback(stop)
	clear_handoffs(get_tree())
	if EXITS.has(track):
		# 尾音可跨過換景。一次性播放器結束後自動釋放。
		var handoff := AudioStreamPlayer.new()
		handoff.name = "ExitMusic"
		handoff.add_to_group(&"exit_music")
		handoff.bus = &"Music"
		handoff.process_mode = Node.PROCESS_MODE_ALWAYS
		handoff.stream = load("res://audio/music/exit_%s.ogg" % EXITS[track])
		handoff.finished.connect(handoff.queue_free)
		get_tree().root.add_child(handoff)
		handoff.play()
