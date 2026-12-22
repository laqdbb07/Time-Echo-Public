extends Node2D
## Pure presentation. All samples are in room space and belong to one take.

const REWIND_SECONDS := 0.34
const CYAN := Color("#53f3ff")
const LAYERS := [&"boots_cell", &"reverse_boots", &"contact_cell", &"reverse_contact",
	&"wall_side", &"wall_distance"]

# Centres of the two cyan device lights in the original 80 px cells.
const JUMP := [Vector2(24, 55), Vector2(21, 53), Vector2(18, 49), Vector2(17, 45),
		Vector2(17, 44), Vector2(18, 40), Vector2(19, 38), Vector2(20, 41)]
const WRIST := [
	[Vector2(29, 57), Vector2(29, 57), Vector2(29, 57), Vector2(29, 58), Vector2(30, 58),
		Vector2(30, 58), Vector2(29, 58), Vector2(29, 57)],
	[Vector2(27, 56), Vector2(27, 56), Vector2(27, 56), Vector2(52, 56), Vector2(52, 56)],
	[Vector2(21, 52), Vector2(22, 55), Vector2(28, 59), Vector2(37, 58), Vector2(46, 53), Vector2(52, 47), Vector2(55, 45),
		Vector2(56, 46), Vector2(52, 52), Vector2(44, 57), Vector2(31, 57), Vector2(25, 53)],
	[Vector2(27, 56), Vector2(28, 59), Vector2(27, 56)], JUMP,
	[Vector2(28, 58), Vector2(29, 62), Vector2(29, 61), Vector2(28, 58),
		Vector2(27, 55), Vector2(26, 53)], [Vector2(60, 51)],
	[Vector2(29, 57), Vector2(36, 55), Vector2(48, 50), Vector2(59, 47), Vector2(66, 44), Vector2(66, 44),
		Vector2(65, 45), Vector2(58, 47), Vector2(47, 51), Vector2(36, 55), Vector2(29, 57)],
	[Vector2(27, 55)], [Vector2(21, 55)], [Vector2(26, 54)], JUMP, [Vector2(21, 52)],
]


class Pose:
	var point: Vector2
	var offset: Vector2
	var cell: int
	var flipped: bool
	var layers: Array = []

	func _init(sprite: Sprite2D, at: Vector2) -> void:
		point = at
		offset = sprite.position
		cell = sprite.frame
		flipped = sprite.flip_h
		for key in LAYERS:
			layers.append(sprite.get_instance_shader_parameter(key))

	func project(sprite: Sprite2D, opacity: float) -> void:
		sprite.position = point + offset
		sprite.frame = cell
		sprite.flip_h = flipped
		for i in layers.size():
			if layers[i] != null:
				sprite.set_instance_shader_parameter(LAYERS[i], layers[i])
		sprite.set_instance_shader_parameter(&"projection", opacity)
		sprite.show()


var actor: EchoCharacter
var source: Sprite2D
var origin: Sprite2D
var ghosts: Array[Sprite2D] = []
var poses: Array[Pose] = []
var distances := PackedFloat32Array()
var elapsed := 0.0
var progress := 0.0
var trail_strength := 1.0


func _init(player: EchoCharacter) -> void:
	name = "RecordingEffects"
	actor = player
	source = player.rescuer
	process_physics_priority = 60
	origin = make_projection()
	origin.name = "Origin"
	origin.set_instance_shader_parameter(&"hollow", true)
	origin.set_instance_shader_parameter(&"projection", 0.67)
	z_index = 2
	for i in 9:
		ghosts.append(make_projection())


func _ready() -> void:
	clear()


func make_projection() -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.z_index = -2
	sprite.texture = source.texture
	sprite.scale = source.scale
	sprite.texture_filter = source.texture_filter
	sprite.hframes = source.hframes
	sprite.vframes = source.vframes
	sprite.material = source.material
	add_child(sprite)
	return sprite


func begin(at: Vector2) -> void:
	clear()
	origin.global_position = at
	origin.flip_h = source.flip_h
	origin.show()
	poses.append(Pose.new(source, origin.position))
	distances.append(0.0)
	show()
	set_physics_process(true)


func clear() -> void:
	set_physics_process(false)
	hide()
	origin.hide()
	for sprite in ghosts:
		sprite.hide()
	poses.clear()
	distances.clear()
	trail_strength = 1.0
	elapsed = 0.0


func rewind() -> void:
	# Automatic stop happens inside the final player step, before pose update.
	var end := to_local(actor.global_position)
	if end.distance_to(poses.back().point) > 0.1:
		sample(end)
	origin.hide()
	elapsed = 0.0


func sample(point: Vector2) -> void:
	distances.append(distances[-1] + point.distance_to(poses.back().point))
	poses.append(Pose.new(source, point))


func _physics_process(delta: float) -> void:
	for sprite in ghosts:
		sprite.hide()
	if origin.visible:
		# Glove alignment can move the sprite without moving the character.
		sample(to_local(actor.global_position))
		for i in 3:
			var age := (i + 1) * 3
			if poses.size() > age and distances[-1] - distances[-1 - age] > age:
				poses[-1 - age].project(ghosts[i], 0.36 - 0.1 * i)
	else:
		progress = elapsed / REWIND_SECONDS
		if progress >= 1.0:
			clear()
			return
		if actor.global_position.distance_to(origin.global_position) > 1.0 or trail_strength < 1.0:
			trail_strength = maxf(0.0, trail_strength - delta * 10.0)
		update_rewind()
	queue_redraw()
	elapsed += delta


func pose_at(distance: float) -> Pose:
	return poses[distances.bsearch(distance)]


func update_rewind() -> void:
	# Walk the recorded arc backwards by distance. Waiting at a wall or at
	# the end of the take must not consume the entire visual rewind.
	var length := distances[-1]
	var head := length * (1.0 - smoothstep(0.0, 1.0, progress))
	var gap := maxf(19.0, length / ghosts.size())
	for i in ghosts.size():
		var distance := head - gap * i
		if distance < 12.0 or trail_strength <= 0.0:
			break
		var pose := pose_at(distance)
		var alpha := trail_strength * (0.85 - i * 0.064) * (1.0 - progress)
		pose.project(ghosts[i], alpha)


func wrist() -> Vector2:
	var cell := source.frame_coords
	var row: Array = WRIST[cell.y]
	var offset: Vector2 = row[cell.x % row.size()] - Vector2(39.5, 39.5)
	if source.flip_h:
		offset.x *= -1
	return to_local(source.to_global(offset))


func _draw() -> void:
	if not visible:
		return
	var target := wrist()
	var strength := 1.0
	if origin.visible:
		var wave := minf(elapsed / 0.32, 1.0)
		draw_set_transform(origin.position + Vector2(0, 15), 0, Vector2(1, 0.22))
		draw_arc(Vector2.ZERO, 14, 0, TAU, 40, Color(CYAN, 0.75), 1.6, true)
		draw_arc(Vector2.ZERO, lerpf(9, 39, wave), 0, TAU, 48, Color(CYAN, 1 - wave), 2.5, true)
		draw_set_transform(Vector2.ZERO)
		strength += 0.12 * sin(elapsed * TAU * 2.0)
	else:
		strength = (1.0 + 0.7 * sin(progress * PI)) * (1.0 - smoothstep(0.72, 1.0, progress))
		if distances[-1] >= 12.0:
			for i in 10:
				var t := smoothstep(0.025 * i, 0.74 + i * 0.025, progress)
				var d := distances[-1] * (1.0 - t) * (1.0 - i * 0.085)
				var pos := pose_at(d).point + Vector2.from_angle(i * 2.4) * 13.0
				pos = pos.lerp(target, smoothstep(0.45, 1.0, t))
				draw_circle(pos, 3.0, Color(CYAN, 0.12 * (1.0 - t)))
				draw_rect(Rect2(pos.round(), Vector2(2, 2)), Color(CYAN, 1.0 - t))
	for radius in [10, 7, 5, 3]:
		draw_circle(target, radius, Color(CYAN, 0.85 * strength / radius))
	draw_rect(Rect2(target - Vector2(2, 0.5), Vector2(4, 1)), Color(Color.WHITE, strength))
