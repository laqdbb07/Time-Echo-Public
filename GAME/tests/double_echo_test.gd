extends SceneTree
## Run with Godot --headless --fixed-fps 60 --path GAME --script res://tests/double_echo_test.gd

const DOUBLE_ECHO := "res://double_echo.tscn"
const MAIN_MENU := "res://main_menu.tscn"
const SHOULDER_SWITCH := "res://shoulder_switch.tscn"
const LEFT := &"move_left"
const RIGHT := &"move_right"
const ECHO_1_JUMP := 450
const ECHO_2_JUMP := 306

var checks := 0
var failures := 0
var room: Node2D
var player: EchoCharacter
var box: CharacterBody2D
var jump_frames: Array[int] = [0, 0, 0]


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	# 此測試由主選單開始，首次啟動另由過場測試涵蓋。
	root.get_node("Language").starting_up = false
	TranslationServer.set_locale("en")
	create_timer(360.0).timeout.connect(func():
		printerr("Double Echo test timed out after %d checks" % checks)
		quit(1)
	)
	change_scene_to_file(MAIN_MENU)
	await scene_changed
	await process_frame
	await press_menu(&"ui_focus_next")
	await press_menu(&"ui_accept")
	await press_menu(&"ui_focus_next")
	await press_menu(&"ui_focus_next")
	var choice := root.gui_get_focus_owner() as Button
	check(choice != null and "Double Echo" in choice.text, "Level Select offers Double Echo")
	if failures == 0:
		await press_menu(&"ui_accept")
		check(await wait_for_scene(DOUBLE_ECHO), "Selecting Double Echo opens the playable scene")
	if failures == 0:
		await play_route(160, 16, true)
		await check_next_level_after_win()
		await load_double_echo()
		await check_box_only()
		await load_double_echo()
		await play_route(160, 16, false)
		await load_double_echo()
		await check_ground_relay()
		# Vary both relay hand-offs independently at 60 physics ticks per second.
		for activation_delay in [154, 160, 166]:
			for player_delay in [13, 16, 22]:
				await load_double_echo()
				await play_route(activation_delay, player_delay, true)
		await check_main_menu_after_win()
	print("Double Echo: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func check_next_level_after_win() -> void:
	check(paused, "Double Echo pauses gameplay after completion")
	if not paused:
		return
	check(root.gui_get_focus_owner() == null and room.has_node("Exit/ExitSequence"), "第二關播放進門動畫")
	check(not room.get_node("EchoStatus").visible, "進門時收起雙槽")
	var continued := await wait_for_scene(SHOULDER_SWITCH)
	check(continued and not paused, "第二關自動進入第三關")
	if continued:
		check(current_scene.get_node("EchoStatus/Status").accessibility_description.count("Empty") == 2,
			"Shoulder Switch starts with both slots empty after Double Echo")


func check_main_menu_after_win() -> void:
	if not await wait_for_scene(SHOULDER_SWITCH):
		check(false, "未到第三關")
		return
	await press_menu(&"ui_cancel")
	check(paused, "進入第三關後仍可暫停")
	await press_menu(&"ui_focus_prev")
	await press_menu(&"ui_accept")
	check(await wait_for_scene(MAIN_MENU) and not paused, "從下一關暫停選單回主選單")


func wait_for_scene(path: String) -> bool:
	for frame in 120:
		if current_scene != null and current_scene.scene_file_path == path:
			return true
		await process_frame
	return false


func bind_room() -> void:
	room = current_scene
	player = room.get_node("Player")
	box = room.get_node("Box")


func load_double_echo() -> void:
	change_scene_to_file(DOUBLE_ECHO)
	paused = false
	await scene_changed


func check_box_only() -> void:
	bind_room()
	await frames(8)
	await walk_to(150.0, RIGHT)
	await press(&"record_echo")
	await frames(15)
	await press(&"record_echo")
	await press(&"play_echo")
	await jump_to(220.0)
	await push_box_for_relay()
	await jump_to(469.0, 16)
	check(player.floor_body() == box, "首次有效 F 後，本體能自行停箱並站上箱頂")
	for frame in 210:
		if room.get_node_or_null("Echo1") == null:
			break
		await physics_frame
	await jump_toward_exit()
	check(room.get_node_or_null("Echo1") == null and not paused, "場上只剩本體與箱子時跳不到出口")
	var previous_room := room.get_instance_id()
	await press(&"restart")
	await frames(8)
	check(current_scene != null and current_scene.get_instance_id() != previous_room
		and absf(current_scene.get_node("Box").position.x - 330.0) < 1.0
		and is_equal_approx(current_scene.get_node("Player").position.x, 100.0)
		and current_scene.get_node_or_null("Echo1") == null
		and "Empty" in current_scene.get_node("EchoStatus/Status").accessibility_description,
		"R restores the box and clears Echoes and recordings")


func play_route(activation_delay: int, player_delay: int, relay: bool) -> void:
	bind_room()
	await frames(8)
	await walk_to(225.0, RIGHT)
	var origin := Engine.get_physics_frames()
	await press(&"record_echo")
	await push_box_for_relay()
	# Clear the side before moving right so the jump doesn't push the box again.
	await jump_to(469.0, 16)
	await wait_until(origin + ECHO_1_JUMP)
	if relay:
		await press(&"jump")
	await frames(50)
	await press(&"record_echo")
	check_recording_time(origin, 1)

	# Rehearse Echo 2's route with the box in its playback position.
	await push_box_for_relay()
	await walk_to(365.0, LEFT)
	await press(&"select_echo_2")
	origin = Engine.get_physics_frames()
	await press(&"record_echo")
	await jump_to(441.0)
	await jump_to(486.0, 6)
	await wait_until(origin + ECHO_2_JUMP)
	if relay:
		await press(&"jump")
	await frames(50)
	await press(&"record_echo")
	check_recording_time(origin, 2)

	await press(&"select_echo_1")
	var first_activation := Engine.get_physics_frames()
	await press(&"play_echo")
	var echo_1 := room.get_node_or_null("Echo1") as EchoCharacter
	check(echo_1 != null and absf(box.position.x - 330.0) < 1.0, "First F resets box before Echo 1 pushes")
	await walk_to(330.0, RIGHT)
	await press(&"select_echo_2")
	await wait_until(first_activation + activation_delay)
	var second_activation := Engine.get_physics_frames()
	await press(&"play_echo")
	var echo_2 := room.get_node_or_null("Echo2") as EchoCharacter
	check(echo_2 != null and absf(box.position.x - 470.0) < 1.0,
		"Echo 1 releases at x=470 and the second F preserves the box position")
	if not is_instance_valid(echo_1) or not is_instance_valid(echo_2):
		return

	await walk_to(365.0, RIGHT)
	await wait_until(second_activation + 125)
	await jump_to(441.0)
	check(player.floor_body() == box, "本體落在箱面左側的落腳處 %s" % player.position)
	await jump_to(456.0)
	check(player.supporter == echo_1, "本體落在 Echo 1 頭頂左側的落腳處")
	await jump_to(484.0, 6)
	check(player.supporter == echo_2 and echo_2.supporter == echo_1 and echo_1.floor_body() == box,
		"接力跳前，本體與兩個 Echo 錯位疊站")

	var box_shape := box.get_node("CollisionShape2D") as CollisionShape2D
	var box_bounds := box_shape.global_transform * box_shape.shape.get_rect()
	var box_ledge := echo_1.body_bounds().position.x - box_bounds.position.x
	var head_ledge := echo_2.body_bounds().position.x - echo_1.body_bounds().position.x
	check(box_ledge >= 16.0 and head_ledge >= 16.0,
		"Exposed ledges are at least 16 px (box %.2f px, head %.2f px)" % [box_ledge, head_ledge])

	if not relay:
		await jump_toward_exit()
		check(not paused, "三人站定後只有本體起跳時跳不到出口")
		return

	watch_relay_jumps(echo_1, echo_2)
	await wait_until(second_activation + ECHO_2_JUMP + player_delay)
	await jump_toward_exit()
	check_relay_order()
	check(player.floor_body() == room.get_node("ExitPlatform") and room.get_node("LevelFlow").level_completed,
		"正式錄製的接力跳讓本體落上出口平台並通關（本體 %s，通關 %s）" % [player.position, paused])


func check_ground_relay() -> void:
	bind_room()
	await frames(8)
	await walk_to(252.0, RIGHT)
	await jump_to(330.0, 6)
	await jump_to(410.0)
	await walk_to(458.0, RIGHT)
	var origin := Engine.get_physics_frames()
	await press(&"record_echo")
	await wait_until(origin + 360)
	await press(&"jump")
	await frames(49)
	await press(&"record_echo")

	await walk_to(414.0, LEFT)
	await press(&"select_echo_2")
	origin = Engine.get_physics_frames()
	await press(&"record_echo")
	await jump_to(478.0)
	await wait_until(origin + 240)
	await press(&"jump")
	await frames(49)
	await press(&"record_echo")

	await press(&"select_echo_1")
	var first_activation := Engine.get_physics_frames()
	await press(&"play_echo")
	await walk_to(252.0, RIGHT)
	await jump_to(330.0, 6)
	await jump_to(381.0)
	await press(&"select_echo_2")
	await wait_until(first_activation + 141)
	var second_activation := Engine.get_physics_frames()
	await press(&"play_echo")
	var echo_1 := room.get_node_or_null("Echo1") as EchoCharacter
	var echo_2 := room.get_node_or_null("Echo2") as EchoCharacter
	check(echo_1 != null and echo_2 != null, "地面接力跳的兩個 Echo 都已啟動")
	if echo_1 == null or echo_2 == null:
		return

	await wait_until(second_activation + 70)
	await jump_to(445.0)
	await jump_to(496.0, 6)
	check(player.supporter == echo_2 and echo_2.supporter == echo_1
		and echo_1.floor_body() == room.get_node("Floor") and box.position.x < 335.0,
		"箱子留在起始區，三人仍可直接在地面疊站（箱位 x=%.0f）" % box.position.x)
	watch_relay_jumps(echo_1, echo_2)
	await wait_until(second_activation + 261)
	await jump_toward_exit()
	check_relay_order()
	check(not paused, "缺少箱面高度時，從地面開始的三段接力跳也到不了出口")


func watch_relay_jumps(echo_1: EchoCharacter, echo_2: EchoCharacter) -> void:
	jump_frames = [0, 0, 0]
	echo_1.jumped.connect(note_relay_jump.bind(0, null), CONNECT_ONE_SHOT)
	echo_2.jumped.connect(note_relay_jump.bind(1, echo_1), CONNECT_ONE_SHOT)
	player.jumped.connect(note_relay_jump.bind(2, echo_2), CONNECT_ONE_SHOT)


func check_relay_order() -> void:
	var first_gap := jump_frames[1] - jump_frames[0]
	var second_gap := jump_frames[2] - jump_frames[1]
	check(jump_frames[0] > 0 and first_gap > 0 and second_gap > 0,
		"接力跳順序與間隔（Echo 1 → Echo 2 %d 幀，Echo 2 → 本體 %d 幀）" % [first_gap, second_gap])


func check_recording_time(origin: int, slot: int) -> void:
	var seconds := (Engine.get_physics_frames() - origin) / float(Engine.physics_ticks_per_second)
	check(seconds <= 10.0 and "Ready" in room.get_node("EchoStatus/Status").accessibility_description,
		"Echo %d finishes recording in %.2f s" % [slot, seconds])


func note_relay_jump(from_character: EchoCharacter, index: int, expected_support: EchoCharacter) -> void:
	jump_frames[index] = Engine.get_physics_frames()
	check(from_character == expected_support and (index != 1 or expected_support.floor_body() != box),
		"接力跳第 %d 段從預期的支撐者起跳" % (index + 1))


func jump_toward_exit() -> void:
	Input.action_press(RIGHT)
	await press(&"jump")
	await frames(64)
	Input.action_release(RIGHT)


func push_box_for_relay() -> void:
	Input.action_press(RIGHT)
	for frame in 160:
		if box.position.x >= 469.5:
			break
		await physics_frame
	Input.action_release(RIGHT)
	await frames(2)
	check(absf(box.position.x - 470.0) < 1.0, "本體鬆開 D 時箱心停在 x=470")


func walk_to(x: float, direction: StringName) -> void:
	Input.action_press(direction)
	await approach_x(x, direction)
	Input.action_release(direction)
	await frames(2)


func jump_to(x: float, jump_before_moving := 0) -> void:
	if jump_before_moving > 0:
		await press(&"jump")
		await frames(jump_before_moving - 2)
	Input.action_press(RIGHT)
	if jump_before_moving == 0:
		await press(&"jump")
	await approach_x(x, RIGHT)
	Input.action_release(RIGHT)
	for frame in 52:
		if player.is_on_floor() or player.supporter != null:
			break
		await physics_frame
	await frames(2)


func approach_x(x: float, direction: StringName) -> void:
	var sign := 1.0 if direction == RIGHT else -1.0
	for frame in 100:
		if (player.position.x - x) * sign >= 0.0:
			return
		await physics_frame
	check(false, "本體走到 x=%.0f（實際 %s）" % [x, player.position])


func frames(count: int) -> void:
	for frame in count:
		await physics_frame


func wait_until(target: int) -> void:
	while Engine.get_physics_frames() < target:
		await physics_frame


func press(action: StringName) -> void:
	Input.action_press(action)
	await physics_frame
	Input.action_release(action)
	await physics_frame


func press_menu(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = InputEventAction.new()
	event.action = action
	Input.parse_input_event(event)
	await process_frame


func check(condition: bool, message: String) -> void:
	checks += 1
	print("%s %s" % ["PASS" if condition else "FAIL", message])
	if not condition:
		failures += 1
