extends SceneTree
## Godot --headless --path GAME --fixed-fps 60 --script res://tests/circuits_test.gd

var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	TranslationServer.set_locale("en")
	await load_level("first_echo")
	await test_warning()
	await test_plate_branches()
	await test_jam()
	await test_crush()
	await load_level("first_echo")
	test_art()
	await load_level("double_echo")
	test_art()
	check(current_scene.timed_doors.is_empty() and current_scene.plate_doors.is_empty(),
		"Double Echo keeps just the relay puzzle")
	for stage in ["shoulder_switch", "final_echo"]:
		await load_level(stage)
		test_art()
		await test_pair("UltraHighButton" if stage == "shoulder_switch" else "ControlButton")
		await test_completed_flow()
	print("Circuits: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func load_level(level: String) -> void:
	change_scene_to_file("res://%s.tscn" % level)
	await scene_changed
	await ticks(3)


func test_warning() -> void:
	var door := current_scene.get_node("TimedDoor")
	check(door.has_signal("warning_pulse"), "A timed door reports each warning flash for audio")
	if not door.has_signal("warning_pulse"):
		return
	var pulses: Array[int] = []
	door.warning_pulse.connect(func(index: int): pulses.append(index))
	door.open()
	await ticks(235)
	check(pulses.is_empty() and not door.is_warning(), "No warning before the final second")
	await ticks(9)
	check(pulses == [1] and door.warning_flash() and door.countdown.text == "1 s",
		"First red flash and one second remaining agree")
	var remaining: float = door.timer.time_left
	door.open()
	check(door.timer.time_left == remaining, "Repeating during the warning cannot add time")
	paused = true
	await ticks(65)
	check(door.timer.time_left == remaining and door.warning_flash() and pulses == [1],
		"Pausing freezes both the flash and the timer")
	paused = false
	await ticks(16)
	check(door.is_warning() and not door.warning_flash(), "The line stays red between flashes")
	await ticks(14)
	check(pulses == [1, 2] and door.warning_flash(), "Only the second flash fires on resume")
	await ticks(18)
	check(door.is_warning() and not door.warning_flash(), "The second flash recedes before expiry")
	await ticks(12)
	check(not door.is_warning() and pulses == [1, 2] and door.panel.visible,
		"The door closes without a third flash")
	door.open()
	await ticks(246)
	check(pulses == [1, 2, 1], "Reopening starts a new warning round")
	door.reset()
	await ticks(60)
	check(not door.is_warning() and pulses == [1, 2, 1], "Reset cancels the pending flash")


func test_plate_branches() -> void:
	var room := current_scene
	var gate = room.pressure_door
	check("powered" in gate.plate_a, "The board reports power separately from the door")
	if not "powered" in gate.plate_a:
		return
	room.player.reset_to(Vector2(250, 468))
	await ticks(2)
	check(gate.plate_a.powered and not gate.plate_b.powered and gate.panel.visible,
		"During preparation the player lights only A")
	room.plate_box.reset_to(Vector2(350, 468))
	await ticks(2)
	check(gate.plate_b.powered and not gate.panel.visible, "Any two valid contacts work during preparation")
	room.executing = true
	await ticks(2)
	check(not gate.plate_a.powered and not gate.plate_b.powered and gate.panel.visible,
		"During execution the player on A and a box on B power neither line")
	room.player.reset_to(Vector2(801, 468))
	room.plate_box.reset_to(Vector2(250, 468))
	await ticks(2)
	check(gate.plate_a.powered and not gate.plate_b.powered and room.plate_c.powered,
		"The correct box and player light A and C independently")
	room.test_button.press(room.player)
	check(room.timed_door.panel.visible and not room.timed_door_opened, "Player E cannot satisfy first C + E")
	var echo := preload("res://player.tscn").instantiate() as EchoCharacter
	echo.position = Vector2(550, 468)
	echo.initialize_replay([{"dir": 0.0, "jump": false, "interact": true}], 2)
	room.add_child(echo)
	await ticks(4)
	check(room.timed_door_opened and not room.timed_door.panel.visible and not room.plate_c.powered,
		"Echo 2 triggers the door, releasing the starter circuit")
	room.player.reset_to(Vector2(900, 468))
	await ticks(3)
	check(not room.plate_c.powered and room.timed_door.timer.time_left > 4.8,
		"Leaving C does not stop the output")


func test_jam() -> void:
	var room := current_scene
	var door = room.timed_door
	var circuit = door.get_node("Circuit")
	var camera := root.get_camera_2d()
	var elapsed: float = circuit.output.elapsed
	camera.set_overview(true)
	paused = true
	await ticks(6)
	check(circuit.output.elapsed == elapsed and circuit.output.energized,
		"Opening M freezes the pulse in flight without replaying it")
	camera.set_overview(false)
	paused = false
	room.exit_box.reset_to(Vector2(850, 468))
	door.close()
	await ticks(3)
	check(door.state == door.State.JAMMED and not circuit.output.energized
		and not door.is_warning() and door.countdown.text == "Box jammed",
		"A blocked shutter loses power and displays the jam")
	room.test_button.press(room.player)
	await ticks(2)
	check(not circuit.output.energized and door.timer.is_stopped(), "Pressing during a jam stays dark")
	room.exit_box.reset_to(Vector2(970, 468))
	await ticks(3)
	check(door.state == door.State.CLOSED and not door.countdown.visible, "Closed door clears jam display")
	room.test_button.press(room.player)
	await ticks(3)
	check(circuit.output.energized and not room.plate_c.powered and door.timer.time_left > 4.9,
		"Once clear a new press powers E without requiring C again")
	room.reset_mechanisms()
	await ticks(3)
	check(not circuit.output.energized and not room.timed_door_opened,
		"Reset clears the starter latch, output and clock")


func test_crush() -> void:
	var room := current_scene
	var door = room.timed_door
	door.open()
	await ticks(247)
	room.player.reset_to(Vector2(850, 468))
	await ticks(58)
	check(paused and room.get_node("LevelFlow").game_over, "Expiry on the player pauses at Game Over")
	check(door.panel.visible and not door.countdown.visible and not door.get_node("Circuit").output.energized,
		"Even a lethal closure displays the closed panel and unpowered line")
	check("Closed" in room.echo_status.clocks[0], "Game Over does not freeze a stale warning in the HUD")
	paused = false


func test_art() -> void:
	var old_marks := ["Echo1StartStripe", "Echo2StartStripe", "BoxAMark", "BoxMark", "Echo1Mark", "Echo2Mark", "BoxStop"]
	check(not old_marks.any(func(mark): return current_scene.has_node(mark)),
		"Only physical objects and active circuits identify floor positions")
	for box in get_nodes_in_group(&"box"):
		var face := box.get_node_or_null("Crate") as Sprite2D
		var shape := box.get_node("CollisionShape2D") as CollisionShape2D
		check(face != null and face.get_rect() == shape.shape.get_rect(),
			"The crate face and landing edge match its collision bounds")
	for door in current_scene.plate_doors + current_scene.timed_doors:
		var circuit := (door as Node).get_node_or_null("Circuit")
		check(circuit and "output" in circuit and circuit.output != null and not circuit.output.energized,
			"Each controlled door has a dark, initialized circuit")
		check("markings" in circuit and circuit.markings.visibility_layer == 2,
			"Room codes stay off the remote Echo feed")
	for door in current_scene.timed_doors:
		check(door.countdown.size.y <= 32 and door.countdown.vertical_alignment == VERTICAL_ALIGNMENT_CENTER,
			"Digit stays within the timer housing")


func test_pair(second: String) -> void:
	var one := current_scene.get_node("TimedDoor1")
	var two := current_scene.get_node("TimedDoor2")
	var a := one.get_node("Circuit")
	var b := two.get_node("Circuit")
	check(a.code == "T1" and a.button == current_scene.get_node("HighButton")
		and b.code == "T2" and b.button == current_scene.get_node(second),
		"Each switch has the matching terminal")
	check(a.output.points[0] == a.button.position and a.output.points[-1].x == one.position.x
		and b.output.points[0] == b.button.position and b.output.points[-1].x == two.position.x
		and b.overhead_y < a.overhead_y, "Independent nested routes terminate at the correct doors")
	var flashes: Array[String] = []
	one.warning_pulse.connect(func(i): flashes.append("T1/%d" % i))
	two.warning_pulse.connect(func(i): flashes.append("T2/%d" % i))
	a.button.pressed.emit()
	await ticks(46)
	check(a.output.energized and not b.output.energized, "High switch powers only T1")
	b.button.pressed.emit()
	await ticks(82)
	check(one.is_warning() and not two.is_warning() and flashes == ["T1/1"],
		"Only T1 enters the warning on staggered openings")
	await ticks(42)
	check(one.is_warning() and two.is_warning() and flashes == ["T1/1", "T1/2", "T2/1"],
		"Overlapping final seconds preserve independent phases")
	await ticks(16)
	check(not a.output.energized and b.output.energized and two.is_warning(),
		"Closing T1 leaves T2 powered")
	await ticks(45)
	check(not b.output.energized and flashes.back() == "T2/2", "T2 also expires after two pulses")
	flashes.clear()
	one.open()
	two.open()
	await ticks(126)
	check(one.warning_flash() and two.warning_flash() and flashes.size() == 2,
		"Both doors can warn on the same frame")
	current_scene.reset_mechanisms()
	await ticks(60)
	check(not a.output.energized and not b.output.energized and flashes.size() == 2,
		"Reset cancels both second pulses and leaves both lines dark")


func test_completed_flow() -> void:
	var circuit := current_scene.get_node("PressurePlateDoor/Circuit")
	var plate := circuit.inputs[0] as Area2D
	current_scene.player.reset_to(plate.position - Vector2(0, 16))
	await ticks(45)
	var wire = circuit.branches[0]
	check(wire.energized and wire.elapsed >= wire.duration, "A single input has finished its light pulse")
	root.get_camera_2d().toggle_view()
	check(wire.energized and wire.elapsed >= wire.duration, "Refitting the cable cannot replay its light pulse")
	root.get_camera_2d().toggle_view()
	root.get_camera_2d().set_overview(true)
	check(wire.energized and wire.elapsed >= wire.duration, "The overview keeps a completed pulse at rest")


func ticks(count: int) -> void:
	for i in count:
		await physics_frame


func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", description)
