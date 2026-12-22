extends Camera2D
## Share the same physical world in every view. The bottom of room is the floor.
const MONITORS := preload("res://echo_monitors.gd")
const CLOSE := 2.0
# The 114 px HUD sits below the conduits, including the junction under each plate pair.
const FLOOR_MARGIN := 194.0
const HEADROOM := 248.0

@export var room: Rect2
@onready var level: Node2D = get_parent()
@onready var player: EchoCharacter = $"../Player"
@onready var hud: CanvasLayer = $"../EchoStatus"
@onready var exit: Area2D = $"../Exit"

var wide := false
var overview := false
var focus: Vector2
var monitors: MONITORS
var world_labels: Dictionary[Label, Vector2] = {}


func _ready() -> void:
	# Wait until the room and its HUD have finished binding their children.
	level.ready.connect(setup, CONNECT_ONE_SHOT)


func setup() -> void:
	for control: Label in level.find_children("*", "Label", true, false):
		if control.get_canvas() == get_canvas():
			# Keep room text out of close-up feeds, especially the box letter under a rider.
			control.visibility_layer = 2
			world_labels[control] = control.position
	monitors = MONITORS.new()
	hud.add_child(monitors)
	get_viewport().size_changed.connect(frame_view)
	frame_view()


func toggle_view() -> void:
	wide = not wide
	frame_view()


func set_overview(value: bool) -> void:
	overview = value
	for key in ["Hint", "Guidance"]:
		var hint := hud.get_node_or_null(key) as Control
		if hint:
			hint.visible = not value
	frame_view()


func frame_view() -> void:
	var screen := get_viewport_rect().size
	var full := wide or overview
	if full:
		var fit := minf(1.0, minf(screen.x / room.size.x, (screen.y - floor_margin()) / room.size.y))
		zoom = Vector2.ONE * fit
		position = Vector2(room.get_center().x, room.end.y - (screen.y * 0.5 - floor_margin()) / fit)
	else:
		zoom = Vector2.ONE * CLOSE
		focus = target(screen)
		position = focus.round()
	force_update_scroll()
	for label in world_labels:
		# Keep room lettering readable without magnifying it over the action.
		var font_scale := 0.75 if full and zoom.x < 0.7 else 1.0
		label.scale = Vector2.ONE * font_scale / zoom.x
		label.pivot_offset_ratio.x = 0.5
		label.position = world_labels[label]
		if not full and label.get_parent() == exit:
			label.position = Vector2(-label.size.x * 0.5, -8)
	for slot in level.slots:
		if is_instance_valid(slot.echo):
			slot.echo.rescuer.check_stack()
			slot.echo.get_node("Hologram").queue_redraw()
	get_tree().call_group(&"door_circuit", &"set_view", zoom.x)
	level.echo_status.set_view(wide, overview)
	update_monitors()


func floor_margin() -> float:
	return 150.0 if level.plate_doors.is_empty() else FLOOR_MARGIN


func target(screen: Vector2) -> Vector2:
	var half := screen * 0.5 / zoom
	var x := room.get_center().x
	if room.size.x > half.x * 2:
		x = clampf(player.global_position.x, room.position.x + half.x, room.end.x - half.x)
	# Keep the floor still through ordinary jumps. Only lift for higher platforms.
	var floor_center := room.end.y - half.y + floor_margin() / zoom.y
	var head_center := player.global_position.y + half.y - HEADROOM / zoom.y
	return Vector2(x, minf(floor_center, head_center))


func _process(delta: float) -> void:
	if not is_instance_valid(monitors):
		return
	if not wide and not overview:
		var goal := target(get_viewport_rect().size)
		# Teleports must be legible on the same frame as Q and first F.
		if player.displacement_frame < 0 or focus.distance_to(goal) > 160:
			focus = goal
		else:
			focus = focus.lerp(goal, 1.0 - exp(-14.0 * delta))
		position = focus.round()
		force_update_scroll()
		update_monitors()


func update_monitors() -> void:
	monitors.update_views(level.slots, get_viewport().canvas_transform, get_viewport_rect().size,
		wide or overview)
