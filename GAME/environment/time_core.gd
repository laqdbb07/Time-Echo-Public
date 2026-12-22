extends Node2D
## Only the stator, rotor, discharge and beacon sweeps inherit this modulation.
const ROOM := preload("res://test_room.gd")
const ANOMALIES := preload("res://environment/anomalies.gd")
const BLOOM := preload("res://mechanisms/bloom.png")
const WARNING_ALPHA := 0.42
const RELEASE_SECONDS := 0.32
const BEACONS := [Vector2(403, 302), Vector2(1610, 302)]

@onready var room := get_node("../..") as ROOM
@onready var anomalies := get_node("../Anomalies") as ANOMALIES
@onready var rotor: Sprite2D = $Rotor


func _physics_process(delta: float) -> void:
	# Sample after both doors tick. Their warning intervals can overlap in either order.
	var reset := true
	for door in room.timed_doors:
		if door.is_warning():
			modulate.a = WARNING_ALPHA
			return
		if door.opened_since_reset:
			reset = false
	var step := delta * (1.0 - WARNING_ALPHA) / RELEASE_SECONDS
	modulate.a = 1.0 if reset else move_toward(modulate.a, 1.0, step)


func _process(_delta: float) -> void:
	rotor.rotation = anomalies.elapsed * 0.143
	queue_redraw()


func _draw() -> void:
	var t := anomalies.elapsed
	var surge := anomalies.pulse
	for beacon in BEACONS:
		draw_beacon(beacon - position, t)
	var strength := 0.73 + 0.08 * sin(t * 3.0) + surge * 0.18
	glow(Vector2.ZERO, Vector2(435, 417), Color(0.12, 0.62, 0.96, 0.54 * strength))
	for side in [-1, 1]:
		var angle: float = side * PI / 2.0 + 0.08 * sin(t)
		draw_arc(Vector2.ZERO, 89, angle - 1.23, angle + 1.23, 56,
			Color(0.51, 0.86, 1, 0.67), 3.0)
		draw_discharge(side, t, surge)
	glow(Vector2.ZERO, Vector2(192, 226), Color(0.22, 0.81, 1, 0.84 * strength))
	glow(Vector2.ZERO, Vector2(42, 260), Color(0.39, 0.86, 1, 0.76 * strength))
	glow(Vector2.ZERO, Vector2(147, 65), Color(0.65, 0.94, 1, strength))
	for i in 35:
		var age := fposmod(t * 0.45 + i * 0.618, 1.0)
		var spark := Vector2(30 * sin(i * 7.4), 71 - age * 142).round()
		draw_rect(Rect2(spark, Vector2(1, 4)), Color(0.72, 0.94, 1, sin(age * PI)))
	draw_rect(Rect2(-10, -3, 20, 6), Color(0.91, 1, 1))
	draw_rect(Rect2(-4, -10, 8, 20), Color(0.91, 1, 1))


func draw_discharge(side: int, t: float, surge: float) -> void:
	var phase := floorf(t * 11.0)
	var arc := PackedVector2Array([Vector2.ZERO])
	for i in range(1, 19):
		var noise := sin(i * 42.53 + side * phase * 2.38) * cos(i + phase * 3.18)
		var y := noise * (6.0 + 8.0 * surge) + sin(t * 2.3 + side) * i * 0.5
		arc.append(Vector2(i * side * 7, roundf(y)))
	draw_polyline(arc, Color(0.22, 0.76, 1, 0.27), 6.0)
	draw_polyline(arc, Color(0.69, 0.94, 1, 0.81 + 0.18 * surge), 2.0)


func draw_beacon(source: Vector2, t: float) -> void:
	var direction := sin(t * 1.64 + signf(source.x))
	var reach := Vector2(253 * direction, 19)
	var spread := Vector2(0, 48 * absf(direction))
	var beam := PackedVector2Array([source, source + reach - spread, source + reach + spread])
	var clear := Color(0.93, 0.29, 0.21, 0)
	if absf(direction) > 0.04:
		draw_polygon(beam, PackedColorArray([Color(1, 0.29, 0.20, 0.21), clear, clear]))
	glow(source + reach * 0.58, Vector2(255, 53), Color(0.91, 0.23, 0.17, 0.12))
	glow(source, Vector2(176, 131), Color(0.99, 0.18, 0.12, 0.29))
	glow(source, Vector2(105, 27), Color(1, 0.28, 0.18, 0.35))
	draw_rect(Rect2(source - Vector2(4, 8), Vector2(8, 16)), Color(1, 0.39, 0.28, 0.68))


func glow(center: Vector2, size: Vector2, tint: Color) -> void:
	draw_texture_rect(BLOOM, Rect2(center - size * 0.5, size), false, tint)
