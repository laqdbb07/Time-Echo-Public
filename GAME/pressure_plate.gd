extends Area2D

signal power_changed(active: bool)

const PRESSED_COLOR := Color(0.31, 0.92, 0.63)

var powered := false

@onready var footprint: CollisionShape2D = $CollisionShape2D
@onready var indicator: ColorRect = $Indicator
@onready var released_color: Color = indicator.color


func is_pressed_at(transforms: Dictionary[CollisionShape2D, Transform2D]) -> bool:
	for shape: CollisionShape2D in transforms:
		if is_pressed_by(shape, transforms[shape]):
			return true
	return false


func is_pressed_by(shape: CollisionShape2D, shape_transform: Transform2D) -> bool:
	var body := shape.get_parent() as CollisionObject2D
	return (bool(collision_mask & body.collision_layer) and not shape.disabled
		and footprint.shape.collide(footprint.global_transform, shape.shape, shape_transform))


func show_pressed(pressed: bool, notify := true) -> void:
	var changed := powered != pressed
	powered = pressed
	indicator.color = PRESSED_COLOR if pressed else released_color
	if changed and notify:
		power_changed.emit(powered)
