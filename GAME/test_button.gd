extends Area2D

signal pressed

var can_press := Callable()

@onready var idle_color: Color = $ColorRect.color


# Called by a character who presses E nearby
func press(character: EchoCharacter) -> void:
	if can_press.is_valid() and not can_press.call(character):
		return
	$ColorRect.color = Color.GREEN
	pressed.emit()


func reset() -> void:
	$ColorRect.color = idle_color
