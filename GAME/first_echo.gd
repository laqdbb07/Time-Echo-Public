extends "res://test_room.gd"

const PLATE_SCRIPT := preload("res://pressure_plate.gd")
var has_moved := false
var timed_door_opened: bool:
	get:
		return timed_door.opened_since_reset
var exit_jump_allowed := false

@onready var pressure_door: PLATE_DOOR_SCRIPT = $PressurePlateDoor
@onready var hint: Label = $EchoStatus/Hint
@onready var plate_c: PLATE_SCRIPT = $PlateC
@onready var timed_door: TIMED_DOOR_SCRIPT = $TimedDoor
@onready var plate_box: BOX_SCRIPT = $PlateBox
@onready var plate_box_shape: CollisionShape2D = $PlateBox/CollisionShape2D
@onready var exit_box: BOX_SCRIPT = $ExitBox
@onready var exit_platform: StaticBody2D = $Platform
@onready var exit_area: Area2D = $Exit


func _ready() -> void:
	super._ready()
	pressure_door.qualify_contacts = qualify_plate_contacts
	plate_box.can_push = func(actor: EchoCharacter) -> bool: return not executing or actor.echo_slot == 1
	exit_box.can_push = func(actor: EchoCharacter) -> bool: return actor == player
	test_button.can_press = can_press_timed_door
	exit_area.can_complete = func() -> bool: return exit_jump_allowed
	player.jumped.connect(on_player_jumped)
	set_exit_jump_allowed(false)


func qualify_plate_contacts(pressed: Vector2i) -> Vector2i:
	if not executing:
		return pressed
	var echo_1 := get_node_or_null(^"Echo1") as EchoCharacter
	var box_on_a := pressed.x and pressure_door.plate_a.is_pressed_by(
		plate_box_shape, plate_box_shape.global_transform)
	var echo_on_b := pressed.y and echo_1 != null and not echo_1.is_queued_for_deletion() and (
		pressure_door.plate_b.is_pressed_by(echo_1.body_shape, echo_1.body_shape.global_transform))
	return Vector2i(int(box_on_a), int(echo_on_b))


func can_press_timed_door(actor: EchoCharacter) -> bool:
	# After the first opening, keep ADR 0001's rescue by a later E.
	if timed_door_opened:
		return true
	if actor.echo_slot != 2 or not player_presses_c():
		return false
	plate_c.show_pressed(false)
	return true


func player_presses_c() -> bool:
	return plate_c.is_pressed_by(player.body_shape, player.body_shape.global_transform)


func reset_mechanisms(projected_plates: Dictionary[PLATE_DOOR_SCRIPT, Vector2i] = {}) -> void:
	super.reset_mechanisms(projected_plates)
	plate_c.show_pressed(player_presses_c(), false)
	set_exit_jump_allowed(false)


func on_player_jumped(from_character: EchoCharacter) -> void:
	if exit_jump_allowed and player.floor_body() == exit_platform:
		return
	var supported_by_echo_2 := (
		is_instance_valid(from_character) and not from_character.is_queued_for_deletion()
		and from_character.echo_slot == 2 and from_character.step_displacement.is_zero_approx()
		and from_character.floor_body() == exit_box
	)
	set_exit_jump_allowed(timed_door_opened and supported_by_echo_2 and exit_box_is_outside())


func exit_box_is_outside() -> bool:
	return timed_door.bounds_in_door(exit_box).end.x < timed_door.threshold.position.x


func set_exit_jump_allowed(allowed: bool) -> void:
	exit_jump_allowed = allowed
	# A relay jump can reach this height too. Only the static stack supports this exit.
	if allowed:
		player.remove_collision_exception_with(exit_platform)
	else:
		player.add_collision_exception_with(exit_platform)


func on_player_physics_step_finished(input: Dictionary) -> void:
	plate_c.show_pressed(not timed_door_opened and player_presses_c())
	if exit_jump_allowed and player.is_on_floor() and player.floor_body() != exit_platform:
		set_exit_jump_allowed(false)
	has_moved = has_moved or input["dir"] != 0.0
	super.on_player_physics_step_finished(input)
	hint.text = "" if has_moved or recording or executing or slots[0].is_ready() or slots[1].is_ready() else "Move with A / D and jump with Space."
