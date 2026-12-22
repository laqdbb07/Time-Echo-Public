extends Control
## 共用左上角關卡銘牌，寬度跟著翻譯調整。

const UI := preload("res://lab_ui.gd")
const CATALOG := preload("res://level_catalog.gd")
var number := "00"
var age := 0.0
@onready var hud := get_parent().get_node("Status")
@onready var camera := get_parent().get_parent().get_node("LevelCamera")


func _ready() -> void:
	name = "LevelBadge"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	for i in CATALOG.LEVELS.size():
		if hud.title == CATALOG.LEVELS[i].title:
			number = "%02d" % (i + 1)
	layout()


func layout() -> void:
	var caption := tr(hud.title)
	size = Vector2(maxf(191, 68 + UI.TYPE.DISPLAY.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x), 39)
	position = Vector2(18, 18)
	if camera.monitors:
		for panel in camera.monitors.panels:
			if panel.visible and panel.get_global_rect().intersects(get_global_rect()):
				position.y = panel.get_global_rect().end.y + 8


func _process(delta: float) -> void:
	layout()
	if age < 0.6:
		age += delta
		modulate.a = smoothstep(0.0, 0.35, age)
		queue_redraw()


func _draw() -> void:
	var mid := roundf(size.x * 0.5)
	var length := roundf((mid - 10) * smoothstep(0.05, 0.56, age))
	draw_rect(Rect2(Vector2.ZERO, size), Color(UI.INK, 0.88))
	draw_string(UI.TYPE.DISPLAY, Vector2(13, 27), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UI.CYAN)
	draw_string(UI.TYPE.DISPLAY, Vector2(54, 27), tr(hud.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UI.TEXT)
	draw_rect(Rect2(mid - 10 - length, 38, length, 1), UI.CYAN)
	draw_rect(Rect2(mid + 10, 38, length, 1), UI.VIOLET)
	draw_arc(Vector2(mid - 4, 38), 5, 0, TAU, 16, UI.CYAN, 1.5)
	draw_arc(Vector2(mid + 4, 38), 5, 0, TAU, 16, UI.VIOLET, 1.5)
