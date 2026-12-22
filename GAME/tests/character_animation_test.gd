extends SceneTree
## Godot --headless --path GAME --fixed-fps 60 --script res://tests/character_animation_test.gd

const CHARACTER := preload("res://player.tscn")
var checks := 0
var failures := 0
var player: EchoCharacter
var sprite: Sprite2D


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	change_scene_to_file("res://double_echo.tscn")
	await scene_changed
	player = current_scene.get_node("Player")
	sprite = player.get_node_or_null("Rescuer")
	check(sprite != null, "Double Echo uses the shared rescuer")
	if sprite != null:
		await frames(8)
		check(sprite.texture.get_size() == Vector2(960, 1040)
			and sprite.get_rect() == Rect2(-40, -40, 80, 80)
			and sprite.scale == Vector2(0.5, 0.5)
			and sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
			"An 80 px cell is centred at (40, 40) and sampled at half size")
		check(sprite.frame_coords.y == 0 and sprite.position == Vector2.ZERO
			and player.body_bounds().size == Vector2(24, 32), "Idle boots meet the unchanged floor contact")
		await test_movement()
		await test_push("double_echo", "Box", 32.0)
		await test_push("first_echo", "PlateBox", 16.0)
		await test_stack(2.0)
		await test_stack(20.0)
		await test_stack(-20.0)
		await test_replay_switch()
	print("Character animation: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func test_movement() -> void:
	await frames(13)
	check(sprite.frame_coords.x > 0, "The idle pose breathes")
	Input.action_press("move_left")
	await frames(1)
	check(sprite.frame_coords.y == 1 and player.velocity.x < 0, "Turn starts without delaying movement")
	await frames(7)
	check(sprite.flip_h and sprite.frame_coords.y == 2, "The runner faces left after turning")
	Input.action_release("move_left")
	Input.action_press("jump")
	await frames(1)
	Input.action_release("jump")
	await frames(1)
	check(sprite.frame_coords.y == 3 and player.velocity.y == -400, "Launch on the first upward tick")
	await frames(19)
	check(sprite.frame_coords.y == 4 and sprite.frame_coords.x < 4, "Rising part of the arc")
	Input.action_press("interact")
	await frames(1)
	Input.action_release("interact")
	await frames(1)
	check(sprite.frame_coords.y == 7, "Midair E reaches for a switch")
	await frames(15)
	check(sprite.frame_coords.y == 4 and sprite.frame_coords.x >= 4, "Return to the descending arc")
	for tick in 24:
		if player.is_on_floor():
			break
		await frames(1)
	check(sprite.frame_coords == Vector2i(0, 5), "The landing starts at contact")
	await frames(14)
	check(sprite.frame_coords.y == 0, "Recovery returns to idle")
	Input.action_press("interact")
	await frames(6)
	Input.action_release("interact")
	check(sprite.frame_coords.y == 7 and sprite.flip_h, "Grounded E keeps facing left")
	var pose := sprite.frame_coords
	paused = true
	await frames(18)
	check(sprite.frame_coords == pose, "Pause freezes the pose")
	paused = false
	player.reset()
	check(sprite.frame_coords == Vector2i.ZERO and not sprite.flip_h, "Reset clears the action and facing")


func test_push(level: String, box_name: String, half_width: float) -> void:
	change_scene_to_file("res://%s.tscn" % level)
	await scene_changed
	player = current_scene.get_node("Player")
	sprite = player.get_node("Rescuer")
	var box: CharacterBody2D = current_scene.get_node(box_name)
	await frames(8)
	var initial_x := box.position.x
	Input.action_press("move_right")
	for tick in 90:
		await frames(1)
		if box.position.x > initial_x:
			break
	check(box.position.x > initial_x and sprite.frame_coords.y == 6, level + " side contact starts the push")
	var aligned := true
	for tick in 12:
		# Glove edge x = 68 in the 80 px push cells.
		aligned = aligned and absf(sprite.global_position.x + 14 - (box.position.x - half_width)) < 0.25
		await frames(1)
	check(aligned, level + " the hand tracks the actual box face")
	Input.action_press("interact")
	await frames(1)
	Input.action_release("interact")
	await frames(4)
	check(sprite.frame_coords.y == 7 and box.velocity.x > 0, "Pushing does not swallow E")
	await frames(13)
	Input.action_release("move_right")
	await frames(2)
	check(sprite.frame_coords.y == 0 and sprite.position == Vector2.ZERO, "Release clears the push pose")


func spawn_echo(slot: int, origin: Vector2, jump_at: int) -> EchoCharacter:
	var echo := CHARACTER.instantiate() as EchoCharacter
	var inputs: Array[Dictionary] = []
	for tick in 60:
		inputs.append({"dir": 0.0, "jump": tick == jump_at, "interact": tick == 5})
	echo.initialize_replay(inputs, slot)
	echo.position = origin
	current_scene.add_child(echo)
	return echo


func test_stack(stagger: float) -> void:
	change_scene_to_file("res://double_echo.tscn")
	await scene_changed
	player = current_scene.get_node("Player")
	await frames(6)
	var lower := spawn_echo(1, Vector2(330, 390), 25)
	var middle := spawn_echo(2, Vector2(330 + stagger, 358), 41)
	player.reset_to(Vector2(330 + stagger, 326))
	await frames(9)
	var base: Sprite2D = lower.get_node("Rescuer")
	var rider: Sprite2D = middle.get_node("Rescuer")
	check(base.frame_coords.y == 7 and rider.frame_coords.y == 7 and player.supporter == middle,
		"Both supporting characters can reach while stacked")
	await frames(12)
	check(player.supporter == middle and middle.supporter == lower, "Three actors stand on the box")
	check(base.frame_coords.y == (8 if stagger == 2 else 10)
		and rider.frame_coords.y == (8 if stagger == 2 else 9), "Stationary stack has fixed helmet tops")
	check(absf(middle.rescuer.hold_center.x) > 16, "The hold strip clears the rider's boots")
	await frames(10)
	check(lower.velocity.y < 0 and base.frame_coords.y == 11 and player.supporter == middle,
		"A jumping carrier still supports the entire stack")
	check(base.flip_h == (stagger < 0) and rider.flip_h == (stagger < 0),
		"A carrier leans toward the staggered rider throughout takeoff")
	await frames(16)
	check(middle.velocity.y < 0 and rider.frame_coords.y == 12 and player.supporter == middle,
		"The second jump carries the player on the same tick")
	check(absf(player.body_bounds().end.y - (rider.global_position.y - 16)) < 0.2,
		"Boots touch the middle helmet in flight")


func test_replay_switch() -> void:
	change_scene_to_file("res://first_echo.tscn")
	await scene_changed
	var echo := CHARACTER.instantiate() as EchoCharacter
	echo.position = Vector2(555, 468)
	var inputs: Array[Dictionary] = [
		{"dir": 1.0, "jump": false, "interact": true},
		{"dir": 1.0, "jump": false, "interact": false},
		{"dir": -1.0, "jump": false, "interact": false},
		{"dir": 1.0, "jump": false, "interact": false},
	]
	echo.initialize_replay(inputs, 2)
	current_scene.add_child(echo)
	await frames(6)
	var projection: Sprite2D = echo.get_node("Rescuer")
	check(projection.flip_h and projection.frame_coords.y == 7 and echo.position.x > 555,
		"Replay reaches left for the switch while travelling right")
	check(current_scene.get_node("TimedDoor/Panel").visible, "An E pose alone never opens the timed door")
	await frames(18)
	check(projection.frame_coords.y == 0 and not projection.flip_h, "Holding returns to the last movement direction")


func frames(count: int) -> void:
	for tick in count:
		await physics_frame


func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", description)
