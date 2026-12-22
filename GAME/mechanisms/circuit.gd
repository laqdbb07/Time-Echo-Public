extends "res://mechanisms/hardware.gd"
## Mounted under its own door. All vertices use level coordinates.
const BARRIER := preload("res://door_barrier.gd")
const TIMED := preload("res://timed_door.gd")
const PAIR := preload("res://pressure_plate_door.gd")
const PLATE := preload("res://pressure_plate.gd")

@export var button: Area2D
@export var starter: PLATE
@export var overhead_y: float
@export var lead_offset := 0.0
@export var code: String

@onready var door: BARRIER = get_parent()
@onready var pair := door as PAIR
@onready var timed := door as TIMED

var inputs: Array[PLATE] = []
var branches: Array[WIRE] = []
var output := WIRE.new()
var junction: Vector2
var top: Vector2
var base: Vector2
var full := false
var last_state := -1
var needs_starter := false


func _ready() -> void:
	# The live Echo feeds render hardware, but omit world text and timer backplates.
	markings.visibility_layer = 2
	markings.draw.connect(draw_markings)
	add_child(markings)
	door.ready.connect(setup, CONNECT_ONE_SHOT)


func setup() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	process_physics_priority = 110
	z_index = -1
	position = -door.position
	top = door.position + Vector2(0, door.threshold.position.y)
	base = door.position + Vector2(0, door.threshold.end.y)
	door.panel.self_modulate = Color.TRANSPARENT
	door.get_node("Lintel").hide()
	if door.has_node("DoorLabel"):
		door.get_node("DoorLabel").hide()
	if pair:
		inputs.assign([pair.plate_a, pair.plate_b])
		code = plate_code(pair.plate_a) + "+" + plate_code(pair.plate_b)
	else:
		button.get_node("ColorRect").hide()
		if starter:
			inputs.append(starter)
	for board in inputs:
		branches.append(WIRE.new())
		board.indicator.hide()
		board.get_node("Label").hide()
	add_to_group(&"door_circuit")
	set_view(2.0)


func plate_code(board: PLATE) -> String:
	return board.get_node("Label").text


func set_view(zoom: float) -> void:
	full = zoom <= 1.0
	unit = 2 if zoom < 0.7 else 1
	pixel = 2 * unit if full else 1
	if inputs.is_empty():
		lay_overhead()
	else:
		lay_floor()
	if timed:
		timed.countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		timed.countdown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		timed.countdown.size = Vector2(128, 28)
		timed.countdown.pivot_offset_ratio = Vector2(0.5, 0.5)
		timed.countdown.position = clock_center() - door.position - timed.countdown.size * 0.5
	refresh(0.0)
	queue_redraw()
	markings.queue_redraw()


func lay_overhead() -> void:
	var start := button.position
	var bend := Vector2(start.x - lead_offset, overhead_y)
	var route := PackedVector2Array([start])
	if bend.x != start.x:
		route.append(start - Vector2.ONE * lead_offset)
	route.append_array([bend + Vector2(0, 32), bend + Vector2(32, 0),
		Vector2(top.x - 32, overhead_y), Vector2(top.x, overhead_y + 32), top])
	output.lay(route)


func lay_floor() -> void:
	var y := base.y + 32 * unit
	var corner := 16 * unit
	junction = Vector2(inputs[-1].position.x + corner, y)
	for i in inputs.size():
		var p := inputs[i].position
		var line := PackedVector2Array([p, Vector2(p.x, y - corner), Vector2(p.x + corner, y)])
		if line[-1] != junction:
			line.append(junction)
		branches[i].lay(line)
	var route := PackedVector2Array([junction, Vector2(base.x - 12 * unit, y),
		Vector2(base.x, y - 12 * unit), base])
	if starter:
		var start := button.position
		route = PackedVector2Array([start, Vector2(start.x, y - 12),
			Vector2(start.x + 12, y)]) + route
	output.lay(route)


func clock_center() -> Vector2:
	return top + Vector2(0, 34 * unit) if full else base - Vector2(0, 83)


func _physics_process(delta: float) -> void:
	refresh(delta)


func _notification(what: int) -> void:
	# Crushing the player pauses the tree inside close_barrier(), before it sets the panel.
	if what == NOTIFICATION_PAUSED and is_node_ready():
		refresh.call_deferred(0.0)


func refresh(delta: float) -> void:
	var opened := door.state == BARRIER.State.OPEN
	var changed := output.update(opened, delta)
	for i in branches.size():
		if branches[i].update(inputs[i].powered, delta):
			changed = true
	if starter:
		var armed := not timed.opened_since_reset
		changed = changed or needs_starter != armed
		needs_starter = armed
	var moving := (timed and opened) or door.state == BARRIER.State.JAMMED
	if not changed and last_state == door.state and not moving:
		return
	last_state = door.state
	if timed:
		timed.countdown.visible = door.state != BARRIER.State.CLOSED
		var tint := Color("#ffb0a2") if timed.is_warning() else WIRE.CORE
		if timed.countdown.get_theme_color("font_color") != tint:
			timed.countdown.add_theme_color_override("font_color", tint)
	light = WIRE.RED if timed and timed.is_warning() else WIRE.AMBER
	queue_redraw()
	markings.queue_redraw()


func _draw() -> void:
	if output.points.is_empty():
		return
	var warning := timed != null and timed.is_warning()
	var flash := warning and timed.warning_flash()
	core = (Color("#ffe6dd") if flash else Color("#ff7066")) if warning else WIRE.CORE
	var on := door.state == BARRIER.State.OPEN
	for i in branches.size():
		branches[i].paint(self, unit, false, false)
	output.paint(self, unit, warning, flash)
	if not branches.is_empty():
		terminal(junction, on)
	for board in inputs:
		plate(board.position, board.footprint.shape.size.x, board.powered)
	if button:
		switch(button.position, on)
	if door.panel.visible:
		shutter(Rect2(door.position + door.panel.position, door.panel.size), door.state == BARRIER.State.JAMMED)
	gate(top, base, on)
	if flash:
		bloom(base, Vector2(56, 27) * unit, WIRE.RED, 0.85)


func draw_markings() -> void:
	var on := door.state == BARRIER.State.OPEN
	for board in inputs:
		badge(board.position + Vector2(0, 13 * unit), plate_code(board), board.powered)
	if button:
		var offset := 15 * unit + (3 * code.length() + 2) * pixel
		badge(button.position - Vector2(offset, 0), code, on)
	var label := code
	if needs_starter:
		label = plate_code(starter) + "+" + code
	badge(top - Vector2(0, 18 * unit) if full else base - Vector2(0, 104), label, on)
	if timed and timed.countdown.visible:
		var center := clock_center()
		var display := Vector2(56 if on else 144, 30) * timed.countdown.scale
		var panel := Rect2(center - display * 0.5, display)
		markings.draw_rect(panel, DARK)
		if on:
			var width := (display.x - 4) * timed.timer.time_left / timed.timer.wait_time
			markings.draw_rect(Rect2(panel.position.x + 2, panel.end.y - 2 * unit, width, 2 * unit), light)
