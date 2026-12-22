extends StaticBody2D
## The shared threshold, crushing and box jamming rules for the two doors.

enum State { CLOSED, OPEN, JAMMED }

signal moved(previous: State, current: State)

# Keep the collision margin clear when the drawn panel rests on the box.
const JAM_CLEARANCE := 0.2

var state := State.CLOSED
var threshold: Rect2

@onready var barrier: CollisionShape2D = $CollisionShape2D
@onready var panel: ColorRect = $Panel


func _ready() -> void:
	var closed_shape := barrier.shape as RectangleShape2D
	threshold = barrier.transform * closed_shape.get_rect()
	barrier.shape = closed_shape.duplicate()


func blocks_after_reset(
	query: PhysicsShapeQueryParameters2D, initial_transforms: Dictionary[CollisionShape2D, Transform2D]
) -> bool:
	if not (query.collision_mask & collision_layer):
		return false
	var blocking_panel := blocking_panel_for(closing_panel(initial_transforms))
	if not blocking_panel.has_area():
		return false
	var shape := RectangleShape2D.new()
	shape.size = blocking_panel.size
	return query.shape.collide(
		query.transform, shape, global_transform * Transform2D(0.0, blocking_panel.get_center())
	)


func open_barrier(notify := true) -> void:
	var previous := state
	state = State.OPEN
	barrier.disabled = true
	panel.hide()
	if notify and previous != state:
		moved.emit(previous, state)


func close_barrier(crush := true) -> void:
	if crush and state == State.CLOSED:
		return

	var panel_bounds := closing_panel()
	var next_state := State.CLOSED if panel_bounds.end.y == threshold.end.y else State.JAMMED
	var blocking_panel := blocking_panel_for(panel_bounds)
	var shape := barrier.shape as RectangleShape2D
	var height := maxf(blocking_panel.size.y, 0.01)
	if crush and blocking_panel.has_area() and (state == State.OPEN or height > shape.size.y):
		for character in get_tree().get_nodes_in_group(&"character"):
			if character is EchoCharacter and not character.is_queued_for_deletion():
				if blocking_panel.intersects(bounds_in_door(character)):
					character.crush()

	var previous := state
	state = next_state
	if not is_equal_approx(shape.size.y, height):
		shape.size.y = height
		barrier.position.y = threshold.position.y + height / 2.0
		barrier.force_update_transform()
	panel.offset_bottom = panel_bounds.end.y
	barrier.disabled = not blocking_panel.has_area()
	panel.visible = panel_bounds.has_area()
	if crush and previous != state:
		moved.emit(previous, state)


func closing_panel(box_transforms: Dictionary[CollisionShape2D, Transform2D] = {}) -> Rect2:
	var panel_bounds := threshold
	for box in get_tree().get_nodes_in_group(&"box"):
		var shape := box.get_node("CollisionShape2D") as CollisionShape2D
		var shape_transform: Transform2D = box_transforms.get(shape, shape.global_transform)
		var box_bounds := shape_bounds_in_door(shape, shape_transform)
		if threshold.intersects(box_bounds):
			panel_bounds.end.y = clampf(box_bounds.position.y, threshold.position.y, panel_bounds.end.y)
	return panel_bounds


func blocking_panel_for(panel_bounds: Rect2) -> Rect2:
	if panel_bounds.end.y < threshold.end.y:
		panel_bounds.size.y = maxf(panel_bounds.size.y - JAM_CLEARANCE, 0.0)
	return panel_bounds


func bounds_in_door(body: Node2D) -> Rect2:
	var collider := body.get_node("CollisionShape2D") as CollisionShape2D
	return shape_bounds_in_door(collider, collider.global_transform)


func shape_bounds_in_door(collider: CollisionShape2D, shape_transform: Transform2D) -> Rect2:
	var rectangle := collider.shape as RectangleShape2D
	var local_transform := global_transform.affine_inverse() * shape_transform
	return local_transform * rectangle.get_rect()
