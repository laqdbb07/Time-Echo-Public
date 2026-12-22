extends SceneTree
## Run with Godot --headless --path GAME --script res://tests/first_echo_test.gd

const FIRST_ECHO := "res://first_echo.tscn"
const DOUBLE_ECHO := "res://double_echo.tscn"
const MAIN_MENU := "res://main_menu.tscn"
const LEFT := &"move_left"
const RIGHT := &"move_right"
const CHARACTER := preload("res://player.tscn")
var checks := 0
var failures := 0
var room: Node2D
var player: EchoCharacter


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	# 此測試由主選單開始，首次啟動另由過場測試涵蓋。
	root.get_node("Language").starting_up = false
	TranslationServer.set_locale("en")
	create_timer(240.0).timeout.connect(func():
		printerr("First Echo test timed out after %d checks" % checks)
		quit(1)
	)
	var language := root.get_node("Language")
	language.preferences_path = "user://first-test-%s.cfg" % Time.get_ticks_usec()
	check(language.mark_calibrated() == OK, "建立已校準的獨立測試進度")
	await open_menu()
	await press_menu(&"ui_accept")
	var started := await wait_for_scene(FIRST_ECHO)
	check(started, "Start opens First Echo")
	if not started:
		quit(1)
		return
	room = current_scene
	player = room.get_node("Player")
	await frames(12)
	check(tutorial_text() == "Move with A / D and jump with Space."
		and room.get_node("EchoStatus/Status").accessibility_description.count("Empty") == 2,
		"Entry shows one movement hint and both empty slots")
	await play_complete_route(true, 102, 757.0)
	await check_next_level()
	await load_first_echo()
	await play_complete_route(false, 108, 777.0)
	await check_exit_input(true)
	await check_only_echo_2()
	await check_echo_1_cannot_skip_pushing()
	await check_missed_interaction(48, "E in range without the player on C", false)
	await check_missed_interaction(18, "E too early")
	await check_missed_interaction(66, "E after passing the button")
	await check_c_substitutes()
	await check_exit_shortcuts()
	await check_echo_cannot_retrieve_exit_box()
	await check_occupant_crushed_by_timed_door(false)
	await check_occupant_crushed_by_timed_door(true)
	await check_timed_door_jam()
	await check_timed_door_rescues_player()
	await check_pressure_door_closes_on_echo()
	await check_exit_waits_for_player()
	await check_level_selection()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(language.preferences_path))
	print("First Echo: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func play_complete_route(verify_clue: bool, walk_frames: int, push_to: float) -> void:
	await record_plate_route()
	await record_button_route(48, verify_clue, walk_frames)
	await play_plate_route()
	await press(&"interact")
	check(not timed_gate_is_open(), "The player cannot open the door with E while only Echo 1 is active")
	await walk_to(801, RIGHT)
	if verify_clue:
		check(tutorial_text().is_empty(), "未按 H 不直接揭露當前解法")
	await press(&"select_echo_2")
	if verify_clue:
		check(tutorial_text().is_empty(), "未按 H 不直接揭露當前解法")
	await press(&"play_echo")
	await frames(47)
	var echo := room.get_node_or_null("Echo2") as EchoCharacter
	check(echo != null and echo.position.x > 450, "Echo 2 crosses the open pressure plate door")
	for frame in 8:
		if timed_gate_is_open():
			break
		await frames()
	check(timed_gate_is_open(), "The same E opens the timed door in range")
	if timed_gate_is_open():
		await finish_first_echo(echo, push_to)


func record_plate_route() -> void:
	await walk_to(135, RIGHT)
	await press(&"record_echo")
	check(tutorial_text().is_empty(), "未按 H 不直接揭露當前解法")
	await walk_to(219, RIGHT)
	check(room.get_node("PressurePlateDoor/Panel").visible, "A alone leaves the pressure door closed")
	await jump_to(350, RIGHT)
	check(not room.get_node("PressurePlateDoor/Panel").visible, "Box on A and player on B open the door")
	await frames(165)
	await press(&"record_echo")
	check(room.get_node("PressurePlateDoor/Panel").visible, "Recording reset closes the pressure plate door")


func record_button_approach(interact_frame: int, verify_clue: bool, walk_frames: int) -> void:
	await walk_to(144, RIGHT)
	await jump_to(277, RIGHT)
	await walk_to(390, RIGHT)
	await press(&"select_echo_2")
	await press(&"record_echo")
	Input.action_press(RIGHT)
	await frames(12)
	if verify_clue:
		var blocked_x := player.position.x
		var runner: Sprite2D = player.get_node("Rescuer")
		var first_step := runner.frame_coords
		await frames(6)
		check(is_equal_approx(player.position.x, blocked_x) and player.is_on_wall(), "Recording stops at the closed door", player.position)
		check(first_step.y == 2 and runner.frame_coords.y == 2 and runner.frame_coords.x != first_step.x,
			"Holding D against the door still advances the run cycle")
		check(tutorial_text().is_empty(), "未按 H 不直接揭露當前解法")
		await frames(interact_frame - 18)
	else:
		await frames(interact_frame - 12)
	await press(&"interact")
	check(not timed_gate_is_open(), "E stays out of range during the blocked recording")
	await frames(walk_frames - interact_frame - 2)
	Input.action_release(RIGHT)


func record_button_route(interact_frame: int, verify_clue: bool, walk_frames := 102, jump_frame := 318) -> void:
	await record_button_approach(interact_frame, verify_clue, walk_frames)
	await frames(jump_frame - walk_frames)
	await press(&"jump")
	await frames(140)
	if verify_clue:
		check(tutorial_text().is_empty(), "未按 H 不直接揭露當前解法")
	await press(&"record_echo")
	if verify_clue:
		check(tutorial_text().is_empty(), "未按 H 不直接揭露當前解法")
		var status: Control = room.get_node("EchoStatus/Status")
		check("locks both slots" in status.accessibility_description and "F: Start Echo." not in status.accessibility_description,
			"The shared HUD warns about the lock without contradicting the First Echo route")


func play_plate_route() -> void:
	await press(&"select_echo_1")
	await press(&"play_echo")
	await walk_to(205, RIGHT)
	await jump_to(307, RIGHT)
	await jump_to(464, RIGHT)
	check(not room.get_node("PressurePlateDoor/Panel").visible, "Echo 1 holds A and B open while the player crosses")
	await walk_to(580, RIGHT)


func finish_first_echo(echo: EchoCharacter, push_to: float) -> void:
	var box := room.get_node("ExitBox") as CharacterBody2D
	var timer := room.get_node("TimedDoor/Timer") as Timer
	await walk_to(904, RIGHT)
	check(timed_gate_is_open() and not timer.is_stopped(), "Countdown continues after leaving C", 5.0 - timer.time_left)
	await jump_to(981, RIGHT)
	check(player.position.x > box.position.x + 28.0, "Player can circle to the far side of the exit box", 5.0 - timer.time_left)
	await walk_to(814, LEFT)
	check(box.position.x + 16.0 < 842.0 and player.position.x + 12.0 < 842.0 and timed_gate_is_open(),
		"Player and box clear the threshold before the five seconds run out", 5.0 - timer.time_left)
	await walk_to(push_to, LEFT)
	for frame in 135:
		if is_instance_valid(echo) and echo.floor_body() == box:
			break
		await frames()
	if not is_instance_valid(echo):
		check(false, "Echo 2 is still present when the second box arrives")
		return
	check(echo.floor_body() == box,
		"Echo 2 replays the wait and jump and lands on the second box", [echo.position, box.position])
	var landed_at := Engine.get_physics_frames()
	await walk_to(echo.position.x + 36.0, RIGHT)
	await press(&"jump")
	await frames(14)
	await walk_to(echo.position.x + 5.0, LEFT)
	await frames(35)
	check(player.supporter == echo, "Player stands on Echo 2's head", player.position)
	await jump_to(640, LEFT)
	check(paused and room.get_node("LevelFlow").level_completed, "Player reaches the exit from Echo 2 and completes the level",
		[player.position, (Engine.get_physics_frames() - landed_at) / float(Engine.physics_ticks_per_second)])
	check(tutorial_text().is_empty(), "The tutorial clears once the final jump is underway")


func check_next_level() -> void:
	check(paused and room.has_node("Exit/ExitSequence") and root.gui_get_focus_owner() == null, "進門時停止操控，不顯示選單")
	var started := await wait_for_scene(DOUBLE_ECHO)
	check(started and not paused, "第一關自動銜接第二關")
	if started:
		check(current_scene.get_node("EchoStatus/Status").accessibility_description.count("Empty") == 2,
			"Double Echo starts with two empty slots after clearing First Echo")


func check_exit_input(use_restart_key: bool) -> void:
	var previous := current_scene
	if use_restart_key:
		await send_restart()
	else:
		await press_menu(&"ui_cancel")
		await press_menu(&"ui_accept")
	check(current_scene == previous and paused and root.gui_get_focus_owner() == null, "通關演出不接受重來或選單按鍵")
	await check_next_level()


func check_fresh_room() -> void:
	check(current_scene.get_node_or_null("Echo1") == null and current_scene.get_node_or_null("Echo2") == null,
		"A fresh First Echo has no active Echoes")
	check(current_scene.get_node("Player").position.x == 82.0
		and current_scene.get_node("PlateBox").position.x == 180.0
		and current_scene.get_node("ExitBox").position.x == 938.0
		and current_scene.get_node("TimedDoor/Timer").is_stopped()
		and current_scene.get_node("TimedDoor/Panel").visible
		and current_scene.get_node("PressurePlateDoor/Panel").visible
		and not current_scene.get_node("TimedDoor/CollisionShape2D").disabled
		and not current_scene.get_node("PressurePlateDoor/CollisionShape2D").disabled
		and current_scene.slots[0].inputs.is_empty() and current_scene.slots[1].inputs.is_empty()
		and current_scene.get_node("EchoStatus/Status").accessibility_description.count("Empty") == 2,
		"A fresh First Echo restores the player, both boxes, both doors and both slots")


func check_only_echo_2() -> void:
	await load_first_echo()
	await record_button_route(48, false)
	await press(&"play_echo")
	await frames(110)
	var echo := room.get_node_or_null("Echo2") as EchoCharacter
	check(echo != null and echo.position.x < 420.0
		and room.get_node("PressurePlateDoor/Panel").visible and not timed_gate_is_open(),
		"Echo 2 alone cannot cross the pressure door or open the timed door")


func check_echo_1_cannot_skip_pushing() -> void:
	await load_first_echo()
	await walk_to(144, RIGHT)
	await jump_to(277, RIGHT)
	await walk_to(350, RIGHT)
	await press(&"record_echo")
	await frames(200)
	await press(&"record_echo")
	await press(&"play_echo")
	Input.action_press(RIGHT)
	for frame in 110:
		if player.position.x >= 219.0:
			break
		await frames()
	Input.action_release(RIGHT)
	await frames(4)
	var box := room.get_node("PlateBox") as CharacterBody2D
	check(absf(box.position.x - 180.0) < 0.2 and room.get_node("PressurePlateDoor/Panel").visible,
		"Echo 1 cannot skip the first box and leave the push to the player", box.position)


func check_c_substitutes() -> void:
	await load_first_echo()
	var echo_on_c := spawn_echo_at(Vector2(801, 468), [EchoCharacter.IDLE_INPUT], 1)
	var interact_input: Array[Dictionary] = [{"dir": 0.0, "jump": false, "interact": true}]
	var button_echo := spawn_echo_at(Vector2(550, 468), interact_input)
	await frames(3)
	check(not timed_gate_is_open(), "Echo 1 cannot stand in for the player on C")
	echo_on_c.queue_free()
	button_echo.queue_free()
	await frames(2)
	room.get_node("PlateBox").reset_to(Vector2(801, 468))
	button_echo = spawn_echo_at(Vector2(550, 468), interact_input)
	await frames(3)
	check(not timed_gate_is_open(), "A box cannot stand in for the player on C")
	button_echo.queue_free()
	room.get_node("PlateBox").reset()
	await frames(2)
	player.reset_to(Vector2(801, 468))
	spawn_echo_at(Vector2(550, 468), interact_input, 1)
	await frames(3)
	check(not timed_gate_is_open(), "Echo 1 cannot stand in for Echo 2 at the button")


func check_exit_shortcuts() -> void:
	await load_first_echo()
	await open_timed_door_for_adr_test()
	var box := room.get_node("ExitBox") as CharacterBody2D
	var first_box := room.get_node("PlateBox") as CharacterBody2D
	box.reset_to(Vector2(710, 468))
	player.reset_to(Vector2(710, 436))
	await frames(3)
	await jump_to(640, LEFT)
	check(not paused and player.position.y > 400, "The second box alone cannot reach the exit", player.position)
	box.reset()
	var floor_echo := spawn_echo_at(Vector2(706, 468))
	player.reset_to(Vector2(706, 432))
	await frames(10)
	check(player.supporter == floor_echo, "Ground-Echo shortcut starts with the player supported")
	await jump_to(640, LEFT)
	check(not paused and player.position.y > 400, "An Echo on the floor cannot reach the exit", player.position)
	floor_echo.queue_free()

	var jump_inputs: Array[Dictionary] = []
	jump_inputs.resize(20)
	jump_inputs.fill(EchoCharacter.IDLE_INPUT)
	jump_inputs.append({"dir": 0.0, "jump": true, "interact": false})
	player.reset_to(Vector2(706, 436))
	var jumping_echo := spawn_echo_at(Vector2(706, 468), jump_inputs)
	await frames(31)
	check(player.supporter == jumping_echo and player.position.y < 400, "Relay shortcut starts with the player carried into the air")
	await jump_to(640, LEFT)
	check(not paused and player.position.y > 350, "A relay jump cannot land at the exit", player.position)
	jumping_echo.queue_free()

	first_box.reset_to(Vector2(706, 468))
	player.reset_to(Vector2(706, 404))
	var substitute_echo := spawn_echo_at(Vector2(706, 436))
	await frames(5)
	check(player.supporter == substitute_echo and substitute_echo.floor_body() == first_box,
		"Wrong-box shortcut starts with a stable stack on the first box")
	await jump_to(640, LEFT)
	check(not paused and player.position.y > 350, "The first box cannot replace the second box", player.position)


func check_echo_cannot_retrieve_exit_box() -> void:
	await load_first_echo()
	await open_timed_door_for_adr_test()
	var box := room.get_node("ExitBox") as CharacterBody2D
	var push_inputs: Array[Dictionary] = []
	push_inputs.resize(90)
	push_inputs.fill({"dir": -1.0, "jump": false, "interact": false})
	var echo := spawn_echo_at(Vector2(985, 468), push_inputs)
	await frames(88)
	check(is_instance_valid(echo) and echo.is_on_wall() and absf(box.position.x - 938.0) < 0.2,
		"Echo 2 can reach the far side but cannot push the second box out", box.position)


func check_missed_interaction(interact_frame: int, label: String, stand_on_c := true) -> void:
	await load_first_echo()
	await record_plate_route()
	await record_button_route(interact_frame, false)
	await play_plate_route()
	if stand_on_c:
		await walk_to(801, RIGHT)
	await press(&"select_echo_2")
	await press(&"play_echo")
	await frames(interact_frame + 5)
	check(not timed_gate_is_open(), "%s leaves the timed door closed" % label)


func check_occupant_crushed_by_timed_door(return_to_menu: bool) -> void:
	await load_first_echo()
	await record_plate_route()
	await record_button_approach(48, false, 55)
	await press(&"record_echo")
	await play_plate_route()
	await walk_to(801, RIGHT)
	await press(&"select_echo_2")
	await press(&"play_echo")
	await frames(55)
	check(timed_gate_is_open(), "The recorded E opens the timed door for the Game Over route")
	if not timed_gate_is_open():
		return
	await walk_to(850, RIGHT)
	var timer := room.get_node("TimedDoor/Timer") as Timer
	await timer.timeout
	check(paused and has_result_label("Game Over"), "Closing the timed door immediately shows Game Over for the player on the threshold")
	if paused:
		var previous_room := room.get_instance_id()
		if return_to_menu:
			await press_menu(&"ui_focus_next")
		var choice := root.gui_get_focus_owner() as Button
		check(choice != null and choice.text == ("Main Menu" if return_to_menu else "Restart Level"),
			"Game Over lets the player select the requested action")
		await press_menu(&"ui_accept")
		if return_to_menu:
			var returned := await wait_for_scene(MAIN_MENU)
			check(returned and not paused, "Main Menu returns home after Game Over")
			if returned:
				await press_menu(&"ui_accept")
				var started := await wait_for_scene(FIRST_ECHO)
				check(started and not paused, "Start works again after returning from Game Over")
				if started:
					check_fresh_room()
		else:
			var restarted := await wait_for_scene(FIRST_ECHO, previous_room)
			check(restarted and not paused, "Restart Level resets the room after Game Over")
			if restarted:
				check_fresh_room()


func check_timed_door_jam() -> void:
	await load_first_echo()
	await open_timed_door_for_adr_test()
	player.reset_to(Vector2(550, 468))
	await frames(3)
	var timer := room.get_node("TimedDoor/Timer") as Timer
	await frames(120)
	var remaining := timer.time_left
	await press(&"interact")
	check(timer.time_left < remaining and timer.time_left > 2.0, "E during countdown does not refresh the timer")
	var box := room.get_node("ExitBox") as CharacterBody2D
	var door_panel := room.get_node("TimedDoor/Panel") as ColorRect
	var full_height := door_panel.size.y
	box.reset_to(Vector2(847, 468))
	await frames(190)
	check(door_panel.visible and absf(door_panel.size.y - (full_height - 32.0)) < 0.2,
		"Closing timed door stops at the top of a box", [door_panel.size.y, box.position])
	await press(&"interact")
	check(timer.is_stopped() and door_panel.visible, "E does not reopen a timed door jammed by a box")
	player.reset_to(Vector2(813, 468))
	await frames(3)
	await walk_to(835, RIGHT)
	check(box.position.x > 857.0 and door_panel.size.y < full_height, "The jammed box can be pushed while its rear edge overlaps",
		[box.position, door_panel.size.y])
	player.reset_to(Vector2(550, 468))
	box.reset_to(Vector2(875, 468))
	await frames(3)
	check(door_panel.visible and is_equal_approx(door_panel.size.y, full_height), "The door closes fully as soon as the box clears")
	await press(&"interact")
	check(timed_gate_is_open() and timer.time_left > 4.9, "A new E after full closure starts a fresh countdown")


func open_timed_door_for_adr_test() -> void:
	player.reset_to(Vector2(801, 468))
	var echo := spawn_echo_at(Vector2(550, 468), [{"dir": 0.0, "jump": false, "interact": true}])
	await frames(3)
	check(timed_gate_is_open(), "Echo 2 in range opens the timed door while the player stands on C")
	echo.queue_free()


func check_timed_door_rescues_player() -> void:
	await load_first_echo()
	await record_plate_route()
	# Remain near the button and press E again just after the first five seconds.
	await record_button_approach(48, false, 55)
	await frames(313)
	await press(&"interact")
	await press(&"record_echo")
	await play_plate_route()
	await walk_to(801, RIGHT)
	await press(&"select_echo_2")
	await press(&"play_echo")
	await frames(55)
	check(timed_gate_is_open(), "First replayed E opens the door with the player on C")
	await walk_to(905, RIGHT)
	for tick in 300:
		if not timed_gate_is_open():
			break
		await frames()
	check(not timed_gate_is_open() and not paused and player.position.x > 890.0,
		"With the threshold empty, the closed door leaves the player alive inside")
	Input.action_press(LEFT)
	await frames(16)
	Input.action_release(LEFT)
	check(not timed_gate_is_open() and player.is_on_wall() and absf(player.position.x - 870.0) < 1.0,
		"The fully closed timed door blocks the path out", player.position)
	for tick in 40:
		if timed_gate_is_open():
			break
		await frames()
	var timer := room.get_node("TimedDoor/Timer") as Timer
	var countdown := room.get_node("TimedDoor/Countdown") as Label
	check(timed_gate_is_open() and countdown.text == "5 s" and timer.time_left > 4.9,
		"Echo 2's later E outside rescues the trapped player with a full countdown")
	await walk_to(800, LEFT)
	await frames(300)
	check(not timed_gate_is_open() and not paused and player.position.x < 820.0,
		"The rescued player is fully outside and can keep moving after the door closes")
	var outside_x := player.position.x
	await walk_to(outside_x - 30.0, LEFT)
	check(player.position.x < outside_x - 25.0, "Player controls still work after closure outside")


func check_pressure_door_closes_on_echo() -> void:
	await load_first_echo()
	room.get_node("PlateBox").reset_to(Vector2(250, 468))
	player.reset_to(Vector2(350, 468))
	await frames(6)
	var panel := room.get_node("PressurePlateDoor/Panel") as ColorRect
	check(not panel.visible, "Both plates open the pressure door")
	var echo := spawn_echo_at(Vector2(420, 468))
	await frames(3)
	await walk_to(310, LEFT)
	check(panel.visible and not is_instance_valid(echo) and not paused,
		"Releasing B crushes an Echo in the pressure door while the player continues")


func check_exit_waits_for_player() -> void:
	await load_first_echo()
	spawn_echo_at(Vector2(640, 320))
	await frames(6)
	check(not paused and not room.get_node("LevelFlow").level_completed, "An Echo inside the exit does not complete the level")


func check_level_selection() -> void:
	await open_menu()
	await press_menu(&"ui_focus_next")
	await press_menu(&"ui_accept")
	await press_menu(&"ui_focus_next")
	var choice := root.gui_get_focus_owner() as Button
	check(choice != null and "First Echo" in choice.text, "Level Select highlights First Echo")
	await press_menu(&"ui_accept")
	var started := await wait_for_scene(FIRST_ECHO)
	check(started, "Selecting First Echo opens the playable level")
	if started:
		room = current_scene
		player = room.get_node("Player")
		await frames(12)
		await play_complete_route(false, 108, 777.0)
		await check_exit_input(false)


func open_menu() -> void:
	change_scene_to_file(MAIN_MENU)
	await scene_changed
	await process_frame


func wait_for_scene(path: String, previous_id := 0) -> bool:
	for frame in 120:
		if current_scene != null and current_scene.scene_file_path == path:
			if current_scene.get_instance_id() != previous_id:
				return true
		await process_frame
	return false


func load_first_echo() -> void:
	change_scene_to_file(FIRST_ECHO)
	paused = false
	await scene_changed
	room = current_scene
	player = room.get_node("Player")
	await frames(12)


func spawn_echo_at(origin: Vector2, inputs: Array[Dictionary] = [EchoCharacter.IDLE_INPUT], slot := 2) -> EchoCharacter:
	var echo := CHARACTER.instantiate() as EchoCharacter
	echo.position = origin
	echo.initialize_replay(inputs, slot)
	room.add_child(echo)
	return echo


func has_result_label(text: String) -> bool:
	for label: Label in room.get_node("LevelFlow").find_children("*", "Label", true, false):
		if label.text == text:
			return true
	return false


func send_restart() -> void:
	send_action(&"restart", true)
	await process_frame
	send_action(&"restart", false)
	await frames(8)


func walk_to(target_x: float, direction: StringName) -> void:
	Input.action_press(direction)
	await approach_x(target_x, direction)
	Input.action_release(direction)
	await frames(2)


func jump_to(target_x: float, direction: StringName) -> void:
	Input.action_press(direction)
	await press(&"jump")
	await approach_x(target_x, direction)
	Input.action_release(direction)
	for frame in 52:
		if paused or player.is_on_floor() or player.supporter != null:
			return
		await frames()


func approach_x(target_x: float, direction: StringName) -> void:
	var side := 1.0 if direction == RIGHT else -1.0
	for frame in 150:
		if paused:
			return
		if (player.position.x - target_x) * side >= 0.0:
			return
		await frames()
	check(false, "Player reaches x=%d" % target_x, player.position)


func timed_gate_is_open() -> bool:
	return not room.get_node("TimedDoor/Panel").visible


func tutorial_text() -> String:
	var hint := room.get_node_or_null("EchoStatus/Hint") as Label
	return hint.text if hint != null and hint.visible else ""


func frames(count := 1) -> void:
	for index in count:
		await physics_frame


func press(action: StringName) -> void:
	Input.action_press(action)
	await frames()
	Input.action_release(action)
	await frames()


func press_menu(action: StringName) -> void:
	send_action(action, true)
	await process_frame
	send_action(action, false)
	await frames(3)


func send_action(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func check(condition: bool, label: String, actual: Variant = null) -> void:
	checks += 1
	print("%s %s | %s" % ["PASS" if condition else "FAIL", label, str(actual)])
	if not condition:
		failures += 1
