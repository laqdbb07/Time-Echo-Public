extends Control
## A second view of the world canvas only. No actors, input or clocks are duplicated.
const UI := preload("res://lab_ui.gd")
const COLORS := [Color("#62f1e0"), Color("#c592ff")]
const SIZE := Vector2(196, 144)
const PAIR_SIZE := Vector2(300, 184)
const SCALE := 2.0
# Near-view switch bezel plus the engraved two-character code on its left.
const SWITCH_BOUNDS := Rect2(-34, -13, 47, 26)

var panels: Array[Panel] = []
var views: Array[SubViewport] = []
var switches: Array[Area2D] = []


func _ready() -> void:
	name = "EchoMonitors"
	mouse_filter = MOUSE_FILTER_IGNORE
	switches.assign(get_tree().get_nodes_in_group(&"interactable"))


func add_view() -> void:
	var view := SubViewport.new()
	view.disable_3d = true
	view.gui_disable_input = true
	view.transparent_bg = true
	view.canvas_cull_mask = 1
	view.world_2d = get_viewport().world_2d
	add_child(view)
	views.append(view)
	var frame := Panel.new()
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", UI.surface(UI.INK, UI.LINE))
	add_child(frame)
	panels.append(frame)
	var image := TextureRect.new()
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.texture_filter = TEXTURE_FILTER_NEAREST
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture = view.get_texture()
	frame.add_child(image)
	image.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	image.offset_left = 2
	image.offset_right = -2
	image.offset_top = 2
	image.offset_bottom = -2


func update_views(slots: Array, canvas: Transform2D, screen: Vector2, disabled: bool) -> void:
	var remote: Array[int] = []
	if not disabled:
		# Allow for the hold lights above the head and the HUD below the floor.
		var safe := Rect2(44, 116, screen.x - 88, screen.y - 265)
		for i in slots.size():
			if is_instance_valid(slots[i].echo) and not slots[i].echo.is_queued_for_deletion():
				var point: Vector2 = canvas * slots[i].echo.global_position
				if not safe.has_point(point) or (point.y < 210 and point.x > screen.x - 470):
					remote.append(i)
	var used := 0
	var right := feed_edge(screen) if not remote.is_empty() else 0.0
	if remote.size() == 2:
		var a: Vector2 = slots[0].echo.global_position
		var b: Vector2 = slots[1].echo.global_position
		if absf(a.x - b.x) <= 98 and absf(a.y - b.y) <= 36:
			show_view(0, right, (a + b) / 2, PAIR_SIZE, UI.LINE)
			used = 1
			remote.clear()
	# Fill from the right edge, keeping cyan on the left as in the timeline.
	remote.reverse()
	for i in remote:
		show_view(used, right, slots[i].echo.global_position, SIZE, COLORS[i])
		used += 1
		right -= SIZE.x + 14
	for i in range(used, panels.size()):
		panels[i].hide()
		views[i].render_target_update_mode = SubViewport.UPDATE_DISABLED


func feed_edge(screen: Vector2) -> float:
	# Reserve a pair of panels so a second activation won't move the first feed over a switch.
	var group_width := 2 * (SIZE.x + 4) + 10
	var right := screen.x - 20
	var zone := Rect2(right - group_width, 16, group_width, PAIR_SIZE.y + 4)
	for button in switches:
		var bounds := button.get_global_transform_with_canvas() * SWITCH_BOUNDS
		if zone.intersects(bounds):
			return 20 + group_width
	return right


func show_view(index: int, right: float, center: Vector2, area: Vector2, tint: Color) -> void:
	if index == panels.size():
		add_view()
	var frame := panels[index]
	var view := views[index]
	frame.position = Vector2(right - area.x - 4, 16)
	frame.size = area + Vector2(4, 4)
	var style := frame.get_theme_stylebox("panel") as StyleBoxFlat
	style.border_color = tint
	frame.show()
	view.size = Vector2i(area)
	view.canvas_transform = Transform2D(0.0, Vector2.ONE * SCALE, 0.0,
		(area * 0.5 - (center - Vector2(0, 10)) * SCALE).round())
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
