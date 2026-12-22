extends "res://mechanisms/circuit.gd"


func setup() -> void:
	super.setup()
	code = "A+B+E"


func _draw() -> void:
	super._draw()
	var at := pair.plate_b.position - Vector2(0, 57)
	var powered := pair.plate_a.powered and pair.plate_b.powered
	var active := door.state == BARRIER.State.OPEN
	var tint := Color("#65ffb0") if active else WIRE.AMBER
	draw_rect(Rect2(at.x - 2, at.y, 4, 56), DARK)
	draw_rect(Rect2(at.x - 1, at.y, 2, 56), tint if powered else STEEL)
	var previous := light
	light = tint
	core = tint
	switch(at, powered)
	light = previous


func draw_markings() -> void:
	super.draw_markings()
	badge(pair.plate_b.position - Vector2(26 * unit, 57), "E", pair.plate_b.powered and pair.plate_a.powered)
