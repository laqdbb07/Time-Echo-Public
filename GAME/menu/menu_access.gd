extends RefCounted
## 只讀持久進度。重玩來源只附在這次建立的場景，不寫進存檔。

var calibrated := false
var intro_started := false
var credits_finished := false


func _init(path: String) -> void:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return
	calibrated = flag(config, "calibrated")
	intro_started = flag(config, "intro_started")
	credits_finished = flag(config, "credits_finished")


func flag(config: ConfigFile, key: String) -> bool:
	var value: Variant = config.get_value("progress", key, false)
	return value is bool and value


func start_path(calibration: String, first_level: String) -> String:
	return calibration if available(calibration) and not calibrated else first_level


func can_watch_ending(path: String) -> bool:
	return credits_finished and available(path)


func available(path: String) -> bool:
	return not path.is_empty() and ResourceLoader.exists(path, "PackedScene")


static func replay_calibration(tree: SceneTree, path: String) -> Error:
	var scene := load(path) as PackedScene
	if scene == null:
		return ERR_CANT_OPEN
	var room := scene.instantiate()
	room.set_meta(&"from_level_select", true)
	return tree.change_scene_to_node(room)
