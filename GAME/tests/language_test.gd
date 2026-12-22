extends SceneTree
## Godot --headless --path GAME --fixed-fps 60 --script res://tests/language_test.gd
## Test the UI route here. The individual level suites solve the actual puzzles.

const MENU := "res://main_menu.tscn"
const LEVELS := preload("res://level_catalog.gd").LEVELS
const LANGUAGE := preload("res://language.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	# 此測試由主選單開始，首次啟動另由過場測試涵蓋。
	root.get_node("Language").starting_up = false
	create_timer(30.0).timeout.connect(func(): quit(1))
	var language := root.get_node("Language") as LANGUAGE
	# Never read back or overwrite a player's preference during the test.
	language.preferences_path = "user://language-test-%s.cfg" % Time.get_ticks_usec()
	TranslationServer.set_locale("zh_TW")
	language.load_preference()
	check(TranslationServer.get_locale() == "en", "English on a fresh start")
	change_scene_to_file(MENU)
	await scene_changed
	await process_frame
	check(focus_text() == "Start Game", "English home")
	for i in 3:
		await key(KEY_DOWN)
	check(focus_text() == "Settings", "鍵盤可開啟設定")
	if failures:
		quit(1)
		return
	await key(KEY_ENTER)
	for i in 3:
		await key(KEY_DOWN)
	check(focus_text() == "Language", "以鍵盤選擇語言")
	await key(KEY_ENTER)
	check(focus_text() == "語言" and has_text("繁體中文") and has_text("字幕"), "切換語言保留原焦點")
	for i in 3:
		await key(KEY_DOWN)
	check(focus_text() == "套用", "鍵盤套用")
	await key(KEY_ENTER)
	check(focus_text() == "設定" and has_text("開始"), "回到主選單的設定")
	TranslationServer.set_locale("en")
	language.load_preference()
	check(TranslationServer.get_locale().begins_with("zh"), "Saved Traditional Chinese preference")
	check(TranslationServer.translate("Stand just left of the first box and press Q to record Echo 1.")
		== "站在第一個箱子左邊，按 Q 錄製分身 1。", "Recording hint")
	await key(KEY_UP)
	await key(KEY_ENTER)
	check(has_text("空白鍵") and has_text("跳躍") and has_text("暫停或恢復"), "Localized controls")
	await key(KEY_ENTER)
	check(focus_text() == "玩法", "返回原本的玩法按鈕")
	await key(KEY_UP)
	await key(KEY_ENTER)
	check(focus_text() == "校準實驗", "校準入口")
	await key(KEY_DOWN)
	check(focus_text() == "初次回響" and has_text("最後的實驗"), "Localized level list")
	await key(KEY_ENTER)
	await exercise_route(true)
	if failures == 0:
		for i in 3:
			await key(KEY_DOWN)
		await key(KEY_ENTER)
		for i in 3:
			await key(KEY_DOWN)
		await key(KEY_LEFT)
		check(focus_text() == "Language" and has_text("English"), "切回英文不失焦")
		for i in 3:
			await key(KEY_DOWN)
		await key(KEY_ENTER)
		TranslationServer.set_locale("zh_TW")
		language.load_preference()
		check(TranslationServer.get_locale() == "en", "Saved English preference")
		for i in 3:
			await key(KEY_UP)
		await key(KEY_ENTER)
		if await entered("res://calibration.tscn"):
			await key(KEY_ESCAPE)
			for step in 3:
				await key(KEY_DOWN)
			await key(KEY_ENTER)
		await exercise_route(false)
	var invalid := ConfigFile.new()
	invalid.set_value("interface", "language", 7)
	invalid.save(language.preferences_path)
	TranslationServer.set_locale("zh_TW")
	language.load_preference()
	check(TranslationServer.get_locale() == "en", "Unknown preference falls back to English")
	if FileAccess.file_exists(language.preferences_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(language.preferences_path))
	print("Language: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func exercise_route(chinese: bool) -> void:
	for index in LEVELS.size():
		if not await entered(LEVELS[index].scene):
			return
		var status: Control = current_scene.get_node("EchoStatus/Status")
		check(("分身 1：空白" if chinese else "Echo 1: Empty") in status.accessibility_description, "Fresh HUD")
		if index == 0:
			check(has_text("按 A／D 移動，空白鍵跳躍。" if chinese else "Move with A / D and jump with Space."), "First hint")
			await key(KEY_Q)
			check(("錄製中" if chinese else "Recording") in status.accessibility_description, "Recording countdown")
			await key(KEY_ESCAPE)
			check(paused and focus_text() == ("繼續遊戲" if chinese else "Resume"), "Pause")
			var frozen := status.accessibility_description
			for tick in 10:
				await physics_frame
			check(frozen == status.accessibility_description, "Pause freezes the localized HUD")
			await key(KEY_ENTER)
			await key(KEY_Q)
			check(("就緒" if chinese else "Ready") in status.accessibility_description, "Stop recording")
			var door := current_scene.get_node("TimedDoor")
			door.open()
			check(door.countdown.text == ("5 秒" if chinese else "5 s"), "Timed door countdown")
			current_scene.get_node("LevelFlow").show_game_over()
			check(has_text("挑戰失敗" if chinese else "Game Over"), "Failure")
			var previous := current_scene.get_instance_id()
			await key(KEY_ENTER)
			if not await entered(LEVELS[index].scene, previous):
				return
		elif index == 1:
			check(has_text("出口" if chinese else "EXIT"), "Exit sign")
		else:
			var door := current_scene.get_node("TimedDoor1" if index == 2 else "TimedDoor2")
			door.open()
			check(door.countdown.text == ("3 秒" if chinese else "3 s"), "Localized switch countdown")
		if index == 2:
			await key(KEY_M)
			check(paused and has_text("關卡總覽　·　已暫停　·　M 繼續" if chinese else "Level Overview    ·    Paused    ·    M to resume"), "Overview")
			await key(KEY_M)
		current_scene.get_node("LevelFlow").complete_level()
		check(paused and current_scene.has_node("Exit/ExitSequence"), "英繁皆自動進門")
		check(focus_text().is_empty() and not has_text("下一關" if chinese else "Next Level"), "演出期間不顯示通關選單")
	if await entered("res://cinema/ending.tscn"):
		check(not paused and not current_scene.replay, "通關進正式告別")
		current_scene.elapsed = current_scene.END_LENGTH - 0.05
	if await entered(MENU):
		check(not paused and focus_text() == ("開始" if chinese else "Start Game"), "Language survives scene changes")


func entered(path: String, previous := 0) -> bool:
	for tick in 132:
		if current_scene != null and current_scene.scene_file_path == path and current_scene.get_instance_id() != previous:
			for frame in 4:
				await physics_frame
			check(true, path)
			return true
		await process_frame
	check(false, "Expected " + path)
	return false


func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		for frame in 3:
			await physics_frame


func focus_text() -> String:
	var button := root.gui_get_focus_owner() as Button
	return button.tr(button.text) if button else ""


func has_text(expected: String) -> bool:
	for node in current_scene.find_children("*", "Control", true, false):
		if (node is Label or node is Button) and node.is_visible_in_tree() and node.tr(node.text) == expected:
			return true
	return false


func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", description)
