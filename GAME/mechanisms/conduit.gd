extends RefCounted
## A run from one terminal to the next. Its animation has no effect on power.
const BLOOM := preload("res://mechanisms/bloom.png")
const AMBER := Color("#ffae39")
const CORE := Color("#fff1a8")
const RED := Color("#f33b38")
const IDLE := Color("#829eac")

var points: PackedVector2Array
var path := Curve2D.new()
var energized := false
var elapsed := 0.0
var duration: float


func lay(route: PackedVector2Array) -> void:
	points = route
	path.clear_points()
	for point in points:
		path.add_point(point)


func update(power: bool, delta: float) -> bool:
	var changed := power != energized
	if not changed and (not power or elapsed >= duration):
		return false
	# Choose the travel time once per activation. V/M can change the length mid-pulse.
	if changed and power:
		duration = clampf(path.get_baked_length() * 0.0015, 0.16, 0.52)
	elapsed = 0.0 if changed else elapsed + delta
	energized = power
	return true


func paint(canvas: Node2D, unit: float, warning: bool, flash: bool) -> void:
	canvas.draw_polyline(points, Color("#040c15"), 9 * unit)
	canvas.draw_polyline(points, Color("#2c4756"), 6 * unit)
	if not energized:
		canvas.draw_polyline(points, IDLE, 2 * unit)
		return
	var light := RED if warning else AMBER
	var center := Color("#ff9380") if warning else CORE
	if flash:
		center = Color("#fff0dc")
	canvas.draw_polyline(points, Color(light, 0.13 if flash else 0.055), 17 * unit)
	canvas.draw_polyline(points, Color(light, 0.38 if flash else 0.18), 10 * unit)
	canvas.draw_polyline(points, light, (6 if flash else 4) * unit)
	canvas.draw_polyline(points, center, 2 * unit)
	if warning or elapsed >= duration:
		return
	var distance := path.get_baked_length() * elapsed / duration
	var head := path.sample_baked(distance).round()
	for i in 6:
		var offset := distance - i * 3 * unit
		if offset < 0:
			break
		var tail := path.sample_baked(offset).round()
		canvas.draw_rect(Rect2(tail - Vector2.ONE * 2 * unit, Vector2.ONE * 4 * unit),
			Color(Color.WHITE, 1.0 - i * 0.15))
	var radius := Vector2(26, 20) * unit
	canvas.draw_texture_rect(BLOOM, Rect2(head - radius, radius * 2), false, Color(CORE, 0.74))
