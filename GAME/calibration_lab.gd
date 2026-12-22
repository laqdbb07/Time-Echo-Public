extends "res://mechanisms/lab.gd"
## 校準室共用正式關卡的地板與箱子，額外光源只畫在機關背後。

const CYAN := Color("#62e5ff")
const GOLD := Color("#ffc16a")


func _draw() -> void:
	super._draw()
	# 燈光留在玻璃內側，機關上的亮色仍表示實際通電。
	for lamp in [Vector2(366, 304), Vector2(846, 293)]:
		ceiling_lamp(lamp)


func ceiling_lamp(at: Vector2) -> void:
	var floor_at := Vector2(at.x - 53, floor_y)
	for ray in [Vector4(-37, 36, -79, 77), Vector4(-24, 12, -42, 25),
			Vector4(-12, -8, -19, -10), Vector4(18, 23, 41, 49)]:
		var beam := PackedVector2Array([at + Vector2(ray.x, 0), at + Vector2(ray.y, 0),
			floor_at + Vector2(ray.w, 0), floor_at + Vector2(ray.z, 0)])
		draw_polygon(beam, PackedColorArray([Color(CYAN, 0.1), Color(CYAN, 0.1),
			Color(CYAN, 0), Color(CYAN, 0)]))
	draw_texture_rect(BLOOM, Rect2(at - Vector2(104, 45), Vector2(208, 123)), false, Color(CYAN, 0.35))
	for side in [-1, 1]:
		draw_rect(Rect2(at.x + 33 * side - 2, at.y - 42, 5, 39), SHADOW)
		draw_rect(Rect2(at.x + 33 * side, at.y - 42, 1, 39), STEEL)
	draw_set_transform(at, 0, Vector2(1, 0.22))
	draw_circle(Vector2(0, -25), 49, SHADOW)
	draw_circle(Vector2.ZERO, 48, Color("#183244"))
	draw_arc(Vector2.ZERO, 46, 0, TAU, 48, EDGE, 1)
	draw_circle(Vector2.ZERO, 39, SHADOW)
	for i in 12:
		var start := TAU * i / 12
		draw_arc(Vector2.ZERO, 33, start, start + 0.44, 6, CYAN, 5)
	draw_circle(Vector2.ZERO, 24, Color("#cefaff"))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(BLOOM, Rect2(at - Vector2(65, 18), Vector2(130, 36)), false, Color(CYAN, 0.7))


func draw_exit() -> void:
	var entry: Rect2 = room.get_node("Exit/Marker").get_global_rect()
	var top := entry.position.y
	draw_rect(entry.grow(7), SHADOW)
	draw_rect(entry.grow(5), STEEL)
	draw_rect(entry.grow(3), Color("#302b30"))
	draw_rect(entry, Color("#754f33"))
	draw_rect(entry.grow(-2), Color("#563f35"))
	for x in [entry.position.x, entry.end.x - 2]:
		draw_rect(Rect2(x, top, 2, entry.size.y), GOLD)
		draw_rect(Rect2(x - 1, top + 13, 4, 13), Color("#fff3cb"))
		draw_texture_rect(BLOOM, Rect2(x - 15, top - 9, 32, 82), false, Color(GOLD, 0.68))
	draw_rect(Rect2(entry.position, Vector2(entry.size.x, 2)), GOLD)
	draw_rect(Rect2(entry.position.x - 5, entry.end.y - 1, entry.size.x + 10, 2), Color("#fff3cb"))
	draw_texture_rect(BLOOM, entry.grow(17), false, Color(GOLD, 0.32))
	draw_texture_rect(BLOOM, Rect2(entry.position.x - 39, entry.end.y - 4, 112, 10), false, GOLD)
