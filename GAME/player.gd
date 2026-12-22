class_name EchoCharacter
extends CharacterBody2D

signal physics_step_finished(input: Dictionary)
signal restart_requested
signal crushed
signal jumped(from_character: EchoCharacter)

const RESCUER := preload("res://characters/rescuer.gd")
const HOLD_SECONDS := 3
const IDLE_INPUT := {"dir": 0.0, "jump": false, "interact": false}
const SUPPORT_DISTANCE := 2.0

const SPEED = 200.0
const JUMP_VELOCITY = -400.0
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

# Echoes use the same movement with recorded input.
@export var is_player_controlled := true

# The character we are standing on (null if none)
var supporter: EchoCharacter
var step_displacement := Vector2.ZERO
var displacement_frame := -1

# Game feel: about 0.1 seconds each at 60 FPS
const COYOTE_FRAMES = 6
const JUMP_BUFFER_FRAMES = 6
var coyote_counter := 0
var jump_buffer_counter := 0

# Area around the character used to find buttons
@onready var interact_area: Area2D = $InteractArea
@onready var rescuer: RESCUER = $Rescuer
@onready var body_shape: CollisionShape2D = $CollisionShape2D

# Where this character starts, used by reset()
var spawn_position: Vector2

# FIX: prevents reloading the scene twice in the same frame
var is_restarting := false
# A death can reload the scene while the same R press is still being processed.
static var restart_press_consumed := false

var replay_inputs: Array[Dictionary] = []
var echo_slot := 0
var replay_index := 0
var hold_frames := 0
var skip_current_step := false

# Runs once when the character appears, remember the spawn point
func _ready() -> void:
	spawn_position = global_position
	update_physics_priority()
	# A new Echo has no floor contact cached until its first movement.
	if not is_player_controlled and test_move(global_transform, Vector2.DOWN):
		coyote_counter = COYOTE_FRAMES


func initialize_replay(inputs: Array[Dictionary], slot_number: int) -> void:
	is_player_controlled = false
	echo_slot = slot_number
	replay_inputs = inputs
	$Rescuer.show_echo(slot_number)


func _physics_process(delta: float) -> void:
	# Press R to restart the level (player only, not recorded by echoes)
	if is_player_controlled:
		if Input.is_action_just_pressed("restart"):
			if not restart_press_consumed:
				restart_level()
			return
		if not Input.is_action_pressed("restart"):
			restart_press_consumed = false
		if is_restarting:
			return
	if skip_current_step:
		skip_current_step = false
		return
	var input: Dictionary
	if is_player_controlled:
		input = read_keyboard()
	else:
		input = next_replay_input()
	var step_start := global_position
	follow_supporter()
	apply_movement(input, delta)
	find_supporter(step_start)
	rescuer.observe(input)
	# Include motion inherited from below so the next rider gets the full displacement.
	step_displacement = global_position - step_start
	displacement_frame = Engine.get_physics_frames()
	update_physics_priority()
	if is_player_controlled:
		physics_step_finished.emit(input)


func update_physics_priority() -> void:
	# Run lower characters first on the next tick, regardless of spawn order.
	process_physics_priority = -int(global_position.y)

# Read keyboard input for this frame
func read_keyboard() -> Dictionary:
	return {
		"dir": Input.get_axis("move_left", "move_right"),
		"jump": Input.is_action_just_pressed("jump"),
		"interact": Input.is_action_just_pressed("interact"),
	}

func next_replay_input() -> Dictionary:
	if replay_frames_left() > 0:
		var input := replay_inputs[replay_index]
		replay_index += 1
		return input

	if hold_frames == 0:
		print("Echo holding for 3 seconds.")
	hold_frames += 1
	if hold_frames_left() == 0:
		print("Echo disappeared.")
		queue_free()
	return IDLE_INPUT


func replay_frames_left() -> int:
	return replay_inputs.size() - replay_index


func hold_frames_left() -> int:
	return HOLD_SECONDS * Engine.physics_ticks_per_second - hold_frames


func has_room_at(origin: Vector2, exclude_self := true) -> bool:
	var excluded: Array[RID] = []
	if exclude_self:
		excluded.append(get_rid())
	return get_world_2d().direct_space_state.intersect_shape(make_room_query(origin, excluded), 1).is_empty()


func make_room_query(origin: Vector2, excluded: Array[RID]) -> PhysicsShapeQueryParameters2D:
	var shape := RectangleShape2D.new()
	# Edge contact is allowed, including standing directly on the floor.
	shape.size = (body_shape.shape as RectangleShape2D).size - Vector2(0.2, 0.2)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, origin) * body_shape.transform
	query.collision_mask = collision_mask
	query.exclude = excluded
	return query

# Shared movement logic for both the player and echoes
func apply_movement(input: Dictionary, delta: float) -> void:
	var supported := is_on_floor() or supporter != null
	# Coyote time: count down after leaving the floor or a character's head.
	if supported:
		coyote_counter = COYOTE_FRAMES
	elif coyote_counter > 0:
		coyote_counter -= 1

	# Jump buffer: remember a jump press for a few frames
	if input["jump"]:
		jump_buffer_counter = JUMP_BUFFER_FRAMES
	elif jump_buffer_counter > 0:
		jump_buffer_counter -= 1

	if not supported:
		velocity.y += gravity * delta
	elif supporter != null:
		velocity.y = 0.0

	# Jump if we pressed jump recently AND were on the floor recently
	if jump_buffer_counter > 0 and coyote_counter > 0:
		velocity.y = JUMP_VELOCITY
		jump_buffer_counter = 0
		coyote_counter = 0
		jumped.emit(supporter)

	velocity.x = input["dir"] * SPEED
	# Contact is already maintained by the carry sweep. Godot's floor snap
	# against the same moving body would add a second vertical correction.
	if supporter != null:
		add_collision_exception_with(supporter)
	move_and_slide()
	if supporter != null:
		remove_collision_exception_with(supporter)
	push_boxes(input["dir"])

	# Press E to use a button (shared by player and echoes)
	if input["interact"]:
		rescuer.reach_direction = 0.0
		try_interact()

# Push any box we walked into from the side
func push_boxes(dir: float) -> void:
	if dir == 0.0:
		return
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var body := collision.get_collider()
		if body.is_in_group("box") and collision.get_normal().x * dir < -0.5:
			rescuer.box_contact = collision.get_collider_shape() as CollisionShape2D
			body.push(dir, self)

# Move together with the character below us
func follow_supporter() -> void:
	if not is_instance_valid(supporter) or supporter.is_queued_for_deletion():
		supporter = null
		return
	var motion := supporter.step_displacement
	if supporter.displacement_frame == Engine.get_physics_frames() and not motion.is_zero_approx():
		# The supporter already moved. Sweep against the rest of the room.
		add_collision_exception_with(supporter)
		move_and_collide(motion)
		remove_collision_exception_with(supporter)
	if not touches_supporter():
		supporter = null


func touches_supporter() -> bool:
	# A rising one-way collider can stop reporting a floor even while the feet
	# and head still move together. Keep established contact while their edges meet.
	var feet := body_bounds()
	var head := supporter.body_bounds()
	return (absf(feet.end.y - head.position.y) <= SUPPORT_DISTANCE
		and feet.end.x > head.position.x and feet.position.x < head.end.x)


func body_bounds() -> Rect2:
	return body_shape.global_transform * body_shape.shape.get_rect()


func floor_body() -> Object:
	if not is_on_floor():
		return null
	var contact := move_and_collide(Vector2.DOWN * SUPPORT_DISTANCE, true, safe_margin, true)
	if contact and contact.get_normal().dot(up_direction) >= cos(floor_max_angle):
		return contact.get_collider()
	return null


# After moving, check if we are standing on another character
func find_supporter(step_start: Vector2) -> void:
	if velocity.y >= 0.0 and supporter != null and touches_supporter():
		return
	supporter = null
	var rising_character := find_rising_contact(step_start)
	if rising_character != null:
		land_on_character(rising_character)
		return
	if velocity.y < 0.0:
		return
	var collision := move_and_collide(Vector2.DOWN * SUPPORT_DISTANCE, true, safe_margin, true)
	if collision and collision.get_normal().dot(up_direction) >= cos(floor_max_angle):
		var character := collision.get_collider() as EchoCharacter
		if is_instance_valid(character) and not character.is_queued_for_deletion():
			var overlap := body_bounds().end.y - character.body_bounds().position.y
			if is_on_floor() or overlap >= 0.0:
				land_on_character(character)


func find_rising_contact(step_start: Vector2) -> EchoCharacter:
	var feet := body_bounds()
	var previous_feet_y := feet.end.y - (global_position.y - step_start.y)
	var frame := Engine.get_physics_frames()
	var contact: EchoCharacter
	var highest_head := feet.end.y
	for node in get_tree().get_nodes_in_group(&"character"):
		var lower := node as EchoCharacter
		if lower == null or lower == self or lower.is_queued_for_deletion():
			continue
		if lower.displacement_frame != frame or lower.step_displacement.y >= 0.0:
			continue
		var head := lower.body_bounds()
		# A head can catch feet from below even if both characters are rising.
		var previous_head_y := head.position.y - lower.step_displacement.y
		if (previous_feet_y <= previous_head_y + safe_margin and head.position.y < highest_head
				and feet.end.x > head.position.x and feet.position.x < head.end.x):
			contact = lower
			highest_head = head.position.y
	return contact


func land_on_character(character: EchoCharacter) -> void:
	var overlap := body_bounds().end.y - character.body_bounds().position.y
	if overlap > safe_margin:
		# Sweep out of contact while still respecting walls and ceilings.
		add_collision_exception_with(character)
		move_and_collide(Vector2.UP * overlap)
		remove_collision_exception_with(character)
	supporter = character
	if touches_supporter():
		velocity.y = 0.0
	else:
		supporter = null

# Press every interactable object inside our interact area
func try_interact() -> void:
	# Query at this tick's position, including the Echo's first replay tick.
	var range_shape := $InteractArea/CollisionShape2D as CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = range_shape.shape
	query.transform = range_shape.global_transform
	query.collision_mask = interact_area.collision_mask
	query.collide_with_bodies = false
	query.collide_with_areas = true
	for hit in get_world_2d().direct_space_state.intersect_shape(query):
		var area := hit["collider"] as Area2D
		if area.is_in_group("interactable"):
			rescuer.reach_direction = signf(area.global_position.x - global_position.x)
			area.press(self)

# Go back to the start, used when the first echo starts
func reset() -> void:
	reset_to(spawn_position)


func reset_to(origin: Vector2, skip_step := false) -> void:
	skip_current_step = skip_step
	global_position = origin
	force_update_transform()
	update_physics_priority()
	velocity = Vector2.ZERO
	supporter = null
	step_displacement = Vector2.ZERO
	displacement_frame = -1
	coyote_counter = 0
	jump_buffer_counter = 0
	rescuer.reset()

# Called by hazards such as the timed door
func die() -> void:
	if is_player_controlled:
		restart_level()
	else:
		queue_free()


func crush() -> void:
	if not is_player_controlled:
		queue_free()
	elif not crushed.has_connections():
		die()
		return
	crushed.emit()


# FIX: reload the level only once, even if R and death happen in the same frame
func restart_level() -> void:
	if is_restarting:
		return
	is_restarting = true
	reload_level.call_deferred()


func reload_level() -> void:
	if restart_requested.has_connections():
		restart_requested.emit()
	else:
		consume_restart_press()
		get_tree().reload_current_scene()


static func consume_restart_press() -> void:
	restart_press_consumed = Input.is_action_pressed("restart") or Input.is_action_just_pressed("restart")
