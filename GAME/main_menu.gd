extends Control

const CATALOG := preload("res://level_catalog.gd")
const UI := preload("res://lab_ui.gd")
const ACCESS := preload("res://menu/menu_access.gd")
const SETTINGS := preload("res://menu/settings.gd")
const OBSERVATORY := preload("res://menu/observatory.gd")
const WORDMARK := preload("res://menu/wordmark.gd")
const HELP := preload("res://menu/controls.gd")
const CALIBRATION_PREVIEW := preload("res://menu/calibration.png")
const PREVIEWS := [
	preload("res://menu/scene0.png"), preload("res://menu/scene1.png"),
	preload("res://menu/scene2.png"), preload("res://menu/scene3.png"),
]

@export_file("*.tscn") var calibration_scene := ""
@export_file("*.tscn") var intro_scene := ""
@export_file("*.tscn") var ending_scene := ""

var home := UI.column(472, 8)
var access: ACCESS
var subpage: Control
var origin: Button
var feedback := UI.label("", 16, Color("#ffd779"))
var transition_pending := false


func _ready() -> void:
	preload("res://audio/afterimage.gd").clear_handoffs(get_tree())
	access = ACCESS.new(Language.preferences_path)
	var background := OBSERVATORY.new(access.credits_finished)
	add_child(background)
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var layout := CenterContainer.new()
	add_child(layout)
	layout.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	layout.anchor_right = 0.55
	layout.add_child(home)
	home.add_child(WORDMARK.new())
	var start := UI.button("Start Game", enter_level.bind(access.start_path(calibration_scene, CATALOG.LEVELS[0].scene)))
	home.add_child(start)
	home.add_child(UI.button("Level Select", show_levels))
	home.add_child(UI.button("How to Play", show_controls))
	home.add_child(UI.button("Settings", show_settings))
	if access.available(intro_scene):
		home.add_child(UI.button("Watch Intro", enter_level.bind(intro_scene)))
	if access.can_watch_ending(ending_scene):
		home.add_child(UI.button("Watch Ending", enter_level.bind(ending_scene)))
	home.add_child(UI.button("Quit", get_tree().quit))
	feedback.hide()
	home.add_child(feedback)
	home.add_child(UI.label("↑ ↓   Navigate       Enter   Select", 16, UI.MUTED, 21))
	if Language.starting_up and not access.intro_started and access.available(intro_scene):
		hide()
		launch_intro.call_deferred(start)
	else:
		start_menu_music()
		start.grab_focus()


func launch_intro(start: Button) -> void:
	enter_level(intro_scene)
	if not transition_pending:
		show()
		start_menu_music()
		start.grab_focus()


func start_menu_music() -> void:
	var music := AudioStreamPlayer.new()
	music.name = "MenuMusic"
	music.bus = &"Music"
	var track := "dawn" if access.credits_finished else "cold"
	music.stream = load("res://audio/music/%s.ogg" % track)
	add_child(music)
	music.play()


func _unhandled_input(event: InputEvent) -> void:
	if subpage and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		show_home()


func show_home() -> void:
	feedback.hide()
	if feedback.get_parent() != home:
		feedback.reparent(home, false)
	subpage.hide()
	if not subpage is SETTINGS:
		subpage.queue_free()
	subpage = null
	home.show()
	origin.grab_focus()


func show_subpage(content: Control) -> void:
	origin = get_viewport().gui_get_focus_owner() as Button
	home.hide()
	subpage = ColorRect.new()
	subpage.color = Color("#030b17ae")
	add_child(subpage)
	subpage.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UI.centered(subpage, content)


func show_settings() -> void:
	origin = get_viewport().gui_get_focus_owner() as Button
	home.hide()
	var settings := SETTINGS.new()
	subpage = settings
	settings.closed.connect(show_home)
	add_child(settings)


func show_levels() -> void:
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 42)
	show_subpage(content)
	var actions := UI.column(330)
	content.add_child(actions)
	actions.add_child(UI.heading("Level Select"))
	var preview := TextureRect.new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size = Vector2(576, 267)
	preview.size_flags_vertical = SIZE_SHRINK_CENTER
	content.add_child(preview)
	var first: Button
	if access.available(calibration_scene):
		first = UI.button("Calibration", enter_level.bind(calibration_scene, true), "00")
		first.focus_entered.connect(preview.set_texture.bind(CALIBRATION_PREVIEW))
		first.gui_input.connect(preview_on_motion.bind(first))
		actions.add_child(first)
	for i in CATALOG.LEVELS.size():
		var level: Dictionary = CATALOG.LEVELS[i]
		var choice := UI.button(level.title, enter_level.bind(level.scene), "%02d" % (i + 1))
		choice.focus_entered.connect(preview.set_texture.bind(PREVIEWS[i]))
		choice.gui_input.connect(preview_on_motion.bind(choice))
		actions.add_child(choice)
		if first == null:
			first = choice
	actions.add_child(UI.button("Main Menu", show_home))
	feedback.reparent(actions, false)
	first.grab_focus()


func preview_on_motion(event: InputEvent, choice: Button) -> void:
	if event is InputEventMouseMotion and not event.relative.is_zero_approx():
		choice.grab_focus()


func show_controls() -> void:
	var content := UI.column(0, 14)
	show_subpage(content)
	content.add_child(UI.heading("How to Play"))
	content.add_child(HELP.new())
	var back := UI.button("Main Menu", show_home)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	content.add_child(back)
	back.grab_focus()


func enter_level(path: String, replay := false) -> void:
	if transition_pending:
		return
	transition_pending = true
	var result := ACCESS.replay_calibration(get_tree(), path) if replay else get_tree().change_scene_to_file(path)
	if result != OK:
		transition_pending = false
		feedback.text = tr("Could not load the level (%s).") % error_string(result)
		feedback.show()
