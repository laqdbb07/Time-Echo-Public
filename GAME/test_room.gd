extends Node2D

signal recording_changed(active: bool)
signal echo_spawned(echo: EchoCharacter)
signal mechanisms_reset
signal slot_changed

const CHARACTER_SCENE := preload("res://player.tscn")
const BOX_SCRIPT := preload("res://box.gd")
const BUTTON_SCRIPT := preload("res://test_button.gd")
const DOOR_SCRIPT := preload("res://door_barrier.gd")
const PLATE_DOOR_SCRIPT := preload("res://pressure_plate_door.gd")
const TIMED_DOOR_SCRIPT := preload("res://timed_door.gd")
const ECHO_HUD := preload("res://echo_hud.gd")
const RECORDING_SECONDS := 10
const RECORDING_EFFECTS := preload("res://characters/recording_effects.gd")
const HOLOGRAM := preload("res://characters/hologram.gd")
const LEVEL_AUDIO := preload("res://audio/level_audio.gd")


class Slot:
	var origin: Vector2
	var inputs: Array[Dictionary] = []
	var used := false
	var blocked := false
	var echo: EchoCharacter

	func is_ready() -> bool:
		return not used and not inputs.is_empty()


var slots: Array[Slot] = [Slot.new(), Slot.new()]
var available_slots := 2
var selected_slot := 0
var executing := false
var recording: Slot
var box_positions_at_recording_start: Dictionary[BOX_SCRIPT, Vector2] = {}
var initial_transforms: Dictionary[CollisionShape2D, Transform2D] = {}
var plate_doors: Array[PLATE_DOOR_SCRIPT] = []
var timed_doors: Array[TIMED_DOOR_SCRIPT] = []
var feedback_key := ""
var blocker_key := ""
var slot_feedback: String:
	get:
		if feedback_key.is_empty():
			return ""
		var message := tr(feedback_key)
		return message % tr(blocker_key) if "%s" in message else message

@onready var player: EchoCharacter = $Player
@onready var effects := RECORDING_EFFECTS.new(player)
@onready var test_button: Area2D = get_node_or_null("TestButton")
@onready var echo_status := ECHO_HUD.new()


func _ready() -> void:
	add_child(effects)
	player.physics_step_finished.connect(on_player_physics_step_finished)
	remember_initial_shape(player)
	for box: BOX_SCRIPT in get_tree().get_nodes_in_group("box"):
		remember_initial_shape(box)
	for door: PLATE_DOOR_SCRIPT in get_tree().get_nodes_in_group("pressure_plate_door"):
		plate_doors.append(door)
	for door: TIMED_DOOR_SCRIPT in get_tree().get_nodes_in_group("timed_door"):
		timed_doors.append(door)
	$EchoStatus.add_child(echo_status)
	$EchoStatus.move_child(echo_status, 0)
	if has_node("LevelFlow"):
		if has_node("LevelCamera") and not echo_status.title.is_empty():
			$EchoStatus.add_child(preload("res://level_badge.gd").new())
			if scene_file_path != "res://calibration.tscn":
				$EchoStatus.add_child(preload("res://guidance.gd").new())
		var audio := LEVEL_AUDIO.new()
		audio.name = "LevelAudio"
		add_child(audio)


func remember_initial_shape(body: CharacterBody2D) -> void:
	var shape := body.get_node("CollisionShape2D") as CollisionShape2D
	initial_transforms[shape] = shape.global_transform


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("restart") or player.is_restarting:
		return

	if recording != null:
		if Input.is_action_just_pressed("record_echo"):
			finish_recording(true)
		return

	if Input.is_action_just_pressed("select_echo_2") or Input.is_action_just_pressed("select_echo_1"):
		var next := int(Input.is_action_just_pressed("select_echo_2"))
		if next < available_slots:
			if next != selected_slot:
				selected_slot = next
				slot_changed.emit()
			feedback_key = ""

	if Input.is_action_just_pressed("record_echo"):
		if executing:
			feedback_key = "Recording is locked. Press R to restart."
		elif player.is_on_floor() and player.has_room_at(player.global_position):
			start_recording()
			return
		else:
			feedback_key = "Stand on clear ground to record."
			return

	if Input.is_action_just_pressed("play_echo"):
		start_echo()


func start_recording() -> void:
	recording = Slot.new()
	recording.origin = player.global_position
	recording_changed.emit(true)
	effects.begin(recording.origin)
	for box: BOX_SCRIPT in get_tree().get_nodes_in_group("box"):
		box_positions_at_recording_start[box] = box.position
	feedback_key = ""


func on_player_physics_step_finished(input: Dictionary) -> void:
	if recording == null:
		return
	recording.inputs.append(input)
	if recording.inputs.size() >= RECORDING_SECONDS * Engine.physics_ticks_per_second:
		finish_recording(false)


func finish_recording(before_player_step: bool) -> void:
	effects.rewind()
	player.reset_to(recording.origin, before_player_step)
	for box: BOX_SCRIPT in box_positions_at_recording_start:
		if is_instance_valid(box):
			box.reset_to(box_positions_at_recording_start[box])
	box_positions_at_recording_start.clear()
	reset_mechanisms()
	slots[selected_slot] = recording
	recording = null
	recording_changed.emit(false)


func reset_mechanisms(projected_plates: Dictionary[PLATE_DOOR_SCRIPT, Vector2i] = {}) -> void:
	for interactable in get_tree().get_nodes_in_group(&"interactable"):
		if interactable is BUTTON_SCRIPT:
			interactable.reset()
	for door in timed_doors:
		door.reset()
	for door in plate_doors:
		if projected_plates.has(door):
			door.apply_occupancy(projected_plates[door], false)
		else:
			door.refresh(false)
	mechanisms_reset.emit()


func start_echo() -> void:
	var slot := slots[selected_slot]
	feedback_key = ""
	if not slot.is_ready():
		return

	var projected_plates: Dictionary[PLATE_DOOR_SCRIPT, Vector2i] = {}
	if executing:
		var blocker := live_spawn_blocker(player.make_room_query(slot.origin, []))
		if not blocker.is_empty():
			slot.blocked = true
			blocker_key = blocker
			feedback_key = "Echo blocked by %s. Clear the recording origin and press F again."
			return
	else:
		for door in plate_doors:
			projected_plates[door] = door.project_occupancy(initial_transforms)
		var blocker := reset_spawn_blocker(slot.origin, projected_plates)
		if not blocker.is_empty():
			slot.blocked = true
			blocker_key = blocker
			feedback_key = "Echo blocked after reset by %s. Choose another slot or re-record."
			return
		player.reset_to(player.spawn_position, true)
		for shape: CollisionShape2D in initial_transforms:
			var box := shape.get_parent() as BOX_SCRIPT
			if box != null:
				box.reset()
		reset_mechanisms(projected_plates)
		# The second F checks the live scene, not the projected reset.
		for prepared in slots:
			prepared.blocked = false
		executing = true

	var echo := CHARACTER_SCENE.instantiate() as EchoCharacter
	echo.name = "Echo%d" % (selected_slot + 1)
	echo.position = to_local(slot.origin)
	echo.initialize_replay(slot.inputs, selected_slot + 1)
	add_child(echo)
	echo.add_child(HOLOGRAM.new())
	effects.clear()
	slot.blocked = false
	slot.used = true
	slot.echo = echo
	echo_spawned.emit(echo)


func reset_spawn_blocker(origin: Vector2, projected_plates: Dictionary[PLATE_DOOR_SCRIPT, Vector2i]) -> String:
	# Ignore current positions of everything whose position or enabled state will reset.
	var excluded: Array[RID] = []
	for shape: CollisionShape2D in initial_transforms:
		excluded.append((shape.get_parent() as CollisionObject2D).get_rid())
	for door in timed_doors:
		excluded.append(door.get_rid())
	for door in plate_doors:
		excluded.append(door.get_rid())

	var query := player.make_room_query(origin, excluded)
	for shape: CollisionShape2D in initial_transforms:
		var body := shape.get_parent() as CollisionObject2D
		if not shape.disabled and query.collision_mask & body.collision_layer:
			if query.shape.collide(query.transform, shape.shape, initial_transforms[shape]):
				return spawn_blocker_name(body)
	for door in timed_doors:
		if door.blocks_after_reset(query, initial_transforms):
			return spawn_blocker_name(door)
	for door in plate_doors:
		if not door.is_open_for(projected_plates[door]) and door.blocks_after_reset(query, initial_transforms):
			return spawn_blocker_name(door)
	return live_spawn_blocker(query)


func live_spawn_blocker(query: PhysicsShapeQueryParameters2D) -> String:
	var hits := get_world_2d().direct_space_state.intersect_shape(query, 1)
	if hits.is_empty():
		return ""
	return spawn_blocker_name(hits[0]["collider"])


func spawn_blocker_name(blocker: Object) -> String:
	if blocker == player:
		return "the player"
	if blocker is EchoCharacter:
		return "the cyan Echo" if blocker.echo_slot == 1 else "the violet Echo"
	if blocker is BOX_SCRIPT:
		return "a box"
	if blocker is DOOR_SCRIPT:
		return "a door"
	return "solid scenery"
