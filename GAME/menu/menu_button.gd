extends Button
## 焦點外觀不改動文字鍵，保留 Godot 內建翻譯與鍵盤巡覽。

const ACCENT := Color("#75f9ff")
const TYPE := preload("res://fonts/pixel_type.gd")

var number := ""


func _init() -> void:
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(242, 48)
	TYPE.apply(self, 24)
	add_theme_color_override("font_color", Color("#bed3e8"))
	add_theme_color_override("font_focus_color", Color.WHITE)
	add_theme_color_override("font_hover_color", ACCENT)
	add_theme_color_override("font_pressed_color", Color.WHITE)
	add_theme_stylebox_override("normal", background(Color("#09182845")))
	add_theme_stylebox_override("hover", background(Color("#1b405693")))
	add_theme_stylebox_override("pressed", background(Color("#246686df")))
	add_theme_stylebox_override("focus", background(Color("#185473e0")))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func background(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.content_margin_left = 44
	style.content_margin_right = 16
	style.border_color = Color("#5a96ac45")
	style.border_width_bottom = 1
	return style


func _draw() -> void:
	if has_focus():
		var p := Vector2(21, floorf(size.y * 0.5))
		draw_rect(Rect2(0, 0, 3, size.y), ACCENT)
		draw_polyline(PackedVector2Array([p + Vector2(-3, -6), p + Vector2(3, 0), p + Vector2(-3, 6)]), ACCENT, 2.5, true)
		draw_line(Vector2(3, 0), Vector2(size.x, 0), Color(ACCENT, 0.42))
	if not number.is_empty():
		draw_string(TYPE.BODY, Vector2(size.x - 50, size.y / 2 + 6), number,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ACCENT if has_focus() else Color("#80a0bd"))
