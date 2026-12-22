extends ColorRect
## 主選單與暫停共用。呼叫端只負責收起原頁、還原焦點。

signal closed

const UI := preload("res://lab_ui.gd")
const VOLUME_LABELS := {&"Music": "Music", &"SFX": "Sound Effects", &"Voice": "Voice"}
enum Option { LOCALE, SUBTITLES, FULLSCREEN }
const OPTIONS := {Option.LOCALE: "Language", Option.SUBTITLES: "Subtitles", Option.FULLSCREEN: "Fullscreen"}

var volumes: Dictionary[StringName, Label] = {}
var options: Dictionary[Option, Label] = {}
var error_label: Label
var original_locale: String
var original_volumes: Dictionary[StringName, int]
var original_subtitles: bool
var original_fullscreen: bool


func _ready() -> void:
	color = Color("#030b17b8")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	original_locale = TranslationServer.get_locale()
	original_volumes = Language.volumes.duplicate()
	original_subtitles = Language.subtitles
	original_fullscreen = Language.fullscreen
	var content := UI.column(622, 6)
	UI.centered(self, content)
	content.add_child(UI.heading("Settings"))
	content.add_child(UI.label("Left / Right to adjust     ·     Esc to cancel", 16, UI.MUTED, 21))
	var rows := UI.column(0, 4)
	content.add_child(rows)
	for bus in Language.BUSES:
		var row := UI.button(VOLUME_LABELS[bus], advance)
		rows.add_child(row)
		var slider := HSlider.new()
		slider.focus_mode = Control.FOCUS_NONE
		slider.step = 5
		slider.value = Language.volumes[bus]
		slider.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		slider.add_theme_stylebox_override("slider", UI.surface(UI.LINE, UI.LINE, 0))
		slider.get_theme_stylebox("slider").content_margin_top = 5
		for state in ["grabber_area", "grabber_area_highlight"]:
			slider.add_theme_stylebox_override(state, UI.surface(UI.CYAN, UI.CYAN, 0))
		row.add_child(slider)
		slider.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT)
		slider.offset_left = -340
		slider.offset_right = -104
		slider.offset_top = -12
		slider.offset_bottom = 12
		slider.value_changed.connect(change_volume.bind(bus))
		slider.drag_started.connect(row.grab_focus)
		row.gui_input.connect(adjust_volume.bind(slider))
		volumes[bus] = add_value(row)
	rows.add_child(HSeparator.new())
	for option in OPTIONS:
		var row := UI.button(OPTIONS[option], toggle.bind(option))
		rows.add_child(row)
		row.gui_input.connect(adjust_option.bind(option))
		options[option] = add_value(row)
	error_label = UI.label("Could not save settings.", 16, Color("#ff9b8d"))
	error_label.hide()
	content.add_child(error_label)
	content.add_child(UI.button("Apply", apply))
	content.add_child(UI.button("Cancel", cancel))
	refresh()
	rows.get_child(0).grab_focus()


func add_value(row: Button) -> Label:
	var value := UI.label("", 24, UI.CYAN)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(value)
	value.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	value.offset_right = -22
	return value


func refresh() -> void:
	for bus in Language.BUSES:
		volumes[bus].text = "%d%%" % Language.volumes[bus]
	options[Option.LOCALE].text = "English"
	options[Option.SUBTITLES].text = "On" if Language.subtitles else "Off"
	options[Option.FULLSCREEN].text = "On" if Language.fullscreen else "Off"
	for value in volumes.values() + options.values():
		value.get_parent().accessibility_description = tr(value.text)


func advance() -> void:
	get_viewport().gui_get_focus_owner().find_next_valid_focus().grab_focus()


func adjust_volume(event: InputEvent, slider: HSlider) -> void:
	var right := event.is_action_pressed("ui_right", true)
	if not right and not event.is_action_pressed("ui_left", true):
		return
	accept_event()
	slider.value += slider.step * (1 if right else -1)


func adjust_option(event: InputEvent, option: Option) -> void:
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		accept_event()
		toggle(option)


func change_volume(amount: float, bus: StringName) -> void:
	Language.set_volume(bus, int(amount))
	refresh()


func toggle(option: Option) -> void:
	var selected := options[option].get_parent() as Button
	match option:
		Option.LOCALE:
			var english := TranslationServer.get_locale() == Language.ENGLISH
			TranslationServer.set_locale(Language.TRADITIONAL_CHINESE if english else Language.ENGLISH)
		Option.SUBTITLES:
			Language.subtitles = not Language.subtitles
		Option.FULLSCREEN:
			Language.set_fullscreen(not Language.fullscreen)
	refresh()
	selected.grab_focus()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		accept_event()
		cancel()


func cancel() -> void:
	TranslationServer.set_locale(original_locale)
	Language.subtitles = original_subtitles
	Language.set_fullscreen(original_fullscreen)
	for bus in original_volumes:
		Language.set_volume(bus, original_volumes[bus])
	close()


func apply() -> void:
	if Language.save_preference() != OK:
		error_label.show()
		return
	close()


func close() -> void:
	hide()
	closed.emit()
	queue_free()
