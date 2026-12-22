extends Area2D

func _ready() -> void:
	body_entered.connect(_on_body_entered)

# Temporary test: kill any character that walks in
func _on_body_entered(body: Node2D) -> void:
	if body.has_method("die"):
		body.die()
