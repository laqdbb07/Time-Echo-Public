extends SceneTree
## Godot --headless --path GAME --fixed-fps 60 --script res://tests/echo_timeline_test.gd

const TRACK := preload("res://echo_track.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	create_timer(60.0, true).timeout.connect(func(): quit(1))
	TranslationServer.set_locale("en")
	change_scene_to_file("res://first_echo.tscn")
	await scene_changed
	await frames(8)
	var hud = current_scene.get_node_or_null("EchoStatus/Status")
	if hud == null or not hud.has_method("track"):
		check(false, "Level exposes the dual timeline")
	else:
		await test_recording(hud)
		await test_log(hud)
		await test_staggered_playback()
		await test_full_input_log()
	print("Timeline: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func test_recording(hud: Control) -> void:
	await press(["record_echo"])
	await frames(4)
	await press(["interact", "jump"])
	await press(["jump"])
	var first = hud.track(0)
	check(first.interactions == PackedInt32Array([6]), "E away from a switch is stamped at 0.10 s")
	check(first.jumps == PackedInt32Array([6, 8]), "Simultaneous jump and midair jump both count")
	check(first.remaining == 591 and first.duration == 9, "Live recording shows time left and elapsed")
	await press(["record_echo"])
	check(first.state == TRACK.State.READY and first.duration == 10, "Manual stop keeps the length")
	await press(["select_echo_2", "record_echo"])
	await frames(599)
	check(hud.track(1).duration == 600 and hud.track(1).state == TRACK.State.READY, "Full take stops at ten seconds")
	await press(["select_echo_1", "record_echo"])
	check(first.jumps.is_empty() and first.interactions.is_empty(), "Overwrite clears only its own markers")
	check(hud.track(1).duration == 600, "The other take is intact")


func test_log(hud: Control) -> void:
	for i in 16:
		await press(["interact", "jump"])
	await key(KEY_ESCAPE)
	var log = current_scene.get_node_or_null("LevelFlow").pause_menu.find_child("InputLog", true, false)
	check(paused and log != null, "Esc shows the input log")
	if log == null:
		return
	var frozen: int = hud.track(0).duration
	check(log.pages == 2 and log.page == 0, "Dense inputs span multiple pages")
	check(log.times(0, true) == log.times(0, false) and log.times(0, true)[0] == "0.033",
		"Simultaneous inputs keep identical timestamps on separate lines")
	await key(KEY_RIGHT)
	check(log.page == 1 and log.times(0, true).size() == 4 and log.times(0, true)[3] == "0.533",
		"Keyboard paging reaches the last input")
	check(log.times(1, true).is_empty() and hud.track(0).duration == frozen, "No cross-slot marks or pause drift")
	await key(KEY_LEFT)
	check(log.page == 0 and root.gui_get_focus_owner().text == "Resume", "Paging preserves menu focus")
	await key(KEY_ENTER)
	check(not paused and hud.track(0).duration > frozen, "Enter resumes the same recording")


func test_staggered_playback() -> void:
	change_scene_to_file("res://double_echo.tscn")
	await scene_changed
	await frames(6)
	var hud = current_scene.echo_status
	for i in 2:
		current_scene.player.reset_to(Vector2(245 - 26 * i, 454))
		await frames(4)
		await press(["select_echo_%d" % (i + 1), "record_echo"])
		await frames(58)
		await press(["record_echo"])
	await press(["select_echo_1", "play_echo"])
	var first: EchoCharacter = current_scene.slots[0].echo
	var cyan = hud.track(0)
	var violet = hud.track(1)
	check(cyan.locked and violet.locked and violet.state == TRACK.State.READY, "First F locks both slots")
	current_scene.player.reset_to(Vector2(219, 454))
	await frames(4)
	await press(["select_echo_2", "play_echo"])
	check(violet.blocked and violet.duration == 60, "Obstruction keeps the recorded take available")
	current_scene.player.reset_to(Vector2(110, 454))
	await frames(12)
	await press(["play_echo"])
	await frames(18)
	var second: EchoCharacter = current_scene.slots[1].echo
	check(not violet.blocked and cyan.remaining < violet.remaining and cyan.remaining == first.replay_frames_left()
		and violet.remaining == second.replay_frames_left(), "Retry starts its own head without restarting the first")
	await frames(28)
	check(cyan.state == TRACK.State.HOLDING and violet.state == TRACK.State.REPLAYING, "Staggered transition into hold")
	await frames(29)
	current_scene.player.reset_to(Vector2(245, 422))
	await frames(5)
	check(first.rescuer.hold_center.x > 16, "Lights clear both the rider and an adjacent Echo on the left")
	check(cyan.remaining == first.hold_frames_left() and violet.remaining == second.hold_frames_left()
		and cyan.remaining < violet.remaining, "Each strip follows its own hold")
	await key(KEY_ESCAPE)
	var frozen: int = cyan.remaining
	await frames(40)
	check(paused and cyan.remaining == frozen and first.hold_frames_left() == frozen, "Esc freezes both readouts")
	await key(KEY_ESCAPE)
	second.crush()
	await frames(2)
	check(violet.state == TRACK.State.USED and violet.remaining == 0, "Crush clears the time immediately")
	await frames(155)
	check(cyan.state == TRACK.State.USED and cyan.remaining == 0, "Expiry clears hold and marks used")


func test_full_input_log() -> void:
	TranslationServer.set_locale("zh_TW")
	change_scene_to_file("res://shoulder_switch.tscn")
	await scene_changed
	await frames(8)
	var hud = current_scene.echo_status
	await press(["record_echo", "jump", "interact"])
	for i in 299:
		await press(["jump", "interact"])
	await frames(2)
	check(hud.track(0).duration == 600 and hud.track(0).title() == "就緒", "Full take is ready in Chinese")
	await press(["play_echo"])
	check(hud.track(0).blocked and not current_scene.executing, "Blocked reset does not lock either take")
	current_scene.player.reset_to(Vector2(350, 584))
	await frames(4)
	await press(["select_echo_2", "record_echo", "interact"])
	await frames(12)
	await press(["record_echo"])
	await press(["play_echo"])
	check(not hud.track(0).blocked and hud.track(0).locked, "Live activation clears the old projected obstruction")
	await key(KEY_ESCAPE)
	var log = current_scene.get_node("LevelFlow").pause_menu.find_child("InputLog", true, false)
	check(log.pages == 25 and log.times(1, true) == PackedStringArray(["0.000"]), "Slot 2 keeps a separate time origin")
	var stamps := PackedStringArray()
	for i in log.pages:
		stamps.append_array(log.times(0, true))
		if log.times(0, true) != log.times(0, false):
			check(false, "Both lanes retain simultaneous events")
		await key(KEY_PAGEDOWN)
	check(stamps.size() == 300 and stamps[0] == "0.000" and stamps[-1] == "9.967",
		"Every press in a ten-second take remains reachable on the keyboard")
	check(log.page == 24 and log.times(1, true).is_empty(), "Paging stops at the end without repeating events")
	await key(KEY_ESCAPE)
	await press(["restart"])
	await frames(8)
	check(current_scene.echo_status.track(0).interactions.is_empty() and current_scene.echo_status.track(1).duration == 0,
		"Restart clears both histories")


func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await frames(3)


func press(actions: Array) -> void:
	for action in actions:
		Input.action_press(action)
	await frames(1)
	for action in actions:
		Input.action_release(action)
	await frames(1)


func frames(count: int) -> void:
	for tick in count:
		await physics_frame


func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", description)
