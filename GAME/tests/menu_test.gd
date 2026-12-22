extends "res://tests/language_test.gd"
## 沿用語系測試的正式場景、按鍵與焦點讀取。只寫獨立的測試檔。

const ACCESS := preload("res://menu/menu_access.gd")
const OBSERVATORY := preload("res://menu/observatory.gd")
var preferences: LANGUAGE


func run() -> void:
	# 此測試由主選單開始，首次啟動另由過場測試涵蓋。
	root.get_node("Language").starting_up = false
	create_timer(90.0).timeout.connect(func(): quit(1))
	preferences = root.get_node("Language")
	preferences.preferences_path = "user://menu-test-%s.cfg" % Time.get_ticks_usec()
	preferences.load_preference()
	await test_home()
	await test_audio_settings()
	await test_pause()
	await test_fail_and_clear()
	await test_progress()
	if FileAccess.file_exists(preferences.preferences_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(preferences.preferences_path))
	print("Menus: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func go(path: String) -> void:
	paused = false
	change_scene_to_file(path)
	await scene_changed
	await frames(8)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func down(count: int) -> void:
	for i in count:
		await key(KEY_DOWN)


func check_type(page: String) -> void:
	var count := 0
	var problems: Array[String] = []
	for item in current_scene.find_children("*", "Control", true, false):
		if not (item is Label or item is Button) or not item.is_visible_in_tree():
			continue
		var font: Font = item.get_theme_font("font")
		var size: int = item.get_theme_font_size("font_size")
		var caption: String = item.tr(item.text)
		if caption.is_empty():
			continue
		count += 1
		if not font.resource_path.begins_with("res://fonts/") or size not in [12, 16, 24, 36]:
			problems.append(caption)
		for ch in caption:
			if not font.has_char(ch.unicode_at(0)):
				problems.append(ch)
	check(count > 0 and problems.is_empty(), "%s 使用內附像素字且無缺字 %s" % [page, problems])


func test_home() -> void:
	await go(MENU)
	check_type("主選單")
	check(focus_text() == "Start Game", "新進度預選開始")
	check(has_text("Watch Intro") and not has_text("Watch Ending"), "開場可重播，結尾尚未解鎖")
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	check(focus_text() == "Calibration", "校準是選關的第 00 關")
	await key(KEY_DOWN)
	check_type("選關")
	for i in LEVELS.size():
		check(focus_text() == LEVELS[i].title, "四關均可用鍵盤選取 %d" % i)
		await key(KEY_DOWN)
	await key(KEY_ESCAPE)
	check(focus_text() == "Level Select", "第四關之後按 Esc 回到選關")
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	check(has_text("Esc") and has_text("Pause for overview"), "玩法含暫停與總覽")
	check(has_text("Skip Calibration") and has_text("Reveal the next hint in levels 1-4"), "玩法區分教學跳過與正式關卡提示")
	check_type("玩法")
	TranslationServer.set_locale("zh_TW")
	await frames(2)
	check_type("繁中玩法")
	TranslationServer.set_locale("en")
	await key(KEY_ESCAPE)
	check(focus_text() == "How to Play", "玩法 Esc 返回原按鈕")
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	await key(KEY_LEFT)
	await down(3)
	await key(KEY_RIGHT)
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	await key(KEY_ESCAPE)
	check(focus_text() == "Settings" and preferences.subtitles, "Esc 捨棄語言與字幕，返回設定")
	check(preferences.volumes[&"Music"] == 100, "取消還原配樂")


func test_audio_settings() -> void:
	await key(KEY_ENTER)
	check_type("設定")
	for bus in LANGUAGE.BUSES:
		var index := AudioServer.get_bus_index(bus)
		check(index > 0, "%s 匯流排" % bus)
		for i in 20:
			await key(KEY_LEFT)
		check(AudioServer.is_bus_mute(index), "%s 歸零靜音" % bus)
		await key(KEY_RIGHT)
		check(not AudioServer.is_bus_mute(index), "%s 非零解除靜音" % bus)
		check(is_equal_approx(AudioServer.get_bus_volume_db(index), -26.0206), "%s 線性 5%%" % bus)
		await key(KEY_DOWN)
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	await down(2)
	await key(KEY_ENTER)
	check(focus_text() == "Settings", "套用回主選單")
	preferences.load_preference()
	check(not preferences.subtitles, "重讀字幕關閉")
	for bus in LANGUAGE.BUSES:
		check(preferences.volumes[bus] == 5, "重讀 %s" % bus)


func open_paused_settings() -> void:
	await key(KEY_ESCAPE)
	await down(2)
	await key(KEY_ENTER)
	check(focus_text() == "Music" and paused, "暫停開設定")


func test_pause() -> void:
	await go(LEVELS[3].scene)
	var score: AudioStreamPlayer = current_scene.get_node("LevelAudio").music
	var player_count := root.find_children("*", "AudioStreamPlayer", true, false).size()
	await key(KEY_Q)
	for i in 14:
		await key(KEY_E)
	await key(KEY_ESCAPE)
	await key(KEY_RIGHT)
	var n: int = current_scene.recording.inputs.size()
	await down(2)
	await key(KEY_ENTER)
	await key(KEY_LEFT)
	await frames(610)
	check(paused and current_scene.recording.inputs.size() == n, "錄製停在原幀")
	check(not score.stream_paused and is_equal_approx(score.volume_db, score.track_db - 5.25), "設定頁仍隔窗續播")
	await key(KEY_ESCAPE)
	var log = current_scene.get_node("LevelFlow").pause_menu.find_child("InputLog", true, false)
	check(log.page == 1 and log.times(0, true).size() == 2, "保留原明細頁與按鍵")
	check(focus_text() == "Settings" and paused, "Esc 回暫停頁原焦點")
	check_type("暫停與時間明細")
	await key(KEY_ESCAPE)
	await key(KEY_Q)
	await key(KEY_F)
	var hud = current_scene.echo_status
	check("blocked" in hud.feedback, "原地啟動被本體擋住")
	await open_paused_settings()
	await down(3)
	await key(KEY_ENTER)
	await down(3)
	await key(KEY_ENTER)
	check(paused and focus_text() == "設定" and has_text("按鍵時刻（秒）"), "繁中套用後仍停在暫停頁")
	check_type("繁中暫停與時間明細")
	await key(KEY_ESCAPE)
	check("本體" in hud.feedback and "鎖定" in hud.notice, "受阻者與鎖定提醒跟隨語言")
	check(root.find_children("*", "AudioStreamPlayer", true, false).size() == player_count, "切頁不增加播放器")
	await key(KEY_ESCAPE)
	await key(KEY_ENTER)
	TranslationServer.set_locale("en")
	await go(LEVELS[3].scene)
	var slot = current_scene.slots[0]
	slot.origin = Vector2(650, 584)
	for i in 90:
		slot.inputs.append({"dir": 0.0, "jump": false, "interact": false})
	await key(KEY_F)
	var door = current_scene.timed_doors[0]
	door.open()
	for holding in [false, true]:
		if holding:
			await frames(122)
		await open_paused_settings()
		var echo: EchoCharacter = slot.echo
		var tick := echo.hold_frames_left() if holding else echo.replay_frames_left()
		var left: float = door.timer.time_left
		var music: AudioStreamPlayer = current_scene.get_node("LevelAudio").music
		await key(KEY_LEFT)
		await frames(205)
		check(tick > 0 and tick == (echo.hold_frames_left() if holding else echo.replay_frames_left()),
			"停留不扣時" if holding else "回放不扣時")
		check(left > 0 and door.timer.time_left == left and not music.stream_paused, "門暫停，配樂繼續")
		if holding:
			check(is_equal_approx(music.volume_db, music.track_db - 5.25 - 4.15), "暫停與最後一秒警告分開降低增益")
		await down(6)
		await key(KEY_ENTER)
		check(paused and focus_text() == "Settings", "設定套用仍暫停")
		await key(KEY_ESCAPE)
		check(not paused and door.timer.time_left < left and not music.stream_paused, "門與配樂恢復")
	await frames(80)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Music")), "警告結束保留靜音")


func test_fail_and_clear() -> void:
	await go(LEVELS[0].scene)
	var door = current_scene.timed_door
	door.open()
	current_scene.player.reset_to(door.global_position)
	await frames(5)
	door.close()
	await frames(3)
	check(paused and has_text("The door crushed the player.") and focus_text() == "Restart Level", "夾死原因與預選重來")
	check_type("失敗")
	var cards := current_scene.get_node("LevelFlow").find_children("*", "PanelContainer", true, false)
	var position: Vector2 = current_scene.player.get_global_transform_with_canvas().origin
	check(cards.size() == 1 and not cards[0].get_global_rect().grow(32).has_point(position), "失敗卡不遮住本體")
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	check(current_scene.scene_file_path == MENU and not paused, "失敗返回主選單")
	for i in 3:
		await go(LEVELS[i].scene)
		var flow := current_scene.get_node("LevelFlow")
		var entry: Rect2 = current_scene.get_node("Exit/Marker").get_global_rect()
		current_scene.player.reset_to(Vector2(entry.position.x - 14, entry.end.y - 16))
		await key(KEY_V)
		var clears := [0]
		flow.result_shown.connect(func(success): clears[0] += int(success))
		flow.complete_level()
		flow.complete_level()
		check(paused and clears[0] == 1 and focus_text().is_empty(), "第 %d 關通關只觸發一次，沒有選單" % (i + 1))
		var frozen: Vector2 = current_scene.player.position
		var actor: Sprite2D = current_scene.player.rescuer
		for code in [KEY_R, KEY_ESCAPE, KEY_ENTER, KEY_M, KEY_V, KEY_Q, KEY_F, KEY_SPACE, KEY_D, KEY_H]:
			await key(code)
			check(root.get_visible_rect().encloses(actor.get_global_transform_with_canvas() * actor.get_rect()), "從全景推近時仍看得到進門位置")
		check(paused and focus_text().is_empty() and current_scene.player.position == frozen and not flow.pause_menu, "過場鎖住操作")
		check(is_zero_approx(actor.modulate.a) and not current_scene.get_node("EchoStatus").visible, "走入門內後角色與介面已收起")
		check(await entered(LEVELS[i + 1].scene) and not paused and current_scene.get_node("EchoStatus").has_node("ArrivalFade"), "自動淡入下一關")
		await frames(30)
		check(not current_scene.get_node("EchoStatus").has_node("ArrivalFade"), "淡入結束沒有殘留遮罩")
		await key(KEY_ESCAPE)
		await down(3)
		await key(KEY_ENTER)
		check(current_scene.scene_file_path == MENU and not paused, "新關卡可用 Esc 返回主選單")
		check(not has_group(&"exit_music"), "立即回主選單不殘留過關尾音")


func test_progress() -> void:
	var path := preferences.preferences_path
	var before := ACCESS.new(path)
	check(not before.credits_finished and not before.intro_started and not before.calibrated, "進度互相獨立")
	check(before.start_path("", LEVELS[0].scene) == LEVELS[0].scene, "校準缺席時直接開始第一關")
	check(before.start_path(MENU, LEVELS[0].scene) == MENU, "校準接妥後可用首次入口")
	check(not before.can_watch_ending(MENU), "通關前不可重播結尾")
	var fixture := ConfigFile.new()
	fixture.load(path)
	fixture.set_value("progress", "credits_finished", true)
	fixture.set_value("progress", "calibrated", true)
	fixture.save(path)
	await go(MENU)
	var after := ACCESS.new(path)
	check(after.credits_finished and after.can_watch_ending(MENU) and not after.can_watch_ending(""), "重播須同時通關及接妥場景")
	check(after.start_path(MENU, LEVELS[0].scene) == LEVELS[0].scene and not after.intro_started, "校準完成不影響開場狀態")
	check(current_scene.get_child(0).texture == OBSERVATORY.DAWN and has_text("Watch Ending"), "測試進度晨光與重播結尾")
	await down(3)
	await key(KEY_ENTER)
	await down(6)
	await key(KEY_ENTER)
	check(ACCESS.new(path).credits_finished, "套用設定保留既有進度")
	# 只在測試場景綁定可辨識的現有關卡，驗證入口呼叫的目的地。
	for entry in ["Watch Intro", "Watch Ending", "Calibration"]:
		var menu = load(MENU).instantiate()
		menu.intro_scene = LEVELS[1].scene
		menu.ending_scene = LEVELS[2].scene
		menu.calibration_scene = LEVELS[3].scene
		change_scene_to_node(menu)
		await scene_changed
		await frames(4)
		var target := 1 if entry == "Watch Intro" else 2
		if entry == "Calibration":
			await key(KEY_DOWN)
			await key(KEY_ENTER)
			target = 3
		else:
			await down(3 + target)
		check(focus_text() == entry, "有場景才開放 %s" % entry)
		await key(KEY_ENTER)
		check(current_scene.scene_file_path == LEVELS[target].scene, "%s 連到指定場景" % entry)
	check(ACCESS.new(path).credits_finished, "切換場景不清除測試進度")
