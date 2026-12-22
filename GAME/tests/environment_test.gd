extends SceneTree
## Godot --headless --path GAME --fixed-fps 60 --script res://tests/environment_test.gd
const DUST := preload("res://environment/dust.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var room := await load_room("first_echo", "ObservationRoom")
	if room:
		await test_dust(room)
	await test_shaft()
	await test_ventilation()
	await test_core()
	print("Environment: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func load_room(level: String, backdrop: String) -> Sprite2D:
	change_scene_to_file("res://%s.tscn" % level)
	await scene_changed
	await process_frame
	var room := current_scene.get_node_or_null(backdrop) as Sprite2D
	check(room != null and room.is_visible_in_tree() and room.texture != null,
		"%s has a visible background" % level)
	if not room:
		return null
	var lab := current_scene.get_node("Lab")
	check(not lab.use_gallery, "%s replaces the gallery" % backdrop)
	check(room.z_index < lab.z_index, "%s remains behind the platform and deck" % backdrop)
	check(room.find_children("*", "CollisionObject2D", true, false).is_empty(),
		"%s has no physical or interactive surfaces" % backdrop)
	var bounds := room.global_transform * room.get_rect()
	check(bounds.encloses(root.get_camera_2d().room), "%s covers the playing area" % backdrop)
	return room


func test_dust(room: Sprite2D) -> void:
	var dust := room.get_node_or_null("Dust") as DUST
	check(dust != null and dust.is_visible_in_tree(), "Dust is visible in the light shafts")
	if not dust:
		return
	check(not dust.lamps.is_empty() and not dust.motes.is_empty(),
		"Lamps emit dust on entry")
	var initial: float = dust.elapsed
	await toggle(&"switch_view")
	check(not paused and dust.elapsed > initial, "Ambient motion continues in V")
	for action in [&"level_overview", &"ui_cancel"]:
		await toggle(action)
		var frozen: float = dust.elapsed
		for frame in 10:
			await process_frame
		check(paused and dust.elapsed == frozen, "%s freezes the dust" % action)
		await toggle(action)
		check(not paused and dust.elapsed > frozen, "%s resumes the dust" % action)


func test_shaft() -> void:
	await load_room("double_echo", "Shaft")
	var debris := current_scene.get_node_or_null("Shaft/Anomalies/Fragments") as Sprite2D
	check(debris != null and debris.is_visible_in_tree() and debris.texture != null,
		"Metal fragments behind the shaft glass")
	if not debris:
		return
	var top := debris.position
	var lowest := top
	for frame in 480:
		await process_frame
		if debris.position.y > lowest.y:
			lowest = debris.position
	check(lowest.y - top.y > 60 and lowest.x < 300, "Debris falls away from the relay jump")
	check(debris.position.distance_to(top) < 1.0, "Debris returns to its original position")


func test_ventilation() -> void:
	const CRUISE := 170
	const BRAKING := 55
	await load_room("shoulder_switch", "EngineRoom")
	check(not current_scene.has_node("HighButton/Target"), "No extra label on the high switch")
	check(not current_scene.has_node("UltraHighButton/Target"),
		"The upper switch keeps its engraved T2 code without a relay hint")
	var fan := current_scene.get_node_or_null("EngineRoom/Anomalies/Fans/Center") as Sprite2D
	check(fan != null and fan.is_visible_in_tree() and fan.texture != null,
		"Shoulder Switch has a working extractor")
	if not fan:
		return
	var start := fan.rotation
	await frames(CRUISE)
	var forward := fan.rotation
	await frames(BRAKING)
	var slowing := fan.rotation
	await frames(53)
	var backward := fan.rotation
	await frames(141)
	check(forward > start and slowing > forward
		and (slowing - forward) / BRAKING < (forward - start) / CRUISE,
		"The fan slows before changing direction")
	check(backward < slowing and fan.rotation > backward, "The fan reverses and recovers")


func test_core() -> void:
	await load_room("final_echo", "CoreHall")
	check(not current_scene.has_node("HighButton/Target"), "No extra label on the high switch")
	check(not current_scene.has_node("ControlButton/Target"), "No extra label on the control switch")
	check(not current_scene.has_node("Skylight"), "No caption over the hatch")
	check(not current_scene.has_node("ControlRoom"), "No room caption beside the T2 badge")
	var core := current_scene.get_node_or_null("CoreHall/TimeCore") as Node2D
	check(core != null and core.is_visible_in_tree(), "Final Echo shows the complete time core")
	if not core:
		return
	for part in ["Stator", "Rotor"]:
		var ring := core.get_node_or_null(part) as Sprite2D
		check(ring != null and ring.texture != null and ring.is_visible_in_tree(),
			"%s has visible segments" % part)
		if not ring:
			return
	var rotor := core.get_node("Rotor") as Sprite2D
	var t1 := current_scene.get_node("TimedDoor1")
	var t2 := current_scene.get_node("TimedDoor2")
	var plate := current_scene.get_node("PressurePlateDoor")
	var normal := core.modulate
	var start := rotor.rotation
	current_scene.get_node("BoxA").position.x = plate.plate_a.position.x
	current_scene.get_node("BoxB").position.x = plate.plate_b.position.x
	await frames(10)
	check(plate.state == plate.State.OPEN and core.modulate == Color.WHITE,
		"The plate door alone leaves the core at full strength")
	check(rotor.rotation > start, "The inner ring turns")
	t1.open()
	await frames(45)
	t2.open()
	await frames(72)
	check(core.modulate == normal, "No dimming ahead of the final second")
	await frames(8)
	var dim := core.modulate
	check(t1.is_warning() and not t2.is_warning() and dim.a < normal.a, "T1 warning dims the core")
	await frames(45)
	check(t1.is_warning() and t2.is_warning() and core.modulate == dim,
		"Overlapping warnings do not compound")
	for action in [&"level_overview", &"ui_cancel"]:
		await toggle(action)
		var frozen := rotor.rotation
		var time_left: float = t1.timer.time_left
		await frames(16)
		check(paused and rotor.rotation == frozen and core.modulate == dim
			and t1.timer.time_left == time_left, "%s freezes the core and warnings" % action)
		await toggle(action)
	await frames(20)
	check(not t1.is_warning() and t2.is_warning() and core.modulate == dim,
		"T2 alone holds the same dimming after T1 closes")
	await frames(35)
	check(not t2.is_warning() and core.modulate.a > dim.a and core.modulate.a < normal.a,
		"Light eases back after both warnings end")
	await frames(30)
	check(core.modulate == normal, "The original brightness returns")
	t1.open()
	t2.open()
	await frames(125)
	check(t1.is_warning() and t2.is_warning() and core.modulate == dim,
		"Simultaneous warnings have the same strength")
	current_scene.reset_mechanisms()
	await frames(2)
	check(core.modulate == normal, "Mechanism reset clears the warning without a fading tail")
	await test_expiry(core)


func test_expiry(core: Node2D) -> void:
	var door := current_scene.get_node("TimedDoor2")
	door.open()
	await frames(126)
	var remaining: float = door.timer.time_left
	door.open()
	check(door.timer.time_left == remaining and core.modulate.a < 1.0,
		"Repeated activation cannot extend the warning")
	var box := current_scene.get_node("BoxB")
	box.position.x = door.position.x
	await frames(80)
	check(door.state == door.State.JAMMED and core.modulate == Color.WHITE,
		"A jammed door no longer holds the core dim")
	box.position.x = current_scene.get_node("Plate2").position.x
	await frames(3)
	door.open()
	await frames(126)
	check(door.is_warning() and core.modulate.a < 1.0, "A new opening can dim the core again")
	var old := current_scene.get_instance_id()
	await toggle(&"restart")
	await frames(8)
	check(current_scene.get_instance_id() != old
		and current_scene.get_node("CoreHall/TimeCore").modulate == Color.WHITE,
		"Restart during the last second clears all warning light")


func frames(count: int) -> void:
	for frame in count:
		await process_frame


func toggle(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


func check(condition: bool, observation: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("FAIL ", observation)
