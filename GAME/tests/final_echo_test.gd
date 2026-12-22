extends SceneTree
## Godot --headless --fixed-fps 60 --path GAME --script res://tests/final_echo_test.gd

const MENU := "res://main_menu.tscn"
const SHOULDER_SWITCH := "res://shoulder_switch.tscn"
const FINAL_ECHO := "res://final_echo.tscn"
const LEVEL_TITLE := "Final Echo"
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
var timer_1: Timer
var timer_2: Timer
var hud: Control
var demo := "--record-demo" in OS.get_cmdline_user_args()


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	# 此測試由主選單開始，首次啟動另由過場測試涵蓋。
	root.get_node("Language").starting_up = false
	TranslationServer.set_locale("en")
	create_timer(90.0).timeout.connect(func(): quit(1))
	change_scene_to_file(MENU)
	await scene_changed
	if demo:
		await frames(105)
	if await activate_button("Level Select"):
		if demo:
			await frames(95)
		if await activate_button(LEVEL_TITLE):
			var entered := await wait_for_scene(FINAL_ECHO)
			check(entered, "主選單選關可直接進入 Final Echo")
			if entered:
				bind_level()
				await play_route()
	if not demo:
		await test_shoulder_transition()
		await test_geometry()
		await test_recording_restores_box()
		await test_timed_door(1)
		await test_timed_door(2)
		await test_echo_exit()
	print("Final Echo: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func bind_level() -> void:
	player = current_scene.get_node("Player")
	box_a = current_scene.get_node("BoxA")
	box_b = current_scene.get_node("BoxB")
	timer_1 = current_scene.get_node("TimedDoor1/Timer")
	timer_2 = current_scene.get_node("TimedDoor2/Timer")
	hud = current_scene.get_node("EchoStatus/Status")


func play_route() -> void:
	await frames(90 if demo else 8)
	await walk_to(672.0, RIGHT)
	await jump_to(780.0, RIGHT)
	var origin_1 := player.position
	var box_before_1 := box_a.position
	var record_1 := Engine.get_physics_frames()
	await press(RECORD)
	await frames(16)
	await walk_to(860.0, RIGHT)
	check(not pressure_gate_is_closed(), "箱子 A 和本體分別壓住兩塊板時，雙板門開啟")
	await wait_until(record_1 + 365)
	await walk_to(735.0, LEFT)
	check(pressure_gate_is_closed(), "本體離開板 2 後雙板門關閉")
	await jump_to(700.0, LEFT)
	check(player.floor_body() == box_a, "本體回到箱子 A 頂上準備高按鈕")
	await press(JUMP)
	await frames(21)
	await press(INTERACT)
	check(timer_1.time_left >= 2.95 and timer_2.is_stopped(), "箱上起跳按 E 只打開限時門 1")
	await frames(22)
	await press(RECORD)
	check(player.position.is_equal_approx(origin_1) and box_a.position.is_equal_approx(box_before_1)
		and timer_1.is_stopped() and "Echo 1: Ready" in hud.accessibility_description, "槽位 1 錄完回錄製起點並還原箱子及機關")

	await walk_to(354.2, LEFT)
	await jump_to(box_a.position.x, LEFT)
	check(player.floor_body() == box_a, "本體在控制室牆邊踩上箱子 A")
	await jump_to(257.0, LEFT)
	check(player.position.y < 490.0, "踩箱子 A 可登上控制室屋頂")
	await press(INTERACT)
	check(timer_2.is_stopped(), "從屋頂按 E 不會觸發控制按鈕")
	await walk_to(150.0, LEFT)
	await frames(44)
	await walk_to(235.0, RIGHT)
	var origin_2 := player.position
	check(origin_2.x < 294.0 and player.is_on_floor() and origin_2.y > 580.0, "從天窗落入控制室地面")
	await press(&"select_echo_2")
	await press(RECORD)
	await frames(16)
	await press(INTERACT)
	check(timer_2.time_left >= 2.95 and timer_1.is_stopped(), "控制室地面按 E 只打開限時門 2")
	await frames(38)
	await press(RECORD)
	check(player.position.is_equal_approx(origin_2) and timer_2.is_stopped()
		and hud.accessibility_description.count("Ready") == 2, "槽位 2 錄完仍在控制室，兩個槽位就緒")

	await press(&"select_echo_1")
	await press(REPLAY)
	var echo_1 := current_scene.get_node_or_null("Echo1") as EchoCharacter
	check(echo_1 != null and absf(echo_1.position.x - origin_1.x) < 1.0
		and absf(player.position.x - 420.0) < 1.0 and absf(box_a.position.x - 530.0) < 1.0
		and absf(box_b.position.x - 1150.0) < 1.0 and timer_1.is_stopped() and timer_2.is_stopped()
		and pressure_gate_is_closed() and "Recording is locked." in hud.accessibility_description,
		"首次 F 回整關出生點、還原箱子與機關，Echo 1 從錄製起點出現且兩個槽位鎖定")
	if echo_1 == null:
		return
	await walk_to(672.0, RIGHT)
	check(not pressure_gate_is_closed(), "箱子 A 與 Echo 1 壓住兩塊板，雙板門開啟")
	await jump_to(780.0, RIGHT)
	await walk_to(819.0, RIGHT)
	await jump_to(905.0, RIGHT)
	await walk_to(1005.0, RIGHT)
	check(player.position.x >= 1005.0, "在 Echo 1 離開板 2 前穿過雙板門")
	await jump_to(1090.0, RIGHT)
	await walk_to(1397.5, RIGHT)
	check(await wait_for_open(timer_1, 130), "Echo 1 回跳至箱子 A，回放 E 並開啟限時門 1")
	if timer_1.is_stopped():
		return
	await walk_to(1696.0, RIGHT)
	check(box_b.position.x > 1720.0, "本體推箱子 B 穿過限時門 1 到限時門 2 前")
	await press(&"select_echo_2")
	var before_late_start := player.position
	var box_before_late_start := box_b.position
	var timer_before_late_start := timer_1.time_left
	await press(REPLAY)
	var echo_2 := current_scene.get_node_or_null("Echo2") as EchoCharacter
	check(echo_2 != null and echo_2.position.distance_to(origin_2) < 0.1
		and player.position.distance_to(before_late_start) < 0.1 and box_b.position.distance_to(box_before_late_start) < 0.1
		and timer_1.time_left > 0.0 and timer_1.time_left < timer_before_late_start
		and pressure_gate_is_closed() and timer_2.is_stopped(),
		"延後啟動的 Echo 2 在控制室出現，位置與門狀態延續，門 1 倒數 %.3f → %.3f 秒"
		% [timer_before_late_start, timer_1.time_left])
	check(await wait_for_open(timer_2, 50), "Echo 2 在控制室回放 E 並開啟限時門 2")
	if timer_2.is_stopped():
		return
	await walk_to(1795.0, RIGHT)
	await jump_to(box_b.position.x, RIGHT)
	check(player.floor_body() == box_b, "本體踩上出口高台旁的箱子 B")
	await jump_to(1870.0, RIGHT)
	await walk_to(1950.0, RIGHT)
	check(paused and current_scene.has_node("Exit/ExitSequence") and root.gui_get_focus_owner() == null,
		"本體由箱子 B 登上出口高台，鎖定操作並進門")
	if paused:
		await key(KEY_R)
		check(paused and current_scene.get_node("LevelFlow").level_completed, "第四關過場不接受 R")
		check(await wait_for_scene("res://cinema/ending.tscn") and not paused, "第四關直接進告別")
	if demo:
		await frames(60)
	else:
		await reload_level()
		await test_restart()


func test_restart() -> void:
	var previous_level := current_scene.get_instance_id()
	await key(KEY_R)
	var restarted := await wait_for_scene(FINAL_ECHO, previous_level)
	check(restarted, "遊玩中可用 R 重開第四關")
	if restarted:
		bind_level()
		check(not paused and player.position.x == 420.0 and box_a.position.x == 530.0
			and box_b.position.x == 1150.0 and timer_1.is_stopped() and timer_2.is_stopped()
			and pressure_gate_is_closed() and hud.accessibility_description.count("Empty") == 2,
			"重來還原本體、箱子、門及兩個槽位")


func test_shoulder_transition() -> void:
	paused = false
	change_scene_to_file(SHOULDER_SWITCH)
	await scene_changed
	# 從出口平台走入第三關大門。
	var shoulder_player: EchoCharacter = current_scene.get_node("Player")
	shoulder_player.reset_to(Vector2(1978, 484))
	player = shoulder_player
	await walk_to(2020.0, RIGHT)
	check(paused and current_scene.get_node("LevelFlow").level_completed, "第三關由本體觸發通關")
	check(await wait_for_scene(FINAL_ECHO) and not paused, "第三關自動接到可遊玩的第四關")


func test_geometry() -> void:
	await reload_level()
	player.reset_to(Vector2(350, 584))
	await frames(8)
	await jump_against(LEFT)
	check(player.position.x > 310.0 and player.is_on_floor(), "從地面跳不上控制室屋頂")
	player.reset_to(Vector2(360, 584))
	var roof_support := stationary_echo(Vector2(326, 584))
	await frames(8)
	await jump_to(326.0, LEFT)
	check(player.supporter == roof_support, "牆邊的 Echo 可以成為控制室屋頂的踏腳點")
	await jump_to(257.0, LEFT)
	check(player.position.y < 490.0, "從牆邊的 Echo 頭頂起跳可以登上屋頂")
	roof_support.queue_free()
	player.reset_to(Vector2(150, 584))
	await frames(8)
	await press(JUMP)
	await frames(21)
	check(player.position.y > 495.0, "站在天窗正下方跳，最高點仍低於屋頂")

	player.reset_to(Vector2(700, 584))
	await frames(8)
	await apex_press()
	check(timer_1.is_stopped(), "從地面跳到最高點按 E 仍按不到高按鈕")
	player.reset_to(Vector2(700, 548))
	var supporter := stationary_echo(Vector2(700, 584))
	await frames(8)
	check(player.supporter == supporter, "高按鈕測試從地面 Echo 頭頂開始")
	await apex_press()
	check(timer_1.time_left >= 2.95 and timer_2.is_stopped(), "踩角色起跳按高按鈕也只開門 1")
	Input.action_press(RIGHT)
	await frames(183)
	Input.action_release(RIGHT)
	check(timer_1.is_stopped() and player.position.x < 1450.0 - 20.0,
		"按高按鈕後立即跑動，限時門 1 仍在本體抵達前關閉")

	player.reset_to(Vector2(235, 584))
	await frames(8)
	await press(INTERACT)
	await jump_against(RIGHT)
	await frames(128)
	check(timer_2.is_stopped() and player.position.x < 294.0,
		"本體按控制按鈕後無法離開控制室並趕到限時門 2")

	player.reset_to(Vector2(1200, 584))
	await frames(8)
	Input.action_press(LEFT)
	await frames(125)
	Input.action_release(LEFT)
	check(absf(box_b.position.x - 1004.0) < 0.2 and pressure_gate_is_closed(),
		"箱子 B 可一路往左推至關閉的雙板門")

	player.reset_to(Vector2(1790, 584))
	await frames(8)
	await jump_against(RIGHT)
	check(player.position.x < 1840.0 and player.is_on_floor() and not paused,
		"從地面跳不上出口高台")


func test_recording_restores_box() -> void:
	await reload_level()
	await walk_to(560.0, RIGHT)
	var origin := player.position
	var box_before := box_a.position
	await press(RECORD)
	await walk_to(620.0, RIGHT)
	check(box_a.position.x > box_before.x + 50.0, "錄製中可實際推動箱子 A")
	await press(RECORD)
	check(player.position.distance_to(origin) < 0.1 and box_a.position.distance_to(box_before) < 0.1
		and "Echo 1: Ready" in hud.accessibility_description, "停止錄製還原本體與箱子到這段開始前的位置")


func test_timed_door(index: int) -> void:
	await reload_level()
	var door: StaticBody2D = current_scene.get_node("TimedDoor%d" % index)
	var timer: Timer = door.get_node("Timer")
	var countdown: Label = door.get_node("Countdown")
	var door_x := door.position.x
	# Isolate the three threshold occupants while using the normal timer and door physics.
	door.open()
	var opened_at := Engine.get_physics_frames()
	var echo := stationary_echo(Vector2(door_x, 499))
	box_b.reset_to(Vector2(door_x, 584))
	await frames(65)
	check(countdown.text == "2 s", "限時門 %d 的畫面顯示剩餘 2 秒" % index)
	await frames(60)
	check(countdown.text == "1 s", "限時門 %d 的畫面顯示剩餘 1 秒" % index)
	while not timer.is_stopped() and Engine.get_physics_frames() - opened_at < 190:
		await physics_frame
	var elapsed := Engine.get_physics_frames() - opened_at
	await frames(3)
	check(timer.is_stopped() and abs(elapsed - 180) <= 1,
		"限時門 %d 於三秒歸零，實測 %d 個物理影格" % [index, elapsed])
	check(not is_instance_valid(echo) and countdown.text == "Box jammed" and not paused,
		"門 %d 歸零後 Echo 消失並卡在箱頂，本體可繼續行動" % index)
	door.open()
	check(timer.is_stopped(), "門 %d 卡箱期間無法重開" % index)
	player.reset_to(Vector2(door_x - 60.0, 584))
	await frames(8)
	Input.action_press(RIGHT)
	await frames(57)
	Input.action_release(RIGHT)
	check(countdown.text == "Closed" and box_b.position.x > door_x + 23.5,
		"門 %d 的箱子可推出，完全清空門檻後門落到底" % index)
	door.open()
	check(timer.time_left >= 2.99 and countdown.text == "3 s", "門 %d 關到底後可重新倒數" % index)
	player.reset_to(Vector2(door_x, 584))
	await frames(182)
	check(paused and has_label("Game Over"), "本體停在限時門 %d 門檻，歸零時進入 Game Over" % index)


func test_echo_exit() -> void:
	await reload_level()
	var echo := stationary_echo(Vector2(1954, 479))
	await frames(12)
	check(echo.is_on_floor() and not paused and not current_scene.get_node("LevelFlow").level_completed,
		"Echo 能站在出口區域內，畫面仍不觸發逃脫")
	player.reset_to(Vector2(1885, 479))
	await frames(8)
	await walk_to(1950.0, RIGHT)
	check(paused and current_scene.get_node("LevelFlow").level_completed, "同一出口在本體抵達時觸發逃脫")
	check(await wait_for_scene("res://cinema/ending.tscn") and not paused, "本體離開後才進告別")


func reload_level() -> void:
	paused = false
	change_scene_to_file(FINAL_ECHO)
	await scene_changed
	bind_level()
	await frames(8)


func stationary_echo(origin: Vector2) -> EchoCharacter:
	var echo := CHARACTER.instantiate() as EchoCharacter
	var recording: Array[Dictionary] = []
	recording.resize(500)
	recording.fill(EchoCharacter.IDLE_INPUT)
	echo.position = origin
	echo.initialize_replay(recording, 1)
	current_scene.add_child(echo)
	return echo


func jump_against(action: StringName) -> void:
	Input.action_press(action)
	await press(JUMP)
	await frames(55)
	Input.action_release(action)


func apex_press() -> void:
	await press(JUMP)
	await frames(21)
	await press(INTERACT)


func pressure_gate_is_closed() -> bool:
	return current_scene.get_node("PressurePlateDoor/Panel").visible


func has_label(caption: String) -> bool:
	for node in current_scene.find_children("*", "Label", true, false):
		if node.text == caption and node.is_visible_in_tree():
			return true
	return false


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
	for tick in 218:
		if paused or (player.position.x - x) * direction >= 0.0:
			return
		await physics_frame
	check(false, "移動到 x=%.1f，實際 %s" % [x, player.position])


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


func wait_for_scene(path: String, previous_level := 0) -> bool:
	for tick in 132:
		if current_scene != null and current_scene.scene_file_path == path \
			and current_scene.get_instance_id() != previous_level:
			return true
		await process_frame
	return false


func activate_button(caption: String) -> bool:
	for node in current_scene.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == caption and button.is_visible_in_tree():
			button.grab_focus()
			await key(KEY_ENTER)
			await process_frame
			return true
	check(false, "應顯示按鈕 %s" % caption)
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
