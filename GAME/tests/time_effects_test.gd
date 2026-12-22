extends SceneTree
## Run with --headless --path GAME --fixed-fps 60 --script res://tests/time_effects_test.gd

var checks := 0
var failures := 0
var player: EchoCharacter
var fx: Node2D


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	await load_level("double_echo")
	await press(["jump"])
	await press(["record_echo"])
	check(current_scene.recording == null and not origin_visible(), "Midair Q leaves no projection")
	await frames(55)
	await press(["record_echo"])
	check(origin_visible(), "Successful Q leaves a hollow projection at the recording origin")
	if fx != null:
		await test_recording()
	await test_echo()
	await test_retry()
	await test_stationary_push()
	print("Time effects: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func load_level(level: String) -> void:
	change_scene_to_file("res://%s.tscn" % level)
	await scene_changed
	player = current_scene.get_node("Player")
	fx = current_scene.get_node_or_null("RecordingEffects")
	await frames(8)


func origin_visible() -> bool:
	return fx != null and fx.get_node("Origin").is_visible_in_tree()


func test_recording() -> void:
	check(fx.get_node("Origin").global_position == current_scene.recording.origin,
		"Projection marks the exact reset position")
	check(fx.find_children("*", "CollisionObject2D", true, false).is_empty()
		and fx.find_children("*", "Label", true, false).is_empty(), "No physical body, trigger or number")
	await press(["record_echo"])
	check(not origin_visible() and fx.visible and visible_ghosts().is_empty(), "Standing rewind shows only wrist light")
	await press(["record_echo"])
	check(origin_visible(), "Immediate re-record replaces the rewind")
	var start := player.position
	Input.action_press("move_right")
	await press(["jump"])
	await frames(23)
	Input.action_release("move_right")
	check(visible_ghosts().size() in [2, 3] and visible_ghosts()[0].frame_coords.y == 4,
		"A short trail uses the airborne pose")
	await frames(45)
	check(visible_ghosts().is_empty(), "Stopping clears the short trail")
	await press(["record_echo"])
	check(player.position.is_equal_approx(start) and not origin_visible() and not visible_ghosts().is_empty(),
		"Q restores the player immediately and replaces the origin with a rewind")
	var above := false
	for image: Sprite2D in visible_ghosts():
		above = above or image.position.y < start.y - 70
	check(above, "The rewind visits the apex, even after standing still")
	paused = true
	var pose: Vector2 = visible_ghosts()[0].position if above else Vector2.ZERO
	await frames(25)
	check(above and pose == visible_ghosts()[0].position, "Pause freezes the rewind")
	paused = false
	Input.action_press("move_right")
	await frames(8)
	Input.action_release("move_right")
	check(player.position.x > start.x + 20 and visible_ghosts().is_empty(), "Immediate movement shortens the trail")
	await frames(15)
	check(not fx.visible, "Rewind ends within 0.35 seconds")
	await press(["record_echo"])
	var second := player.position
	Input.action_press("move_right")
	await frames(15)
	Input.action_release("move_right")
	await frames(600 - current_scene.recording.inputs.size())
	check(current_scene.recording == null and player.position.is_equal_approx(second)
		and not origin_visible() and not visible_ghosts().is_empty(), "Ten seconds also triggers a rewind")
	await press(["play_echo"])
	check(not fx.visible and player.position.distance_to(player.spawn_position) < 1
		and current_scene.get_node("Echo1").position == second, "F clears the rewind and separates both origins")


func record_stationary_at(point: Vector2, wait: int) -> void:
	player.reset_to(point)
	await frames(5)
	await press(["record_echo"])
	await frames(wait)
	await press(["record_echo"])


func test_echo() -> void:
	await load_level("pressure_plate_test_room")
	await press(["record_echo"])
	await press(["record_echo"])
	await press(["play_echo"])
	check(not current_scene.executing and get_nodes_in_group("character").size() == 1,
		"Blocked first activation creates no hologram")
	await record_stationary_at(Vector2(516, 468), 28)
	await press(["select_echo_2"])
	await record_stationary_at(Vector2(596, 468), 28)
	await press(["select_echo_1"])
	await press(["play_echo"])
	var echo_1: EchoCharacter = current_scene.get_node("Echo1")
	var hologram_1 := echo_1.get_node_or_null("Hologram")
	check(hologram_1 != null and hologram_1.formation < 1.0 and hologram_1.hold_fraction == 0.0,
		"A real spawn starts gathering particles without a hold strip")
	if hologram_1 == null:
		return
	check(not echo_1.has_node("EchoNumber") and hologram_1.lit_segments == 0, "Replay has no badge or hold lights")
	await frames(30)
	check(hologram_1.hold_fraction == 1.0 and hologram_1.formation == 1.0, "Last replay input lights the full strip")
	check(hologram_1.lit_segments == 3, "The first hold frame shows three seconds")
	await frames(56)
	await press(["select_echo_2"])
	Input.action_press("play_echo")
	await frames(1)
	Input.action_release("play_echo")
	check(echo_1.hold_frames_left() == 121 and hologram_1.lit_segments == 3, "Just above two seconds still shows 3")
	await frames(1)
	check(echo_1.hold_frames_left() == 120 and hologram_1.lit_segments == 2, "Exactly two seconds shows 2")
	var echo_2: EchoCharacter = current_scene.get_node("Echo2")
	var hologram_2 := echo_2.get_node("Hologram")
	check(not echo_2.has_node("EchoNumber") and hologram_2.lit_segments == 0, "Echo 2 also replays without numbers")
	await frames(30)
	check(hologram_1.hold_fraction == 0.5 and hologram_2.hold_fraction == 1.0, "Holds are independent")
	check(hologram_1.lit_segments == 2 and hologram_2.lit_segments == 3, "Each strip shows its own remaining seconds")
	var panel: ColorRect = current_scene.get_node("PressurePlateDoor/Panel")
	check(not panel.visible, "Both holding Echoes press the plates")
	await frames(29)
	check(hologram_1.lit_segments == 2 and echo_1.hold_frames_left() == 61, "The last frame above one second shows 2")
	await frames(1)
	check(hologram_1.lit_segments == 1 and echo_1.hold_frames_left() == 60, "Exactly one second shows 1")
	await frames(10)
	check(hologram_1.flicker > 0 and hologram_2.flicker == 0, "Only the last second flickers")
	var light: float = hologram_1.flicker
	paused = true
	await frames(45)
	check(hologram_1.flicker == light and echo_1.hold_frames_left() == 50 and echo_2.hold_frames_left() == 140,
		"Pause freezes the light and both clocks")
	check(hologram_1.lit_segments == 1 and hologram_2.lit_segments == 3, "Pause freezes both light strips")
	paused = false
	await frames(49)
	check(echo_1.hold_frames_left() == 1 and hologram_1.lit_segments == 1, "The last visible frame still shows 1")
	await frames(1)
	check(not is_instance_valid(echo_1) and hologram_2.hold_fraction == 0.5 and panel.visible,
		"First departure closes the door with 1.5 seconds left on the other strip")
	check(not is_instance_valid(hologram_1) and hologram_2.lit_segments == 2, "Only the surviving countdown remains")
	check(current_scene.has_node("Dissolve") and get_nodes_in_group("character").size() == 2,
		"Particles outlive the first Echo without weight")
	await frames(30)
	check(not current_scene.has_node("Dissolve"), "The burst is short-lived")
	check(hologram_2.lit_segments == 1, "Echo 2 counts down to 1 independently")
	player.reset_to(echo_2.position - Vector2(0, 32))
	await frames(6)
	check(player.supporter == echo_2 and absf(echo_2.rescuer.hold_center.x) > 16,
		"A holding Echo supports the player and moves its lights clear")
	echo_2.crush()
	await frames(1)
	check(not is_instance_valid(echo_2) and not current_scene.has_node("Dissolve"), "Crush skips the burst")
	await load_level("double_echo")
	player.reset_to(Vector2(180, 454))
	await frames(5)
	Input.action_press("move_right")
	await press(["record_echo", "jump"])
	Input.action_release("move_right")
	await frames(6)
	await press(["record_echo"])
	await press(["play_echo"])
	var runner: EchoCharacter = current_scene.get_node("Echo1")
	await frames(1)
	check(runner.replay_index == 1 and runner.velocity.y < 0 and runner.velocity.x > 0
		and runner.get_node("Hologram").formation < 1.0, "First input moves and jumps during formation")
	await press(["restart"])
	await frames(5)
	check(not is_instance_valid(runner) and not current_scene.get_node("RecordingEffects").visible,
		"Restart discards effects with the level")


func test_retry() -> void:
	await load_level("double_echo")
	await record_stationary_at(Vector2(170, 454), 15)
	await press(["select_echo_2"])
	await record_stationary_at(Vector2(235, 454), 15)
	await press(["select_echo_1"])
	await press(["play_echo"])
	player.reset_to(Vector2(235, 454))
	await press(["select_echo_2"])
	await press(["play_echo"])
	check(not current_scene.has_node("Echo2") and current_scene.slots[1].is_ready(),
		"An occupied second origin creates no Echo and keeps the take")
	player.reset_to(Vector2(110, 454))
	await frames(3)
	await press(["play_echo"])
	check(current_scene.has_node("Echo2/Hologram") and current_scene.slots[1].used,
		"The second hologram appears on successful retry")


func test_stationary_push() -> void:
	await load_level("double_echo")
	Input.action_press("move_right")
	await frames(285)
	Input.action_release("move_right")
	await frames(5)
	var start := player.position
	await press(["record_echo"])
	for cycle in 6:
		await press(["move_right"])
	check(start.distance_to(player.position) < 1.0 and absf(current_scene.get_node("Box").position.x - 746) < 0.2,
		"The box rests against the right wall and prevents further travel")
	await press(["record_echo"])
	check(visible_ghosts().is_empty(), "Glove alignment at a blocked box is not a rewind path")


func visible_ghosts() -> Array[Sprite2D]:
	var result: Array[Sprite2D] = []
	for sprite in fx.get_children():
		if sprite is Sprite2D and sprite.name != &"Origin" and sprite.is_visible_in_tree():
			result.append(sprite)
	return result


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
