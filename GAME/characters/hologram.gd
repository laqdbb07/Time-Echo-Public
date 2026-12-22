extends Node2D
## One per successful activation. No timer or animation can gate replay.

const FORM_SECONDS := 0.24
const INK := Color("#071628")

@onready var actor: EchoCharacter = get_parent()
@onready var tint: Color = actor.rescuer.COLORS[actor.echo_slot - 1]

var formation := 0.0
var hold_fraction := 0.0
var lit_segments := 0
var flicker := 0.0
var age := 0.0


func _init() -> void:
	name = "Hologram"
	process_physics_priority = 60
	z_index = 1


func _ready() -> void:
	refresh()


func _physics_process(_delta: float) -> void:
	if actor.is_queued_for_deletion():
		if actor.hold_frames_left() == 0:
			var burst := Dissolve.new()
			burst.tint = tint
			burst.position = actor.position
			actor.get_parent().add_child(burst)
		return
	refresh()


func refresh() -> void:
	var rate := float(Engine.physics_ticks_per_second)
	age = (actor.replay_index + actor.hold_frames) / rate
	formation = minf(1.0, age / FORM_SECONDS)
	if actor.replay_frames_left() == 0:
		var remaining := actor.hold_frames_left() / rate
		lit_segments = ceili(remaining)
		hold_fraction = remaining / EchoCharacter.HOLD_SECONDS
		if remaining <= 1.0:
			flicker = 0.5 - 0.5 * cos(TAU * 3.5 * (1.0 - remaining))
	actor.rescuer.set_instance_shader_parameter(&"hologram", Vector3(formation, age, flicker))
	queue_redraw()


func _draw() -> void:
	# The character sheet supplies the tint. Only draw light outside the pose.
	if formation < 1.0:
		for i in 16:
			var t := clampf(formation * 1.6 - (i % 4) * 0.17, 0.0, 1.0)
			var side := -1 if i % 2 == 0 else 1
			var x := side * lerpf(16 + i % 5, 2 + i % 8, t)
			var y := 14.0 - t * (12 + (i * 7) % 20)
			draw_rect(Rect2(Vector2(x, y).round(), Vector2(2, 2)), Color(tint, 1.0 - t * t))
	else:
		for i in 4:
			var t := fmod(age * 1.2 + i * 0.25, 1.0)
			var x := (13 + i % 3) * (-1 if i % 2 == 0 else 1)
			draw_rect(Rect2(x, roundf(13 - 24 * t), 1.5, 1.5), Color(tint, 0.65 * sin(PI * t)))
	if hold_fraction > 0.0:
		draw_hold_strip()


func draw_hold_strip() -> void:
	var scale_factor := actor.rescuer.hold_scale
	draw_set_transform(actor.rescuer.hold_center, 0.0, Vector2.ONE * scale_factor)
	var seconds := hold_fraction * EchoCharacter.HOLD_SECONDS
	for i in EchoCharacter.HOLD_SECONDS:
		var track := Rect2(-8.5 + i * 6, -1, 5, 2)
		draw_rect(track.grow(0.5), Color(INK, 0.9))
		draw_rect(track, Color(tint, 0.22))
		if i < lit_segments:
			var fill := track
			fill.size.x = maxf(1.0, snappedf(5.0 * minf(1, seconds - i), 0.5))
			draw_rect(fill.grow(1), Color(tint, 0.13))
			draw_rect(fill, tint)
			draw_rect(Rect2(fill.position, Vector2(fill.size.x, 0.5)), tint.lightened(0.65))


class Dissolve extends Node2D:
	var tint: Color
	var t := 0.0

	func _init() -> void:
		name = "Dissolve"
		z_index = 1

	func _physics_process(delta: float) -> void:
		t += delta / 0.32
		if t >= 1.0:
			queue_free()
		else:
			queue_redraw()

	func _draw() -> void:
		for i in 18:
			var start := Vector2(i * 7 % 15 - 7, i * 11 % 27 - 13)
			var spread := Vector2.from_angle(i * 2.4) * (8 + i % 10)
			var point := start + spread * t * (2.0 - t) + Vector2.UP * t * 10
			draw_rect(Rect2(point.round(), Vector2(2, 2)), Color(tint, 1.0 - t * t))
