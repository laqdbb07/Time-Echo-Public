extends Node2D
## A local cycle, independent of the puzzle, recordings and door clocks.
const CYCLE := 7.6
const BLOOM := preload("res://mechanisms/bloom.png")

@export var vents: PackedVector2Array

@onready var fragments := get_node_or_null("Fragments") as Sprite2D
var fans: Array[Node2D] = []
var origin: Vector2
var elapsed := 0.0
var pulse := 0.0
var flow := 0.0


func _ready() -> void:
	if fragments:
		origin = fragments.position
	if has_node("Fans"):
		for fan in $Fans.get_children():
			fans.append(fan)


func _process(delta: float) -> void:
	elapsed += delta
	var phase := fposmod(elapsed, CYCLE)
	pulse = smoothstep(3.3, 4.05, phase) * (1.0 - smoothstep(4.05, 5.5, phase))
	if fragments:
		# Use one path in both directions, including the brief rest at the bottom.
		var fall := clampf((phase - 1.6) / 1.8, 0.0, 1.0)
		var rise := clampf((phase - 4.0) / 1.45, 0.0, 1.0)
		var travel := fall - rise
		fragments.position = origin + Vector2(12.0 * travel, 98.0 * travel * travel).round()
		fragments.rotation = travel * 2.8
	# Run the same motion backwards and retain its phase across cycle boundaries.
	var rewind := floorf(elapsed / CYCLE) + smoothstep(3.32, 4.98, phase)
	flow = elapsed - 2.25 * rewind
	for fan in fans:
		fan.rotation = flow * 0.4
	if not vents.is_empty():
		queue_redraw()


func _draw() -> void:
	var phase := fposmod(elapsed, CYCLE)
	var suction := smoothstep(3.65, 4.74, phase) * (1.0 - smoothstep(4.74, 5.8, phase))
	for vent in vents:
		for i in 32:
			var age := fposmod(flow * 0.52 + i * 0.618, 1.0)
			var trail := age * (1.0 - 0.96 * suction)
			var drift := 0.17 + 0.13 * sin(flow * 3.0 + age * 6.0) + 0.06 * cos(i * 2.0)
			var center := vent + Vector2(drift, -1.0) * 106.0 * trail
			var size := Vector2(9, 15) + Vector2(58, 55) * trail
			var opacity := (1.0 - age) * (1.0 - suction) * 0.16
			draw_texture_rect(BLOOM, Rect2(center - size * 0.5, size), false,
				Color(0.79, 0.86, 0.89, opacity))
