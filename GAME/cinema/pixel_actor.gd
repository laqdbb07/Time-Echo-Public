extends Control
## 以 960 × 540 為攝影機座標。沿用 #41 的身體、轉頭和步幅，手部特寫另畫關節。
const UI := preload("res://lab_ui.gd")
const FRAME := Vector2(960, 540)
const INK := Color("#040b15")
const CYAN := Color("#6ff5ff")
const VIOLET := Color("#c59aff")
const GOLD := Color("#ffd49a")
const BLOOM := preload("res://mechanisms/bloom.png")
const CAST := [preload("res://characters/Player.png"), preload("res://characters/Echo-1.png"), preload("res://characters/Echo-2.png"), preload("res://cinema/evacuee.png")]
const EVACUEE := 3
var framing := Transform2D.IDENTITY


func fit() -> float:
	return minf(size.x / FRAME.x, size.y / FRAME.y)


func lens(focus := FRAME * 0.5, zoom := 1.0) -> void:
	var scale_px := fit() * zoom
	framing = Transform2D(0, Vector2.ONE * scale_px, 0, size / 2 - focus * scale_px)
	draw_set_transform_matrix(framing)


func brush(at: Vector2, scale_xy: Vector2, angle := 0.0) -> void:
	draw_set_transform_matrix(framing * Transform2D(angle, scale_xy, 0, at))


func window(t: float, start: float, full: float, end: float, out: float) -> float:
	return smoothstep(start, full, t) * (1.0 - smoothstep(end, out, t))


func veil(alpha: float) -> void:
	if alpha > 0:
		draw_rect(Rect2(Vector2.ZERO, FRAME), Color(INK, alpha))


func glow(at: Vector2, radius: Vector2, tint: Color, power: float) -> void:
	draw_texture_rect(BLOOM, Rect2(at - radius, radius * 2), false, Color(tint, power))


func label_at(key: String, at: Vector2, px: int, tint: Color, width: float) -> void:
	var font: Font = UI.TYPE.BODY if px == 16 else UI.TYPE.DISPLAY
	draw_string(font, (at - Vector2(width / 2, 0)).round(), tr(key), HORIZONTAL_ALIGNMENT_CENTER, width, px, tint)


func caption(key: String, y: float, px: int, tint: Color) -> void:
	label_at(key, Vector2(480, y), px, tint, 922)


func shade_edges(t: float, amount: float) -> void:
	for i in 16:
		var edge := Rect2(i * 6, i * 6, 960 - 12 * i, 540 - 12 * i)
		draw_rect(edge, Color(INK, (16 - i) * 0.011), false, 6)
	for y in [0.0, 540 - 54 * amount]:
		draw_rect(Rect2(0, y, 960, 54 * amount), Color("#020710"))
	for i in 95:
		var p := Vector2(fposmod(i * 188.36 + 4 * t, 960), 63 + fposmod(i * 433.28 - t * (2 + i % 6), 398))
		draw_rect(Rect2(p, Vector2.ONE * (1 + i % 2)), Color(CYAN, 0.13 + 0.1 * sin(t + i)))


func actor(t: float, feet: Vector2, unit: float, direction: int, walk := -1.0, turn := -1.0,
		kind := 0, opacity := 1.0, reach := -1.0, chest := 0.0, radio := 0.0, nod := 0.0,
		look_back := 0.0, equipped := true) -> void:
	var frame := Vector2i(int(t * 5) % 8, 0)
	if walk >= 0:
		frame = Vector2i(int(walk * 0.15 / unit) % 12, 2)
	if turn >= 0:
		frame = Vector2i(clampi(int(turn * 5), 0, 4), 1)
	var light := [CYAN, CYAN, VIOLET, GOLD][kind] as Color
	var tint := Color(Color.WHITE, opacity)
	if kind == 1 or kind == 2:
		glow(feet - Vector2(0, unit * 36), Vector2(48, 68) * unit, light, opacity * 0.23)
	else:
		glow(feet, Vector2(35, 4) * unit, INK, 0.8)
	brush(feet, Vector2(direction, 1) * unit)
	var uv := Vector2(frame) * 80
	if reach < 0 or frame.y != 0:
		draw_texture_rect_region(CAST[kind], Rect2(-40, -72, 80, 80), Rect2(uv, Vector2(80, 80)), tint)
	else:
		# 遠手在胸前握住肩上的電台。近手從背向觀眾的肩膀帶動前臂。
		var hand := Vector2(14, -13).lerp(Vector2(15, -27), radio)
		segment(Vector2(10, -30), Vector2(17 + 6 * radio, -17), 8, Color("#163764"), opacity)
		segment(Vector2(17 + 6 * radio, -17), hand, 7, Color("#293d58"), opacity)
		draw_texture_rect_region(CAST[kind], Rect2(-4, -36, 17, 30), Rect2(uv + Vector2(36, 36), Vector2(17, 30)), tint)
		draw_texture_rect_region(CAST[kind], Rect2(-20, -11, 40, 11), Rect2(uv + Vector2(20, 61), Vector2(40, 11)), tint)
		draw_rect(Rect2(-10, -30, 8, 18), Color(Color("#193460"), opacity))

		var shoulder := Vector2(-8, -29)
		var wrist := Vector2(-11, -15).lerp(Vector2(28, -31), reach)
		wrist = wrist.lerp(Vector2(7, -26), chest)
		var joint := shoulder.lerp(wrist, 0.46) + Vector2(-3 + reach * 4, 5 + 4 * sin(reach * PI))
		var sleeve := Color("#2184de") if kind == 0 else light.darkened(0.42)
		if kind == EVACUEE:
			sleeve = Color("#4b5971")
		segment(shoulder, joint, 10, sleeve, opacity)
		segment(joint, wrist, 9, sleeve.darkened(0.22), opacity)
		draw_rect(Rect2(-11, -32, 7, 2), Color(light, opacity))
		draw_rect(Rect2(-10, -29, 4, 1), Color(UI.TEXT, opacity))
		var band := joint.lerp(wrist, 0.67)
		draw_rect(Rect2(band - Vector2(2, 4), Vector2(4, 8)), Color(INK, opacity))
		draw_rect(Rect2(band - Vector2(1, 3), Vector2(2, 6)), Color(light.darkened(0.34) if equipped else GOLD, opacity))
		draw_rect(Rect2(wrist - Vector2(5, 5), Vector2(10, 10)), Color(INK, opacity))
		var glove_color := Color("#798aa0") if kind == EVACUEE or not equipped else light
		draw_rect(Rect2(wrist - Vector2(4, 3), Vector2(8, 4)), Color(glove_color, opacity))
		draw_rect(Rect2(wrist + Vector2(1, 0), Vector2(5, 5)), Color(light.darkened(0.67), opacity))
		if radio > 0:
			draw_rect(Rect2(12, -35, 6, 10), Color(INK, radio))
			draw_rect(Rect2(14, -32, 4, 2), Color(GOLD, radio))
			draw_rect(Rect2(hand - Vector2(3, 3), Vector2(7, 7)), Color(Color("#314560"), radio))
			for k in 3:
				draw_rect(Rect2(hand + Vector2(-2, -2 + k * 2), Vector2(4, 1)), Color(Color("#98b2ca"), radio))
		if kind != EVACUEE and equipped:
			glow(wrist, Vector2(12, 10), light, opacity * 0.48)
		if look_back > 0:
			uv = Vector2(roundf(look_back * 4) * 80, 80)
		draw_texture_rect_region(CAST[kind], Rect2(-24, -72 + nod, 48, 39), Rect2(uv + Vector2(16, 0), Vector2(48, 39)), tint)
	glow(Vector2(10 - 20 * look_back, -45 + nod), Vector2(19, 5), light, 0.34 * opacity)
	draw_set_transform_matrix(framing)


func segment(a: Vector2, b: Vector2, width: int, tint: Color, alpha: float) -> void:
	for i in 3:
		var w := width - i * 2
		var c := [INK, tint, tint.lightened(0.12)][i] as Color
		for j in 24:
			var p := a.lerp(b, j / 23.0).round() - Vector2.ONE * floorf(w * 0.5)
			draw_rect(Rect2(p, Vector2.ONE * w), Color(c, alpha))


func impact(at: Vector2, age: float, tint: Color) -> void:
	if age < 0 or age > 0.86:
		return
	var power := pow(1.0 - age / 0.86, 2)
	glow(at, Vector2(110, 93), tint, 0.88 * power)
	for offset in [0.0, 0.075]:
		if age > offset:
			draw_arc(at, 5 + 132 * (age - offset), 0, TAU, 62, Color(tint, power * 0.74), 2.2)
	draw_circle(at, 8, Color(Color.WHITE, power))


func glove(t: float, release: float, present: float, pressure: float, fitting := 3.0) -> void:
	# 同一機位。四根指節各晚一點伸開，手腕最後才離開玻璃。
	var contact := Vector2(385, 267)
	var wall := GOLD.lerp(CYAN, maxf(present, pressure))
	draw_rect(Rect2(0, 0, 960, 540), Color("#061323", 0.73))
	glow(contact, Vector2(470, 378), wall, 0.32)
	if fitting > 2.5:
		draw_rect(Rect2(326, 0, 13, 540), Color("#416980"))
		draw_rect(Rect2(337, 0, 3, 540), wall)
	if present < 1:
		draw_rect(Rect2(299, 137, 77, 263), Color(INK, 1.0 - present))
		draw_rect(Rect2(314, 156, 59, 226), Color(Color("#916448"), 1.0 - present))
		draw_rect(Rect2(345, 176, 51 - 16 * pressure, 187), Color(wall, 1.0 - present))
	var at := contact + Vector2(-16 * pressure + release * 93, 31 * release + 2 * sin(t * 3))
	brush(at, Vector2.ONE * 4.0, 0.22 - 0.14 * release)
	segment(Vector2(57, 7), Vector2(161, 12), 46, Color("#153d71"), 1)
	segment(Vector2(23, 0), Vector2(53, 5), 37, Color("#24374c"), 1)
	for j in 4:
		var u := smoothstep(j * 0.14, 0.55 + j * 0.14, release)
		var knuckle := Vector2(20 + j * 2, -15 + 10 * j)
		var middle := Vector2(5 - u * 8 + j * 2, knuckle.y - u * (13 - j * 6))
		var tip := middle + Vector2(-1 - u * (14 - absf(j - 1) * 2), 9 - 14 * u + j * u * 3)
		segment(knuckle, middle, 11, Color("#384c62"), 1)
		segment(middle, tip, 9, Color("#2a4058"), 1)
		draw_rect(Rect2(middle - Vector2(3, 3), Vector2(5, 2)), wall)
	segment(Vector2(43, 12), Vector2(21, 17 + release * 8), 11, Color("#3c526d"), 1)
	if present == 0:
		draw_rect(Rect2(51, -16, 13, 37), INK)
		draw_rect(Rect2(53, -14, 9, 33), Color("#5b6570"))
		draw_rect(Rect2(55, -14, 3, 33), GOLD)
	else:
		# 上下扣件各自滑入手腕。第二槽只在校準成功後才亮。
		var gap := roundf(54 * (1.0 - smoothstep(0.22, 1.03, fitting)))
		for side in [-1, 1]:
			var y: float = 4 + side * gap - (24 if side < 0 else 0)
			if fitting < 2.5:
				var retract := roundf(76 * smoothstep(1.11, 1.88, fitting))
				var jaw: float = y + (24 if side == 1 else 0) + side * retract
				var rail := jaw - (95 if side < 0 else 0)
				draw_rect(Rect2(54, rail, 15, 95), INK)
				draw_rect(Rect2(56, rail, 11, 95), Color("#658099"))
				draw_rect(Rect2(58, rail, 2, 95), Color("#aec5d2"))
				draw_rect(Rect2(45, jaw - (9 if side < 0 else 0), 33, 9), INK)
				draw_rect(Rect2(47, jaw + (2 if side > 0 else -7), 29, 5), Color("#2e4c69"))
				for j in 3:
					draw_rect(Rect2(49 + 4 * j, jaw + (3 if side > 0 else -6), 2, 3), GOLD)
			draw_rect(Rect2(47, y, 29, 24), INK)
			draw_rect(Rect2(49, y + 1, 25, 22), Color("#49607e"))
			draw_rect(Rect2(49, y + 2, 25, 2), UI.MUTED)
			draw_rect(Rect2(52, y + 17, 19, 3), Color("#273652"))
		var lit := smoothstep(1.18, 1.41, fitting)
		if gap <= 1:
			draw_rect(Rect2(50, -11, 23, 24), INK)
			for j in 2:
				var c := CYAN if j == 0 else VIOLET
				var amount := lit if j == 0 or fitting > 2.5 else 0.0
				draw_rect(Rect2(53 + 10 * j, -7, 7, 16), UI.LINE.lerp(c, amount))
				glow(Vector2(56 + j * 10, 1), Vector2(17, 26), c, 0.58 * amount)
	sleeve_mark(Vector2(87, -4))
	draw_set_transform_matrix(framing)


func sleeve_mark(origin: Vector2) -> void:
	for i in 2:
		draw_circle(origin + Vector2(i * 9, 0), 2.6, UI.TEXT)
	for j in 4:
		draw_rect(Rect2(origin + Vector2(17 + 3 * j, -5 - (j % 3)), Vector2(2, 10)), UI.TEXT)
	draw_rect(Rect2(origin + Vector2(17, 4), Vector2(11, 7)), UI.TEXT)
	draw_line(origin + Vector2(14, 5), origin + Vector2(20, 11), UI.TEXT, 3)
