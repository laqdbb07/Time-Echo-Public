extends "res://cinema/pixel_actor.gd"
## 門外的人用同一組動作和節奏報平安。
const HALL := preload("res://cinema/lab.png")
const OUTSIDE := preload("res://cinema/balcony.png")
const OBSERVATORY := preload("res://menu/cold.png")
const STATOR := preload("res://environment/stator.png")
const ROTOR := preload("res://environment/rotor.png")
const KNOCK_GAP := 0.54
const CONTROL_AT := 10.2
const DRILL_TAP := 13.3
const REPLY_AT := 19.12
const GOODBYE_TAP := 9.0
const ANSWER := 11.65
const DRILL_SCALE := 3.24
const FLOOR_Y := 405.0
const GLASS_X := 595.0


func shutter(x: float, top: float, bottom: float, width: float, tint: Color) -> void:
	draw_rect(Rect2(x, top, width, bottom - top), INK)
	for i in ceili((bottom - top) / 22):
		var y := bottom - 22 * i
		var h := minf(20, y - top)
		draw_rect(Rect2(x + 2, y - h, width - 4, h), Color("#23354b"))
		draw_rect(Rect2(x + 6, y - h, width - 12, 2), Color("#466078"))
		if h > 9:
			draw_rect(Rect2(x + 10, y - 7, width - 20, 5), Color("#101d2f"))
	draw_rect(Rect2(x, bottom - 12, width, 13), INK)
	for i in int(width / 12):
		draw_line(Vector2(x + 3 + i * 12, bottom - 3), Vector2(x + 8 + i * 12, bottom - 10), GOLD, 4)
	draw_rect(Rect2(x, bottom, width, 3), tint)
	glow(Vector2(x + width / 2, bottom), Vector2(width, 32), tint, 0.56)


func drill(t: float) -> void:
	# 先讓觀眾認出場地和兩個人，門開始落下才伸手。
	var press := smoothstep(4.85, 5.45, t) - window(t, 14.74, 15.35, 15.86, 16.27)
	if (t >= 4.82 and t < 6.14) or t >= 21.95:
		draw_texture(HALL, Vector2.ZERO, Color("#9b7980"))
		glove(t, 0, 0, press)
		return
	var reach := 0.76 * smoothstep(3.96, 4.87, t) + 0.24 * press
	var gate := 148 + 126 * smoothstep(3.90, 5.45, t) - 159 * smoothstep(5.5, 6.95, t)
	gate += 150 * window(t, 15.10, 16.24, 16.28, 17.27)
	var establish := smoothstep(0.0, 4.86, t)
	var approach := smoothstep(6.8, 9.12, t)
	var reveal := smoothstep(13.96, 16.86, t)
	var near := smoothstep(17.65, 22.0, t)
	var focus := Vector2(480, 270).lerp(Vector2(406, 270), establish)
	focus = focus.lerp(Vector2(527, 268), approach).lerp(Vector2(405, 275), reveal)
	var push := window(t, 9.86, DRILL_TAP, 13.96, 15.06)
	focus = focus.lerp(Vector2(570, 285), push)
	var zoom := 1.02 + 0.28 * establish + (approach - reveal) * 0.12 + push * 0.14 + near * 1.72
	lens(focus.lerp(Vector2(331, 298), near), zoom)
	draw_texture(HALL, Vector2.ZERO, Color("#9b7980"))
	veil(0.33)
	for i in 5:
		var x := 60 + 212 * i
		draw_rect(Rect2(x, 0, 19, 406), INK)
		draw_rect(Rect2(x + 1, 16, 2, 373), Color("#87665a"))
	for x in [188, 461, 736]:
		glow(Vector2(x, 130), Vector2(198, 206), Color("#ff974d"), 0.47)
		draw_rect(Rect2(x - 42, 124, 84, 4), GOLD)
	for i in 26:
		draw_rect(Rect2(i * 38, 405, 37, 8), Color("#5a5654"))
	draw_rect(Rect2(592, 118, 368, 287), Color("#83ffec", 0.09))
	for x in [495, 576]:
		draw_rect(Rect2(x, 0, 22, 405), INK)
		draw_rect(Rect2(x + 4, 0, 3, 405), Color("#677081"))
		draw_rect(Rect2(x + 13, 133, 3, 268), Color("#b49468"))
	shutter(510, 0, gate, 72, GOLD if press < 0.9 else CYAN)
	draw_rect(Rect2(523, 0, 44, 119), INK)
	draw_rect(Rect2(532, 84, 26, 16), Color("#47505a"))
	draw_rect(Rect2(602, 398, 18, 16), CYAN)
	glow(Vector2(611, 404), Vector2(56, 19), CYAN, 0.57)
	for i in 3:
		var arrow := Vector2(630 + i * 20, 284)
		draw_polyline(PackedVector2Array([arrow + Vector2(-6, -8), arrow, arrow + Vector2(-6, 8)]), CYAN, 3)
	var sign := 1.0 - smoothstep(6.75, 7.64, t)
	draw_rect(Rect2(124, 133, 312, 54), Color(INK, sign))
	draw_rect(Rect2(126, 135, 308, 50), Color(GOLD, 0.5 * sign), false, 2)
	label_at("RESCUE DRILL", Vector2(280, 173), 36, Color(GOLD, sign), 296)
	draw_rect(Rect2(674, 138, 124, 45), Color(INK, sign))
	label_at("EXIT", Vector2(736, 169), 24, Color(CYAN, sign), 112)
	# 門框旁的隔音玻璃。以同一條邊定位手套和兩圈漣漪。
	draw_rect(Rect2(GLASS_X - 2, 122, 3, 276), Color("#d5f8ff", 0.74))
	for i in 3:
		draw_line(Vector2(672 + i * 47, 127), Vector2(599 + i * 47, 308), Color(CYAN, 0.075), 11)
	draw_rect(Rect2(264, 267, 32, 71), INK)
	draw_rect(Rect2(268, 271, 23, 63), Color("#715942"))
	var switch_color := GOLD.lerp(CYAN, press)
	draw_rect(Rect2(282, 280, 20 - 9 * press, 45), switch_color)
	glow(Vector2(292, 302), Vector2(71, 70), switch_color, 0.48)
	var comm := window(t, 18.39, 19.04, 21.35, 21.97)
	var glance := window(t, 0.0, 0.72, 3.57, 4.18) + window(t, 8.12, 8.70, 14.12, 14.74)
	glance += window(t, 16.87, 17.48, 18.48, 19.08)
	actor(t, Vector2(398, FLOOR_Y), DRILL_SCALE, -1, -1, -1, 0, 1, reach, 0, comm, comm * 2, glance, false)
	if (t > CONTROL_AT - 0.15 and t < CONTROL_AT + 1.06) or comm > 0.65:
		glow(Vector2(350, 303), Vector2(32, 32), GOLD, 0.55 + 0.18 * sin(t * 57))
	evacuate(t)


func knock_reach(since: float) -> float:
	# 先蓄力，碰到玻璃才回彈，第二次碰到後讓手停在窗前。
	var reach := smoothstep(-0.82, 0, since)
	reach -= 0.18 * window(since, 0.016, 0.24, 0.29, KNOCK_GAP)
	reach -= 0.07 * smoothstep(KNOCK_GAP + 0.04, KNOCK_GAP + 0.32, since)
	return reach


func evacuate(t: float) -> void:
	# 共用救援員的地面與像素比例。四步越過安全線，減速站穩後才轉身。
	var at := Vector2(GLASS_X + DRILL_SCALE * 33, FLOOR_Y)
	var start := at - Vector2(160 * DRILL_SCALE, 0)
	var u := t - 6.65
	if u < 0:
		actor(t, start, DRILL_SCALE, 1, -1, -1, EVACUEE)
	elif u < 2.06:
		var v := 2.06 - u
		var travel := u - 0.13
		if u < 0.26:
			travel = u * u / 0.52
		elif v < 0.26:
			travel = 1.80 - v * v / 0.52
		var d := (at.x - start.x) * travel / 1.80
		actor(t, start + Vector2(d, 0), DRILL_SCALE, 1, d, -1, EVACUEE)
	elif u < 2.62:
		actor(t, at, DRILL_SCALE, 1, -1, smoothstep(2.14, 2.62, u), EVACUEE)
	else:
		var since := t - DRILL_TAP
		var reach := knock_reach(since) * (1.0 - smoothstep(14.45, 15.31, t))
		actor(t, at, DRILL_SCALE, -1, -1, -1, EVACUEE, 1, reach, 0, 0, 0, 0, false)
		var glass_at := Vector2(GLASS_X, FLOOR_Y - 31 * DRILL_SCALE)
		impact(glass_at, since, GOLD)
		impact(glass_at, since - KNOCK_GAP, GOLD)


func invitation(t: float) -> void:
	if t < 2.25:
		var fade := window(t, 0.05, 0.53, 1.76, 2.25)
		caption("Weeks later", 279, 24, Color(UI.TEXT, fade))
		return
	var press := window(t, 7.67, 8.0, 8.39, 8.76)
	var accepted := smoothstep(7.98, 8.14, t)
	var approach := smoothstep(5.9, 7.12, t)
	var pause := window(t, 6.69, 7.13, 7.54, 7.90)
	var tint := GOLD.lerp(CYAN, accepted)
	lens(Vector2(480, 270), 1.0 + 0.08 * smoothstep(2.25, 8.19, t))
	draw_texture(HALL, Vector2.ZERO, Color("#a58a80"))
	veil(0.55)
	draw_rect(Rect2(103, 96, 754, 348), INK)
	draw_rect(Rect2(110, 103, 740, 334), UI.LINE, false, 3)
	draw_rect(Rect2(122, 115, 716, 310), Color("#102035"))
	draw_rect(Rect2(122, 115, 716, 4), tint)
	for j in 3:
		draw_rect(Rect2(137 + 12 * j, 131, 8, 4), tint)
	glow(Vector2(480, 339), Vector2(375, 170), tint, 0.13 + 0.12 * press)
	caption("RESCUE TECHNOLOGY TRIAL", 171, 24, tint)
	caption("Volunteers wanted", 203, 16, UI.MUTED)
	caption("What if the one holding the door could get out too?", 264, 24, UI.TEXT)
	var button := Rect2(338, 306 + 3 * press, 284, 60)
	draw_rect(button, Color(tint, 0.09 + 0.12 * approach + 0.62 * accepted))
	draw_rect(button, tint, false, 2)
	caption("Volunteer" if t < 8.02 else "Enrolled", 344 + 3 * press, 24, INK if accepted > 0.5 else tint)
	# 食指從右下方靠近，停一下再按。袖口仍是演練時的救援隊圖記。
	var fingertip := Vector2(598, 355).lerp(Vector2(571, 340), press)
	fingertip += Vector2(245, 198) * (1.0 - approach) + Vector2(7, 4) * pause
	brush(fingertip, Vector2.ONE * 3.4, 0.37 - 0.14 * press)
	segment(Vector2(50, 10), Vector2(147, 23), 43, Color("#153d71"), 1)
	segment(Vector2(19, 9), Vector2(52, 10), 31, Color("#263853"), 1)
	for j in 3:
		segment(Vector2(10 + j * 2, 8 + j * 8), Vector2(29, 6 + j * 7), 10, Color("#354960"), 1)
	segment(Vector2(30, 3), Vector2(1, 0), 11, Color("#485d74"), 1)
	segment(Vector2(40, 8), Vector2(32, -8), 11, Color("#394e6a"), 1)
	draw_rect(Rect2(2, -3, 6, 2), tint)
	sleeve_mark(Vector2(69, 13))
	draw_set_transform_matrix(framing)
	impact(Vector2(563, 338), t - 8.0, CYAN)
	lens()
	veil(1.0 - window(t, 2.25, 2.66, 9.13, 9.5))


func fit_wristband(t: float) -> void:
	draw_texture(HALL, Vector2.ZERO)
	glove(t, 0, 1, 0, minf(t, 2.5))
	var active := smoothstep(1.18, 1.41, t)
	var color := UI.MUTED.lerp(CYAN, active)
	label_at("ECHO WRISTBAND", Vector2(238, 200), 24, color, 348)
	if active > 0:
		label_at("Slot 01 online", Vector2(238, 238), 16, Color(CYAN, active), 348)
	veil(1.0 - window(t, 0, 0.28, 3.08, 3.4))


# 模擬器和真實關卡分開，錄製與回放用同一段路徑，只有本體會轉向出口。
const SIM_START := Vector2(438, 376)
const SIM_STEP := 1.85
const SIM_TURN := 4.25
const SIM_REPLAY := 5.65
const SIM_PRESS := 2.55
const SIM_LENGTH := 11.8


func press_switch(local_time: float, kind: int) -> void:
	var p := clampf((local_time - 1.10) / 1.06, 0, 1)
	var distance := 158 * p
	var feet := SIM_START - Vector2(distance, 0)
	var walk := distance if p > 0 and p < 1 else -1.0
	var reach := smoothstep(2.16, SIM_PRESS, local_time) if p == 1 else -1.0
	actor(local_time, feet, SIM_STEP, -1, walk, -1, kind, 1.0, reach)


func simulation(t: float) -> void:
	lens(Vector2(480, 270), 1.0 + 0.035 * smoothstep(0, SIM_LENGTH, t))
	draw_texture(HALL, Vector2.ZERO)
	veil(0.67)
	var screen := Rect2(79, 84, 802, 370)
	draw_rect(screen.grow(10), INK)
	draw_rect(screen.grow(4), UI.LINE, false, 2)
	draw_rect(screen, Color("#081a2a"))
	for i in 25:
		draw_rect(Rect2(96 + 32 * i, 153, 1, 223), Color("#11314a"))
	for i in 7:
		draw_rect(Rect2(80, 184 + 32 * i, 800, 1), Color("#11314a"))
	draw_rect(Rect2(79, 84, 802, 3), CYAN)
	draw_rect(Rect2(79, 150, 802, 2), UI.LINE)
	label_at("TRIAL SIMULATION", Vector2(480, 128), 24, UI.TEXT, 720)
	draw_rect(Rect2(80, 376, 800, 3), UI.LINE)
	var back := smoothstep(SIM_TURN, SIM_TURN + 0.56, t)
	var echo_time := t - SIM_REPLAY
	var opening := smoothstep(SIM_PRESS, SIM_PRESS + 0.59, t) - back + smoothstep(SIM_PRESS, SIM_PRESS + 0.59, echo_time)
	var active := (t >= SIM_PRESS and t < SIM_TURN) or echo_time >= SIM_PRESS
	var color := CYAN if active else GOLD
	draw_rect(Rect2(190, 288, 22, 62), INK)
	draw_rect(Rect2(195, 293, 13, 52), UI.LINE)
	draw_rect(Rect2(206, 302, 13 if active else 18, 32), color)
	glow(Vector2(218, 319), Vector2(54, 54), color, 0.37)
	shutter(602, 153, 373 - 196 * opening, 42, color)
	draw_rect(Rect2(598, 152, 50, 21), UI.LINE)
	for j in 3:
		var pos := Vector2(737 + j * 23, 284)
		draw_polyline(PackedVector2Array([pos + Vector2(-6, -9), pos, pos + Vector2(-6, 9)]), Color(CYAN, 0.28 + 0.65 * opening), 4)
	var label := "Wristband recording"
	var ink := GOLD
	if t < SIM_TURN:
		press_switch(t, 0)
	elif echo_time < 0:
		label = "Return to start"
		ink = CYAN
		for j in 5:
			var phase := smoothstep(SIM_TURN + 0.04 * (4 - j), SIM_TURN + 0.67, t)
			actor(t, SIM_START - Vector2(158 * (1.0 - phase), 0), SIM_STEP, -1, -1, -1, 1, 0.14 * (1.0 - back))
		actor(t, SIM_START - Vector2(158 * (1.0 - back), 0), SIM_STEP, -1, -1, -1, 0, 1, 1.0 - back)
	else:
		label = "Echo replaying your actions"
		ink = CYAN
		press_switch(echo_time, 1)
		var turn := smoothstep(1.30, 1.70, echo_time)
		var progress := clampf((echo_time - 2.98) / 1.86, 0, 1)
		var d := 326 * progress
		actor(t, SIM_START + Vector2(d, 0), SIM_STEP, 1 if turn == 1 else -1,
			d if progress > 0 and progress < 1 else -1.0, turn if turn < 1 else -1.0)
	draw_rect(Rect2(80, 449, 800 * clampf((t if echo_time < 0 else echo_time) / SIM_TURN, 0, 1), 4), ink)
	label_at(label, Vector2(480, 422), 24, ink, 754)
	lens()
	veil(1.0 - window(t, 0, 0.28, SIM_LENGTH - 0.32, SIM_LENGTH))


func observatory(t: float) -> void:
	if t < 7.85:
		var pan := smoothstep(2.0, 6.52, t)
		if t < 6.52:
			lens(Vector2(508 + pan * 48, 273), 1.08 + 0.09 * pan)
		else:
			lens(Vector2(680, 299), 2.83 + 0.28 * smoothstep(6.52, 7.85, t))
		draw_texture(HALL, Vector2.ZERO)
		veil(0.25)
		actor(t, Vector2(680, 405), 2.62, -1, -1, -1, 0, 1, 0, 1.0 - smoothstep(6.25, 7.62, t), 0, 3.0 - 3.0 * smoothstep(5.63, 6.3, t))
		var scan := lerpf(395, 197, smoothstep(4.12, 6.64, t))
		draw_rect(Rect2(555, scan, 250, 2), Color(CYAN, 0.79))
		glow(Vector2(680, scan), Vector2(157, 13), CYAN, 0.53)
		if t < 6.52:
			draw_rect(Rect2(162, 173, 420, 126), Color(INK, 0.89))
			draw_rect(Rect2(162, 173, 420, 2), CYAN)
			label_at("HUMAN SUBJECTS    01", Vector2(372, 215), 24, CYAN, 406)
			label_at("Can one person complete a two-person test?", Vector2(372, 264), 16, UI.TEXT, 406)
			var x := 879 - 105 * pan
			draw_rect(Rect2(x, 0, 20, 540), Color(INK, 0.9))
			draw_rect(Rect2(x + 2, 0, 3, 540), Color("#355570"))
		else:
			glow(Vector2(655, 286), Vector2(89, 21), CYAN, window(t, 6.52, 6.84, 7.11, 7.56))
		lens()
		veil(1.0 - smoothstep(2.0, 2.46, t))
	elif t < 13.25:
		glass(t, false)
		lens()
		veil(smoothstep(12.65, 13.25, t))
	else:
		var zoom := 1.0 + 0.48 * (1.0 - smoothstep(13.25, 16.45, t))
		lens(Vector2(480 + 156 * (zoom - 1), 270 + 49 * (zoom - 1)), zoom)
		draw_texture_rect(OBSERVATORY, Rect2(Vector2.ZERO, FRAME), false)
		lens()
		veil(1.0 - window(t, 13.25, 13.88, 19.5, 20.0))


func glass(t: float, outside: bool) -> void:
	var since := t - GOODBYE_TAP
	var pane := Vector2(446, 293)
	var zoom := smoothstep(-1.5, 3.4, since)
	lens(Vector2(482 - zoom * 10, 265 + zoom * 6), 1.02 + zoom * 0.1)
	draw_texture(OUTSIDE if outside else HALL, Vector2.ZERO)
	veil(0.23 if outside else 0.64)
	draw_rect(Rect2(0, 0, pane.x, 540), Color("#06182d", 0.65))
	if outside:
		# 紫色手套落在青色肩上，第二聲由肩一路傳到玻璃。
		var response_time := t - ANSWER
		var shoulder := smoothstep(0.02, KNOCK_GAP, response_time)
		var reply := window(response_time, -0.8, 0, 1.34, 2.36)
		actor(t, Vector2(196, 418), 3.36, 1, -1, -1, 2, 0.94, shoulder)
		actor(t, Vector2(338, 419), 3.34, 1, -1, -1, 1, 0.96, reply, 0, 0, 2 * shoulder)
		var touch := Vector2(305, 318)
		if shoulder > 0:
			var glove_pos := Vector2(287, 315).lerp(touch, shoulder)
			draw_rect(Rect2(glove_pos - Vector2(14, 9), Vector2(27, 18)), Color(Color("#67498e"), shoulder))
			for finger in 3:
				draw_rect(Rect2(glove_pos + Vector2(-3 + 5 * finger, -8), Vector2(4, 12)), Color(VIOLET, shoulder))
		impact(touch, t - ANSWER - KNOCK_GAP, VIOLET)
		var wave := window(response_time, KNOCK_GAP - 0.06, KNOCK_GAP, 0.66, 1.04)
		draw_line(touch, touch.lerp(Vector2(446, 316), smoothstep(KNOCK_GAP - 0.12, KNOCK_GAP, response_time)), Color(VIOLET, wave), 4)
	else:
		glow(Vector2(636, 213), Vector2(424, 342), CYAN, 0.24)
		actor(t, Vector2(294, 450), 4.85, 1, -1, -1, 0, 0.054)
	for x in [112, 224, 392]:
		draw_line(Vector2(x, 0), Vector2(x - 127, 540), Color(CYAN, 0.044), 23)
	draw_rect(Rect2(430, 0, 16, 540), Color("#112439", 0.82))
	draw_rect(Rect2(431, 0, 2, 540), Color("#57819a"))
	draw_rect(Rect2(444, 0, 3, 540), Color("#a7eafa"))
	glow(Vector2(446, 270), Vector2(32, 217), CYAN, 0.24)
	if outside:
		actor(t, Vector2(610, 448), 5, -1, -1, -1, 0, 1, knock_reach(since))
		impact(pane, since, CYAN)
		impact(pane, since - KNOCK_GAP, CYAN)
		impact(Vector2(446, 316), t - ANSWER, CYAN)
		impact(Vector2(446, 316), t - ANSWER - KNOCK_GAP, VIOLET)
		glow(Vector2(888, 205), Vector2(311, 301), GOLD, 0.26)
	else:
		# 手抬到一半便停住。窗外沒有人，整段沒有敲擊音和接觸光。
		var hesitate := window(t, 8.35, 9.64, 10.53, 12.36)
		actor(t, Vector2(610, 448), 5, -1, -1, -1, 0, 1, 0.56 * hesitate, 0, 0, 2.6 * smoothstep(10.31, 12.22, t))


const FADE_START := 16.85
const ECHO_STAGGER := 1.55
const FADE_LENGTH := 3.0
const TURN_AWAY := FADE_START + ECHO_STAGGER + FADE_LENGTH + 0.70
const LEAVE := TURN_AWAY + 0.84
const WALK_TIME := 4.41
const ECHO_SIZE := 1.86

# 小塊位置和紋理座標相同，透明像素不發光。固定亂數讓每次重播都從同一處散開。
var fragments: Array[Array] = [[], []]


func prepare_fragments(index: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4917 + index
	for y in range(0, 80, 2):
		for x in range(16, 64, 2):
			var delay := rng.randf_range(0.0, 0.95) + 0.65 * y / 80.0
			var floating := rng.randf() < 0.13
			var drift := Vector2(rng.randf_range(-13, 27), rng.randf_range(-40, -14))
			if not floating:
				drift *= 0.09
			var life := rng.randf_range(1.02, 1.40) if floating else rng.randf_range(0.4, 0.84)
			fragments[index].append([Vector2(x, y), delay, life, drift, floating])


func farewell_echo(t: float, i: int) -> void:
	var start := FADE_START + i * ECHO_STAGGER
	var age := t - start
	var alpha := smoothstep(4.91 + 0.60 * i, 6.05 + 0.60 * i, t)
	if age >= FADE_LENGTH or alpha <= 0.0:
		return
	var feet := Vector2(315 - i * 109, 398)
	if age < 0:
		actor(t, feet, ECHO_SIZE, 1, -1, -1, i + 1, alpha)
		return
	if fragments[i].is_empty():
		prepare_fragments(i)
	var light := VIOLET if i else CYAN
	var halo := 1.0 - smoothstep(0, 1.86, age)
	glow(feet - Vector2(0, 36 * ECHO_SIZE), Vector2(48, 68) * ECHO_SIZE, light, 0.23 * halo)
	# 擷取最後一格呼吸姿勢，讓飄起的光點保持原來的顏色和輪廓。
	var frame := Vector2(80 * (int(start * 5) % 8), 0)
	brush(feet, Vector2.ONE * ECHO_SIZE)
	for part in fragments[i]:
		var u := maxf(0.0, (age - part[1]) / part[2])
		if u >= 1.0:
			continue
		var source: Vector2 = part[0]
		var drift: Vector2 = part[3]
		var at := source - Vector2(40, 72) + drift * Vector2(u * u, u)
		var brightness := 1.0 + (1.25 if part[4] else 0.32) * sin(PI * u)
		var tint := Color(brightness, brightness, brightness, 1.0 - smoothstep(0.28, 1, u))
		draw_texture_rect_region(CAST[i + 1], Rect2(at, Vector2(2, 2)), Rect2(frame + source, Vector2(2, 2)), tint)
	draw_set_transform_matrix(framing)


func farewell(t: float) -> void:
	if t >= 7.60 and t < 13.28:
		glass(t, true)
		return
	if t >= 13.28 and t < 16.23:
		draw_texture(OUTSIDE, Vector2.ZERO)
		glove(t, smoothstep(13.58, 15.92, t), 1, 0)
		return
	if t < 4.68:
		var follow := smoothstep(0, 4.68, t)
		lens(Vector2(398 + 49 * follow, 258), 1.41 - 0.23 * follow)
	elif t < 7.60:
		var push := smoothstep(4.68, 7.60, t)
		lens(Vector2(391 + 38 * push, 282), 1.18 + 0.27 * push)
	else:
		var widen := smoothstep(16.23, TURN_AWAY, t)
		var track := smoothstep(TURN_AWAY, 29.3, t)
		lens(Vector2(416 + 64 * widen + 67 * track, 284 - 17 * widen), 1.39 - 0.25 * widen + 0.05 * track)
	draw_texture(OUTSIDE, Vector2.ZERO)
	shutter(408, 90, 100 + 295 * smoothstep(0.81, 2.12, t), 73, CYAN if t >= 1.22 else GOLD)
	var power := 1.0 - smoothstep(1.22, 3.51, t)
	var spin := minf(t, 1.22) + 1.145 * (1.0 - pow(1.0 - clampf((t - 1.22) / 2.29, 0, 1), 2))
	brush(Vector2(163, 211), Vector2.ONE)
	draw_texture_rect(STATOR, Rect2(-107, -107, 214, 214), false, Color(Color.WHITE, 0.26 + power * 0.6))
	brush(Vector2(163, 211), Vector2.ONE, spin * 0.68)
	draw_texture_rect(ROTOR, Rect2(-96, -96, 192, 192), false, Color(Color.WHITE, 0.26 + power * 0.6))
	draw_set_transform_matrix(framing)
	glow(Vector2(163, 211), Vector2(147, 132), CYAN, power * 0.77)
	if t < 1.22:
		glow(Vector2(380, 135), Vector2(207, 153), Color("#ff5132"), 0.41 + sin(t * 11) * 0.16)
	var tint := GOLD if t < 1.22 else CYAN
	draw_rect(Rect2(239, 118, 150, 107), INK)
	draw_rect(Rect2(239, 118, 150, 2), tint)
	label_at("PEOPLE INSIDE", Vector2(314, 150), 16, UI.TEXT, 148)
	label_at("01" if t < 1.22 else "00", Vector2(314, 203), 48, tint, 148)
	for i in 2:
		farewell_echo(t, i)
	var x := 452 + 145 * minf(1, t / 2.11) + 293 * clampf((t - LEAVE) / WALK_TIME, 0, 1)
	var walk := x - 452 if t < 2.11 else (x - 597 if t >= LEAVE and t < LEAVE + WALK_TIME else -1.0)
	var turn := -1.0
	var facing := -1 if t >= 4.10 and t < TURN_AWAY + 0.60 else 1
	if t >= 3.50 and t < 4.10:
		turn = (t - 3.50) / 0.60
	if t >= TURN_AWAY and t < TURN_AWAY + 0.60:
		turn = (t - TURN_AWAY) / 0.60
	var chest := 1.0 - smoothstep(20.5, 21.72, t) if t > 13.28 else 0.0
	actor(t, Vector2(x, 398), 1.78, facing, walk, turn, 0, 1, 0.0 if chest > 0 else -1.0, chest, 0, 2 * window(t, 19.75, 20.48, 21.04, 21.95))
	glow(Vector2(806, 275), Vector2(351, 310), GOLD, 0.09 + 0.18 * smoothstep(21.4, 25.8, t))
	for i in 6:
		var bird := Vector2(570 + 16 * t - 19 * i, 136 + 11 * i + sin(i * 98 + t) * 13)
		for side in [-1, 1]:
			draw_line(bird, bird + Vector2(7 * side, sin(t * 5 + i) * 3 - 2), Color("#64445599"), 1.5)
	if t >= TURN_AWAY:
		draw_rect(Rect2(0, 405, 960, 160), Color(INK, smoothstep(TURN_AWAY, LEAVE, t) * 0.91))
