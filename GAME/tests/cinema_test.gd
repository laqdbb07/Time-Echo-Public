extends "res://tests/calibration_test.gd"
## 使用獨立偏好與正式入口。刻意跨到指定鏡頭，完整播放另由實機錄影涵蓋。
const INTRO := "res://cinema/intro.tscn"
const ENDING := "res://cinema/ending.tscn"


func run() -> void:
	create_timer(160).timeout.connect(func(): quit(1))
	preferences = root.get_node("Language")
	preferences.preferences_path = "user://test-calibration-%s.cfg" % Time.get_ticks_usec()
	preferences.load_preference()
	await boot_and_replay()
	await announcements()
	await escape()
	await old_profile()
	remove_fixture()
	print("Cinema: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func progress():
	return ACCESS.new(preferences.preferences_path)


func saved() -> String:
	return FileAccess.get_file_as_string(preferences.preferences_path)


func boot_and_replay() -> void:
	await go(MENU)
	check(current_scene.scene_file_path == INTRO and not current_scene.replay, "新進度先播開場")
	if current_scene.scene_file_path != INTRO:
		quit(1)
		return
	check(progress().intro_started and not progress().calibrated, "首鏡已存檔，尚未校準")
	check(not current_scene.get_node("intro_music").playing, "開場留給無線電和敲窗聲")
	var original := saved()
	var delay: float = current_scene.REPLY_AT - current_scene.CONTROL_AT - current_scene.get_node("control").stream.get_length()
	check(delay >= 7.8 and delay <= 8.3, "兩句無線電之間留八秒")
	check(current_scene.DRILL_TAP > current_scene.CONTROL_AT + 2.14, "讀完字幕才敲玻璃")
	for i in range(1, current_scene.INTRO_CUES.size()):
		check(current_scene.INTRO_CUES[i][0] >= current_scene.INTRO_CUES[i - 1][0], "聲音依畫面先後觸發")
	current_scene.elapsed = current_scene.CONTROL_AT + 0.06
	await frames(2)
	var radio = current_scene.get_node("control")
	check(radio.playing and radio.bus == &"Voice", "控制室透過語音匯流排")
	await hold(KEY_ESCAPE, 22)
	check(current_scene.scene_file_path == MENU and focus_text() == "Start Game", "按住跳過仍留在選單")
	check(not is_instance_valid(radio) and not paused, "離場不留無線電")
	check(has_text("Watch Intro") and not has_text("Watch Ending"), "首次選單沒有結尾")
	var cold := current_scene.get_node("MenuMusic")
	check(cold.stream.resource_path.ends_with("cold.ogg") and cold.playing, "冷光選單接四音動機")
	for page in [&"show_levels", &"show_controls", &"show_settings"]:
		current_scene.call(page)
		await frames(3)
		await key(KEY_ESCAPE)
		check(current_scene.get_node("MenuMusic") == cold and cold.playing, "切換選單共用同一播放器")
	await down(4)
	await key(KEY_ENTER)
	check(await entered(INTRO) and current_scene.replay and current_scene.elapsed < 1, "從演練重播")
	current_scene.elapsed = current_scene.REPLY_AT + 0.08
	await frames(3)
	var actor = current_scene.get_node("rescuer")
	check(actor.playing and actor.bus == &"Voice", "主角單次回話")
	var theme := current_scene.get_node("intro_music")
	check(not theme.playing, "先聽主角回答")
	current_scene.elapsed = 21.01
	await frames(2)
	check(theme.playing and theme.bus == &"Music", "招募前接入主角旋律")
	await key(KEY_ESCAPE)
	check(await entered(MENU) and not is_instance_valid(actor) and original == saved(), "跳過回話不改進度")
	await key(KEY_ENTER)
	check(await entered(ROOM), "跳過開場後首次開始仍校準")
	await key(KEY_K)
	check(await entered(LEVELS[0].scene) and progress().calibrated, "主動略過校準才記錄")
	check(current_scene.has_node("StoryMonitor"), "跳過兩段仍有逃生目標")
	var complete := saved()
	await go(INTRO)
	current_scene.elapsed = current_scene.DEMO + 0.48
	await frames(2)
	check(current_scene.get_node("record").playing and complete == saved(), "裝置示範只播放錄音提示，不存入校準進度")
	check(not current_scene.has_node("Player") and not current_scene.has_node("EchoStatus"), "模擬不建立正式角色和槽位")
	current_scene.elapsed = current_scene.DEMO + current_scene.SIM_REPLAY + 0.02
	await frames(2)
	check(current_scene.get_node("spawn").playing, "回聲在回放開始時出現")
	current_scene.elapsed = current_scene.INTRO_LENGTH - 0.02
	await frames(6)
	check(current_scene.scene_file_path == MENU and saved() == complete, "完整開場回選單不改校準")
	await key(KEY_ENTER)
	check(await entered(LEVELS[0].scene), "完成校準後按開始進第一關")


func announcements() -> void:
	await go(ROOM)
	room = current_scene
	var speaker = room.get_node("LevelAudio")
	await frames(93)
	room.player.reset_to(Vector2(840, 420))
	room.unlock()
	await frames(165)
	check(speaker.announcement.is_empty() and room.available_slots == 2, "第二槽先亮，不會引起事故")
	await frames(20)
	check(speaker.announcement == &"calibrated" and speaker.broadcast.playing, "解鎖音後播校準")
	await key(KEY_ESCAPE)
	check(paused and speaker.broadcast.stream_paused, "暫停時凍結廣播")
	await key(KEY_ESCAPE)
	await frames(62)
	await key(KEY_ENTER)
	check(room.phase == room.Phase.LOCKDOWN, "確認後進事故")
	room.elapsed = 11.18
	await frames(3)
	check(speaker.announcement == &"lockdown" and speaker.broadcast.bus == &"Voice", "門鎖與廣播同步")
	await key(KEY_K)
	check(await entered(LEVELS[0].scene) and not is_instance_valid(speaker), "略過封鎖無殘音")
	await go(LEVELS[3].scene)
	var voice = current_scene.get_node("LevelAudio")
	await frames(39)
	check(voice.announcement == &"unstable" and voice.broadcast.playing, "直選第四關看到核心後播異常")
	current_scene.timed_doors[0].open()
	await frames(125)
	check(voice.broadcast.volume_db <= -10 and voice.music.ducked, "最後一秒警告優先")
	var before := saved()
	current_scene.player.crush()
	await frames(5)
	check(paused and not voice.broadcast.playing and not progress().credits_finished, "夾死停止廣播，不解鎖")
	await key(KEY_ENTER)
	await frames(56)
	check(not is_instance_valid(voice) and current_scene.get_node("StoryMonitor").retry, "重試保留螢幕及來源")
	check(current_scene.get_node("LevelAudio").announcement.is_empty() and before == saved(), "重試不重播、不寫檔")
	await key(KEY_R)
	await frames(55)
	check(current_scene.get_node("LevelAudio").announcement.is_empty(), "R 不重播核心異常")


func escape() -> void:
	var flow = current_scene.get_node("LevelFlow")
	var before := saved()
	for slot in current_scene.slots:
		check(not is_instance_valid(slot.echo), "不需要場上 Echo")
	current_scene.player.reset_to(current_scene.get_node("Exit").global_position)
	await frames(7)
	check(paused and flow.level_completed, "本體進門成立")
	flow.complete_level()
	await key(KEY_ESCAPE)
	check(await entered(ENDING) and not paused and not current_scene.replay, "只進一次正式告別")
	check(not current_scene.has_node("EchoStatus") and current_scene.audio.size() == 2, "過場沒有遊玩 HUD")
	for voice in current_scene.audio:
		check(voice.bus in [&"Music", &"SFX"], "告別不含旁白或廣播")
	await hold(KEY_ESCAPE, 42)
	check(current_scene.elapsed < 2 and not progress().credits_finished, "短按不能略過")
	await hold(KEY_ESCAPE, 73)
	check(current_scene.elapsed >= current_scene.CREDITS and current_scene.elapsed < current_scene.CREDITS + 1.0, "長按只到名單")
	await key(KEY_ESCAPE)
	check(saved() == before and current_scene.scene_file_path == ENDING, "名單未播完仍未解鎖")
	await frames(426)
	check(current_scene.scene_file_path == MENU and progress().credits_finished and has_text("Watch Ending"), "名單完畢解鎖")
	check(current_scene.get_child(0).texture == OBSERVATORY.DAWN, "回到晨光觀察窗")
	var dawn := current_scene.get_node("MenuMusic")
	check(dawn.playing and dawn.stream.resource_path.ends_with("dawn.ogg"), "名單後接晨光主題")
	var unlocked := saved()
	for i in 2:
		await down(5)
		await key(KEY_ENTER)
		check(await entered(ENDING) and current_scene.replay, "重播直接進告別")
		if i == 0:
			await key(KEY_ESCAPE)
		else:
			check(current_scene.TURN_AWAY > current_scene.FADE_START + current_scene.ECHO_STAGGER + current_scene.FADE_LENGTH, "兩個 Echo 都消失才轉身")
			await frames(ceili(current_scene.END_LENGTH * 60) + 10)
		check(current_scene.scene_file_path == MENU and saved() == unlocked, "重播和跳過都不改進度")


func old_profile() -> void:
	var config := ConfigFile.new()
	config.set_value("progress", "calibrated", true)
	config.set_value("interface", "language", "zh_TW")
	config.set_value("interface", "subtitles", false)
	config.set_value("audio", "Voice", 0)
	config.set_value("extra", "keep", 49)
	config.save(preferences.preferences_path)
	preferences.load_preference()
	await go(INTRO)
	check(progress().intro_started and progress().calibrated and not progress().credits_finished, "舊檔缺開場旗標只補開場")
	check(not preferences.subtitles and AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Voice")), "保留靜音及字幕關閉")
	check(TranslationServer.translate("I'm still holding the door.") == "我還在撐門。", "救援台詞繁中")
	check(TranslationServer.translate("Emergency lockdown in effect.") == "已啟動緊急封鎖。", "封鎖繁中")
	await key(KEY_ESCAPE)
	check(focus_text() == "開始" and has_text("重播開場"), "繁中重播選項")
	config.load(preferences.preferences_path)
	check(config.get_value("extra", "keep", 0) == 49, "保留舊檔其他欄位")
	for bus in preferences.BUSES:
		preferences.set_volume(bus, 0)
	await go(LEVELS[3].scene)
	await frames(48)
	check(current_scene.get_node("StoryMonitor").visible, "完全靜音與字幕關閉保留設備螢幕")
	for bus in preferences.BUSES:
		check(AudioServer.is_bus_mute(AudioServer.get_bus_index(bus)), "保留靜音 %s" % bus)
