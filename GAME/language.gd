extends Node
## 沿用舊語系設定檔。設定頁可即時試用，只有套用才寫入。

const ENGLISH := "en"
const TRADITIONAL_CHINESE := "zh_TW"
const BUSES := [&"Music", &"SFX", &"Voice"]

var preferences_path := "user://language.cfg"
var subtitles := true
var starting_up := true
var volumes: Dictionary[StringName, int] = {}
var fullscreen := false
var _window_rect := Rect2i()
var _window_mode := Window.MODE_WINDOWED


func _enter_tree() -> void:
	load_preference()
	get_tree().scene_changed.connect(func(): starting_up = false, CONNECT_ONE_SHOT)


func load_preference() -> void:
	var config := ConfigFile.new()
	config.load(preferences_path)
	var locale: Variant = config.get_value("interface", "language", ENGLISH)
	TranslationServer.set_locale(TRADITIONAL_CHINESE if locale is String and locale == TRADITIONAL_CHINESE else ENGLISH)
	var captions: Variant = config.get_value("interface", "subtitles", true)
	subtitles = captions if captions is bool else true
	for bus in BUSES:
		var value: Variant = config.get_value("audio", bus, 100)
		set_volume(bus, value if value is int else 100)
	var saved: Variant = config.get_value("interface", "fullscreen", false)
	set_fullscreen(saved is bool and saved)


func set_volume(bus: StringName, percent: int) -> void:
	var index := AudioServer.get_bus_index(bus)
	var value := clampi(percent, 0, 100)
	volumes[bus] = value
	if index < 0:
		return
	if value > 0:
		AudioServer.set_bus_volume_db(index, linear_to_db(value / 100.0))
	AudioServer.set_bus_mute(index, value == 0)


func set_fullscreen(enabled: bool) -> void:
	var window := get_window()
	fullscreen = enabled
	if DisplayServer.get_name() == "headless":
		return
	var was_full := window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	if enabled == was_full:
		return
	if enabled:
		_window_mode = window.mode
		_window_rect = Rect2i(window.position, window.size)
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = _window_mode
		if _window_mode == Window.MODE_WINDOWED and _window_rect.has_area():
			window.size = _window_rect.size
			window.position = _window_rect.position


func save_preference() -> Error:
	var config := ConfigFile.new()
	if FileAccess.file_exists(preferences_path):
		var existing := config.load(preferences_path)
		if existing != OK:
			return existing
	config.set_value("interface", "language", TranslationServer.get_locale())
	config.set_value("interface", "subtitles", subtitles)
	config.set_value("interface", "fullscreen", fullscreen)
	for bus in BUSES:
		config.set_value("audio", bus, volumes[bus])
	return store_config(config)


func mark_calibrated() -> Error:
	return mark_progress("calibrated")


func mark_progress(key: String) -> Error:
	var config := ConfigFile.new()
	if FileAccess.file_exists(preferences_path):
		var result := config.load(preferences_path)
		if result != OK:
			return result
	config.set_value("progress", key, true)
	return store_config(config)


func store_config(config: ConfigFile) -> Error:
	var temp := preferences_path + ".tmp"
	var result := config.save(temp)
	if result != OK:
		return result
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(preferences_path))
