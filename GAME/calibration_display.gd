extends Control
## 螢幕提示跟隨語系，場景按鍵跟隨世界座標。暫停時由 EchoStatus 一起隱藏。

const UI := preload("res://lab_ui.gd")
const GLOW := preload("res://mechanisms/bloom.png")
@onready var room := get_parent().get_parent()
var prompt := UI.label("", 16, UI.TEXT, 38)


func _ready() -> void:
	name = "Guidance"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(prompt)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_stylebox_override("normal", UI.surface(UI.PANEL, UI.LINE, 1))


func _process(_delta: float) -> void:
	prompt.text = room.instruction()
	prompt.visible = not prompt.text.is_empty()
	prompt.position = Vector2(size.x * 0.5 - 280, 18)
	prompt.size = Vector2(560, 38)
	prompt.add_theme_color_override("font_color", Color("#ffcf85") if room.missed else UI.TEXT)
	queue_redraw()


func tag(at: Vector2, key: String) -> void:
	var w := UI.TYPE.BODY.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 22
	var rect := Rect2(at.x - w / 2, at.y - 15, w, 30)
	draw_rect(rect, UI.INK)
	draw_rect(rect, UI.CYAN, false, 1)
	draw_string(UI.TYPE.BODY, at + Vector2(-w / 2, 6), key, HORIZONTAL_ALIGNMENT_CENTER, w, 16, UI.TEXT)
	draw_colored_polygon([at + Vector2(-5, 16), at + Vector2(5, 16), at + Vector2(0, 21)], UI.CYAN)


func _draw() -> void:
	var t: float = room.elapsed
	var view := get_viewport().canvas_transform
	var hand: Vector2 = room.player.get_global_transform_with_canvas().origin + Vector2(-7 * room.player.rescuer.facing, 5) * view.x.x
	match room.phase:
		room.Phase.BOOT:
			draw_rect(Rect2(0, 0, size.x, size.y - 114), Color(UI.INK, 0.86 * (1.0 - minf(t, 1.0))))
			glow(hand, UI.CYAN, 36.0)
		room.Phase.PRACTICE:
			if not room.executing and not room.recording and not room.slots[0].is_ready():
				tag(view * Vector2(367, 417), "Q")
				tag(view * Vector2(450, 386), "A / D")
			elif room.executing and room.player.position.x > 530 and room.player.position.x < 710:
				tag(view * Vector2(671, 405), tr("Space"))
		room.Phase.UNLOCK:
			transfer(t, hand)
		room.Phase.LOCKDOWN:
			incident(t)
	header()


func transfer(t: float, hand: Vector2) -> void:
	var focus := smoothstep(0.0, 0.55, t)
	var finish := smoothstep(2.93, 3.50, t)
	var tint := UI.VIOLET
	var strip: Rect2 = room.echo_status.strips[1].get_global_rect()
	var lock := strip.position + Vector2(strip.size.x * 0.5, 46 * strip.size.y / 78)
	draw_rect(Rect2(0, 0, size.x, size.y - 114), Color(UI.INK, focus * (0.54 - 0.23 * finish)))
	glow(hand, tint, 31 + 22 * sin(minf(t, 1.0) * PI) + 4 * sin(t * 5))
	if t < 1.02:
		draw_arc(hand, 9 + 51 * t, 0, TAU, 42, Color(tint, 1 - t), 2.2)
	if t > 0.50 and t < 1.88:
		var a := hand + Vector2(116, -91)
		var b := lock + Vector2(-94, -120)
		for i in range(16, -1, -1):
			var k := (t - 0.5 - 0.018 * i) / 1.08
			if k <= 0 or k >= 1:
				continue
			var p := hand.bezier_interpolate(a, b, lock, smoothstep(0, 1, k))
			var intensity := 1.0 - i / 17.0
			if i == 0:
				glow(p, tint, 46)
			else:
				p.x += sin(i + 23 * k) * i * 0.4
				draw_circle(p, 1 + 3 * intensity, Color(tint, intensity))
	if t > 1.50 and t < 3.45:
		var pulse := smoothstep(1.50, 1.75, t) * (1.0 - finish)
		draw_rect(strip.grow(1), Color(tint, pulse), false, 2)
		if t < 2.39:
			var burst := clampf((t - 1.82) / 0.57, 0, 1)
			for i in 14:
				var start := Vector2.RIGHT.rotated(i * TAU / 14)
				var p := lock + start * (9 + burst * (38 + 9 * (i % 3)))
				draw_rect(Rect2(p, Vector2(3, 3)), Color(tint, (1.0 - burst) * pulse))
			draw_texture_rect(GLOW, Rect2(lock - Vector2(51, 51), Vector2(102, 102)), false, Color(tint, 0.66 * pulse))
		if t >= 2.08:
			var length := (strip.size.x - 50) * smoothstep(2.08, 3.02, t)
			var rail := strip.position + Vector2(25, strip.size.y * 50.0 / 78)
			draw_rect(Rect2(rail.x, rail.y - 2, length, 4), Color(tint, pulse))
			glow(rail + Vector2(length, 0), tint, 45 * pulse)
	var announce := 2.93 if get_node("/root/Language").subtitles else float(room.REVEAL)
	if t >= announce:
		var alpha := smoothstep(announce, announce + 0.32, t)
		var ability := tr("You can now record a second Echo.") if t >= room.REVEAL else ""
		banner(tr("Calibration complete"), ability, tint, alpha)
		if t >= room.CONTINUE_DELAY:
			center_line(tr("Enter to continue"), 61, 16, UI.TEXT)


func incident(t: float) -> void:
	var seq = room.sequence
	var bars := roundf(size.y * 0.117 * smoothstep(0, 0.63, t))
	var blackout := smoothstep(10.27, seq.DARK, t) * (1.0 - smoothstep(seq.ALARM, seq.ALARM + 0.33, t))
	var flash := smoothstep(seq.ALARM, seq.ALARM + 0.26, t) * (1.0 - smoothstep(14.9, 16.5, t))
	if flash > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.84, 0.08, 0.035, flash * (0.13 + 0.055 * sin(t * 6))))
	if blackout > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(UI.INK, 0.96 * blackout))
	for y in [0.0, size.y - bars]:
		draw_rect(Rect2(0, y, size.x, bars), Color("#030914"))
	if t > seq.FADE:
		draw_rect(Rect2(Vector2.ZERO, size), Color(Color.BLACK, smoothstep(seq.FADE, seq.END - 0.03, t)))


func header() -> void:
	if room.phase == room.Phase.LOCKDOWN and room.elapsed > room.sequence.FADE:
		return
	var right_y := 18.0
	# 回放時遠端小窗佔用右上角，操作說明移到小窗下方。
	for panel in room.get_node("LevelCamera").monitors.panels:
		if panel.is_visible_in_tree():
			right_y = maxf(right_y, panel.position.y + panel.size.y + 8)
	var at := Vector2(size.x - 226, right_y)
	draw_rect(Rect2(at, Vector2(208, 34)), Color(UI.INK, 0.88))
	draw_string(UI.TYPE.BODY, at + Vector2(0, 22), tr("Esc  Pause    K  Skip"), HORIZONTAL_ALIGNMENT_CENTER, 208, 16, UI.TEXT)


func glow(at: Vector2, tint: Color, radius: float) -> void:
	draw_texture_rect(GLOW, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, tint)
	draw_rect(Rect2(at - Vector2(3, 2), Vector2(6, 4)), Color.WHITE)


func banner(title: String, detail: String, color: Color, alpha: float) -> void:
	var rect := Rect2(size.x * 0.5 - 247, size.y * 0.30 - 62, 494, 144)
	draw_rect(rect, Color(UI.PANEL, UI.PANEL.a * alpha))
	draw_rect(rect, Color(UI.LINE, alpha), false, 1)
	draw_rect(Rect2(rect.position, Vector2(494, 3)), Color(color, alpha))
	center_line(title, -12, 24, Color(color, alpha))
	center_line(detail, 26, 16, Color(UI.TEXT, alpha))


func center_line(value: String, dy: int, px: int, color: Color) -> void:
	var font: Font = UI.TYPE.BODY if px == 16 else UI.TYPE.DISPLAY
	draw_string(font, Vector2(0, size.y * 0.30 + dy), value, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, color)
