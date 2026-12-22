extends Node2D
## 第四關入口顯示完整核心與持續警告，出口旁另有獨立人數計。
const UI := preload("res://lab_ui.gd")
const STATOR := preload("res://environment/stator.png")
const ROTOR := preload("res://environment/rotor.png")
const AMBER := Color("#ffbd72")
const FIRST := Vector2(164, 393)
const FINAL := Vector2(467, 461)
var final_room := false
var retry := false
var elapsed := 0.0
var reported := false
var audio: Node


func _ready() -> void:
	z_index = -3
	visibility_layer = 2
	name = "StoryMonitor"


func _physics_process(delta: float) -> void:
	elapsed += delta
	if final_room and not reported and not retry and elapsed >= 0.54:
		reported = true
		audio.announce(&"unstable")
	queue_redraw()


static func waveform(panel: CanvasItem, center: Vector2, tint: Color, t: float) -> void:
	for i in range(-6, 7):
		var h := 1 + roundf(6 * absf(sin(i * 0.65 + t * 17) * cos(i * 3.8 - t * 8)))
		panel.draw_rect(Rect2(center.x + i * 4, center.y - h, 2, h * 2), tint)


func line(key: String, y: float, color: Color) -> void:
	draw_string(UI.TYPE.BODY, Vector2(-183, y), tr(key), HORIZONTAL_ALIGNMENT_CENTER, 366, 16, color)


func panel(center: Vector2, color: Color, wide: bool) -> void:
	draw_set_transform(center, 0, Vector2(0.5, 0.5))
	var face := Rect2(-250 if wide else -191, -52, 442 if wide else 382, 104)
	draw_rect(face.grow(5), UI.INK)
	draw_rect(face.grow(3), UI.LINE, false, 2)
	draw_rect(face, Color("#081525"))
	draw_rect(Rect2(face.position, Vector2(face.size.x, 2)), color)
	for i in 8:
		var lit := i <= int(fmod(elapsed * 3.6, 8.0)) if final_room else true
		draw_rect(Rect2(-156 + i * 10, -39, 7, 3), color if lit else UI.LINE)


func _draw() -> void:
	if not final_room:
		panel(FIRST, UI.CYAN, false)
		line("TIME LAB   /   01", -30, UI.CYAN)
		line("The experiment went wrong.", -4, UI.TEXT)
		line("Work with your past selves", 16, UI.TEXT)
		line("to escape the lab.", 36, UI.TEXT)
		return
	panel(FINAL, AMBER, true)
	draw_texture_rect(STATOR, Rect2(-242, -31, 62, 62), false)
	draw_set_transform(FINAL - Vector2(105.5, 0), elapsed * 0.45, Vector2(0.5, 0.5))
	draw_texture_rect(ROTOR, Rect2(-26, -26, 52, 52), false)
	draw_set_transform(FINAL, 0, Vector2(0.5, 0.5))
	line("TIME LAB   /   04", -30, AMBER)
	# 廣播只在首次進場播放。設備警告在靜音、關字幕和重試時都保留。
	var timed := not retry and bool(get_node("/root/Language").subtitles)
	if timed and reported and elapsed < 3.75:
		waveform(self, Vector2(132, -35), AMBER, elapsed)
	line("Warning.", 1, AMBER)
	if not timed or elapsed >= 1.55:
		line("Core instability detected.", 28, UI.TEXT)
	draw_set_transform(Vector2(1847, 413), 0, Vector2(0.5, 0.5))
	draw_rect(Rect2(-96, -20, 192, 40), UI.INK)
	draw_rect(Rect2(-96, -20, 192, 2), AMBER)
	line("PEOPLE INSIDE   01", 6, AMBER)
