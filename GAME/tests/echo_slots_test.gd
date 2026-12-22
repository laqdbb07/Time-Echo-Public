extends SceneTree
## Run with Godot --headless --path GAME --script res://tests/echo_slots_test.gd

const BASE := "res://test_room.tscn"
const TIMED := "res://timed_door_test_room.tscn"
const PLATES := "res://pressure_plate_test_room.tscn"
const FIRST_ECHO := "res://first_echo.tscn"
const BOX := preload("res://box.tscn")
const DOOR := preload("res://door_barrier.gd")
const ROOM := preload("res://test_room.gd")
const Q := "record_echo"
const F := "play_echo"
const R := "restart"
const ONE := "select_echo_1"
const TWO := "select_echo_2"
const HEAD_HEIGHT := 32.0
const BODY_WIDTH := 24.0

var room: ROOM
var failures := 0
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	TranslationServer.set_locale("en")
	create_timer(150.0).timeout.connect(func():
		printerr("T07 timed out after %d checks" % checks)
		quit(1)
	)
	await test_spawn_retry()
	await test_spawn_under_reset_door()
	await test_recording()
	await test_order(0, true)
	await test_order(1, true)
	await test_order(0, false)
	await test_order(1, false)
	await test_plates()
	await test_initial_open_plates()
	await test_hold_and_expiry()
	await test_blocked_replay()
	for direction in [-1, 1]:
		await test_opposing_echo_pushes(direction)
	await test_support_and_momentum()
	for direction in [-1, 1]:
		await test_character_side_collision(direction, true)
		await test_character_side_collision(direction, false)
	await test_echoes_stop_side_by_side()
	for jump_delay in [12, 16, 32, 40]:
		await test_landing_on_rising_player(jump_delay)
	await test_player_carries_echoes()
	await test_recorded_relay_jump()
	await test_timed_door()
	for door_room in [PLATES, TIMED]:
		await test_door_jam(door_room)
		await test_door_crushes_player(door_room, "Restart Level")
		await test_door_crushes_player(door_room, "Main Menu")
		for holding in [false, true]:
			await test_door_crushes_echo(door_room, holding)
	await test_restart()
	await test_result_screen_retry(false)
	await test_result_screen_retry(true)
	test_keyboard_devices()
	print("T07: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func check(condition: bool, label: String, actual: Variant = null) -> void:
	checks += 1
	print("%s %s | %s" % ["PASS" if condition else "FAIL", label, str(actual)])
	if not condition:
		failures += 1


func frames(count := 1) -> void:
	for index in count:
		await physics_frame


func load_room(path: String, second_box := false, plates_initially_pressed := false) -> void:
	if second_box:
		var custom_room := (load(path) as PackedScene).instantiate() as ROOM
		var extra := BOX.instantiate()
		extra.position = Vector2(180, 467)
		if plates_initially_pressed:
			extra.name = "PlateBBox"
			extra.position = Vector2(596, 468)
			custom_room.get_node("StaticBody2D/ColorRect/Box").position = Vector2(516, -16)
		custom_room.add_child(extra)
		await mount_room(custom_room)
	else:
		change_scene_to_file(path)
		await scene_changed
		room = current_scene
	await frames(14)


func mount_room(custom_room: ROOM) -> void:
	if current_scene != null:
		current_scene.queue_free()
		await process_frame
	room = custom_room
	root.add_child(room)
	current_scene = room


func press(actions: Array) -> void:
	for action in actions:
		Input.action_press(action)
	await frames()
	for action in actions:
		Input.action_release(action)
	await frames()


func place(x: float, y := 468.0) -> void:
	room.player.reset_to(Vector2(x, y))
	await frames(3)


func add_take(index: int, origin: Vector2, inputs := 30, interact := false) -> void:
	room.slots[index].origin = origin
	for step in inputs:
		room.slots[index].inputs.append({"dir": 0.0, "jump": false, "interact": interact and step == 0})


func echo(index: int) -> EchoCharacter:
	return room.get_node_or_null("Echo%d" % (index + 1))


func status_contains(message: String) -> bool:
	var status := room.get_node_or_null("EchoStatus/Status") as Control
	return status != null and status.is_visible_in_tree() and message in status.accessibility_description


func test_spawn_retry() -> void:
	await load_room(BASE)
	await press([Q])
	await frames(4)
	await press([Q])
	await walk("move_left", 30)
	await press([TWO, Q])
	await frames(4)
	await press([Q])
	var retry_origin := room.player.global_position

	await press([ONE, F])
	check(echo(0) == null and echo(1) == null and room.player.global_position.is_equal_approx(retry_origin)
		and status_contains("Echo 1: Ready") and status_contains("Echo 2: Ready"),
		"first blocked F leaves the player and both ready slots in place")
	check(status_contains("blocked after reset by the player"),
		"first blocked F identifies the projected player")
	await press([Q])
	await create_timer(0.0).timeout
	check(status_contains("Echo 1: Recording") and status_contains("Echo 2: Ready"),
		"Q can overwrite the blocked slot while the other take stays ready", room.echo_status.accessibility_description)
	await frames(4)
	await press([Q])
	await press([F])
	check(echo(0) != null and echo(0).spawn_position.is_equal_approx(retry_origin),
		"first F succeeds at the new origin even though the player currently stands there")

	await press([TWO, F])
	var first_echo := echo(0)
	check(first_echo != null and echo(1) == null and status_contains("Echo 2: Ready"),
		"second blocked F leaves the first Echo and the ready slot in place")
	check(status_contains("blocked by the cyan Echo"),
		"second blocked F identifies the live Echo")
	await frames(Engine.physics_ticks_per_second * 3 + 20)
	await press([F])
	check(echo(1) != null and echo(1).spawn_position.is_equal_approx(retry_origin),
		"the same slot starts once Echo 1 disappears from the recording origin")


func test_spawn_under_reset_door() -> void:
	var custom_room := (load(TIMED) as PackedScene).instantiate() as ROOM
	var box := custom_room.get_node("StaticBody2D/ColorRect/Box") as Node2D
	box.position = Vector2(557.5, -17)
	await mount_room(custom_room)
	var door := room.timed_doors[0]
	door.reset()
	await frames(14)
	await walk("move_right", 37)
	await press([Q])
	await frames(4)
	await press([Q])
	var origin := room.player.global_position
	check(status_contains("Echo 1: Ready") and absf(origin.x - door.global_position.x) < 7.0
		and door.state == DOOR.State.JAMMED,
		"a take fits beside the box under the jammed panel", [origin, door.state])
	await press([F])
	check(echo(0) != null and echo(0).spawn_position.is_equal_approx(origin)
		and door.state == DOOR.State.JAMMED,
		"first F uses the jammed panel that will exist after reset", origin)


func test_keyboard_devices() -> void:
	var bindings := {
		"move_left": KEY_A,
		"move_right": KEY_D,
		"jump": KEY_SPACE,
		"interact": KEY_E,
		R: KEY_R,
		ONE: KEY_1,
		TWO: KEY_2,
		Q: KEY_Q,
		F: KEY_F,
	}
	for action: String in bindings:
		for device in [0, 1, 16]:
			var event := InputEventKey.new()
			event.device = device
			event.physical_keycode = bindings[action]
			event.pressed = true
			var matched := InputMap.event_is_action(event, action)
			Input.parse_input_event(event)
			Input.flush_buffered_events()
			var pressed := Input.is_action_pressed(action)

			var release := event.duplicate() as InputEventKey
			release.pressed = false
			Input.parse_input_event(release)
			Input.flush_buffered_events()
			check(matched and pressed and not Input.is_action_pressed(action),
				"physical key matches, presses and releases %s on device %d" % [action, device])


func test_recording() -> void:
	await load_room(TIMED, true)
	var boxes := get_nodes_in_group("box")
	var door = room.timed_doors[0]
	check(room.selected_slot == 0, "initial slot is 1")
	await place(330)
	await press([F])
	check(not room.executing and echo(0) == null, "empty F in preparation leaves both slots unlocked")
	var origin := room.player.global_position
	boxes[0].reset_to(Vector2(680, -16))
	boxes[1].reset_to(Vector2(210, 468))
	var saved := [boxes[0].position, boxes[1].position]
	await press([Q, "interact"])
	check(not door.timer.is_stopped(), "E opens door during recording", door.timer.time_left)
	await press([TWO, F])
	check(room.selected_slot == 0 and not room.executing, "selection and F ignored during recording")
	boxes[0].reset_to(Vector2(650, -16))
	boxes[1].reset_to(Vector2(235, 468))
	await place(285)
	await press([Q])
	check(room.player.global_position.is_equal_approx(origin), "manual stop restores recording origin", room.player.global_position)
	check(boxes[0].position.distance_to(saved[0]) < 0.1 and boxes[1].position.distance_to(saved[1]) < 0.1,
		"manual stop restores both previous box positions", [boxes[0].position, boxes[1].position])
	check(door.timer.is_stopped() and not door.barrier.disabled and door.countdown.text == "Closed",
		"manual stop restores closed door", [door.timer.time_left, door.countdown.text])
	var first := room.slots[0].inputs.duplicate(true)
	check(not first.is_empty() and first[0].interact, "recording captured E on first tick", first)

	await place(375)
	Input.action_press("move_right")
	await press([TWO, Q, "interact"])
	Input.action_release("move_right")
	await press([Q])
	var second := room.slots[1].inputs.duplicate(true)
	var second_origin := room.slots[1].origin
	check(room.slots[0].inputs == first and room.slots[0].origin == origin and second[0].interact
		and second[0].dir == 1.0 and door.timer.is_stopped(), "independent slot captures D and out-of-range E", second)
	await place(280)
	await press([ONE, Q])
	boxes[0].reset_to(Vector2(620, -16))
	boxes[1].reset_to(Vector2(245, 468))
	door.open()
	var limit := Engine.physics_ticks_per_second * 10
	while room.recording != null and room.recording.inputs.size() < limit - 2:
		await frames()
	await press([F])
	check(room.slots[0].inputs.size() == limit and not room.executing and room.recording == null,
		"10-second cap and F on final recording tick", room.slots[0].inputs.size())
	check(room.slots[1].inputs == second and room.slots[1].origin == second_origin,
		"overwriting slot 1 preserves slot 2")
	check(absf(room.player.position.x - 280.0) < 0.1 and door.timer.is_stopped()
		and boxes[0].position.distance_to(saved[0]) < 0.1 and boxes[1].position.distance_to(saved[1]) < 0.1,
		"auto-stop restores player, both boxes and timer",
		[room.player.position, boxes[0].position, boxes[1].position, door.timer.time_left])
	var overwritten_first := room.slots[0].inputs.duplicate(true)
	await place(290)
	await press([TWO, Q])
	await press([Q])
	check(room.slots[0].inputs == overwritten_first and room.slots[1].origin.x == 290.0,
		"overwriting slot 2 preserves slot 1")
	room.player.reset_to(Vector2(260, 340))
	await press([Q])
	check(room.recording == null and room.slots[1].origin.x == 290.0,
		"invalid airborne overwrite preserves the old take")
	await place(290)
	boxes[1].reset_to(room.player.global_position)
	await press([Q])
	check(room.recording == null and room.slots[1].origin.x == 290.0,
		"invalid overlapping overwrite preserves the old take")


func test_order(first: int, both: bool) -> void:
	await load_room(BASE)
	var other := 1 - first
	var origin := Vector2(330, 468)
	add_take(first, origin)
	if both:
		add_take(other, Vector2(240, 468))
	var selectors := [ONE, TWO]
	var box = get_first_node_in_group("box")
	var initial_box: Vector2 = box.start_position
	await place(origin.x)
	box.reset_to(Vector2(650, -16))
	check(not room.player.has_room_at(origin, false), "current player really blocks the first origin")
	await press([selectors[first], F])
	var first_echo := echo(first)
	check(room.executing and room.slots[first].used and first_echo != null,
		"first F ignores present occupant and starts selected slot", [first + 1, both])
	check(absf(room.player.position.x - room.player.spawn_position.x) < 0.1
		and box.position.distance_to(initial_box) < 1.1 and first_echo.spawn_position == origin,
		"first F restores player/box and uses the take origin",
		[room.player.position, box.position, first_echo.spawn_position])
	await press([Q, selectors[other]])
	check(room.recording == null and room.selected_slot == other, "both slots locked, selection still works")
	check(status_contains("Recording is locked"), "locked Q explains itself on screen")
	var index := first_echo.replay_index
	box.reset_to(Vector2(655, -16))
	await place(240)
	var body_position := room.player.position
	var box_position: Vector2 = box.position
	await press([F])
	check(echo(other) == null and not room.slots[other].used
		and room.player.position.is_equal_approx(body_position), "empty or player-blocked second F has no side effect")
	if both:
		check(status_contains("Clear the recording origin"), "live obstruction is explained on screen")
		await place(185)
		var expected_body := room.player.position
		await press([F])
		check(echo(other) != null and room.slots[other].used and echo(first) == first_echo
			and first_echo.replay_index > index and room.player.position.is_equal_approx(expected_body)
			and box.position.is_equal_approx(box_position), "second activation preserves state and replay progress",
			[first_echo.replay_index, room.player.position, box.position])
		var second_echo := echo(other)
		await press([F])
		check(echo(other) == second_echo and get_nodes_in_group("character").filter(func(node): return node is EchoCharacter).size() == 3, "used slot cannot spawn again")


func test_plates() -> void:
	await load_room(PLATES, true)
	var door = room.plate_doors[0]
	var box = get_first_node_in_group("box")
	box.reset_to(Vector2(516, -16))
	await place(596)
	check(door.barrier.disabled, "A box + B player opens plate door", door.barrier.disabled)
	await press([Q])
	box.reset_to(Vector2(450, -16))
	await place(420)
	check(not door.barrier.disabled, "released plates close physically", door.barrier.disabled)
	await press([Q])
	check(door.barrier.disabled and door.plate_a.indicator.color != door.plate_a.released_color and door.plate_b.indicator.color != door.plate_b.released_color,
		"restored positions recompute both plates", [box.global_position, room.player.position, door.barrier.disabled, door.plate_a.indicator.color != door.plate_a.released_color, door.plate_b.indicator.color != door.plate_b.released_color])
	add_take(1, door.global_position + Vector2(0, 59))
	await press([TWO, F])
	check(not room.executing and not room.slots[1].used and door.barrier.disabled,
		"open current door blocks spawn in projected closed state")
	check(status_contains("blocked after reset"), "projected obstruction is explained on screen")
	await press([ONE, F])
	check(room.executing and echo(0) != null and not door.barrier.disabled,
		"first valid F establishes initial closed plate door", [room.executing, echo(0), door.barrier.disabled, door.plate_a.indicator.color != door.plate_a.released_color, door.plate_b.indicator.color != door.plate_b.released_color])


func test_initial_open_plates() -> void:
	await load_room(PLATES, true, true)
	var door = room.plate_doors[0]
	var origin := Vector2(655, 468)
	var box = get_first_node_in_group("box")
	check(door.barrier.disabled and room.player.has_room_at(origin, false),
		"initial boxes hold both plates and clear the physical doorway")
	box.reset_to(Vector2(460, -16))
	await frames(3)
	check(not room.player.has_room_at(origin, false), "current plate door physically blocks origin")
	add_take(0, origin, 30)
	add_take(1, Vector2(250, 468), 30)
	await press([F])
	check(room.slots[0].used and door.barrier.disabled and echo(0).spawn_position == origin,
		"first F uses projected open plates", [box.position, door.barrier.disabled])

	await place(195)
	var first_echo := echo(0)
	var before := first_echo.replay_index
	await press([TWO, F])
	check(room.slots[1].used and door.barrier.disabled and echo(0) == first_echo
		and first_echo.replay_index > before and box.position.x == 516.0,
		"second F preserves already-open plates and box", [before, first_echo.replay_index, box.position])


func test_hold_and_expiry() -> void:
	for start_during_hold in [true, false]:
		await load_room(PLATES)
		var door = room.plate_doors[0]
		add_take(0, Vector2(596, 468), 1)
		add_take(1, Vector2(260, 468), 2)
		await press([F])
		var first_echo := echo(0)
		get_first_node_in_group("box").reset_to(Vector2(516, -16))
		await frames(3)
		check(first_echo.hold_frames > 0 and door.barrier.disabled,
			"holding Echo plus box keeps plates open", first_echo.hold_frames)
		if start_during_hold:
			var before := first_echo.hold_frames
			await press([TWO, F])
			check(room.slots[1].used and echo(0) == first_echo and first_echo.hold_frames > before
				and door.barrier.disabled, "second F preserves elapsed hold and open plates",
				[before, first_echo.hold_frames])
		var hold_ticks := Engine.physics_ticks_per_second * 3
		while is_instance_valid(first_echo) and first_echo.hold_frames < hold_ticks - 1:
			await frames()
		var hold_progress := first_echo.hold_frames if is_instance_valid(first_echo) else -1
		check(hold_progress == hold_ticks - 1, "Echo still holds on penultimate tick", hold_progress)
		await frames(2)
		check(echo(0) == null and room.slots[0].used and not door.barrier.disabled,
			"three-second expiry releases plate and retains used slot")
		if not start_during_hold:
			room.slots[1].origin = door.global_position + Vector2(0, 59)
			await press([TWO, F])
			check(not room.slots[1].used, "closed live plate door blocks second F")
			room.slots[1].origin = Vector2(260, 468)
			await press([F])
			check(room.slots[1].used and echo(0) == null,
				"second slot can start after first Echo expires")
			await press([ONE, F])
			check(echo(0) == null, "expired first Echo cannot be started again")


func test_blocked_replay() -> void:
	await load_room(TIMED)
	var door = room.timed_doors[0]
	await place(516)
	Input.action_press("move_right")
	await press([Q, "interact"])
	await frames(8)
	Input.action_release("move_right")
	await press([Q])
	var slot := room.slots[0]
	var moving_ticks := slot.inputs.filter(func(input): return input.dir == 1.0).size()
	check(moving_ticks >= 8 and slot.inputs[0].interact and door.timer.is_stopped(),
		"closed door keeps blocked movement and out-of-range E in take", [moving_ticks, slot.inputs.size()])
	await press([F])
	var replay := echo(0)
	await frames(slot.inputs.size() + 2)
	check(replay != null and replay.replay_index == slot.inputs.size()
		and absf(replay.global_position.x - slot.origin.x) < 0.1 and door.timer.is_stopped(),
		"blocked replay consumes first and last input without extending replay or firing E")


func test_opposing_echo_pushes(direction: int) -> void:
	await load_room(PLATES)
	var box := get_first_node_in_group(&"box") as CharacterBody2D
	var box_start := box.global_position.x
	var toward := "move_right" if direction > 0 else "move_left"
	var away := "move_left" if direction > 0 else "move_right"

	await place(box_start - direction * 34.0)
	await press([ONE, Q])
	await frames(10)
	await walk(toward, 95)
	await press([Q])
	await place(box_start + direction * 34.0)
	await press([TWO, Q])
	await frames(10)
	await walk(away, 40)
	await walk(toward, 30)
	await press([Q])

	await press([ONE, F])
	await press([TWO, F])
	var long_echo := echo(0)
	var short_echo := echo(1)
	check(long_echo != null and short_echo != null, "both recorded pushes activate", direction)
	if long_echo == null or short_echo == null:
		return

	# Leave room for the short Echo to retreat when pushing to the left.
	await walk("move_left", 20)
	var opposed_x := box.global_position.x
	var long_remaining := long_echo.replay_frames_left()
	var short_remaining := short_echo.replay_frames_left()
	var box_travel := 0.0
	for tick in 20:
		await frames()
		box_travel = maxf(box_travel, absf(box.global_position.x - opposed_x))
	check(box_travel < 0.01, "box stays still while both Echoes push", [direction, box_travel])
	check(long_echo.replay_frames_left() == long_remaining - 20
		and short_echo.replay_frames_left() == short_remaining - 20,
		"both Echoes replay on schedule while blocked", direction)

	await frames(27)
	var resumed_distance := (box.global_position.x - opposed_x) * direction
	check(resumed_distance > 15.0,
		"box moves in the remaining push direction after the other Echo retreats", [direction, resumed_distance])
	await frames(long_echo.replay_frames_left() + 1)
	check(long_echo.replay_frames_left() == 0 and short_echo.replay_frames_left() == 0
		and long_echo.hold_frames > 0 and short_echo.hold_frames > long_echo.hold_frames,
		"both Echoes finish replay and enter hold in recorded order", direction)


func test_timed_door() -> void:
	await load_room(TIMED)
	var door = room.timed_doors[0]
	var box = get_first_node_in_group("box")
	var initial_box: Vector2 = box.global_position
	await place(330)
	add_take(0, door.global_position + Vector2(0, 59))
	add_take(1, initial_box)
	door.open()
	var before: float = door.timer.time_left
	box.reset_to(Vector2(630, -16))
	await press([F])
	check(not room.executing and not room.slots[0].used and door.barrier.disabled
		and door.timer.time_left < before and door.timer.time_left > before - 0.2,
		"closed projected timed door blocks without touching live timer", door.timer.time_left)
	await press([TWO, F])
	check(not room.executing and not room.slots[1].used and box.position.x == 630,
		"projected box blocks while live box stays moved", box.position)
	room.slots[1].origin = room.player.spawn_position
	await press([F])
	check(not room.executing and not room.slots[1].used, "projected player blocks first F")
	room.slots[1].origin = Vector2(330, 468)
	room.slots[1].inputs[0].interact = true
	await press([F])
	check(room.executing and echo(1) != null and door.timer.is_stopped()
		and not door.barrier.disabled, "valid first F closes door before first replay step")
	await frames()
	check(room.executing and echo(1) != null and door.barrier.disabled and door.timer.time_left > 4.8,
		"first F resets door and first replayed E opens it", door.timer.time_left)
	before = door.timer.time_left
	door.open()
	check(is_equal_approx(door.timer.time_left, before), "press again does not extend timer", before)

	room.slots[0].origin = Vector2(330, 468)
	await press([ONE, F])
	check(not room.slots[0].used and echo(0) == null, "second F respects first Echo collision")
	room.slots[0].origin = box.global_position
	await press([F])
	check(not room.slots[0].used, "second F respects live box collision")
	room.slots[0].origin = Vector2(535, 468)
	before = door.timer.time_left
	await press([F])
	check(room.slots[0].used and door.barrier.disabled and door.timer.time_left < before
		and door.timer.time_left > before - 0.2 and echo(1) != null,
		"second F uses open live door and preserves countdown", [before, door.timer.time_left])
	await frames(31)
	var second_echo := echo(1)
	var hold_progress := second_echo.hold_frames if second_echo != null else -1
	check(hold_progress > 0, "Echo entered three-second hold", hold_progress)
	await frames(Engine.physics_ticks_per_second * 3)
	check(echo(1) == null and echo(0) == null and room.slots[1].used, "expired Echo leaves slot used")
	await frames(Engine.physics_ticks_per_second * 2)
	check(door.timer.is_stopped() and not door.barrier.disabled, "timer expires and collision closes")
	await place(330)
	await press(["interact"])
	check(door.barrier.disabled and door.timer.time_left > 4.8, "closed timed door reopens", door.timer.time_left)


func load_open_door(path: String) -> DOOR:
	var timed := path == TIMED
	await load_room(path, not timed, not timed)
	if timed:
		await place(330)
		await press(["interact"])
		return room.timed_doors[0]
	return room.plate_doors[0]


func release_plate_b() -> void:
	room.get_node("PlateBBox").reset_to(Vector2(190, 468))


func test_door_jam(path: String) -> void:
	var timed := path == TIMED
	var door: DOOR
	var box: CharacterBody2D
	if timed:
		door = await load_open_door(path)
		box = room.get_node("StaticBody2D/ColorRect/Box")
	else:
		await load_room(FIRST_ECHO)
		door = room.plate_doors[0]
		box = room.get_node("PlateBox")
		box.reset_to(Vector2(250, 468))
		await place(350)
	var door_x := door.position.x
	var closed_bottom := door.panel.offset_bottom
	var box_y := box.position.y
	check(not door.panel.visible, "%s opens before the box enters" % door.name)
	box.reset_to(Vector2(door_x, box_y))
	await frames(303 if timed else 1)
	var box_top := door.to_local(box.global_position).y - 16.0
	check(door.panel.visible and absf(door.panel.offset_bottom - box_top) < 0.15 and not paused,
		"%s visibly stops at the box top" % door.name)
	if timed:
		await press(["interact"])
		check(room.timed_doors[0].countdown.text == "Box jammed", "E is ignored while the timed door is jammed")
	await place(door_x - 33.0)
	await walk("move_right", 8)
	check(box.global_position.x > door_x + 5.0 and door.panel.offset_bottom < closed_bottom,
		"%s allows a real push while the rear edge still overlaps" % door.name)
	# Let an Echo finish the push so the player can test E at the button after closure.
	await place(330)
	var replay: Array[Dictionary] = []
	for tick in 30:
		replay.append({"dir": 1.0, "jump": false, "interact": false})
	var pusher := ROOM.CHARACTER_SCENE.instantiate() as EchoCharacter
	pusher.position = box.global_position - Vector2(33, 0)
	pusher.initialize_replay(replay, 1)
	room.add_child(pusher)
	var threshold_end := door_x + (7.0 if timed else 8.0)
	var cleared := false
	for tick in 30:
		await frames()
		if box.global_position.x - 16.0 >= threshold_end:
			cleared = true
			break
	check(cleared and door.panel.visible and is_equal_approx(door.panel.offset_bottom, closed_bottom),
		"%s reaches the floor on the first tick after the rear edge clears" % door.name)
	if timed:
		await frames(2)
		check(room.timed_doors[0].countdown.text == "Closed", "A jammed E is not queued for reopening")
		await press(["interact"])
		check(room.timed_doors[0].countdown.text == "5 s" and room.timed_doors[0].timer.time_left > 4.9
			and not door.panel.visible,
			"A new E after full closure starts the full five seconds")


func test_door_crushes_player(path: String, action: String) -> void:
	var door := await load_open_door(path)
	var door_name := door.name
	await place(door.position.x - 29.0)
	await walk("move_right", 6)
	if path == PLATES:
		release_plate_b()
		await frames()
	else:
		await frames(303)
	var previous_room := room.get_instance_id()
	var result_button: Button
	for button: Button in room.find_children("*", "Button", true, false):
		if button.text == action:
			result_button = button
			break
	check(paused and result_button != null, "%s crushes a straddling player and offers %s" % [door.name, action])
	if result_button == null:
		paused = false
		return
	if action == "Main Menu":
		await press_result_action(&"ui_focus_next")
	check(root.gui_get_focus_owner() == result_button, "%s is reachable by keyboard" % action)
	await press_result_action(&"ui_accept")
	for tick in 15:
		if current_scene != null and current_scene.get_instance_id() != previous_room:
			break
		await frames()
	var expected_path := path if action == "Restart Level" else "res://main_menu.tscn"
	check(not paused and current_scene != null and current_scene.scene_file_path == expected_path
		and current_scene.get_instance_id() != previous_room,
		"%s works after being crushed by %s" % [action, door_name])
	if paused:
		paused = false


func press_result_action(action: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


func test_door_crushes_echo(path: String, holding: bool) -> void:
	var timed := path == TIMED
	await load_room(path, not timed, not timed)
	if timed:
		await place(330)
		await press([Q])
		await press(["interact"])
		await walk("move_right", 62)
		# Keep the recorder safe while storing a wait that the Echo will replay at the door.
		await place(330)
		await frames(80 if holding else 255)
		await press([Q])
	else:
		# The first activation restores both boxes to the plates.
		add_take(0, Vector2(630, 468), 20 if holding else 60)
		for tick in 8:
			room.slots[0].inputs[tick] = {"dir": 1.0, "jump": false, "interact": false}
	await press([F])
	var door: DOOR = room.timed_doors[0] if timed else room.plate_doors[0]
	if timed:
		await place(250)
		await frames(290)
	else:
		await frames(30)
	var actor := echo(0)
	var phase := "holding" if holding else "replaying"
	check(actor != null and not door.panel.visible and absf(actor.position.x - door.position.x) < 8.0
		and (actor.hold_frames > 0) == holding, "%s Echo straddles open %s" % [phase, door.name])
	if timed:
		for tick in 20:
			if door.panel.visible:
				break
			await frames()
	else:
		release_plate_b()
		await frames()
	check(door.panel.visible and (not is_instance_valid(actor) or actor.is_queued_for_deletion()),
		"%s removes the %s Echo on the closing tick" % [door.name, phase])
	await process_frame
	check(echo(0) == null and not paused, "The Echo disappears and the player continues")
	check(status_contains("Already used"), "Crushed Echo's selected slot immediately shows it is used")
	await press([F])
	check(echo(0) == null, "Crushed Echo cannot start again")


func test_support_and_momentum() -> void:
	await load_room(BASE)
	add_take(0, Vector2(300, 468))
	add_take(1, Vector2(245, 468))
	await press([F])
	var first_echo := echo(0)
	await place(300, 436)
	check(room.player.supporter == first_echo, "player can stand on existing Echo",
		[room.player.position, first_echo.position])
	await press([TWO])
	room.player.velocity = Vector2(12, -35)
	var progress := first_echo.replay_index
	var body_position := room.player.global_position
	var echo_position := first_echo.global_position
	room.start_echo()
	check(echo(1) != null and room.player.supporter == first_echo
		and room.player.velocity == Vector2(12, -35) and room.player.global_position == body_position
		and first_echo.global_position == echo_position and first_echo.replay_index == progress,
		"second activation preserves momentum, support and replay cursor at commit",
		[room.player.velocity, room.player.supporter, progress, first_echo.replay_index])


func walk(action: String, ticks: int) -> void:
	Input.action_press(action)
	await frames(ticks)
	Input.action_release(action)


func jump_and_move(action: String, ticks: int) -> void:
	Input.action_press(action)
	await press(["jump"])
	await frames(ticks - 2)
	Input.action_release(action)


func stands_on_head(rider: EchoCharacter, lower: EchoCharacter) -> bool:
	return absf(lower.position.y - rider.position.y - HEAD_HEIGHT) < 1.0


func test_character_side_collision(direction: int, player_moves: bool) -> void:
	await load_room(BASE)
	var player_x := 300.0
	var echo_x := player_x + 60.0 * direction * (1 if player_moves else -1)
	add_take(0, Vector2(echo_x, 468), 120)
	if not player_moves:
		for tick in range(30, 74):
			room.slots[0].inputs[tick].dir = float(direction)
	await press([F])
	await place(player_x)
	var replay := echo(0)
	if replay == null:
		check(false, "Echo starts for side collision")
		return
	var mover := room.player if player_moves else replay
	var blocker := replay if player_moves else room.player
	var direction_action := "move_left" if direction < 0 else "move_right"
	var blocker_start := blocker.position
	if player_moves:
		await walk(direction_action, 40)
	else:
		await frames(74)
	var gap := (blocker.position.x - mover.position.x) * direction
	check(absf(gap - BODY_WIDTH) < 0.3 and blocker.position.distance_to(blocker_start) < 0.3,
		"%s stops against the other character from the %s"
		% ["player" if player_moves else "Echo", "right" if direction < 0 else "left"],
		[gap, mover.position, blocker.position])


func test_echoes_stop_side_by_side() -> void:
	await load_room(BASE)
	add_take(0, Vector2(240, 468), 120)
	add_take(1, Vector2(330, 468), 120)
	for tick in range(20, 64):
		room.slots[1].inputs[tick].dir = -1.0
	await press([ONE, F])
	await press([TWO, F])
	var blocker := echo(0)
	var mover := echo(1)
	if blocker == null or mover == null:
		check(false, "both Echoes start for side collision")
		return
	var blocker_start := blocker.position
	await frames(66)
	var gap := mover.position.x - blocker.position.x
	check(absf(gap - BODY_WIDTH) < 0.3 and blocker.position.distance_to(blocker_start) < 0.3,
		"replaying Echo stops against the side of another Echo", [gap, mover.position, blocker.position])


func test_landing_on_rising_player(jump_delay: int) -> void:
	await load_room(BASE)
	await walk("move_left", 15)
	await press([Q])
	await jump_and_move("move_right", 15)
	await frames(120)
	await press([Q])
	await press([F])
	await frames(jump_delay)
	var bottom := room.player
	var rider := echo(0)
	if rider == null:
		check(false, "recorded Echo appears before landing on the rising player")
		return
	Input.action_press("jump")
	await frames()
	Input.action_release("jump")
	var closest_gap := INF
	for tick in 45:
		closest_gap = minf(closest_gap, bottom.position.y - rider.position.y)
		await frames()
	check(closest_gap >= HEAD_HEIGHT - 0.1 and stands_on_head(rider, bottom),
		"Echo lands on the rising player without overlapping at %d frames" % jump_delay,
		[closest_gap, bottom.position, rider.position])


func test_player_carries_echoes() -> void:
	await load_room(BASE)
	var bottom := room.player
	# Both recordings start on the floor at x=356 and jump to the spawn column.
	await walk("move_left", 15)
	await press([ONE, Q])
	await jump_and_move("move_right", 15)
	await frames(130)
	await walk("move_left", 12)
	await frames(60)
	await press([Q])
	await press([TWO, Q])
	await jump_and_move("move_right", 15)
	await frames(200)
	await press([Q])

	await press([ONE, F])
	await frames(55)
	await press([TWO, F])
	await frames(55)
	var middle := echo(0)
	var top := echo(1)
	check(middle != null and top != null, "both recorded Echoes start with the player below")
	if middle == null or top == null:
		return
	check(stands_on_head(middle, bottom) and stands_on_head(top, middle),
		"both Echoes jump onto the player's stack", [bottom.position, middle.position, top.position])
	var start := bottom.position
	var middle_x := middle.position.x
	var top_x := top.position.x
	await walk("move_left", 9)
	var distance := bottom.position.x - start.x
	check(distance < -12.0 and absf(middle.position.x - middle_x - distance) < 1.0
		and absf(top.position.x - top_x - distance) < 1.0,
		"player walks and both Echoes move with it", [bottom.position, middle.position, top.position])
	await press(["jump"])
	await frames(8)
	check(bottom.position.y < start.y - 20.0 and stands_on_head(middle, bottom)
		and stands_on_head(top, middle),
		"player jumps and lifts both Echoes", [bottom.position, middle.position, top.position])
	await frames(29)
	var before_fall := middle.position
	await frames(12)
	check(absf(middle.position.x - bottom.position.x) > 30.0
		and middle.position.y > before_fall.y + 10.0 and stands_on_head(top, middle),
		"middle Echo falls after walking off the player and the top Echo follows",
		[before_fall, bottom.position, middle.position, top.position])


func test_recorded_relay_jump() -> void:
	await load_room(BASE)
	var top := room.player
	# Record the bottom Echo's walk and jump from x=306.
	await walk("move_left", 30)
	await press([Q])
	await frames(260)
	await walk("move_left", 9)
	await press(["jump"])
	await frames(70)
	await press([Q])

	# Record the middle Echo jumping left from x=356 and jumping again later.
	await walk("move_right", 15)
	await press([TWO, Q])
	await jump_and_move("move_left", 15)
	await frames(270)
	await press(["jump"])
	await frames(70)
	await press([Q])

	await press([ONE, F])
	await press([TWO, F])
	var bottom := echo(0)
	var middle := echo(1)
	check(bottom != null and middle != null, "both recorded Echoes start from the floor")
	if bottom == null or middle == null:
		return
	await walk("move_left", 15)
	await frames(50)
	await jump_and_move("move_left", 15)
	await frames(50)
	check(stands_on_head(middle, bottom) and stands_on_head(top, middle),
		"recorded Echo and player land in order on each other's heads",
		[bottom.position, middle.position, top.position])
	var bottom_x := bottom.position.x
	var middle_x := middle.position.x
	var top_x := top.position.x
	await frames(137)
	var distance := bottom.position.x - bottom_x
	check(distance < -12.0 and absf(middle.position.x - middle_x - distance) < 1.0
		and absf(top.position.x - top_x - distance) < 1.0,
		"bottom Echo walks and carries both riders", [bottom.position, middle.position, top.position])
	await frames(12)
	check(bottom.position.y < 430.0 and stands_on_head(middle, bottom) and stands_on_head(top, middle),
		"bottom Echo lifts both riders while airborne", [bottom.position, middle.position, top.position])
	await frames(12)
	check(bottom.position.y < 430.0 and bottom.position.y - middle.position.y > 48.0
		and stands_on_head(top, middle),
		"supported middle Echo jumps in midair and lifts the player",
		[bottom.position, middle.position, top.position])
	await walk("move_right", 12)
	var before_fall := top.position
	await frames(15)
	check(top.position.y > before_fall.y + 10.0 and absf(top.position.x - before_fall.x) < 1.0,
		"player falls after walking off the airborne Echo", [before_fall, top.position])


func test_restart() -> void:
	for stage in ["preparation", "recording", "one Echo", "two Echoes", "expired"]:
		await load_room(TIMED)
		var old_room := room
		var scene_changes: Array[bool] = []
		var count_change := func(): scene_changes.append(true)
		scene_changed.connect(count_change)
		var initial_box: Vector2 = get_first_node_in_group("box").start_position
		add_take(0, Vector2(240, 468), 1)
		add_take(1, Vector2(330, 468), 1)
		match stage:
			"recording":
				await press([Q])
			"one Echo", "expired":
				await press([F])
				if stage == "expired":
					await frames(Engine.physics_ticks_per_second * 3 + 2)
			"two Echoes":
				await press([F])
				await press([TWO, F])
		room.timed_doors[0].open()
		get_first_node_in_group("box").reset_to(Vector2(650, -16))
		if stage == "two Echoes":
			room.player.die()
		await press([R, Q, F, TWO])
		room = current_scene
		if room == null:
			await scene_changed
			room = current_scene
		await frames(2)
		scene_changed.disconnect(count_change)
		check(scene_changes.size() == 1 and room != old_room and room.slots[0].inputs.is_empty() and room.slots[1].inputs.is_empty()
			and room.selected_slot == 0 and room.recording == null and not room.executing
			and echo(0) == null and echo(1) == null and room.timed_doors[0].timer.is_stopped()
			and absf(room.player.position.x - room.player.spawn_position.x) < 0.1
			and get_first_node_in_group("box").position.distance_to(initial_box) < 1.1,
			"R restores all state from " + stage, [scene_changes.size(), room.player.position, get_first_node_in_group("box").position])


func test_result_screen_retry(use_restart_key: bool) -> void:
	await load_room(BASE)
	add_take(0, Vector2(300, 468))
	await press([F])
	await place(670)
	var retry: Button
	for button: Button in room.find_children("*", "Button", true, false):
		if button.text == "Restart Level":
			retry = button
			break
	check(paused and retry != null and echo(0) != null, "reaching the exit opens the existing result screen")
	if retry == null:
		paused = false
		return
	var scene_changes: Array[bool] = []
	var count_change := func(): scene_changes.append(true)
	scene_changed.connect(count_change)
	var restart_key := InputEventKey.new()
	restart_key.physical_keycode = KEY_R
	if use_restart_key:
		restart_key.pressed = true
		Input.parse_input_event(restart_key)
		Input.flush_buffered_events()
	else:
		retry.pressed.emit()
	await scene_changed
	await frames(3)
	if use_restart_key:
		restart_key.pressed = false
		Input.parse_input_event(restart_key)
		Input.flush_buffered_events()
	scene_changed.disconnect(count_change)
	room = current_scene
	check(scene_changes.size() == 1 and not paused and room != null and echo(0) == null
		and room.slots[0].inputs.is_empty() and not room.executing,
		"result screen restarts once and returns to preparation via " + ("R" if use_restart_key else "Retry"),
		scene_changes.size())
