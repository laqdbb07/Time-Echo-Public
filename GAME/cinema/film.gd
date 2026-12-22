extends "res://cinema/stage.gd"
## 音效與鏡頭共用秒數。重看只建立過場，不需要遊戲房間或槽位。
const ACCESS := preload("res://menu/menu_access.gd")
const WORDMARK := preload("res://menu/wordmark.gd")
const MENU := "res://main_menu.tscn"
const INVITATION := 24.0
const FITTING := INVITATION + 9.5
const DEMO := FITTING + 3.4
const LAB := DEMO + SIM_LENGTH - 2.0
const CREDITS := 29.5
const INTRO_LENGTH := LAB + 20.0
const END_LENGTH := CREDITS + 7.0
const INTRO_CUES := [
	[0.0, &"drill", &"SFX"], [CONTROL_AT, &"control", &"Voice"], [REPLY_AT, &"rescuer", &"Voice"],
	[21.0, &"intro_music", &"Music"], [INVITATION, &"trial", &"SFX"],
	[DEMO + 0.44, &"record", &"SFX", -8.0], [DEMO + SIM_PRESS, &"lift", &"SFX", -12.0],
	[DEMO + SIM_TURN, &"rewind", &"SFX", -7.0], [DEMO + SIM_REPLAY, &"spawn", &"SFX", -9.0],
	[DEMO + SIM_REPLAY + SIM_PRESS, &"lift", &"SFX", -12.0],
	[LAB, &"intro_sfx", &"SFX"]
]
const END_CUES := [[0.0, &"outro_music", &"Music"], [0.0, &"outro_sfx", &"SFX"]]

@export var ending := false
var elapsed := 0.0
var replay := false
var leaving := false
var holding := false
var held := 0.0
var next_cue := 0
var audio: Array[AudioStreamPlayer] = []
var wordmark := WORDMARK.new()


func _ready() -> void:
	var access := ACCESS.new(Language.preferences_path)
	replay = not has_meta(&"escaped") if ending else access.intro_started
	if not ending and not replay:
		remember("intro_started")
	for cue in END_CUES if ending else INTRO_CUES:
		var voice := AudioStreamPlayer.new()
		if cue.size() == 4:
			voice.stream = load("res://audio/sfx/%s.wav" % cue[1])
			voice.volume_db = cue[3]
		else:
			voice.stream = load("res://cinema/sound/%s.ogg" % cue[1])
		voice.name = cue[1]
		voice.bus = cue[2]
		add_child(voice)
		audio.append(voice)
	add_child(wordmark)
	wordmark.hide()
	refresh()


func remember(key: String) -> void:
	var result := Language.mark_progress(key)
	if result != OK:
		push_warning("無法儲存過場進度 %s (%s)" % [key, error_string(result)])


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
	if leaving:
		return
	if event.is_action_released("ui_cancel"):
		holding = false
		held = 0
	elif event.is_action_pressed("ui_cancel"):
		if not ending or replay:
			return_home()
		elif elapsed < CREDITS:
			holding = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		holding = false
		held = 0


func _process(delta: float) -> void:
	if leaving:
		return
	elapsed += delta
	if holding and elapsed < CREDITS:
		held += delta
		if held >= 1.0:
			elapsed = CREDITS
			holding = false
			for voice in audio:
				if voice.bus == &"Music":
					voice.play(CREDITS)
				else:
					voice.stop()
	if elapsed >= (END_LENGTH if ending else INTRO_LENGTH):
		if ending and not replay:
			remember("credits_finished")
		return_home()
		return
	refresh()


func refresh() -> void:
	var cues := END_CUES if ending else INTRO_CUES
	while next_cue < cues.size() and elapsed >= cues[next_cue][0]:
		var offset := elapsed - float(cues[next_cue][0])
		if offset < audio[next_cue].stream.get_length():
			audio[next_cue].play(offset)
		next_cue += 1
	var fade := credits_fade(elapsed) if ending else window(elapsed - LAB, 14.4, 16.0, 19.18, 20.0)
	wordmark.visible = fade > 0
	wordmark.modulate.a = fade
	var factor := minf(size.x / 1152, size.y / 648)
	wordmark.scale = Vector2.ONE * factor
	var center := Vector2(0.5, 0.27) if ending else Vector2(0.277, 0.43 - smoothstep(16.1, 19.5, elapsed - LAB) * 0.20)
	wordmark.position = (size * center - wordmark.custom_minimum_size * factor / 2).round()
	queue_redraw()


func return_home() -> void:
	leaving = true
	for voice in audio:
		voice.stop()
	var result := get_tree().change_scene_to_file(MENU)
	if result != OK:
		leaving = false
		push_error(error_string(result))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	if leaving:
		return
	var t := elapsed
	lens()
	if ending:
		if t < CREDITS:
			farewell(t)
			lens()
			shade_edges(t, 1.0 - smoothstep(21.0, 22.53, t))
			veil(1.0 - window(t, 0, 0.42, 27.26, CREDITS))
			var text_in := window(t, 22.54, 23.18, 28.78, CREDITS)
			if text_in > 0:
				caption("You couldn't have made it alone.", 456, 24, Color(UI.TEXT, text_in))
				caption("And yet, it was always you.", 496, 24, Color(GOLD, text_in * smoothstep(25.40, 26.08, t)))
		else:
			credits(t)
	else:
		if t < INVITATION:
			drill(t)
			lens()
			veil(smoothstep(22.96, INVITATION, t))
		elif t < FITTING:
			invitation(t - INVITATION)
		elif t < DEMO:
			fit_wristband(t - FITTING)
		elif t < DEMO + SIM_LENGTH:
			simulation(t - DEMO)
		else:
			observatory(t - LAB)
		lens()
		shade_edges(t, 1.0 - smoothstep(14.1, 16.0, t - LAB))
		veil(1.0 - smoothstep(0, 0.43, t))
		if Language.subtitles:
			if t >= CONTROL_AT - 0.06 and t < CONTROL_AT + 2.14:
				radio("CONTROL", "Everyone's out.", GOLD)
			elif t >= REPLY_AT - 0.07 and t < REPLY_AT + 2.73:
				radio("RESCUER", "I'm still holding the door.", CYAN)
	lens()
	if ending and not replay:
		if t < CREDITS and (t < 4.8 or holding):
			label_at("Hold Esc   Credits", Vector2(824, 32), 16, UI.MUTED, 238)
			draw_rect(Rect2(740, 38, 168 * held, 2), CYAN)
	elif t < 4.8 or (not ending and t < LAB + 13):
		label_at("Esc   Skip", Vector2(877, 32), 16, UI.MUTED, 158)
	# 寬高比超出電影畫幅時保持黑邊。
	draw_set_transform(Vector2.ZERO)
	var margin := (size - FRAME * fit()) / 2
	for edge in [Vector2.ZERO, size]:
		draw_rect(Rect2(Vector2(edge.x - (margin.x if edge.x else 0), 0), Vector2(margin.x, size.y)), Color.BLACK)
		draw_rect(Rect2(Vector2(0, edge.y - (margin.y if edge.y else 0)), Vector2(size.x, margin.y)), Color.BLACK)


func radio(speaker: String, words: String, tint: Color) -> void:
	var width := UI.TYPE.DISPLAY.get_string_size(tr(words), HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var tag := UI.TYPE.DISPLAY.get_string_size(tr(speaker), HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	label_at(speaker, Vector2(464 - width / 2, 519), 24, tint, tag + 4)
	draw_rect(Rect2(479 + (tag - width) / 2, 499, 2, 22), Color(tint, 0.56))
	label_at(words, Vector2(496 + tag / 2, 519), 24, UI.TEXT, width + 4)


func credits_fade(t: float) -> float:
	return window(t - CREDITS, 0.18, 0.93, 6.16, 7.0)


func credits(t: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, FRAME), INK)
	var strength := credits_fade(t)
	glow(Vector2(480, 240), Vector2(470, 360), CYAN, strength * 0.11)
	for i in 2:
		var p := Vector2(467 + i * 26, 66)
		var tint := VIOLET if i else CYAN
		draw_arc(p, 24, 0, TAU, 64, Color(tint, strength * 0.52), 1.2)
		glow(p + Vector2.RIGHT.rotated(t * 1.47 + i * PI) * 24, Vector2(24, 24), tint, strength)
	caption("A GAME BY", 251, 24, Color(CYAN, strength))
	label_at("TIME ECHO TEAM", Vector2(480, 350), 36, Color(UI.TEXT, strength), 540)
	caption("THANK YOU FOR PLAYING", 470, 16, Color(UI.MUTED, strength))
