extends CanvasLayer
## Owns pause, result screens, and scene transitions for the current level.

signal result_shown(success: bool)
signal listening_changed(mode: StringName)

const CATALOG := preload("res://level_catalog.gd")
const DEPARTURE := preload("res://exit_sequence.gd")
const EXIT_SCRIPT := preload("res://exit.gd")
const UI := preload("res://lab_ui.gd")
const DETAILS := preload("res://pause_details.gd")
const SETTINGS := preload("res://menu/settings.gd")
const FOCUS_CAMERA := preload("res://focus_camera.gd")
const ENDING := "res://cinema/ending.tscn"
const MAIN_MENU := "res://main_menu.tscn"

@export var player: EchoCharacter
@export var exit: EXIT_SCRIPT
@export var completion_title := "Level Clear"
@export var completion_detail := "You reached the exit."

var level_completed := false
var game_over := false
var transition_pending := false
var restarting := false
var feedback: Label
var pause_menu: ColorRect
var settings: SETTINGS
var overview_caption: Label
@onready var camera := get_node_or_null("../LevelCamera") as FOCUS_CAMERA


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	player.restart_requested.connect(on_player_restart_requested)
	player.crushed.connect(show_game_over)
	exit.level_completed.connect(complete_level)
	if camera:
		overview_caption = UI.label("Level Overview    ·    Paused    ·    M to resume", 16, UI.CYAN)
		overview_caption.name = "OverviewCaption"
		overview_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		overview_caption.hide()
		add_child(overview_caption)
		overview_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		overview_caption.offset_top = -114
		overview_caption.offset_bottom = -85


func _unhandled_input(event: InputEvent) -> void:
	if settings != null:
		return
	if transition_pending or (level_completed and camera):
		return
	if level_completed or game_over:
		if event.is_action_pressed("restart"):
			get_viewport().set_input_as_handled()
			restart_level()
		return
	if player.is_restarting:
		return
	if camera:
		if not get_tree().paused and event.is_action_pressed("switch_view"):
			get_viewport().set_input_as_handled()
			camera.toggle_view()
			return
		if event.is_action_pressed("level_overview"):
			get_viewport().set_input_as_handled()
			if pause_menu == null:
				overview_caption.visible = not overview_caption.visible
				camera.set_overview(overview_caption.visible)
				get_tree().paused = overview_caption.visible
				listening_changed.emit(&"overview" if overview_caption.visible else &"play")
			return
		if overview_caption.visible:
			return
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if pause_menu == null:
		pause_level()
	else:
		resume_level()


func pause_level() -> void:
	listening_changed.emit(&"pause")
	get_tree().paused = true
	var hud = get_parent().echo_status
	hud.refresh()
	get_node("../EchoStatus").hide()
	pause_menu = add_overlay(Color("#050c18da"))
	build_pause_menu(0, false)


func build_pause_menu(page: int, returning: bool) -> void:
	var log := DETAILS.new(get_parent().echo_status)
	log.show_page(page)
	var actions := add_menu_card(pause_menu, "Paused", "Esc: Resume", log)
	var resume := UI.button("Resume", resume_level)
	actions.add_child(resume)
	actions.add_child(UI.button("Restart Level", restart_level))
	var options := UI.button("Settings", open_settings.bind(log))
	actions.add_child(options)
	add_pause_actions(actions)
	actions.add_child(UI.button("Main Menu", request_transition.bind(MAIN_MENU)))
	add_transition_feedback(actions)
	if returning:
		options.grab_focus()
	else:
		resume.grab_focus()


func add_pause_actions(_actions: VBoxContainer) -> void:
	pass


func open_settings(log: DETAILS) -> void:
	var page := log.page
	pause_menu.hide()
	settings = SETTINGS.new()
	settings.closed.connect(restore_pause.bind(page))
	add_child(settings)


func restore_pause(page: int) -> void:
	# 重建當頁的動態文字，保留原本凍結的雙槽時間軸。
	pause_menu.queue_free()
	pause_menu = add_overlay(Color("#050c18da"))
	settings = null
	build_pause_menu(page, true)


func resume_level() -> void:
	if transition_pending:
		return
	close_pause_menu()
	listening_changed.emit(&"play")
	get_tree().paused = false


func close_pause_menu() -> void:
	if settings != null:
		settings.cancel()
	if pause_menu != null:
		get_node("../EchoStatus").show()
		pause_menu.hide()
		pause_menu.queue_free()
		pause_menu = null
		feedback = null


func complete_level() -> void:
	if level_completed or game_over or transition_pending:
		return
	level_completed = true
	# 舊測試房沒有正式關卡的鏡頭與出口。
	if not camera:
		show_result(completion_title, completion_detail)
		return
	result_shown.emit(true)
	get_tree().paused = true
	get_node("../EchoStatus").hide()
	get_parent().effects.hide()
	var shot := DEPARTURE.new()
	exit.add_child(shot)
	shot.prepare(player, camera)
	var cover := add_overlay(Color.BLACK)
	cover.modulate.a = 0.0
	var path := CATALOG.next_scene(get_parent().scene_file_path)
	if get_parent().scene_file_path == CATALOG.LEVELS[-1].scene:
		path = ENDING
	elif path.is_empty():
		path = MAIN_MENU
	var film := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel()
	film.tween_method(shot.update_shot, 0.0, DEPARTURE.DURATION, DEPARTURE.DURATION)
	film.tween_property(cover, "modulate:a", 1.0, 0.37).set_delay(DEPARTURE.DURATION - 0.37)
	film.chain().tween_callback(request_transition.bind(path))


func show_game_over() -> void:
	if level_completed or game_over or transition_pending:
		return
	game_over = true
	show_result("Game Over", "The door crushed the player.")


func show_result(title: String, detail: String) -> void:
	result_shown.emit(level_completed)
	if overview_caption != null:
		overview_caption.hide()
	close_pause_menu()
	get_tree().paused = true

	add_retry_menu(title, detail)


func add_overlay(color: Color) -> ColorRect:
	var dim := ColorRect.new()
	dim.color = color
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return dim


func add_menu_card(dim: ColorRect, title: String, subtitle: String, side_panel: Control = null) -> VBoxContainer:
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 40)
	var center := UI.centered(dim, content)
	if game_over:
		# 讓門檻、箱子和本體留在失敗卡的另一側。
		if player.get_global_transform_with_canvas().origin.x < get_viewport().get_visible_rect().size.x / 2:
			center.anchor_left = 0.52
		else:
			center.anchor_right = 0.48
	var actions := UI.column(254 if side_panel else 368, 10)
	content.add_child(actions)
	if side_panel:
		content.add_child(side_panel)
	var accent := Color("#ff8e86") if game_over else UI.CYAN
	for i in CATALOG.LEVELS.size():
		var entry: Dictionary = CATALOG.LEVELS[i]
		if get_parent().scene_file_path == entry.scene:
			actions.add_child(UI.label("%02d    /    %s" % [i + 1, tr(entry.title)], 16, accent, 21))
	actions.add_child(UI.heading(title, accent))
	actions.add_child(UI.label(subtitle, 16, accent if game_over else UI.MUTED, 24))
	actions.add_child(HSeparator.new())
	return actions


func add_transition_feedback(actions: VBoxContainer) -> void:
	feedback = UI.label("", 16, Color("#ffd779"))
	feedback.hide()
	actions.add_child(feedback)


func restart_level() -> void:
	request_transition("")


func on_player_restart_requested() -> void:
	# If a result is already on screen this tick, wait for a result-screen action.
	if not level_completed and not game_over:
		restart_level()


func request_transition(path: String) -> void:
	if transition_pending:
		return
	transition_pending = true
	apply_transition.call_deferred(path)


func apply_transition(path: String) -> void:
	var tree := get_tree()
	restarting = path.is_empty()
	if path.is_empty():
		EchoCharacter.consume_restart_press()
	var result: Error
	if path == ENDING and level_completed:
		var scene := load(ENDING) as PackedScene
		if scene:
			var ending := scene.instantiate()
			ending.set_meta(&"escaped", true)
			result = tree.change_scene_to_node(ending)
			if result != OK:
				ending.free()
		else:
			result = ERR_CANT_OPEN
	else:
		result = reload_room() if path.is_empty() else tree.change_scene_to_file(path)
	if result == OK:
		if level_completed and not path.is_empty() and path != ENDING:
			tree.scene_changed.connect(fade_in.bind(tree, path), CONNECT_ONE_SHOT)
		tree.paused = false
		return
	transition_pending = false
	restarting = false
	player.is_restarting = false
	push_error("Scene transition failed: %s" % error_string(result))
	if level_completed and camera and not is_instance_valid(feedback):
		# 載入失敗仍須有回主選單或重試的途徑。
		tree.paused = true
		add_retry_menu(completion_title, "")
	if feedback != null:
		feedback.text = tr("Could not change scenes (%s).") % error_string(result)
		feedback.show()


func reload_room() -> Error:
	return get_tree().reload_current_scene()


func add_retry_menu(title: String, detail: String) -> void:
	var actions := add_menu_card(add_overlay(Color("#080f1c86")), title, detail)
	var retry := UI.button("Restart Level", restart_level)
	actions.add_child(retry)
	actions.add_child(UI.button("Main Menu", request_transition.bind(MAIN_MENU)))
	add_transition_feedback(actions)
	retry.grab_focus()


static func fade_in(tree: SceneTree, path: String) -> void:
	var level := tree.current_scene
	if level == null or level.scene_file_path != path:
		return
	var cover := ColorRect.new()
	cover.name = "ArrivalFade"
	cover.color = Color.BLACK
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hud := level.get_node_or_null("EchoStatus")
	(hud if hud else level).add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fade := cover.create_tween()
	fade.tween_property(cover, "color:a", 0.0, 0.42)
	fade.tween_callback(cover.queue_free)
