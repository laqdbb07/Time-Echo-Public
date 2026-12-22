extends Node2D
## 過關已成立，房間與碰撞暫停。僅在出口前移動角色圖像，鏡頭及光線跟著演出。
const GLOW := preload("res://mechanisms/bloom.png")
const LIGHT := Color("#84fff0")
const DURATION := 1.48

var entry: Rect2
var actor: Sprite2D
var camera: Camera2D
var origin: Vector2
var start_focus: Vector2
var start_zoom: float
var light := 0.0
var closed := 0.0


func prepare(player: EchoCharacter, view: Camera2D) -> void:
	name = "ExitSequence"
	entry = get_parent().get_node("Marker").get_global_rect()
	get_parent().get_node("Label").hide()
	camera = view
	start_focus = view.position
	start_zoom = view.zoom.x
	actor = player.rescuer
	actor.reset()
	origin = actor.global_position
	actor.flip_h = origin.x > entry.get_center().x
	update_shot(0.0)


func update_shot(t: float) -> void:
	var focus := smoothstep(0.0, 0.86, t)
	var ratio := get_viewport_rect().size.y / 648.0
	# 在畫面座標縮短出口到中心的距離，避免由全景拉近時先把出口擠出右側。
	var offset_px := (start_focus - entry.get_center()) * start_zoom
	camera.zoom = Vector2.ONE * lerpf(start_zoom, maxf(start_zoom, 3.45 * ratio), focus)
	camera.position = entry.get_center() + offset_px * (1.0 - focus) / camera.zoom.x
	camera.force_update_scroll()
	# 跳進出口的本體先落地，鞋底與各關門檻對齊，然後朝門內走入光中。
	var feet := entry.end.y
	var drop := maxf(0.0, feet - 16.0 - origin.y)
	var landing := minf(0.24, sqrt(drop / 500.0))
	var step := clampf((t - landing) / 0.38, 0.0, 1.0)
	var depth := smoothstep(landing + 0.33, landing + 0.64, t)
	var x := lerpf(origin.x, entry.get_center().x, step * (2.0 - step))
	var y := lerpf(origin.y, feet - 16.0, pow(minf(1.0, t / maxf(landing, 0.01)), 2.0))
	actor.global_position = Vector2(x, y + depth * 1.5)
	actor.scale = Vector2.ONE * lerpf(0.5, 0.375, depth)
	var distance := absf(x - origin.x) + depth * 18.0
	if t < landing:
		actor.frame_coords = Vector2i(5, 4)
	else:
		actor.frame_coords = Vector2i(int(distance * 0.30) % 12, 2)
	actor.modulate = Color(1.0 + depth, 1.0 + depth, 1.0 + depth, 1.0 - smoothstep(0.42, 1.0, depth))
	closed = smoothstep(0.91, 1.15, t)
	light = smoothstep(0.04, 0.54, t) * (1.0 - closed)
	queue_redraw()


func _draw() -> void:
	var door := Rect2(to_local(entry.position), entry.size).grow(-2)
	draw_rect(door, Color("#46dfdd", 0.8 * light))
	draw_rect(door.grow(-3), Color("#e2ffef", light))
	draw_texture_rect(GLOW, door.grow(35), false, Color(LIGHT, light * 0.75))
	draw_rect(Rect2(door.position.x - 5, door.end.y, door.size.x + 10, 2), Color(LIGHT, light))
	if closed > 0.0:
		var width := door.size.x * closed * 0.5
		for x in [door.position.x, door.end.x - width]:
			draw_rect(Rect2(x, door.position.y, width, door.size.y), Color("#142d3b"))
			draw_rect(Rect2(x, door.position.y, width, door.size.y), Color("#42627a"), false, 0.8)
			for i in 3:
				draw_rect(Rect2(x, door.position.y + 4 + i * 2, width, 1), Color("#071424"))
		draw_rect(Rect2(door.get_center() - Vector2(0.5, 4), Vector2(1, 8)), Color(LIGHT, closed))
