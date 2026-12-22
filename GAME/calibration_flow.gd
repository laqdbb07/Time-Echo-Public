extends "res://level_flow.gd"
## 從「選關」重玩時，重來沿用原入口。離開不寫進度，跳過和完成各自只切換一次。

const ACCESS := preload("res://menu/menu_access.gd")
@onready var replay := bool(get_parent().get_meta(&"from_level_select", false))


func add_pause_actions(actions: VBoxContainer) -> void:
	actions.add_child(UI.button("Skip Tutorial", finish_tutorial.bind(true)))


func reload_room() -> Error:
	if replay:
		return ACCESS.replay_calibration(get_tree(), get_parent().scene_file_path)
	return super.reload_room()


func complete_level() -> void:
	if not game_over and not transition_pending and not level_completed:
		get_parent().unlock()


func finish_tutorial(skipped := false) -> void:
	if transition_pending or level_completed or game_over:
		return
	var result := Language.mark_calibrated()
	if result != OK:
		push_warning("校準進度無法寫入：%s" % error_string(result))
	# 正常走完教學一律接第一關。選關重玩時主動略過仍回主選單。
	level_completed = not skipped
	request_transition(MAIN_MENU if replay and skipped else CATALOG.LEVELS[0].scene)
