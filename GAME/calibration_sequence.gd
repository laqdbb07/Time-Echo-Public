extends Node2D
## 裝在校準室牆上的控制螢幕、復原燈與安全門。所有燈序共用校準室的時鐘。

const UI := preload("res://lab_ui.gd")
const GLOW := preload("res://mechanisms/bloom.png")
const BLUE := Color("#66e6ff")
const GREEN := Color("#74ffca")
const RED := Color("#ff6656")
const GOLD := Color("#ffca78")
const PLATE := Color("#061423")
const SCREEN := Vector2(735, 371)
const CYCLE := 3.25
const FAULT := 9.35
const DARK := 10.5
const ALARM := 11.15
const COUNT := 13.65
const ROUTE := 15.35
const WALK := 16.04
const FADE := 17.50
const END := 18.0

var t := 0.0
var start_pos: Vector2
var start_zoom: float
@onready var room := get_parent()
@onready var camera := get_node("../LevelCamera") as Camera2D
@onready var actor := get_node("../Player/Rescuer") as Sprite2D
@onready var hud := get_node("../EchoStatus/Status") as Control


func _ready() -> void:
	z_index = -1
	hide()


func prepare() -> void:
	start_pos = camera.position
	start_zoom = camera.zoom.x
	camera.set_process(false)
	camera.monitors.hide()
	hud.queue_redraw()
	# 校準已過關，角色的動作由這段演出接手，不再輸入或改動碰撞。
	actor.frame_coords = Vector2i.ZERO
	actor.flip_h = false


func set_shot(center: Vector2, magnification: float) -> void:
	camera.zoom = Vector2.ONE * magnification
	camera.position = center
	camera.force_update_scroll()


func unlock_shot(seconds: float) -> void:
	var amount := smoothstep(0, 1.0, seconds) * (1.0 - smoothstep(2.70, 3.5, seconds))
	var target: Vector2 = room.player.position - Vector2(0, 10)
	var ratio := get_viewport_rect().size.y / 648.0
	set_shot(start_pos.lerp(target, amount), lerpf(start_zoom, 2.68 * ratio, amount))
	actor.position.y = (420.0 - room.player.position.y) * smoothstep(0.0, 0.32, seconds)
	actor.frame_coords = Vector2i(int(seconds * 5) % 8, 0)


func begin() -> void:
	show()
	hud.hide()
	get_node("../EchoStatus/LevelBadge").hide()
	get_node("../Exit/Label").hide()
	camera.monitors.hide()
	update_shot(0.0)


func update_shot(seconds: float) -> void:
	t = seconds
	self_modulate.a = smoothstep(0.0, 0.5, t)
	var screen := get_viewport_rect().size
	var ratio := minf(screen.x / 1152.0, screen.y / 648.0)
	var open := smoothstep(0, 1.15, t)
	var approach := smoothstep(4.5, 9.05, t) * (1.0 - smoothstep(10.1, 11.65, t))
	var leave := smoothstep(15.1, WALK, t)
	var count_in := smoothstep(12.7, 14.15, t) * (1.0 - leave)
	var zoom := 2.96 + 1.20 * approach + 1.37 * count_in + 0.39 * leave
	var focus := Vector2(798, 378).lerp(Vector2(751, 378), approach + count_in)
	focus.x -= 14.0 * leave
	if t > 12.08 and t < 12.4:
		focus.y += 1.9 * sin((t - 12.08) * 88.0) * (1.0 - smoothstep(12.08, 12.4, t))
	set_shot(start_pos.lerp(focus, open), lerpf(start_zoom, zoom * ratio, open))
	pose()
	queue_redraw()


func pose() -> void:
	# 回頭望向異常的控制螢幕，閘門落下時轉回；離場時只移動演出用的圖像。
	# 鏡頭停在螢幕和出口之間。起步後維持步速，整個角色出鏡才淡出。
	var elapsed := maxf(0.0, t - WALK)
	var ramp := minf(elapsed / 0.20, 1.0)
	var right := camera.position.x + get_viewport_rect().size.x * 0.5 / camera.zoom.x
	var travel := (right + 24.0 - 829.0) * (elapsed - 0.1 * ramp * (2.0 - ramp)) / (FADE - WALK - 0.22)
	var setback: float = (room.player.position.x - 829) * smoothstep(0.75, 1.28, t)
	actor.position.x = travel - setback
	var turn := 0.52 if t < ALARM else ALARM
	actor.flip_h = t >= ALARM
	if t >= turn and t < turn + 0.23:
		actor.frame_coords = Vector2i(mini(4, int((t - turn) * 22)), 1)
	else:
		actor.flip_h = t >= 0.75 and t < ALARM
		if (t > 0.75 and t < 1.28) or t >= WALK:
			actor.frame_coords = Vector2i(int((travel + setback) * 0.30) % 12, 2)
		else:
			actor.frame_coords = Vector2i(int(t * 5) % 8, 0)


func screen_message() -> String:
	if t < FAULT:
		return "Chamber reset"
	if t < DARK:
		return "Reset loop"
	if t < ALARM:
		return ""
	if t < COUNT:
		return "Lockdown"
	if t < ROUTE:
		return "Personnel remaining"
	return "Evacuate"


func line(text: String, y: float, px: int, color: Color) -> void:
	var font: Font = UI.TYPE.DISPLAY if px > 16 else UI.TYPE.BODY
	draw_string(font, Vector2(-148, y), tr(text), HORIZONTAL_ALIGNMENT_CENTER, 296, px, color)


func lamp(p: Vector2, tint: Color, intensity: float, radius: float) -> void:
	draw_texture_rect(GLOW, Rect2(p - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, Color(tint, intensity))


func _draw() -> void:
	var progress := clampf((t - 0.8) / CYCLE, 0, 2.62)
	var cycle := fmod(progress, 1.0)
	var power := smoothstep(0.04, 0.84, cycle)
	if t >= 8.12 and t < FAULT:
		power = clampf(power + 0.14 * sin((t - 8.12) * 17.0) * smoothstep(8.12, 8.54, t) * (1 - smoothstep(9.0, FAULT, t)), 0, 1)
	var black := t >= DARK and t < ALARM
	var tint := BLUE if t < FAULT else RED
	var fade := smoothstep(0.0, 0.55, t)
	# 兩次同樣的燈序與歸零，第三輪被外站截斷。
	for i in 8:
		var p := Vector2(677 + i * 20, 311)
		var lit := not black and (power * 8 > i or t >= ALARM)
		draw_rect(Rect2(p - Vector2(9, 3), Vector2(18, 7)), Color(PLATE, fade))
		if lit:
			draw_rect(Rect2(p - Vector2(7, 1), Vector2(14, 2)), tint)
			lamp(p, tint, 0.69, 17)
	var glitch := Vector2.ZERO
	if t >= 7.6 and t < DARK:
		glitch.x = sin(t * 62.0) * (1.2 if t >= FAULT else 0.35)
	draw_set_transform(SCREEN + glitch, 0, Vector2(0.50, 0.50))
	console(power, tint, black)
	draw_set_transform(Vector2.ZERO)
	scanner(power, tint)
	shutter()
	if t >= ROUTE:
		route_lights()


func console(power: float, tint: Color, black: bool) -> void:
	var face := Rect2(-154, -83, 308, 166)
	draw_rect(face.grow(8), Color("#020a13"))
	draw_rect(face.grow(6), Color("#345064"), false, 3)
	draw_rect(face, PLATE)
	if black:
		return
	if t >= COUNT:
		tint = GOLD if t < ROUTE else GREEN
	draw_rect(Rect2(-154, -83, 308, 3), tint)
	for y in range(-77, 83, 5):
		draw_line(Vector2(-153, y), Vector2(153, y), Color(tint, 0.047), 1)
	for x in [-143, 143]:
		draw_circle(Vector2(x, -67), 2, tint)
	line("TIME LAB   /   00", -54, 16, tint)
	draw_line(Vector2(-132, -42), Vector2(132, -42), Color(tint, 0.5), 1)
	if t < FAULT:
		line(screen_message(), -6, 24, UI.TEXT)
		draw_rect(Rect2(-123, 12, 246, 12), Color("#25384e"))
		draw_rect(Rect2(-123, 12, floorf(246 * power), 12), tint)
		for i in 19:
			draw_rect(Rect2(-111 + 12.3 * i, 12, 2, 12), PLATE)
		line("%d %%" % roundi(power * 100), 57, 24, tint)
		if t >= 7.55:
			for i in 4:
				var y := fmod(275 * t + i * 42, 158) - 79
				draw_rect(Rect2(-149, y, 298, 3), Color(BLUE, 0.30))
	elif t < ALARM:
		line(screen_message(), 0, 24, tint)
		line("Time anomaly", 42, 24, UI.TEXT)
	elif t < COUNT:
		if get_node("/root/Language").subtitles:
			preload("res://cinema/lab_display.gd").waveform(self, Vector2(95, -60), tint, t)
			line("Emergency lockdown in effect.", 0, 16, tint)
		else:
			line(screen_message(), 3, 36, tint)
		line("Main passage sealed", 48, 16, UI.TEXT)
	elif t < ROUTE:
		line(screen_message(), -5, 24, UI.TEXT)
		line("01", 52, 36, tint)
	else:
		line(screen_message(), 0, 24, UI.TEXT)
		line("01  >  02  >  03  >  04", 46, 16, GREEN)


func scanner(power: float, tint: Color) -> void:
	# 導軌在每輪復原移回起點。第三輪保留前幾個位置的殘光，最後卡在半途。
	var x := 674.0 + 122.0 * power
	draw_rect(Rect2(665, 422, 140, 8), PLATE)
	draw_rect(Rect2(669, 425, 132, 2), Color("#34465b"))
	for i in 13:
		draw_rect(Rect2(675 + i * 10, 429, 1, 2), Color("#7596a6"))
	if t >= 7.55 and t < FAULT:
		for trail in 4:
			var past := fmod(t - 0.8 - 0.14 * (trail + 1), CYCLE) / CYCLE
			var previous := 674 + 122 * smoothstep(0.04, 0.84, past)
			var ghost := Color(BLUE, (4 - trail) * 0.15)
			draw_rect(Rect2(previous - 6, 421, 12, 10), ghost)
			draw_line(Vector2(previous, 411), Vector2(previous, 431), ghost, 1.4)
	draw_rect(Rect2(x - 7, 420, 14, 11), Color("#548094"))
	draw_rect(Rect2(x - 6, 421, 12, 9), PLATE)
	draw_rect(Rect2(x - 4, 424, 8, 3), tint)
	lamp(Vector2(x, 425), tint, 0.6, 12)


func shutter() -> void:
	if t < ALARM:
		return
	var drop := smoothstep(ALARM + 0.18, 12.1, t)
	draw_rect(Rect2(847, 373, 34, 63), Color("#05101d", drop))
	var bottom := 373.0 + 63.0 * drop
	for i in 9:
		var y := bottom - (i + 1) * 7.0
		var top := maxf(373, y)
		if top < y + 7:
			draw_rect(Rect2(847, top, 34, y + 7 - top), Color("#263141"))
			draw_line(Vector2(848, top), Vector2(880, top), Color("#596177"), 0.65)
	if drop > 0.12:
		draw_rect(Rect2(847, bottom - 5, 34, 5), Color("#151521"))
		for i in 5:
			draw_line(Vector2(848 + 7 * i, bottom - 1), Vector2(851 + 7 * i, bottom - 4), GOLD, 2.2)
	draw_rect(Rect2(850, 365, 28, 3), RED)
	lamp(Vector2(864, 367), RED, 0.78 + 0.17 * sin(6 * t), 30)


func route_lights() -> void:
	# 平台原本只到 x=916。演出時伸出撤離通道，不改變遊戲碰撞。
	var length := ceilf(get_viewport_rect().size.x / camera.zoom.x * smoothstep(ROUTE, WALK, t))
	draw_rect(Rect2(916, 436, length, 48), Color("#071322"))
	draw_rect(Rect2(916, 436, length, 2), Color("#99bac5"))
	draw_rect(Rect2(916, 438, length, 14), Color("#183346"))
	for i in ceili(length / 12.0):
		draw_rect(Rect2(918 + i * 12, 456, 8, 22), Color("#122b39"))
	for i in 11:
		if t < ROUTE + 0.10 * i:
			break
		var p := Vector2(826 + i * 15, 443)
		lamp(p, GREEN, 0.5, 14)
		draw_polyline(PackedVector2Array([p + Vector2(-2, -3), p + Vector2(2, 0), p + Vector2(-2, 3)]), GREEN, 1.4)
	if t >= ROUTE + 0.5:
		draw_set_transform(Vector2(912, 390), 0, Vector2(0.50, 0.50))
		draw_rect(Rect2(-57, -19, 114, 38), PLATE)
		line("01  >>>", 8, 24, GREEN)
