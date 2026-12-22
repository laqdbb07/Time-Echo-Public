extends Control
## Draw the same instrument in the level HUD and the pause panel.
const UI := preload("res://lab_ui.gd")
const TRACK := preload("res://echo_track.gd")
const COLORS := [Color("#54e7f3"), Color("#c097ff")]
const AMBER := Color("#ffcc82")
const RAIL_Y := 50
const INSET := 22

var data: TRACK
var slot: int
var accent: Color
var transfer_time := -1.0


func animate_transfer(t: float) -> void:
	transfer_time = t
	var focus := smoothstep(0.54, 1.46, t) * (1.0 - smoothstep(2.93, 3.5, t))
	pivot_offset = Vector2(0, size.y)
	scale = Vector2.ONE * (1.0 + 0.105 * focus)
	queue_redraw()


func _init(index: int, track: TRACK) -> void:
	slot = index
	data = track
	accent = COLORS[slot]
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(320, 78)


func _draw() -> void:
	var width := size.x
	var active := data.selected
	var edge := Color(accent, 0.73 if active else 0.27)
	var ink := Color("#0c1929ec").lerp(Color(accent, 0.94), 0.085 if active else 0.025)
	var corners := PackedVector2Array([Vector2(8, 0), Vector2(width, 0), Vector2(width, 70),
		Vector2(width - 8, 78), Vector2(0, 78), Vector2(0, 8), Vector2(8, 0)])
	draw_colored_polygon(corners, ink)
	draw_polyline(corners, edge, 1.0)
	if active:
		draw_rect(Rect2(8, 0, 88, 4), Color(accent, 0.12))
		draw_rect(Rect2(8, 0, 88, 2), accent)
		draw_rect(Rect2(0, 8, 2, 21), accent)
		draw_rect(Rect2(width - 40, 76, 32, 2), accent)
		draw_colored_polygon(PackedVector2Array([Vector2(8, 13), Vector2(13, 18), Vector2(8, 23)]), accent)
	var font := UI.TYPE.BODY
	var title := tr("Echo %d") % (slot + 1)
	draw_string(font, Vector2(18, 24), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, accent)
	draw_rect(Rect2(85, 12, 1, 13), Color(accent, 0.36))
	var color := AMBER if data.blocked else UI.TEXT
	if data.state in [TRACK.State.USED, TRACK.State.EMPTY]:
		color = UI.MUTED
	draw_string(font, Vector2(97, 24), data.title(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)
	if data.remaining > 0 or data.state == TRACK.State.READY:
		var clock := data.time_left() if data.remaining > 0 else data.length_text()
		draw_string(font, Vector2(width - 117, 24), clock, HORIZONTAL_ALIGNMENT_RIGHT, 100, 16, accent)
	else:
		for i in 3:
			draw_line(Vector2(width - 40 + i * 8, 22), Vector2(width - 36 + i * 8, 13), edge, 2)
	draw_rail()
	if data.unavailable:
		draw_colored_polygon(corners, Color("#060d1866"))
		var x := width * 0.5
		draw_rect(Rect2(x - 16, 31, 32, 33), UI.INK)
		var opened := smoothstep(1.80, 1.96, transfer_time)
		if transfer_time > 1.53 and transfer_time < 1.82:
			x += sin(transfer_time * 103) * 2.0
		draw_set_transform(Vector2(x - 6, 46), -0.66 * opened)
		draw_arc(Vector2(6, -2 - 4 * opened), 6, PI, TAU, 12, accent, 2)
		draw_line(Vector2(0, -2 - 4 * opened), Vector2(0, 1), accent, 2)
		draw_line(Vector2(12, -2 - 4 * opened), Vector2(12, 1 - 4 * opened), accent, 2)
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(x - 9, 45, 18, 13), accent)
		draw_rect(Rect2(x - 1, 49, 3, 6), UI.INK)


func draw_rail() -> void:
	var span := size.x - INSET * 2
	var holding := data.state == TRACK.State.HOLDING
	var color := Color(accent, 0.34) if data.state == TRACK.State.USED else accent
	var progress := roundf(span * data.progress())
	draw_rect(Rect2(INSET, RAIL_Y - 2, span, 4), Color("#33465c"))
	if progress > 0:
		draw_rect(Rect2(INSET, RAIL_Y - 5, progress, 10), Color(color, 0.07))
		draw_rect(Rect2(INSET, RAIL_Y - 3, progress, 6), Color(color, 0.21))
		draw_rect(Rect2(INSET, RAIL_Y - 2, progress, 4), color)
	var ticks := EchoCharacter.HOLD_SECONDS if holding else 10
	for i in range(1, ticks):
		var x := INSET + roundf(span * i / ticks)
		if holding:
			draw_rect(Rect2(x - 2, RAIL_Y - 5, 4, 10), UI.INK)
		else:
			draw_rect(Rect2(x, RAIL_Y - 2, 1, 4), Color(UI.INK, 0.45))
	if data.remaining > 0:
		var head := INSET + progress
		draw_rect(Rect2(head - 3, RAIL_Y - 8, 6, 16), Color(accent, 0.32))
		draw_rect(Rect2(head - 1, RAIL_Y - 7, 2, 14), Color.WHITE)
	if holding:
		if data.remaining <= Engine.physics_ticks_per_second:
			draw_rect(Rect2(INSET, RAIL_Y + 7, span / ticks - 2, 1), accent)
		return
	if data.duration:
		var scale_frames := data.limit if data.state == TRACK.State.RECORDING else data.duration
		draw_lane(data.interactions, span / scale_frames, true, color)
		draw_lane(data.jumps, span / scale_frames, false, color)


func draw_lane(frames: PackedInt32Array, spacing: float, interact: bool, color: Color) -> void:
	# Preserve a tick at each true time. Neighbouring presses share one icon and count.
	var y := RAIL_Y - 12 if interact else RAIL_Y + 12
	var start := 0
	while start < frames.size():
		var end := start + 1
		while end < frames.size() and (frames[end] - frames[end - 1]) * spacing < 14:
			end += 1
		var x := INSET + roundi(frames[start] * spacing)
		if end > start + 1:
			for i in range(start, end):
				draw_rect(Rect2(INSET + roundi(frames[i] * spacing), y + (6 if interact else -8), 1, 3), color)
			var count := "×%d" % (end - start)
			var width := UI.TYPE.DISPLAY.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var right := INSET + frames[end] * spacing - 7 if end < frames.size() else size.x - 3
			if x + width + 8 <= right:
				draw_string(UI.TYPE.DISPLAY, Vector2(x + 8, y + 4), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)
		start = end
		if interact:
			draw_rect(Rect2(x - 5, y - 6, 11, 12), color)
			draw_rect(Rect2(x - 2, y - 4, 2, 9), UI.INK)
			for row in [-4, 0, 3]:
				draw_rect(Rect2(x, y + row, 3 if row != 0 else 2, 2), UI.INK)
		else:
			draw_rect(Rect2(x - 1, y - 3, 2, 9), color)
			for step in 3:
				for direction in [-1, 1]:
					draw_rect(Rect2(x - 1 + 2 * step * direction, y - 4 + 2 * step, 2, 3), color)
