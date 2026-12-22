extends SceneTree
## Godot --headless --fixed-fps 60 --path GAME --script res://tests/shoulder_switch_test.gd

const MENU := "res://main_menu.tscn"
const SHOULDER_SWITCH := "res://shoulder_switch.tscn"
const CHARACTER := preload("res://player.tscn")
const LEFT := &"move_left"
const RIGHT := &"move_right"
const JUMP := &"jump"
const RECORD := &"record_echo"
const REPLAY := &"play_echo"
const INTERACT := &"interact"

var checks := 0
var failures := 0
var player: EchoCharacter
var box_a: CharacterBody2D
var box_b: CharacterBody2D
var door_1: Timer
var door_2: Timer


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	# 此測試由主選單開始，首次啟動另由過場測試涵蓋。
	root.get_node("Language").starting_up = false
	TranslationServer.set_locale("en")
	create_timer(90.0).timeout.connect(func(): quit(1))
	await test_menu()
	if failures == 0:
		bind_level()
		await play_route()
	await test_level_overview()
	await test_overview_during_echo()
	await test_button_heights()
	await test_box_b_and_platform()
	await test_timed_door(1)
	await test_timed_door(2)
	print("Shoulder Switch: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func test_menu() -> void:
	change_scene_to_file(MENU)
	await scene_changed
	await activate_button("Level Select")
	if await activate_button("Shoulder Switch"):
		var loaded := false
		for tick in 30:
			if current_scene != null and current_scene.scene_file_path == SHOULDER_SWITCH:
				loaded = true
				break
			await process_frame
		check(loaded, "Level Select loads Shoulder Switch")


func bind_level() -> void:
	player = current_scene.get_node("Player")
	box_a = current_scene.get_node("BoxA")
	box_b = current_scene.get_node("BoxB")
	door_1 = current_scene.get_node("TimedDoor1/Timer")
	door_2 = current_scene.get_node("TimedDoor2/Timer")


func play_route() -> void:
	await frames(8)
	await walk_to(256.0, RIGHT)
	await jump_to(360.0, RIGHT)
	var slot_1 := Engine.get_physics_frames()
	await press(RECORD)
	await walk_to(620.0, RIGHT)
	await wait_until(slot_1 + 294)
	await walk_to(759.0, RIGHT)
	await wait_until(slot_1 + 454)
	await walk_to(343.0, LEFT)
	await jump_to(300.0, LEFT)
	var status: Control = current_scene.get_node("EchoStatus/Status")
	check("Echo 1: Ready" in status.accessibility_description, "Slot 1 records its plate, shoulder and return jump within 10 seconds")

	await walk_to(400.0, RIGHT)
	await press(&"select_echo_2")
	var slot_2 := Engine.get_physics_frames()
	await press(RECORD)
	await walk_to(500.0, RIGHT)
	await wait_until(slot_2 + 187)
	await walk_to(723.0, RIGHT)
	await jump_to(760.0, RIGHT)
	await wait_until(slot_2 + 313)
	await press(JUMP)
	await frames(21)
	await press(INTERACT)
	check(door_1.is_stopped(), "The grounded rehearsal cannot press the high button")
	await wait_until(slot_2 + 538)
	await press(JUMP)
	await frames(21)
	await press(INTERACT)
	await frames(26)
	await press(RECORD)
	check(status.accessibility_description.count("Ready") == 2, "Both recordings are ready")

	await press(&"select_echo_1")
	var execution := Engine.get_physics_frames()
	await press(REPLAY)
	await walk_to(256.0, RIGHT)
	await press(&"select_echo_2")
	await wait_until(execution + 90)
	await press(REPLAY)
	var echo_1 := current_scene.get_node_or_null("Echo1") as EchoCharacter
	var echo_2 := current_scene.get_node_or_null("Echo2") as EchoCharacter
	check(echo_1 != null and echo_2 != null, "Distinct F presses start both recordings")
	if echo_1 == null or echo_2 == null:
		return
	var jumps: Array[EchoCharacter] = []
	echo_2.jumped.connect(func(supporter: EchoCharacter): jumps.append(supporter))
	current_scene.get_node("HighButton").pressed.connect(func():
		check(jumps.back() == echo_1 and door_1.time_left >= 2.99,
			"Echo 2 opens only door 1 with a full three seconds after jumping from Echo 1")
		check(door_2.is_stopped(), "The high button leaves the second timer stopped")
	)
	current_scene.get_node("UltraHighButton").pressed.connect(func():
		check(jumps.back() == echo_1 and echo_1.floor_body() == box_a and echo_1.hold_frames_left() > 0,
			"Echo 2 從在箱子 A 上停留的 Echo 1 頭頂靜態疊站起跳")
		check(door_2.time_left >= 2.99 and door_1.is_stopped(),
			"The ultra-high button opens only door 2 for a full three seconds")
	)
	await jump_to(409.0, RIGHT)
	await walk_to(431.0, RIGHT)
	await jump_to(588.0, RIGHT)
	await jump_to(745.0, RIGHT)
	await walk_to(909.0, RIGHT)
	check(player.position.x > 900.0, "The two Echoes hold both plates as the player crosses the dual gate")
	await walk_to(1509.0, RIGHT)
	check(await wait_for_open(door_1, 90), "The replayed jump and E from Echo 1's head open timed door 1")
	if door_1.is_stopped():
		return
	await walk_to(1544.0, RIGHT)
	await jump_to(1608.0, RIGHT)
	await walk_to(1764.0, RIGHT)
	check(box_b.position.x > 1785.0, "The player passes door 1 and pushes Box B to door 2")
	await wait_until(execution + 628)
	check(echo_1.floor_body() == box_a and (echo_2.supporter == echo_1 or echo_2.position.y < echo_1.position.y - 32.0),
		"Echo 1 carries Echo 2 back and lands on Box A")
	check(await wait_for_open(door_2, 90), "Echo 2's final replayed jump and E open timed door 2")
	if door_2.is_stopped():
		return
	await walk_to(1868.0, RIGHT)
	await jump_to(1914.0, RIGHT)
	check(player.floor_body() == box_b, "The player lands on Box B beyond the second timed door")
	await jump_to(1974.0, RIGHT)
	if not paused:
		await walk_to(2012.0, RIGHT)
	check(paused and current_scene.get_node("LevelFlow").level_completed,
		"The player lands on the exit platform and clears Shoulder Switch")
	check(current_scene.has_node("Exit/ExitSequence") and root.gui_get_focus_owner() == null, "第三關進門取代通關畫面")
	if paused:
		await scene_changed
		check(not paused and current_scene.scene_file_path == "res://final_echo.tscn", "完整路線自動銜接第四關")


func reload_level() -> void:
	change_scene_to_file(SHOULDER_SWITCH)
	paused = false
	await scene_changed
	bind_level()
	await frames(8)


func wait_for_reload(previous_player: int) -> void:
	for tick in 60:
		if current_scene != null and current_scene.get_node("Player").get_instance_id() != previous_player:
			return
		await process_frame
	check(false, "Restart replaces the level scene")


func check_initial_state() -> void:
	var hud: Control = current_scene.get_node("EchoStatus/Status")
	var pressure_panel: ColorRect = current_scene.get_node("PressurePlateDoor/Panel")
	check(not paused and player.position.x == 80.0 and box_a.position.x == 190.0
		and box_b.position.x == 1640.0 and door_1.is_stopped() and door_2.is_stopped()
		and pressure_panel.visible and hud.accessibility_description.count("Empty") == 2,
		"Restart restores the player, both boxes, both slots and all doors")


func test_level_overview() -> void:
	await reload_level()
	var level := current_scene
	var level_camera := root.get_camera_2d()
	await key(KEY_V)
	var visible_world := root.canvas_transform.affine_inverse() * root.get_visible_rect()
	check(not paused and visible_world.encloses(Rect2(-24, 218, 2128, 446)),
		"Both outer walls, the ceiling and the full floor are visible during gameplay")
	var exit_label: Label = level.get_node("Exit/Label")
	var high_door_countdown: Label = level.get_node("TimedDoor1/Countdown")
	var hud: Control = level.get_node("EchoStatus/Status")
	check(is_equal_approx(exit_label.get_global_transform_with_canvas().x.length(), 0.75)
		and is_equal_approx(high_door_countdown.get_global_transform_with_canvas().x.length(), 0.75)
		and is_equal_approx(hud.get_global_transform_with_canvas().x.length(), 1.0),
		"World labels keep their prior screen size and the HUD keeps its own size")
	await key(KEY_SPACE)
	await frames(8)
	await key(KEY_M)
	var overview_caption: Label = level.get_node("LevelFlow/OverviewCaption")
	check(paused and root.get_camera_2d() == level_camera and overview_caption.visible,
		"M pauses the current full view during a jump")
	if not paused:
		return
	var frozen_position := player.position
	await key(KEY_ESCAPE)
	await key(KEY_R)
	await frames(90)
	check(paused and current_scene == level and root.get_camera_2d() == level_camera
		and player.position == frozen_position, "World and camera stay paused until the next M")
	await key(KEY_M)
	check(not paused and root.get_camera_2d() == level_camera and not overview_caption.visible,
		"The next M resumes gameplay with the same full view")
	await frames(8)
	check(player.position.y < frozen_position.y, "The original jump continues from its paused position")
	await key(KEY_ESCAPE)
	await key(KEY_M)
	check(paused and root.get_camera_2d() == level_camera and not overview_caption.visible,
		"M leaves the existing Esc pause menu in place")
	await key(KEY_ESCAPE)
	check(not paused, "Esc still closes the ordinary pause menu")


func test_overview_during_echo() -> void:
	await reload_level()
	var hud: Control = current_scene.get_node("EchoStatus/Status")
	await walk_to(130.0, RIGHT)
	await key(KEY_Q)
	await frames(28)
	await key(KEY_M)
	check(paused, "M pauses a recording in progress")
	if not paused:
		return
	var recording_text := hud.accessibility_description
	await frames(120)
	check(hud.accessibility_description == recording_text and "Recording" in hud.accessibility_description, "The recording countdown freezes in the overview")
	await key(KEY_M)
	await frames(24)
	check(not paused and hud.accessibility_description != recording_text and "Recording" in hud.accessibility_description,
		"The same recording continues when M resumes gameplay")
	await key(KEY_Q)
	await key(KEY_V)
	await key(KEY_F)
	var echo := current_scene.get_node_or_null("Echo1") as EchoCharacter
	check(echo != null, "The recording remains usable after the overview")
	if echo == null:
		return
	check(not echo.has_node("EchoNumber")
		and is_equal_approx(echo.rescuer.hold_scale * root.canvas_transform.x.length(), 0.75),
		"The full view preserves a minimum size for the hold strip without a badge")
	# Isolate an active timer alongside the real replay started with F.
	current_scene.get_node("TimedDoor1").open()
	await frames(12)
	await key(KEY_M)
	var replay_remaining := echo.replay_frames_left()
	var door_remaining := door_1.time_left
	await frames(200)
	check(paused and replay_remaining == echo.replay_frames_left()
		and is_equal_approx(door_remaining, door_1.time_left), "Replay and the open door countdown freeze together")
	await key(KEY_M)
	await frames(12)
	check(not paused and replay_remaining > echo.replay_frames_left() and door_remaining > door_1.time_left,
		"Replay and the door continue from the same remaining time")


func test_button_heights() -> void:
	await reload_level()
	# Set up isolated heights near the same switches used by the full route.
	player.reset_to(Vector2(760, 584))
	await frames(8)
	await jump_and_press()
	check(door_1.is_stopped(), "A ground jump cannot reach the high button even at its apex")
	await frames(30)
	box_a.reset_to(Vector2(760, 584))
	player.reset_to(Vector2(760, 552))
	await frames(8)
	await jump_and_press()
	check(door_1.time_left >= 2.95, "A jump from one box reaches the high button")
	await run_after_press(door_1, 1530.0)

	await reload_level()
	box_a.reset_to(Vector2(300, 584))
	player.reset_to(Vector2(300, 552))
	await frames(8)
	await jump_and_press()
	check(door_2.is_stopped(), "A jump from only Box A cannot reach the ultra-high button")
	await frames(30)
	box_a.reset_to(Vector2(190, 584))
	var lower := stationary_echo(Vector2(300, 584))
	player.reset_to(Vector2(300, 544))
	await frames(14)
	check(player.supporter == lower, "The one-Echo control starts on the Echo's head")
	await jump_and_press()
	check(door_2.is_stopped(), "A jump from only a ground-level Echo cannot reach the ultra-high button")
	await test_ground_relay_jump()
	await test_stacked_jump_with_lateral_movement()


func test_ground_relay_jump() -> void:
	await reload_level()
	var lower := stationary_echo(Vector2(300, 584), 45)
	player.reset_to(Vector2(300, 544))
	await frames(63)
	check(player.supporter == lower and lower.position.y < 540.0,
		"The negative control lifts the player with a ground-level Echo")
	await jump_and_press()
	check(door_2.is_stopped(), "未踩箱子 A 的地面接力跳按不到超高按鈕")


func test_stacked_jump_with_lateral_movement() -> void:
	await reload_level()
	box_a.reset_to(Vector2(300, 584))
	var lower := stationary_echo(Vector2(300, 548))
	player.reset_to(Vector2(300, 508))
	await frames(22)
	check(lower.floor_body() == box_a and player.supporter == lower,
		"本體從箱子 A 上的 Echo 頭頂開始靜態疊站")
	await press(JUMP)
	await walk_to(326.0, RIGHT)
	await frames(11)
	await key(KEY_M)
	if paused:
		await frames(140)
		await key(KEY_M)
	await press(INTERACT)
	check(door_2.time_left >= 2.9, "靜態疊站起跳後暫停、恢復並按 E，仍會開啟門 2")
	await run_after_press(door_2, 1820.0)


func run_after_press(timer: Timer, door_x: float) -> void:
	Input.action_press(RIGHT)
	await frames(182)
	Input.action_release(RIGHT)
	check(timer.is_stopped() and player.position.x < door_x - 12.0,
		"The player runs right after pressing E but the timer expires before arrival")


func jump_and_press() -> void:
	await press(JUMP)
	await frames(21)
	await press(INTERACT)


func stationary_echo(position: Vector2, jump_at := -1) -> EchoCharacter:
	var echo := CHARACTER.instantiate() as EchoCharacter
	var recording: Array[Dictionary] = []
	recording.resize(600)
	recording.fill(EchoCharacter.IDLE_INPUT)
	if jump_at >= 0:
		recording[jump_at] = {"dir": 0.0, "jump": true, "interact": false}
	echo.position = position
	echo.initialize_replay(recording, 1)
	current_scene.add_child(echo)
	return echo


func test_box_b_and_platform() -> void:
	await reload_level()
	player.reset_to(Vector2(1700, 584))
	await frames(8)
	Input.action_press(LEFT)
	await frames(100)
	Input.action_release(LEFT)
	check(absf(box_b.position.x - 1554.0) < 0.2 and player.position.x > box_b.position.x,
		"Box B can be pushed left up to the closed T1 gate (x = %.2f)" % box_b.position.x)
	player.reset_to(Vector2(1890, 584))
	await frames(8)
	Input.action_press(RIGHT)
	await press(JUMP)
	await frames(52)
	Input.action_release(RIGHT)
	check(player.position.x < 1930.0 and player.is_on_floor() and not paused,
		"A ground jump cannot reach the exit platform")


func test_timed_door(index: int) -> void:
	await reload_level()
	var door: StaticBody2D = current_scene.get_node("TimedDoor%d" % index)
	var timer: Timer = door.get_node("Timer")
	var button: Area2D = current_scene.get_node("HighButton" if index == 1 else "UltraHighButton")
	# The full route supplies each opening through replayed E. Isolate expiry at each threshold here.
	var shortest_run := absf(door.position.x - button.position.x) - 50.0
	check(shortest_run > EchoCharacter.SPEED * timer.wait_time,
		"Even at full speed, the same character cannot reach door %d before it closes" % index)
	player.reset_to(Vector2(door.position.x - 52.0, 584.0))
	await frames(8)
	door.open()
	var opened_at := Engine.get_physics_frames()
	await walk_to(door.position.x, RIGHT)
	for tick in 190:
		if paused:
			break
		await physics_frame
	var elapsed := Engine.get_physics_frames() - opened_at
	check(elapsed >= 179 and elapsed <= 181 and timer.is_stopped(),
		"Door %d expires at three seconds (%d physics ticks)" % [index, elapsed])
	check(paused and current_scene.get_node("LevelFlow").game_over,
		"Door %d crushes the player on its threshold and shows Game Over" % index)
	var previous_player := player.get_instance_id()
	await key(KEY_R)
	await wait_for_reload(previous_player)
	bind_level()
	check_initial_state()


func wait_for_open(timer: Timer, limit: int) -> bool:
	for tick in limit:
		if not timer.is_stopped():
			return true
		await physics_frame
	return false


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
		if paused or player.is_on_floor() or player.supporter != null:
			break
		await physics_frame
	await frames(2)


func approach(x: float, action: StringName) -> void:
	var direction := 1.0 if action == RIGHT else -1.0
	for tick in 220:
		if paused or (player.position.x - x) * direction >= 0.0:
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


func wait_until(tick: int) -> void:
	while Engine.get_physics_frames() < tick:
		await physics_frame


func activate_button(caption: String) -> bool:
	for node in current_scene.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == caption and button.is_visible_in_tree():
			button.grab_focus()
			await key(KEY_ENTER)
			await process_frame
			return true
	check(false, "Visible button exists: %s" % caption)
	return false


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await physics_frame
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await physics_frame


func check(condition: bool, observation: String) -> void:
	checks += 1
	if not condition:
		failures += 1
	print("%s %s" % ["PASS" if condition else "FAIL", observation])
