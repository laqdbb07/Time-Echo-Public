extends "res://pressure_plate_door.gd"
## 供電只允許按鈕動作。失壓或重置後必須重新按下。

var last_actor: EchoCharacter
var activated := false
@onready var button := $"../TestButton"


func _ready() -> void:
	super._ready()
	button.can_press = can_activate
	button.pressed.connect(activate)
	refresh(false)


func can_activate(actor: EchoCharacter) -> bool:
	# 互動在移動後、門的物理更新前發生，不能讀上一幀的板位。
	refresh()
	if not plate_a.powered or not plate_b.powered:
		return false
	last_actor = actor
	return true


func activate() -> void:
	activated = true
	open_barrier()


func is_open_for(pressed: Vector2i) -> bool:
	return activated and pressed == Vector2i.ONE


func apply_occupancy(pressed: Vector2i, live_update := true) -> void:
	if not live_update or pressed != Vector2i.ONE:
		activated = false
		last_actor = null
		button.reset()
	super.apply_occupancy(pressed, live_update)
