extends Control
## The lower 114 logical pixels are reserved by the level camera in every view.
const TRACK := preload("res://echo_track.gd")
const STRIP := preload("res://echo_strip.gd")
const CATALOG := preload("res://level_catalog.gd")
const UI := preload("res://lab_ui.gd")
const HEIGHT := 114

var tracks: Array[TRACK] = [TRACK.new(), TRACK.new()]
var strips: Array[STRIP] = []
var wide := false
var overview := false
var title := ""
var notice := ""
var feedback := ""
var clocks := PackedStringArray()
var clock_colors := PackedColorArray()
var guide := ""
@onready var level: Node = get_parent().get_parent()
@onready var has_camera := level.has_node("LevelCamera")


func _ready() -> void:
	name = "Status"
	mouse_filter = MOUSE_FILTER_IGNORE
	if has_camera:
		set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
		offset_top = -HEIGHT
	else:
		# Camera-free test rooms do not reserve space below their floors.
		set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
		offset_bottom = HEIGHT
	for entry in CATALOG.LEVELS:
		if level.scene_file_path == entry.scene:
			title = entry.title
	if level.scene_file_path == "res://calibration.tscn":
		title = "Calibration"
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 16)
	add_child(row)
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.offset_left = 184
	row.offset_right = -184
	row.offset_top = 29
	row.offset_bottom = -7
	for i in tracks.size():
		var strip := STRIP.new(i, tracks[i])
		strip.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(strip)
		strips.append(strip)
	refresh()


func track(index: int) -> TRACK:
	return tracks[index]


func set_view(full: bool, paused_view: bool) -> void:
	wide = full
	overview = paused_view
	refresh()
	queue_redraw()


func _process(_delta: float) -> void:
	refresh()


func _notification(what: int) -> void:
	# Finish reading the door that caused Game Over after its closing step completes.
	if what == NOTIFICATION_PAUSED and is_node_ready():
		refresh.call_deferred()
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh(true)
		for strip in strips:
			strip.queue_redraw()


func refresh(force := false) -> void:
	var changed := force
	for i in tracks.size():
		if tracks[i].sync(level, i):
			strips[i].queue_redraw()
			changed = true
	var door_text := PackedStringArray()
	var colors := PackedColorArray()
	if has_camera and not wide and not overview:
		for index in level.timed_doors.size():
			var door = level.timed_doors[index]
			var value := tr(door.countdown.text)
			var clock := tr("T%d  %s") % [index + 1, value] if level.timed_doors.size() > 1 else tr("Door  %s") % value
			door_text.append(clock)
			var tint := STRIP.AMBER
			if door.is_warning():
				tint = Color("#ffdfd2") if door.warning_flash() else Color("#ff716b")
			colors.append(tint)
	if clocks != door_text or clock_colors != colors:
		clocks = door_text
		clock_colors = colors
		queue_redraw()
	if not changed and feedback == level.slot_feedback:
		return
	feedback = level.slot_feedback
	notice = ""
	if level.executing:
		notice = tr("Recording is locked.")
	elif level.slots[0].is_ready() or level.slots[1].is_ready():
		notice = tr("The first successful F locks both slots.")
	guide = guide_text()
	var lines := PackedStringArray()
	for i in tracks.size():
		var item := tracks[i]
		lines.append(("▸ " if item.selected else "") + tr("Echo %d: %s") % [i + 1, item.title(true)])
	accessibility_description = "    ".join(lines) + "\n" + notice + "\n" + feedback
	queue_redraw()


func guide_text() -> String:
	if title == "First Echo" or title == "Calibration":
		return ""
	return tr("A / D: Move or push     Space: Jump     E: Switch")


func _draw() -> void:
	var font := UI.TYPE.BODY
	draw_rect(Rect2(Vector2.ZERO, size), Color("#07101bed"))
	draw_rect(Rect2(0, 0, size.x, 1), Color("#304756"))
	if overview or strips[1].transfer_time >= 0:
		return
	var show_feedback: bool = (title == "Calibration" or (level.executing and title != "First Echo")) and not feedback.is_empty()
	draw_string(font, Vector2(195, 20), feedback if show_feedback else guide,
		HORIZONTAL_ALIGNMENT_CENTER, size.x - 390, 16, STRIP.AMBER if show_feedback else UI.TEXT)
	if not tracks[1].unlocked:
		draw_key(18, 43, "1 / 2" if level.available_slots == 2 else "1", tr("Select"))
		draw_key(18, 63, "Q", tr("Locked") if level.executing else tr("Record / Stop"))
		var retry: bool = level.executing and tracks[level.selected_slot].blocked
		draw_key(18, 83, "F", tr("Retry") if retry else tr("Activate"))
		draw_key(18, 103, "R", tr("Restart"))
	if has_camera:
		draw_key(size.x - 160, 45, "V", tr("Close view") if wide else tr("Full view"))
		draw_key(size.x - 160, 72, "M", tr("Overview"))
	if level.has_node("LevelFlow"):
		draw_key(size.x - 160, 99, "Esc", tr("Pause"))
	# Keep the same independent warning visible when a lintel is off camera.
	var right := size.x - 16
	for i in range(clocks.size() - 1, -1, -1):
		right -= font.get_string_size(clocks[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(font, Vector2(right, 20), clocks[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, clock_colors[i])
		right -= 14
	if title == "Calibration" or level.has_node("EchoStatus/Guidance"):
		return
	var top := -position.y + 18 if has_camera else 184.0
	if not level.executing and not notice.is_empty():
		draw_message(top, notice, UI.MUTED)
		top += 30
	if not show_feedback and not feedback.is_empty():
		draw_message(top, feedback, STRIP.AMBER)


func draw_message(y: float, message: String, color: Color) -> void:
	var font := UI.TYPE.BODY
	var width := font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_rect(Rect2(18, y, width + 24, 27), Color(UI.INK, 0.92))
	draw_rect(Rect2(18, y, 2, 27), color)
	draw_string(font, Vector2(30, y + 19), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color)


func draw_key(x: float, y: float, key: String, action: String) -> void:
	var font := UI.TYPE.BODY
	draw_rect(Rect2(x, y - 13, 34, 17), Color("#172a3c"))
	draw_rect(Rect2(x, y + 3, 34, 1), UI.LINE)
	draw_string(UI.TYPE.DISPLAY, Vector2(x, y), key, HORIZONTAL_ALIGNMENT_CENTER, 34, 12, UI.TEXT)
	draw_string(font, Vector2(x + 44, y + 1), action, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.MUTED)
