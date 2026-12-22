extends Node2D
## The motes follow the slant of the lamps, independently of puzzle and replay time.
const TINT := Color("#d7eeff")
const SHAFT_HEIGHT := 121.0
const MOTES_PER_LIGHT := 21

@export var lamps: PackedVector2Array

var elapsed := 0.0
## Each mote stores its horizontal position across the beam, initial depth and fall rate.
var motes: Array[Vector3] = []


func _ready() -> void:
	# Use a local generator so resetting the room never changes gameplay randomness.
	var random := RandomNumberGenerator.new()
	random.seed = 45
	for i in lamps.size() * MOTES_PER_LIGHT:
		motes.append(Vector3(random.randf_range(-1.0, 1.0), random.randf(),
			random.randf_range(0.033, 0.084)))


func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()


func _draw() -> void:
	var index := 0
	for lamp in lamps:
		for i in MOTES_PER_LIGHT:
			var mote := motes[index]
			index += 1
			var depth := fposmod(mote.y + elapsed * mote.z, 1.0)
			var drift := sin(elapsed * 0.67 + index) * 4.0
			var x := (21.0 + depth * 17.0) * mote.x - depth * 30.0 + drift
			var point := lamp + Vector2(x, SHAFT_HEIGHT * depth)
			var fade := smoothstep(0.0, 0.12, depth) * (1.0 - depth)
			var alpha := fade * (0.34 + 0.19 * cos(elapsed + index))
			draw_rect(Rect2(point.round(), Vector2.ONE), Color(TINT, alpha))
