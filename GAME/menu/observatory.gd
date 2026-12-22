extends TextureRect

const COLD := preload("res://menu/cold.png")
const DAWN := preload("res://menu/dawn.png")
const COLORS := [Color("#5df8ff"), Color("#cb98ff")]

var time := 0.0


func _init(cleared: bool) -> void:
	texture = DAWN if cleared else COLD
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(cleared)


func _process(delta: float) -> void:
	time += delta
	queue_redraw()


func _draw() -> void:
	if texture != DAWN:
		return
	var factor := maxf(size.x / texture.get_width(), size.y / texture.get_height())
	draw_set_transform((size - texture.get_size() * factor) / 2, 0, Vector2.ONE * factor)
	for i in 22:
		var phase := fmod(i * 0.618 + time * 0.13, 1.0)
		var x := 727 + (87 + 43 * sin(i * 3.7)) * (-1 if i % 2 else 1)
		var p := Vector2(x + 8 * sin(phase * TAU + i), 397 - phase * 151).round()
		var color: Color = COLORS[(i >> 1) % 2]
		var intensity := sin(phase * PI)
		draw_circle(p, 6, Color(color, intensity * 0.18))
		draw_rect(Rect2(p - Vector2.ONE, Vector2(3, 3)), Color(color, intensity))
