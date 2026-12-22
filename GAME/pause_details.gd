extends VBoxContainer
## Each page has a bounded number of labels, even for a full take of rapid inputs.
const STRIP := preload("res://echo_strip.gd")
const HUD := preload("res://echo_hud.gd")
const UI := preload("res://lab_ui.gd")
const COLUMNS := 6
const PER_PAGE := COLUMNS * 2

var hud: HUD
var page := 0
var pages := 1
var page_label: Label
var rows: Array[GridContainer] = []


func _init(source: HUD) -> void:
	hud = source
	name = "InputLog"
	custom_minimum_size.x = 684
	add_theme_constant_override("separation", 10)
	var header := HBoxContainer.new()
	add_child(header)
	var title := UI.label("Input times (s)", 24)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(title)
	page_label = UI.label("", 16, UI.MUTED)
	header.add_child(page_label)
	for slot in 2:
		build_slot(slot)
	show_page(0)


func build_slot(slot: int) -> void:
	var track := hud.track(slot)
	var strip := STRIP.new(slot, track)
	add_child(strip)
	var summary := HBoxContainer.new()
	add_child(summary)
	var length := UI.label(tr("Recorded   %s") % track.length_text(), 16, strip.accent)
	length.size_flags_horizontal = SIZE_EXPAND_FILL
	summary.add_child(length)
	var elapsed := track.elapsed_text()
	if not elapsed.is_empty():
		var clock := UI.label(elapsed, 16, UI.MUTED)
		clock.custom_minimum_size.x = 156
		clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		summary.add_child(clock)
	for interact in [true, false]:
		var row := HBoxContainer.new()
		add_child(row)
		var count := track.interactions.size() if interact else track.jumps.size()
		pages = maxi(pages, ceili(float(count) / PER_PAGE))
		var legend_text := tr("E  × %d") if interact else tr("Space  × %d")
		var legend := UI.label(legend_text % count, 16, strip.accent)
		legend.custom_minimum_size.x = 120
		legend.size_flags_vertical = SIZE_SHRINK_BEGIN
		row.add_child(legend)
		var grid := GridContainer.new()
		grid.columns = COLUMNS
		grid.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_theme_constant_override("v_separation", 0)
		rows.append(grid)
		row.add_child(grid)
		for cell in PER_PAGE:
			var label := UI.label("")
			label.size_flags_horizontal = SIZE_EXPAND_FILL
			label.custom_minimum_size.y = 21
			grid.add_child(label)


func times(slot: int, interact: bool) -> PackedStringArray:
	var track := hud.track(slot)
	var frames := track.interactions if interact else track.jumps
	var values := PackedStringArray()
	var start := page * PER_PAGE
	for i in range(start, mini(start + PER_PAGE, frames.size())):
		values.append("%.3f" % (float(frames[i]) / Engine.physics_ticks_per_second))
	return values


func show_page(target: int) -> void:
	page = clampi(target, 0, pages - 1)
	page_label.text = tr("Left / Right    %d / %d") % [page + 1, pages] if pages > 1 else ""
	for i in rows.size():
		var values := times(i >> 1, i % 2 == 0)
		for cell in PER_PAGE:
			var label := rows[i].get_child(cell) as Label
			label.text = values[cell] if cell < values.size() else ("—" if cell == 0 else "")


func _input(event: InputEvent) -> void:
	if pages < 2 or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_page_up", true):
		show_page(page - 1)
	elif event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_page_down", true):
		show_page(page + 1)
	else:
		return
	get_viewport().set_input_as_handled()
