extends SceneTree
## Run with Godot --headless --path GAME --script res://tests/pause_hud_test.gd

const ROOM := "res://timed_door_test_room.tscn"
const MENU := "res://main_menu.tscn"

var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	TranslationServer.set_locale("en")
	create_timer(40.0).timeout.connect(func(): quit(1))
	await test_pause_menu()
	await test_echo_status_and_pause()
	await test_timed_door_pause()
	print("T13: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func test_pause_menu() -> void:
	change_scene_to_file(ROOM)
	await scene_changed
	await frames(14)
	var level := current_scene
	var player: CharacterBody2D = level.get_node("Player")
	await key(KEY_SPACE)
	await frames(6)
	await key(KEY_ESCAPE)
	check(paused and visible_button("Resume") != null, "Esc opens the pause menu during a jump")
	var position_at_pause := player.position
	await frames(30)
	check(player.position == position_at_pause, "The airborne player stays at the pause point")
	await key(KEY_ESCAPE)
	await frames(4)
	check(not paused and player.position.y < position_at_pause.y, "Esc resumes the same jump")

	await key(KEY_ESCAPE)
	await menu_action("Resume", 0)
	check(not paused and current_scene == level, "The focused Resume button continues the same level")

	await key(KEY_ESCAPE)
	await menu_action("Restart Level", 1)
	check(not paused and current_scene != level and current_scene.scene_file_path == ROOM,
		"Restart Level reloads the same scene and releases pause")

	await key(KEY_ESCAPE)
	await menu_action("Main Menu", 3)
	check(not paused and current_scene.scene_file_path == MENU, "Main Menu leaves the level and releases pause")


func test_echo_status_and_pause() -> void:
	change_scene_to_file(ROOM)
	await scene_changed
	await frames(14)
	var level := current_scene
	var player: CharacterBody2D = level.get_node("Player")
	var status: Control = level.get_node("EchoStatus/Status")
	check(status.accessibility_description.begins_with("▸ Echo 1: Empty") and "Echo 2: Empty" in status.accessibility_description,
		"The HUD shows both empty slots and selects Echo 1 by default")
	await walk(&"move_left", 22)
	await key(KEY_Q)
	check("▸ Echo 1: Recording" in status.accessibility_description and " s" in status.accessibility_description,
		"Recording shows the selected Echo and a countdown")
	var recording_text := status.accessibility_description
	await frames(25)
	check(status.accessibility_description != recording_text, "The recording countdown decreases")
	await walk(&"move_right", 10)
	await key(KEY_Q)
	check("Echo 1: Ready" in status.accessibility_description and "locks both slots" in status.accessibility_description,
		"A saved recording shows Ready and warns before the first activation")
	await key(KEY_SPACE)
	await key(KEY_Q)
	check("Stand on clear ground" in status.accessibility_description and "locks both slots" in status.accessibility_description,
		"A rejected recording explains the problem and keeps the lock warning visible")
	await frames(50)

	await walk(&"move_left", 20)
	await key(KEY_2)
	await key(KEY_Q)
	await frames(35)
	await key(KEY_Q)
	check("Echo 1: Ready" in status.accessibility_description and "▸ Echo 2: Ready" in status.accessibility_description,
		"Changing slots preserves and displays the other ready recording")

	await key(KEY_1)
	await key(KEY_F)
	var echo_1 := level.get_node_or_null("Echo1") as CharacterBody2D
	await key(KEY_2)
	await key(KEY_F)
	var echo_2 := level.get_node_or_null("Echo2") as CharacterBody2D
	check(echo_1 != null and echo_2 != null, "Both recordings can be activated separately")
	if echo_1 == null or echo_2 == null:
		return
	check(player.get_node("Rescuer").texture == preload("res://characters/Player.png")
		and echo_1.get_node("Rescuer").texture == preload("res://characters/Echo-1.png")
		and echo_2.get_node("Rescuer").texture == preload("res://characters/Echo-2.png")
		and not echo_1.has_node("EchoNumber") and not echo_2.has_node("EchoNumber"),
		"The blue player and tinted Echoes keep their distinct sheets without number labels")
	check("Echo 1: Replaying" in status.accessibility_description and "▸ Echo 2: Replaying" in status.accessibility_description
		and "Recording is locked" in status.accessibility_description, "Both active slots display playback and the lock state")

	await key(KEY_ESCAPE)
	var replay_text := status.accessibility_description
	var replay_position := echo_1.position
	await frames(90)
	check(paused and is_instance_valid(echo_1) and echo_1.position == replay_position
		and status.accessibility_description == replay_text, "Pausing longer than the recording freezes playback, position, and its HUD")
	await key(KEY_ESCAPE)
	await frames(32)
	check(is_instance_valid(echo_1) and echo_1.position.x > replay_position.x
		and "Echo 1: Holding" in status.accessibility_description, "Replay resumes its remaining movement before entering Holding")
	if not is_instance_valid(echo_1):
		return

	await frames(30)
	await key(KEY_ESCAPE)
	var hold_text := status.accessibility_description
	await frames(195)
	check(paused and is_instance_valid(echo_1) and status.accessibility_description == hold_text
		and "Echo 1: Holding" in status.accessibility_description, "Waiting longer than 3 seconds while paused preserves Holding")
	await key(KEY_ESCAPE)
	await frames(100)
	check(is_instance_valid(echo_1) and "Echo 1: Holding" in status.accessibility_description,
		"Holding keeps its remaining time after resume")
	await frames(95)
	check(level.get_node_or_null("Echo1") == null and level.get_node_or_null("Echo2") == null
		and "Echo 1: Already used" in status.accessibility_description and "Echo 2: Already used" in status.accessibility_description,
		"Both Echoes expire and both slots show used")
	await key(KEY_ESCAPE)
	await key(KEY_R)
	check(paused and current_scene == level, "Gameplay restart input does not bypass the pause menu")
	await menu_action("Restart Level", 1)
	var fresh_status: Control = current_scene.get_node("EchoStatus/Status")
	check(not paused and current_scene != level and fresh_status.accessibility_description.begins_with("▸ Echo 1: Empty")
		and "Echo 2: Empty" in fresh_status.accessibility_description, "Restart Level clears used slots and returns to preparation")


func test_timed_door_pause() -> void:
	change_scene_to_file(ROOM)
	await scene_changed
	await frames(14)
	var door := current_scene.get_node("TimedDoor")
	var timer: Timer = door.get_node("Timer")
	var countdown: Label = door.get_node("Countdown")
	var panel: ColorRect = door.get_node("Panel")
	await walk(&"move_left", 22)
	await key(KEY_E)
	await frames(90)
	await key(KEY_ESCAPE)
	var remaining := timer.time_left
	var top_text := countdown.text
	check(paused and remaining > 3.0 and remaining < 4.0 and not panel.visible,
		"Esc pauses the timed door partway through its 5-second countdown")
	await frames(310)
	check(is_equal_approx(remaining, timer.time_left) and top_text == countdown.text
		and not panel.visible, "The countdown and open door stay frozen past the original expiry")
	await key(KEY_ESCAPE)
	await frames(60)
	check(remaining - timer.time_left > 0.9 and remaining - timer.time_left < 1.2
		and not panel.visible, "The timed door continues from the same remaining time")
	await frames(170)
	check(panel.visible and countdown.text == "Closed", "The timed door closes at the resumed expiry")


func walk(action: StringName, duration: int) -> void:
	Input.action_press(action)
	await frames(duration)
	Input.action_release(action)
	await frames(3)


func visible_button(title: String) -> Button:
	for button: Button in current_scene.find_children("*", "Button", true, false):
		if button.text == title and button.is_visible_in_tree():
			return button
	return null


func menu_action(title: String, down_presses: int) -> void:
	var button := visible_button(title)
	if button == null:
		check(false, "Pause menu has a visible %s button" % title)
		return
	for index in down_presses:
		await key(KEY_DOWN)
	check(button.has_focus(), "Keyboard navigation focuses %s" % title)
	await key(KEY_ENTER)
	await frames(4)


func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await frames(2)


func frames(count: int) -> void:
	for index in count:
		await physics_frame


func check(condition: bool, description: String) -> void:
	checks += 1
	print("%s %s" % ["PASS" if condition else "FAIL", description])
	if not condition:
		failures += 1
