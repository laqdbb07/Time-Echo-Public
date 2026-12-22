extends Node2D
## Repeated wall and floor panels behind the real collision surfaces.
const GALLERY := preload("res://mechanisms/gallery.png")
const DUCTS := preload("res://mechanisms/ducts.png")
const DECK := preload("res://mechanisms/deck.png")
const BLOOM := preload("res://mechanisms/bloom.png")
const SMALL := preload("res://mechanisms/crate_32.png")
const LARGE := preload("res://mechanisms/crate_64.png")
const SHADOW := Color("#06111e")
const STEEL := Color("#354f60")
const EDGE := Color("#a6c6d1")
const ICE := Color("#73e4dd")
const TYPE := preload("res://fonts/pixel_type.gd")

@export var use_gallery := true

@onready var room: Node2D = get_parent()
@onready var floor_y: float = room.get_node("Floor/Surface").get_global_rect().position.y
@onready var unit := 2 if room.has_node("Ceiling") else 1

var surfaces: Dictionary[StringName, Rect2] = {}


func _ready() -> void:
	z_index = -5
	texture_filter = TEXTURE_FILTER_NEAREST
	# 場景內建的出口、機關標記及關卡提示也沿用選單字型。
	for label: Label in room.find_children("*", "Label", true, false):
		TYPE.apply(label, 24 if label.get_theme_font_size("font_size") >= 20 else 16)
	for child in room.get_children():
		if child.is_in_group(&"box"):
			fit_crate(child)
		elif child is StaticBody2D and child.has_node("Surface"):
			var surface: ColorRect = child.get_node("Surface")
			surfaces[child.name] = surface.get_global_rect()
			surface.hide()
		elif child.name in [&"HallBand", &"TimedRoom", &"ControlRoomWall"]:
			child.hide()
	room.get_node("Exit/Marker").hide()


func fit_crate(box: CharacterBody2D) -> void:
	var crate := Sprite2D.new()
	crate.name = "Crate"
	crate.texture_filter = TEXTURE_FILTER_NEAREST
	crate.texture = LARGE if box.get_node("CollisionShape2D").shape.size.x == 64 else SMALL
	box.add_child(crate)
	box.move_child(crate, 0)
	box.get_node("ColorRect").hide()
	var badge := box.get_node_or_null("Badge") as Label
	if badge:
		# Keep the top clear for the rider. The camera scales labels about their pivot.
		TYPE.apply(badge, 12)
		badge.reset_size()
		badge.pivot_offset_ratio = Vector2(0.5, 0.5)
		badge.position = -badge.size * 0.5


func _draw() -> void:
	var width := GALLERY.get_width() * unit
	var span := surfaces[&"Floor"].size.x
	# Continue through the sides of the camera on wide windows and above high jumps.
	var start := -width
	var end := span + width
	if use_gallery:
		draw_gallery(start, int(end))
	for x in range(int(start), int(end), 520 * unit):
		draw_texture_rect(DECK, Rect2(x, floor_y, 520 * unit, 70 * unit), false)
	draw_rect(Rect2(start, floor_y + 70 * unit, end - start, 300), Color("#030914"))
	for key in surfaces:
		var rect := surfaces[key]
		match key:
			&"Floor", &"Ceiling":
				continue
			&"LeftWall", &"RightWall", &"ControlWall":
				draw_wall(rect)
			_:
				draw_platform(rect)
	draw_exit()


func draw_gallery(start: int, end: int) -> void:
	var band := GALLERY.get_size() * unit
	var top := floor_y - band.y
	var tint := Color("#b1c0ce") if unit == 1 else Color.WHITE
	for x in range(start, end, int(band.x)):
		draw_texture_rect(GALLERY, Rect2(Vector2(x, top), band), false, tint)
	for y in range(int(top), -1024, -72 * unit):
		for x in range(start, end, 416 * unit):
			var shade := clampf(1.0 - (top - y) / (330 * unit), 0.32, 1.0)
			draw_texture_rect(DUCTS, Rect2(x, y - 72 * unit, 416 * unit, 72 * unit),
				false, Color(shade, shade, shade))


func draw_wall(rect: Rect2) -> void:
	draw_rect(rect, SHADOW)
	draw_rect(rect.grow(-2), STEEL)
	for side in [rect.position.x + 3, rect.end.x - 5]:
		draw_rect(Rect2(side, rect.position.y + 2, 2, rect.size.y - 4), Color("#65818d"))
	var mid := rect.get_center().x
	draw_rect(Rect2(mid - 3, rect.position.y, 6, rect.size.y), Color("#172c3d"))
	for y in range(int(rect.position.y) + 6, int(rect.end.y) - 8, 44):
		draw_rect(Rect2(rect.position.x, y, rect.size.x, 7), SHADOW)
		draw_rect(Rect2(rect.position.x + 1, y, rect.size.x - 2, 2), Color("#688390"))
		draw_rect(Rect2(mid - 1, y + 3, 2, 2), STEEL)


func draw_platform(rect: Rect2) -> void:
	draw_rect(rect, SHADOW)
	draw_rect(rect.grow(-2), STEEL)
	draw_rect(rect.grow(-4), Color("#172f40"))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 2)), EDGE)
	for x in range(int(rect.position.x) + 6, int(rect.end.x) - 8, 10):
		draw_line(Vector2(x, rect.position.y + 12), Vector2(x + 5, rect.position.y + 7), STEEL, 3)
	if rect.size.y > 32:
		draw_rect(Rect2(rect.position + Vector2(6, 20), rect.size - Vector2(12, 26)), SHADOW)
		for x in range(int(rect.position.x) + 10, int(rect.end.x) - 10, 7):
			draw_rect(Rect2(x, rect.position.y + 24, 4, rect.size.y - 34), Color("#193444"))


func draw_exit() -> void:
	var entry: Rect2 = room.get_node("Exit/Marker").get_global_rect()
	draw_rect(entry.grow(3), SHADOW)
	draw_rect(entry, Color("#1c5760"))
	draw_rect(entry.grow(-2), Color("#103341"))
	draw_rect(Rect2(entry.position, Vector2(entry.size.x, 2)), ICE)
	draw_texture_rect(BLOOM, entry.grow(16), false, Color(ICE, 0.24))
	for side in [entry.position.x + 1, entry.end.x - 2]:
		draw_rect(Rect2(side, entry.position.y + 3, 1, entry.size.y - 4), Color(ICE, 0.62))
