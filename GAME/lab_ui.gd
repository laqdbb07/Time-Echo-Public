extends RefCounted
## 主選單與關卡共用的色盤、版面和焦點。

const INK := Color("#080f1c")
const PANEL := Color("#091729f5")
const LINE := Color("#35546b")
const TEXT := Color("#edf6ff")
const MUTED := Color("#a8bdce")
const CYAN := Color("#62f1e0")
const VIOLET := Color("#bb9eff")
const MENU_BUTTON := preload("res://menu/menu_button.gd")
const TYPE := preload("res://fonts/pixel_type.gd")


static func surface(fill: Color, border: Color, width: int = 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.anti_aliasing = false
	return style


static func panel() -> PanelContainer:
	var style := surface(PANEL, LINE, 1)
	style.content_margin_left = 32
	style.content_margin_right = 32
	style.content_margin_top = 26
	style.content_margin_bottom = 28
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", style)
	return card


static func label(value: String, font_size: int = 16, color: Color = TEXT, line_height := 0) -> Label:
	var item := Label.new()
	item.text = value
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	TYPE.apply(item, font_size)
	if line_height > 0:
		item.custom_minimum_size.y = line_height
		item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.add_theme_color_override("font_color", color)
	return item


static func button(value: String, action: Callable, number := "") -> MENU_BUTTON:
	var item := MENU_BUTTON.new()
	item.text = value
	item.number = number
	item.pressed.connect(action)
	return item


static func column(width := 0, gap := 8) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = width
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_theme_constant_override("separation", gap)
	return box


static func centered(parent: Node, content: Control) -> CenterContainer:
	var center := CenterContainer.new()
	parent.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := panel()
	center.add_child(card)
	card.add_child(content)
	return center


static func heading(title: String, accent := CYAN) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var rings := Control.new()
	rings.custom_minimum_size.x = 44
	rings.draw.connect(func():
		var p := Vector2(15, rings.size.y / 2)
		rings.draw_arc(p, 13, -0.6, TAU - 1.1, 40, accent, 2, true)
		rings.draw_arc(p + Vector2(14, 0), 13, PI - 0.55, 3 * PI - 1.1, 40, VIOLET, 2, true)
	)
	row.add_child(rings)
	row.add_child(label(title, 36))
	return row
