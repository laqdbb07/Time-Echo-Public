extends Area2D

signal level_completed

var can_complete := Callable()


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body is EchoCharacter and body.is_player_controlled:
		if not can_complete.is_valid() or can_complete.call():
			level_completed.emit()
