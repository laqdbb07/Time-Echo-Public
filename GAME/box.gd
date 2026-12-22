extends CharacterBody2D

signal sliding_changed(moving: bool)

var sliding := false

const PUSH_SPEED = 120.0
var can_push := Callable()
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var push_dir := 0.0
var pushed_left_by_echo := false
var pushed_right_by_echo := false
var start_position: Vector2

func _ready() -> void:
	start_position = position

# Called by the player or an echo when pushing this box
func push(dir: float, actor: EchoCharacter) -> void:
	if can_push.is_valid() and not can_push.call(actor):
		return
	push_dir = dir
	if not actor.is_player_controlled:
		pushed_left_by_echo = pushed_left_by_echo or dir < 0.0
		pushed_right_by_echo = pushed_right_by_echo or dir > 0.0

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta
	# Characters report side contacts before the box moves on this physics tick.
	var opposed := pushed_left_by_echo and pushed_right_by_echo
	var previous_x := global_position.x
	velocity.x = 0.0 if opposed else push_dir * PUSH_SPEED
	var intended := velocity.x
	clear_pushes()
	move_and_slide()
	if opposed and global_position.x != previous_x:
		# Keep gravity and floor contact, but discard sideways collision recovery.
		global_position.x = previous_x
		force_update_transform()
	var moved := (global_position.x - previous_x) * signf(intended) > 0.01
	if moved != sliding:
		sliding = moved
		sliding_changed.emit(sliding)

# Move the box back to where it started
func reset() -> void:
	reset_to(start_position)


func reset_to(saved_position: Vector2) -> void:
	sliding = false
	position = saved_position
	force_update_transform()
	velocity = Vector2.ZERO
	clear_pushes()


func clear_pushes() -> void:
	push_dir = 0.0
	pushed_left_by_echo = false
	pushed_right_by_echo = false
