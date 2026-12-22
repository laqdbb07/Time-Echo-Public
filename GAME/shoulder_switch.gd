extends "res://test_room.gd"

var box_a_jump_expiry: Dictionary[int, int] = {}
var gameplay_tick := 0

@onready var box_a: CharacterBody2D = $BoxA
@onready var ultra_high_button: BUTTON_SCRIPT = $UltraHighButton


func _ready() -> void:
	super._ready()
	ultra_high_button.can_press = can_press_ultra_high_button
	watch_character(player)
	child_entered_tree.connect(watch_character)


func _physics_process(delta: float) -> void:
	gameplay_tick += 1
	super._physics_process(delta)


func watch_character(node: Node) -> void:
	var actor := node as EchoCharacter
	if actor == null:
		return
	var actor_id := actor.get_instance_id()
	actor.jumped.connect(on_character_jumped.bind(actor_id))
	actor.tree_exiting.connect(func(): box_a_jump_expiry.erase(actor_id), CONNECT_ONE_SHOT)


func on_character_jumped(supporter: EchoCharacter, actor_id: int) -> void:
	if is_instance_valid(supporter) and supporter.floor_body() == box_a:
		# At normal gravity the jump lasts less than a second.
		box_a_jump_expiry[actor_id] = gameplay_tick + Engine.physics_ticks_per_second
	else:
		box_a_jump_expiry.erase(actor_id)


func can_press_ultra_high_button(actor: EchoCharacter) -> bool:
	return not actor.is_on_floor() and actor.supporter == null and (
		gameplay_tick < box_a_jump_expiry.get(actor.get_instance_id(), 0))
