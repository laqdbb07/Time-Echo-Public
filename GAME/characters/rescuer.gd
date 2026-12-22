extends Sprite2D

const SHEETS := [preload("res://characters/Echo-1.png"), preload("res://characters/Echo-2.png")]
const COLORS := [Color("#53f3ff"), Color("#c59aff")]
const FRAMES := preload("res://characters/frames.json")
const TURN_FPS := 60.0
const ACTION_FPS := 48.0

@onready var actor: EchoCharacter = get_parent()

var facing := 1
var hold_center := Vector2(0, -21)
var hold_scale := 1.0
var moving := false
var grounded := true
var jumped := false
var relay_jump := false
var action := &""
var action_time := 0.0
var stride := 0.0
var idle_time := 0.0
var box_contact: CollisionShape2D
var push_stride := 0.0
var reach_direction := 0.0
var reach_time := INF


func _ready() -> void:
	actor.jumped.connect(on_jump)
	if actor.echo_slot > 0:
		position_hold_strip(null)


func show_echo(slot: int) -> void:
	texture = SHEETS[slot - 1]


func reset() -> void:
	facing = 1
	moving = false
	grounded = true
	jumped = false
	relay_jump = false
	action = &""
	stride = 0.0
	idle_time = 0.0
	box_contact = null
	position = Vector2.ZERO
	push_stride = 0.0
	reach_direction = 0.0
	reach_time = INF
	flip_h = false
	frame = 0
	update_layers(Vector2i(-1, -1), false)


func on_jump(from_character: EchoCharacter) -> void:
	jumped = true
	relay_jump = is_instance_valid(from_character)


func observe(input: Dictionary) -> void:
	var direction := int(signf(input.dir))
	moving = direction != 0
	if moving and direction != facing:
		facing = direction
		if grounded and not jumped:
			start(&"turn")
	if input.interact:
		reach_time = 0.0


func start(clip: StringName) -> void:
	action = clip
	action_time = 0.0


# Run after all characters and boxes have finished moving, before rendering.
func _physics_process(delta: float) -> void:
	if actor.displacement_frame != Engine.get_physics_frames():
		return
	var supported := actor.is_on_floor() or is_instance_valid(actor.supporter)
	if jumped:
		start(&"launch")
	elif supported and not grounded:
		start(&"land")
	elif not supported and action in [&"land", &"turn"]:
		action = &""
	grounded = supported
	if grounded:
		relay_jump = false
	jumped = false
	flip_h = facing < 0
	position = Vector2.ZERO
	var rider := check_stack()
	var legs := motion_cell(delta)
	show_motion(rider, legs)
	update_layers(legs, rider != null or is_instance_valid(actor.supporter))
	reach_time += delta
	box_contact = null
	action_time += delta
	idle_time = idle_time + delta if grounded and not moving and action == &"" else 0.0


func check_stack() -> EchoCharacter:
	var rider: EchoCharacter
	var overhead: EchoCharacter
	var clear_side := 0.0
	var farthest := -1.0
	for node in get_tree().get_nodes_in_group(&"character"):
		var other := node as EchoCharacter
		if other == null or other == actor or other.is_queued_for_deletion():
			continue
		var separation := actor.global_position - other.global_position
		if absf(separation.y) < 18 and absf(separation.x) < 44:
			clear_side = signf(separation.x)
		# Clear the landing area before contact and while the rider jumps away.
		if absf(separation.x) < 22 and separation.y > 16 and separation.y < 64:
			overhead = other
		# Two people can briefly share the same head. Keep the outer boot supported.
		if other.supporter == actor and absf(separation.x) > farthest:
			farthest = absf(separation.x)
			rider = other
	if actor.echo_slot > 0:
		position_hold_strip(rider if rider != null else overhead, clear_side)
	return rider


func position_hold_strip(rider: EchoCharacter, clear_side := 0.0) -> void:
	var zoom := get_canvas_transform().get_scale().x
	hold_scale = maxf(1.0, 0.75 / zoom)
	hold_center = Vector2(0, -16 - 5 * hold_scale)
	if rider != null:
		var side := clear_side
		if side == 0:
			side = -1 if rider.global_position.x >= actor.global_position.x else 1
		hold_center = Vector2(side * (13 + 9 * hold_scale), -3)
	elif not grounded:
		# Leave overhead switches visible at the apex.
		hold_center = Vector2((clear_side if clear_side else -facing) * (13 + 9 * hold_scale), -4)


func motion_cell(delta: float) -> Vector2i:
	if grounded and moving and not is_instance_valid(box_contact):
		# Each planted boot travels about 3.33 world pixels per run frame.
		var run: Dictionary = FRAMES.data.clips.run
		var cell := Vector2i(int(stride), int(run.row))
		var travel := absf(actor.step_displacement.x)
		# Input still plays a walk cycle when a closed door blocks travel.
		var advance := float(run.suggested_fps) * delta if actor.is_on_wall() else travel * 0.3
		stride = fmod(stride + advance, run.frames)
		return cell
	stride = 0.0
	if not grounded:
		return air_cell(&"jump")
	return Vector2i(-1, -1)


func update_layers(legs: Vector2i, stacked: bool) -> void:
	# E can occur at any point in a replay. Preserve the moving feet and
	# the load-bearing helmet even when a reach coincides with another action.
	var use: Dictionary = FRAMES.data.clips.use
	var reaching := reach_time * ACTION_FPS < int(use.frames)
	var contact := Vector2(-1, -1)
	var contact_flip := flip_h
	var pushing := grounded and is_instance_valid(box_contact)
	if reaching:
		if stacked or pushing:
			contact = Vector2(frame_coords)
		frame_coords = Vector2i(int(reach_time * ACTION_FPS), int(use.row))
		flip_h = reach_direction < 0 if reach_direction != 0 else facing < 0
	set_instance_shader_parameter(&"contact_cell", contact)
	set_instance_shader_parameter(&"reverse_contact", flip_h != contact_flip)

	var blend := frame_coords != legs and (reaching or (grounded and action != &"launch"))
	if blend and grounded and legs.x >= 0:
		# Use the six matching footfalls with the time device above the boot seam.
		legs.x = 6 + legs.x % 6
	set_instance_shader_parameter(&"boots_cell", Vector2(legs) if blend else Vector2(-1, -1))
	set_instance_shader_parameter(&"reverse_boots", flip_h != (facing < 0))
	var wall := 0.0
	if actor.displacement_frame >= 0 and actor.is_on_wall():
		wall = actor.get_wall_normal().x * (1.0 if flip_h else -1.0)
	set_instance_shader_parameter(&"wall_side", wall)
	set_instance_shader_parameter(&"wall_distance", 28.0 if pushing else 24.0)


func show_motion(rider: EchoCharacter, legs: Vector2i) -> void:
	if rider != null:
		action = &""
		if not grounded:
			var rise := relay_jump and not staggered(rider)
			frame_coords = air_cell(&"rise" if rise else &"carry")
			if staggered(rider):
				flip_h = rider.global_position.x < actor.global_position.x
		else:
			show_stack(rider)
		return
	if grounded and is_instance_valid(box_contact):
		show_push()
		return
	push_stride = 0.0
	if grounded and not moving and is_instance_valid(actor.supporter):
		if action != &"land" or staggered(actor.supporter):
			action = &""
			show_stack(null)
			return
	if action != &"":
		var clip: Dictionary = FRAMES.data.clips[action]
		var fps := TURN_FPS if action == &"turn" else ACTION_FPS
		var index := int(action_time * fps + 0.0001)
		if index < clip.frames:
			# The turn sheet already goes from right to left.
			flip_h = facing > 0 if action == &"turn" else facing < 0
			frame_coords = Vector2i(index, int(clip.row))
			return
		action = &""
	if legs.x >= 0:
		frame_coords = legs
	else:
		var idle: Dictionary = FRAMES.data.clips.idle
		frame_coords = Vector2i(int(idle_time * idle.suggested_fps) % int(idle.frames), int(idle.row))


func show_push() -> void:
	# The box has already moved. Match the glove to its near face, even at a stop.
	var bounds := box_contact.global_transform * box_contact.shape.get_rect()
	var edge := bounds.position.x if facing > 0 else bounds.end.x
	position.x = edge - actor.global_position.x - facing * 14.0
	var push: Dictionary = FRAMES.data.clips.push
	frame_coords = Vector2i(int(push_stride), int(push.row))
	push_stride = fmod(push_stride + absf(actor.step_displacement.x) / 2.0, push.frames)
	action = &""


func air_cell(clip_name: StringName) -> Vector2i:
	var progress := (actor.velocity.y / -actor.JUMP_VELOCITY + 1.0) * 0.5
	var clip: Dictionary = FRAMES.data.clips[clip_name]
	return Vector2i(clampi(int(progress * clip.frames), 0, int(clip.frames) - 1), int(clip.row))


func staggered(other: EchoCharacter) -> bool:
	return is_instance_valid(other) and absf(actor.global_position.x - other.global_position.x) > 10


func show_stack(rider: EchoCharacter) -> void:
	# Match the outstretched foot to the leaning helmet on a staggered stack.
	var pose := &"brace"
	if staggered(actor.supporter):
		pose = &"edge"
		flip_h = actor.global_position.x < actor.supporter.global_position.x
	elif staggered(rider):
		pose = &"lift"
		flip_h = rider.global_position.x < actor.global_position.x
	frame_coords = Vector2i(0, int(FRAMES.data.clips[pose].row))
