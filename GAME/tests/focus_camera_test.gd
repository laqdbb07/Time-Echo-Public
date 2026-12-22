extends SceneTree
## Godot --headless --path GAME --fixed-fps 60 --script res://tests/focus_camera_test.gd

const CATALOG := preload("res://level_catalog.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	for entry in CATALOG.LEVELS:
		change_scene_to_file(entry.scene)
		await scene_changed
		await process_frame
		var camera := root.get_camera_2d()
		var player: EchoCharacter = current_scene.player
		var sprite := player.get_node("Rescuer")
		var rendered: Transform2D = sprite.get_global_transform_with_canvas()
		check(rendered.get_scale().is_equal_approx(Vector2.ONE), "Near view maps each atlas pixel 1:1")
		check(root.get_visible_rect().has_point(root.canvas_transform * player.position),
			"Player is visible on entry")
		var start := camera.position
		await key(KEY_M)
		check(paused and camera.zoom.x <= 1.0, "M pauses and frames the full room")
		await key(KEY_V)
		await key(KEY_M)
		check(not paused and camera.zoom.x == 2 and camera.position == start, "M restores near view")
		await key(KEY_V)
		var wide := root.canvas_transform
		check(not paused and camera.zoom.x <= 1.0, "V allows play in full view")
		await key(KEY_M)
		await key(KEY_M)
		check(not paused and wide == root.canvas_transform, "M restores full view")
		await key(KEY_V)
	await test_remote_echoes()
	print("Camera: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func test_remote_echoes() -> void:
	var level := current_scene
	var camera := root.get_camera_2d()
	var feeds := level.get_node("EchoStatus/EchoMonitors")
	var start := camera.position
	# Change the scene between process passes and inspect the next camera update.
	await physics_frame
	level.player.reset_to(Vector2(1700, 584))
	await process_frame
	await process_frame
	check(camera.position.x > start.x + 800, "Follow a teleport immediately")
	for i in 2:
		level.selected_slot = i
		var slot = level.slots[i]
		slot.origin = Vector2(1700 - 400 * i, 584)
		slot.inputs.append({"dir": 0.0, "jump": false, "interact": false})
		level.start_echo()
		await process_frame
		check(is_instance_valid(slot.echo) and camera.position == start,
			"First F returns to spawn while the Echo remains at its origin")
	check(feeds.panels.size() == 2 and feeds.panels[0].visible and feeds.panels[1].visible,
		"Two distant Echoes have live views")
	var button := level.get_node("HighButton") as Area2D
	var switch_area := button.get_global_transform_with_canvas() * Rect2(-34, -13, 47, 26)
	for panel in feeds.panels:
		check(not panel.get_global_rect().intersects(switch_area),
			"Remote views leave the T1 button and its engraved code visible without a label")
	var actor: EchoCharacter = level.slots[0].echo
	check(not actor.has_node("EchoNumber") and actor.rescuer.hold_center.y < -16,
		"Remote replay has no slot tag and reserves space above the helmet")
	await key(KEY_M)
	check(paused and not feeds.panels[0].visible and not feeds.panels[1].visible,
		"No inset over the overview")
	await key(KEY_M)
	check(actor.rescuer.hold_scale == 1.0 and feeds.panels[0].visible,
		"Resuming restores the close-up feed and hold scale")
	level.slots[1].echo.position = level.slots[0].echo.position - Vector2(26, 0)
	await physics_frame
	await physics_frame
	check(level.slots[1].echo.rescuer.hold_center.x == 0 and actor.rescuer.hold_center.x == 0,
		"Adjacent Echoes keep their strips centred on their own helmets")
	level.slots[1].echo.position = level.slots[0].echo.position - Vector2(0, 32)
	await process_frame
	await process_frame
	check(feeds.panels[0].visible and not feeds.panels[1].visible,
		"A remote stack shares one view")
	for tick in 190:
		await physics_frame
	await process_frame
	check(not feeds.panels[0].visible and not feeds.panels[1].visible,
		"Views disappear when the Echoes expire")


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
		print("FAIL ", current_scene.name, " ", observation)
