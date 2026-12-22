extends "res://door_barrier.gd"

const PLATE_SCRIPT := preload("res://pressure_plate.gd")

@export var plate_a: PLATE_SCRIPT
@export var plate_b: PLATE_SCRIPT

var qualify_contacts := Callable()

func _physics_process(_delta: float) -> void:
	refresh()


func refresh(live_update := true) -> void:
	# Use node transforms after movement or teleport, even before the broadphase syncs.
	var transforms: Dictionary[CollisionShape2D, Transform2D] = {}
	for group in [&"box", &"character"]:
		for node in get_tree().get_nodes_in_group(group):
			if node is CharacterBody2D and not node.is_queued_for_deletion():
				var shape := node.get_node("CollisionShape2D") as CollisionShape2D
				transforms[shape] = shape.global_transform
	apply_occupancy(project_occupancy(transforms), live_update)


func project_occupancy(transforms: Dictionary[CollisionShape2D, Transform2D]) -> Vector2i:
	var pressed := Vector2i(int(plate_a.is_pressed_at(transforms)), int(plate_b.is_pressed_at(transforms)))
	if qualify_contacts.is_valid():
		return qualify_contacts.call(pressed)
	return pressed


func is_open_for(pressed: Vector2i) -> bool:
	return pressed == Vector2i.ONE


func apply_occupancy(pressed: Vector2i, live_update := true) -> void:
	# 重置時只重建接觸狀態，不夾人也不發出動作訊號。
	plate_a.show_pressed(bool(pressed.x), live_update)
	plate_b.show_pressed(bool(pressed.y), live_update)
	if is_open_for(pressed):
		if state != State.OPEN:
			open_barrier(live_update)
	else:
		close_barrier(live_update)
