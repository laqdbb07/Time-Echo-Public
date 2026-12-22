extends Control
## 每關共用三層提示，切槽、回放或過門都延續進度。H 不寫入錄製。

const UI := preload("res://lab_ui.gd")
const CIRCUIT := preload("res://mechanisms/circuit.gd")
const REMINDER_DELAY := 120.0
const REPEAT_DELAY := 120.0
const REMINDER_TIME := 4.0
const SECOND := "Press 2 to select Slot 2, then Q to record your second Echo."
const REMINDER := "Need a hint? Press H."
const HINTS := {
	"First Echo": [
		"You ran in place for two seconds. Your Echo ran several meters. How?",
		"Does the wristband record how far you ran or how long you held D? What if the door opens before replay?",
		"Record Echo 2. Hold D against the door and press E when you'd reach the button. Let Echo 1 open the door. Stand on C, then start Echo 2. Yes, run into the door.",
	],
	"Double Echo": [
		"How can you rise twice before you even jump?",
		"When the Echo under you jumps, you go up too. What if another Echo jumps underneath you both?",
		"Stack up on the crate, leaving room on the left. Cyan jumps first. Violet jumps as cyan rises. Jump right as violet rises. No cutting in line.",
	],
	"Shoulder Switch": [
		"How can the same pair of shoulders be taller the second time?",
		"The T2 button is higher than the first. What could lift both Echoes while one carries the other?",
		"Have Echo 2 jump off Echo 1 and press E at the peak for T1. Let Echo 1 carry Echo 2 back onto crate A. Jump and press E again for T2. Thank your driver.",
	],
	"Final Echo": [
		"How can starting later help you beat the clock?",
		"The control room button gives you three seconds. Where do you want to be when your Echo presses it?",
		"Record Echo 1 first. Use crate A to reach the skylight. Inside, record Echo 2 pressing E. Start Echo 1. Push B to the last door, then start Echo 2. Why waste three seconds commuting?",
	],
}

const REMINDERS := [REMINDER, "Another clue? Press H.", "Want the solution? Press H."]

var depth := 0
var idle := 0.0
var reminder_left := 0.0
var reminded := false
var milestones := {}
var remaining := 0.0
var panel := UI.label("", 16, UI.TEXT)
@onready var room := get_parent().get_parent()
@onready var hud := room.get_node("EchoStatus/Status")
@onready var hints: Array = HINTS.get(hud.title, [])
@onready var camera := room.get_node("LevelCamera")


func _ready() -> void:
	name = "Guidance"
	process_priority = 5
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_theme_constant_override("line_spacing", 4)
	var style := UI.surface(UI.PANEL, UI.LINE, 1)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	style.border_width_left = 3
	style.border_color = UI.CYAN
	panel.add_theme_stylebox_override("normal", style)
	add_child(panel)
	panel.hide()


func reset_clock() -> void:
	idle = 0.0
	reminder_left = 0.0
	reminded = false


func progress(key: String) -> void:
	# 同一個動作來回重做不能一直延後提醒。
	if not milestones.has(key):
		milestones[key] = true
		reset_clock()


func check_progress() -> void:
	for i in room.slots.size():
		var slot = room.slots[i]
		if not slot.inputs.is_empty():
			progress("take%d" % i)
		if slot.used:
			progress("play%d" % i)
	for door in room.plate_doors:
		if door.plate_a.powered:
			progress("plate_a")
		if door.plate_b.powered:
			progress("plate_b")
	for door in room.plate_doors + room.timed_doors:
		if door.state == door.State.OPEN:
			progress(str(door.name))
	if is_instance_valid(room.player.supporter):
		progress("shoulder%d" % room.player.supporter.echo_slot)


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.physical_keycode != KEY_H and event.keycode != KEY_H:
		return
	if hints.is_empty():
		return
	get_viewport().set_input_as_handled()
	depth = mini(depth + 1, hints.size())
	reset_clock()
	remaining = 9


func teach_second() -> bool:
	return (hud.title == "First Echo" and not room.executing and not room.recording
		and room.slots[0].is_ready() and room.slots[1].inputs.is_empty())


func message() -> String:
	if remaining > 0:
		return "H   %d/3    " % depth + tr(hints[depth - 1])
	if reminder_left > 0 and depth < REMINDERS.size():
		return tr(REMINDERS[depth])
	if teach_second():
		return tr(SECOND)
	return ""


func advance_clock(delta: float) -> void:
	if depth >= REMINDERS.size():
		return
	reminder_left = maxf(0.0, reminder_left - delta)
	idle += delta
	var delay := REPEAT_DELAY if reminded else REMINDER_DELAY
	# 顯示的四秒算進下一個間隔，保留超過邊界的零頭。
	if idle + 0.000001 >= delay:
		idle = maxf(0.0, idle - delay)
		reminder_left = REMINDER_TIME
		reminded = true


func _process(delta: float) -> void:
	remaining = maxf(0.0, remaining - delta)
	check_progress()
	advance_clock(delta)
	var lines := PackedStringArray()
	var tip := message()
	if not tip.is_empty():
		lines.append(tip)
	if not room.executing:
		if hud.feedback:
			lines.append(hud.feedback)
		elif hud.notice:
			lines.append(hud.notice)
	elif hud.title == "First Echo" and hud.feedback:
		lines.append(hud.feedback)
	panel.visible = not lines.is_empty()
	if panel.visible:
		panel.text = "\n".join(lines)
		place_panel()


func place_panel() -> void:
	# 先排除遠端小窗。鏡頭移動時再避開按鈕、門倒數、角色和出口。
	var left := 18.0
	var right := size.x - 18
	if camera.monitors:
		for feed in camera.monitors.panels:
			if not feed.visible:
				continue
			if feed.position.x < size.x / 2:
				left = maxf(left, feed.position.x + feed.size.x + 12)
			else:
				right = minf(right, feed.position.x - 12)
	var width := minf(592, right - left)
	panel.size = Vector2(width, 0)
	var height := panel.get_combined_minimum_size().y
	panel.size.y = height
	var badge_rect: Rect2 = get_node("../LevelBadge").get_global_rect()
	var hazards: Array[Rect2] = [badge_rect.grow(8)]
	for node in get_tree().get_nodes_in_group(&"interactable") + get_tree().get_nodes_in_group(&"character") + [camera.exit]:
		var p: Vector2 = node.get_global_transform_with_canvas().origin
		hazards.append(Rect2(p - Vector2(52, 68), Vector2(104, 118)))
	for door in room.timed_doors:
		if door.countdown.visible:
			var clock: Label = door.countdown
			hazards.append(clock.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, clock.size))
	for door in room.plate_doors + room.timed_doors:
		var circuit := door.get_node("Circuit") as CIRCUIT
		var badge := circuit.top - Vector2(0, 18 * circuit.unit) if circuit.full else circuit.base - Vector2(0, 104)
		var screen: Vector2 = get_viewport().canvas_transform * badge
		hazards.append(Rect2(screen - Vector2(50, 17), Vector2(100, 34)))
	var center := clampf((size.x - width) / 2, left, right - width)
	for y in [14, 74, 146, 218]:
		for x in [center, right - width, left]:
			var rect := Rect2(x, y, width, height)
			if hazards.all(func(obstacle): return not rect.intersects(obstacle)):
				panel.position = rect.position.round()
				return
	panel.position = Vector2(center, 14)
