extends Node2D
## Pixel art in room coordinates. Badges keep an integral glyph scale at both camera sizes.
const WIRE := preload("res://mechanisms/conduit.gd")
const CODES := preload("res://mechanisms/codes.png")
const SHUTTER := preload("res://mechanisms/shutter.png")
const DARK := Color("#06121e")
const STEEL := Color("#405d70")
const WHITE := Color("#dcf5ff")

var unit := 1
var pixel := 1
var light := WIRE.AMBER
var core := WIRE.CORE
var markings := Node2D.new()


func bloom(center: Vector2, radius: Vector2, tint: Color, strength: float) -> void:
	draw_texture_rect(WIRE.BLOOM, Rect2(center - radius, radius * 2), false, Color(tint, strength))


func badge(center: Vector2, code: String, lit: bool) -> void:
	var size := Vector2(6 * code.length() - 1, 7) * pixel
	var origin := (center - size * 0.5).round()
	var face := Rect2(origin, size).grow(2 * pixel)
	markings.draw_rect(face.grow(2 * unit), DARK)
	markings.draw_rect(face.grow(unit), Color("#98602a") if lit else STEEL)
	markings.draw_rect(face, light if lit else Color("#122b3b"))
	for letter in code:
		var region := Rect2("ABCE12+T".find(letter) * 6, 0, 5, 7)
		markings.draw_texture_rect_region(CODES, Rect2(origin, region.size * pixel), region, DARK if lit else WHITE)
		origin.x += 6 * pixel


func terminal(at: Vector2, on: bool) -> void:
	var connector := Rect2(at - Vector2.ONE * 4 * unit, Vector2.ONE * 8 * unit)
	draw_rect(connector.grow(3 * unit), DARK)
	draw_rect(connector.grow(unit), STEEL)
	draw_rect(connector, core if on else WIRE.IDLE)
	if on:
		bloom(at, Vector2(18, 18) * unit, light, 0.4)


func plate(at: Vector2, width: float, on: bool) -> void:
	var stroke := 2 if on else 5
	var rail := Rect2(at.x - width / 2, at.y - 2, width, 5)
	draw_rect(rail, DARK)
	draw_rect(rail.grow(-1), STEEL)
	var cap := Rect2(rail.position.x + 3, at.y - stroke, width - 6, stroke)
	draw_rect(cap.grow(1), DARK)
	draw_rect(cap, WIRE.AMBER if on else WIRE.IDLE)
	draw_rect(Rect2(cap.position, Vector2(cap.size.x, 1)), WIRE.CORE if on else WHITE)
	if on:
		bloom(at, Vector2(width, 14), WIRE.AMBER, 0.48)


func switch(at: Vector2, on: bool) -> void:
	var size := 10 * unit
	var bezel := Rect2(at - Vector2.ONE * size, Vector2.ONE * 2 * size)
	draw_rect(bezel.grow(3 * unit), DARK)
	draw_rect(bezel.grow(unit), light if on else Color("#9fbac7"))
	draw_rect(bezel.grow(-unit), DARK)
	draw_rect(bezel.grow(-4 * unit), core if on else Color("#5a7688"))
	draw_rect(Rect2(at.x - 6 * unit, at.y - 6 * unit, 12 * unit, unit), WHITE)
	for x in [-9, 8]:
		for y in [-9, 8]:
			draw_rect(Rect2(at + Vector2(x, y) * unit, Vector2.ONE * unit), DARK)
	if on:
		bloom(at, Vector2(31, 31) * unit, light, 0.56)


func shutter(rect: Rect2, jammed: bool) -> void:
	var y := rect.position.y
	while y < rect.end.y:
		var size := Vector2(rect.size.x, minf(32, rect.end.y - y))
		draw_texture_rect_region(SHUTTER, Rect2(Vector2(rect.position.x, y), size), Rect2(Vector2.ZERO, size))
		y += size.y
	var bottom := rect.end.y
	draw_rect(Rect2(rect.position.x, bottom - 7, rect.size.x, 7), DARK)
	for x in range(int(rect.position.x) + 1, int(rect.end.x) - 3, 5):
		draw_line(Vector2(x, bottom - 2), Vector2(x + 3, bottom - 5),
			Color("#ffcf76") if jammed else Color("#c49852"), 2)
	if jammed:
		draw_rect(Rect2(rect.position.x, bottom - 1, rect.size.x, 1), Color("#ffdd93"))


func gate(top: Vector2, bottom: Vector2, on: bool) -> void:
	var rail := Rect2(top.x - 6, top.y, 12, bottom.y - top.y)
	draw_rect(rail, Color(DARK, 0.52))
	for y in range(int(top.y), int(bottom.y) - 4, 10):
		draw_rect(Rect2(top.x - 1, y, 2, 5), Color("#91afbf60"))
	var housing := Rect2(top.x - 21 * unit, top.y - 6 * unit, 42 * unit, 21 * unit)
	draw_rect(housing, DARK)
	draw_rect(housing.grow(-3 * unit), STEEL)
	draw_rect(Rect2(housing.position + Vector2(3, 3) * unit, Vector2(36, 1) * unit), WIRE.IDLE)
	for x in [-19, 17]:
		draw_rect(Rect2(top.x + x * unit, top.y + 4 * unit, 2 * unit, 3 * unit), WIRE.IDLE)
	var lens := top + Vector2(0, 6 * unit)
	draw_rect(Rect2(lens.x - 16 * unit, lens.y - 4 * unit, 32 * unit, 8 * unit), DARK)
	draw_rect(Rect2(lens.x - 14 * unit, lens.y - 2 * unit, 28 * unit, 3 * unit),
		core if on else WIRE.IDLE)
	if on:
		bloom(rail.get_center(), Vector2(48 * unit, rail.size.y * 0.8), light, 0.12)
		bloom(lens, Vector2(36, 22) * unit, light, 0.53)
		bloom(bottom, Vector2(39, 12) * unit, light, 0.44)
		draw_rect(Rect2(bottom.x - 10, bottom.y - 1, 20, 2), core)
