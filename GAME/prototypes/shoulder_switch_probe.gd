extends SceneTree
## Run on the prototype branch with Godot --path GAME --fixed-fps 60 --script res://prototypes/shoulder_switch_probe.gd

const SCENE := "res://prototypes/shoulder_switch.tscn"
const LEFT := &"move_left"
const RIGHT := &"move_right"
const JUMP := &"jump"
const RECORD := &"record_echo"
const REPLAY := &"play_echo"
const INTERACT := &"interact"

var player: EchoCharacter
var box: CharacterBody2D
var button: Area2D
var timer: Timer
var final_jump_from_echo := false
var lower_holding_at_jump := false
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	await try_replay(360.0, true, false)
	await try_replay(380.0, true, false)
	await try_replay(415.0, true, true)
	await try_replay(415.0, false, false)
	await try_box_only()
	print("Shoulder Switch prototype: %d unexpected results" % failures)
	quit(int(failures > 0))


func open_room(button_position: Vector2) -> void:
	change_scene_to_file(SCENE)
	await scene_changed
	player = current_scene.get_node("Player")
	box = current_scene.get_node("BoxA")
	button = current_scene.get_node("TestButton")
	timer = current_scene.get_node("TimedDoor/Timer")
	button.position = button_position
	var height_label := current_scene.get_node("ButtonHeight") as Label
	height_label.position = button_position + Vector2(25, -12)
	height_label.text = "High switch (%d px)" % int(600.0 - button_position.y)
	await frames(8)


func try_replay(button_y: float, carry: bool, should_open: bool) -> void:
	await open_room(Vector2(300.0 if carry else 418.0, button_y))
	await walk_to(253.0, RIGHT)
	await jump_to(354.0, RIGHT)
	await walk_to(417.0, RIGHT)
	await press(RECORD)
	await frames(72)
	if carry:
		await walk_to(343.0, LEFT)
		await jump_to(300.0, LEFT)
	await press(RECORD)

	await walk_to(474.0, RIGHT)
	await press(&"select_echo_2")
	var recording_start := Engine.get_physics_frames()
	await press(RECORD)
	await frames(6)
	await jump_to(418.0, LEFT)
	while Engine.get_physics_frames() - recording_start < 178:
		await physics_frame
	await press(JUMP)
	await frames(21)
	await press(INTERACT)
	check(timer.is_stopped(), "The recorded E does not open the door during rehearsal")
	await frames(50)
	await press(RECORD)
	var status := current_scene.get_node("EchoStatus/Status") as Label
	check(status.text.count("Ready") == 2, "Both Q recordings are ready")

	await press(&"select_echo_1")
	await press(REPLAY)
	await press(&"select_echo_2")
	await press(REPLAY)
	var echo_1 := current_scene.get_node_or_null("Echo1") as EchoCharacter
	var echo_2 := current_scene.get_node_or_null("Echo2") as EchoCharacter
	check(echo_1 != null and echo_2 != null, "Both F activations create their Echoes")
	if echo_1 == null or echo_2 == null:
		return
	final_jump_from_echo = false
	lower_holding_at_jump = false
	echo_2.jumped.connect(on_echo_2_jump.bind(echo_1, echo_2))

	var carried_distance := 0.0
	var carried_up := false
	var on_box := false
	var opening_time := 0.0
	var minimum_y := echo_2.position.y
	for tick in 231:
		if echo_2.supporter == echo_1:
			carried_distance += absf(echo_2.step_displacement.x)
			carried_up = carried_up or (echo_1.velocity.y < -80.0 and echo_2.step_displacement.y < -1.0)
			on_box = on_box or echo_1.floor_body() == box
		if echo_2.replay_index >= 178:
			minimum_y = minf(minimum_y, echo_2.position.y)
		opening_time = maxf(opening_time, timer.time_left)
		await physics_frame

	print("E2 replay: height=%d, carry=%.2f px, rose=%s, stacked_on_box=%s, E2_top_jump=%s, E1_holding=%s, E2_apex_y=%.2f, door_timer=%.2f s"
		% [600.0 - button_y, carried_distance, carried_up, on_box, final_jump_from_echo, lower_holding_at_jump, minimum_y, opening_time])
	if carry:
		check(carried_distance >= 85.0 and carried_up and on_box, "Echo 1 carries Echo 2 horizontally, upward, and lands with it on Box A")
	check(final_jump_from_echo and lower_holding_at_jump, "Echo 2 makes its final jump from the head of the holding Echo 1")
	check((opening_time > 2.95) if should_open else is_zero_approx(opening_time),
		"The replayed E %s the 3-second door at height %d px" % ["opens" if should_open else "cannot open", 600.0 - button_y])


func on_echo_2_jump(supporter: EchoCharacter, echo_1: EchoCharacter, echo_2: EchoCharacter) -> void:
	if echo_2.replay_index >= 178:
		final_jump_from_echo = supporter == echo_1
		lower_holding_at_jump = echo_1.replay_frames_left() == 0 and echo_1.hold_frames > 0


func try_box_only() -> void:
	await open_room(Vector2(300, 415))
	await walk_to(253.0, RIGHT)
	await jump_to(300.0, RIGHT)
	check(player.floor_body() == box, "The box-only control starts on Box A")
	await press(JUMP)
	await frames(21)
	await press(INTERACT)
	check(timer.is_stopped(), "Box A alone is too low to press the 185 px switch")


func walk_to(x: float, action: StringName) -> void:
	Input.action_press(action)
	await approach(x, action)
	Input.action_release(action)
	await frames(2)


func jump_to(x: float, action: StringName) -> void:
	Input.action_press(action)
	await press(JUMP)
	await approach(x, action)
	Input.action_release(action)
	for tick in 56:
		if player.is_on_floor() or player.supporter != null:
			break
		await physics_frame
	await frames(2)


func approach(x: float, action: StringName) -> void:
	var direction := 1.0 if action == RIGHT else -1.0
	for tick in 100:
		if (player.position.x - x) * direction >= 0.0:
			return
		await physics_frame
	check(false, "Movement reaches x=%.1f (actual %s)" % [x, player.position])


func press(action: StringName) -> void:
	Input.action_press(action)
	await physics_frame
	Input.action_release(action)
	await physics_frame


func frames(count: int) -> void:
	for tick in count:
		await physics_frame


func check(condition: bool, observation: String) -> void:
	print("%s %s" % ["OK" if condition else "CHECK", observation])
	if not condition:
		failures += 1
