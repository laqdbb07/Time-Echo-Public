extends "res://tests/menu_test.gd"
## 由正式主選單發按鍵。測試失壓時直接移走 A 板箱子，其餘路線使用鍵盤。

const ROOM := "res://calibration.tscn"
var room
var events: Array[StringName] = []


func run() -> void:
	create_timer(480.0).timeout.connect(func(): quit(1))
	preferences = root.get_node("Language")
	await check_first_start()
	await check_circuit()
	await check_mistakes()
	await check_simultaneous_input()
	await check_holding()
	await check_crush()
	await check_skips()
	await check_replay()
	remove_fixture()
	print("Calibration: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func remove_fixture() -> void:
	var path := preferences.preferences_path
	if path.begins_with("user://test-calibration-") and FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func fresh() -> void:
	remove_fixture()
	preferences.preferences_path = "user://test-calibration-%s.cfg" % Time.get_ticks_usec()
	var config := ConfigFile.new()
	config.set_value("progress", "intro_started", true)
	config.set_value("audio", "Music", 75)
	config.set_value("interface", "subtitles", false)
	check(config.save(preferences.preferences_path) == OK, "測試進度可寫入")
	preferences.load_preference()
	await go(ProjectSettings.get_setting("application/run/main_scene"))


func start(replay := false, wait_boot := true) -> void:
	if replay:
		await key(KEY_DOWN)
		await key(KEY_ENTER)
	await key(KEY_ENTER)
	check(await entered(ROOM), "校準入口")
	room = current_scene
	check(room.flow.replay == replay and not paused, "保留啟動來源")
	check(room.get_node("LevelAudio").music.stream.resource_path.ends_with("calibration.ogg"), "校準使用腕間微光")
	if wait_boot:
		await frames(92)


func hold(code: Key, count: int) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await frames(count if pressed else 3)


func origin() -> void:
	await hold(KEY_A, 25)
	check(room.player.position.x > 350 and room.player.position.x < 380, "錄製點在出生點左邊")


func gate_open() -> bool:
	return room.gate.activated and room.gate.barrier.disabled and not room.gate.panel.visible


func take() -> void:
	await origin()
	await key(KEY_Q)
	check(room.recording != null, "站穩後可錄製")
	await hold(KEY_A, 32)
	check(room.gate.plate_b.powered and not gate_open(), "同壓只通電")
	await key(KEY_E)
	await frames(24)
	check(gate_open(), "放開 E 後仍開門")
	await key(KEY_Q)
	check(not room.missed and room.slots[0].is_ready() and not gate_open(), "保留成功紀錄，結束關門")
	check(room.player.position.distance_to(room.slots[0].origin) < 1, "Q 回錄製起點")
	check(room.echo_status.track(0).interactions.size() == 1, "E 標記保留")
	var saved = room.slots[0]
	await key(KEY_2)
	check(room.selected_slot == 0 and room.slots[0] == saved and room.slots[1].inputs.is_empty(), "按 2 不影響現有錄製")


func play() -> void:
	await key(KEY_F)
	check(room.executing and not gate_open() and not room.missed, "首次 F 重置、鎖定並收回重錄提示")
	check(room.player.position.distance_to(room.player.spawn_position) < 2 and room.slots[0].echo.position.x < 390, "本體與分身從不同位置出發")
	await frames(42)
	check(gate_open() and room.replay_activated and room.gate.last_actor == room.slots[0].echo, "Echo 重新壓板按 E")


func cross() -> void:
	events.clear()
	room.slot_unlocked.connect(func(): events.append(&"wrist"))
	room.lockdown_started.connect(func(): events.append(&"alarm"))
	room.get_node("LevelAudio").cue_played.connect(func(cue, _source): events.append(cue))
	await frames(52)
	await hold(KEY_D, 64)
	check(room.player.position.x > 630 and room.player.is_on_floor(), "等到停留才步行穿門，能站定再跳")
	await frames(16)
	await key(KEY_SPACE)
	await hold(KEY_D, 68)
	check(room.phase == room.Phase.UNLOCK and not events.has(&"wrist"), "抵達出口先看腕光，不立即解鎖")
	await frames(75)
	check(room.available_slots == 1 and room.echo_status.strips[1].scale.x > 1, "飛行中第二槽放大且仍然上鎖")
	await key(KEY_ENTER)
	check(room.phase == room.Phase.UNLOCK, "提早按鍵不會蓋過解鎖演出")
	await frames(66)
	check(events.has(&"wrist") and events.find(&"plate_up") < events.find(&"wrist"), "鎖扣音及解鎖訊號時序")
	check(room.elapsed < room.REVEAL, "先解鎖，稍後才顯示說明")
	await frames(104)
	check(room.elapsed >= room.CONTINUE_DELAY and room.echo_status.strips[1].scale == Vector2.ONE, "恢復原尺寸後等待閱讀")
	check(room.echo_status.track(1).title() == TranslationServer.translate("Unlocked") and events.has(&"pulse_high") and events.has(&"spawn"), "第二槽亮起，確認聲及尾音均已觸發")
	check(not events.has(&"alarm"), "等待讀完才進事故")


func check_first() -> void:
	check(await entered(LEVELS[0].scene), "進入第一關")
	var level = current_scene
	check(not paused and not level.executing and level.recording == null and level.available_slots == 2, "進入乾淨雙槽")
	check(level.slots[0].inputs.is_empty() and level.slots[1].inputs.is_empty() and level.selected_slot == 0, "兩槽無教學輸入")
	check(level.player.position.distance_to(level.player.spawn_position) < 2 and not level.timed_door_opened, "出生點及計時器還原")
	check(level.get_node("LevelAudio").music.stream.resource_path.ends_with("first_echo.ogg") and not is_instance_valid(room), "校準及音訊已卸載")
	var config := ConfigFile.new()
	check(config.load(preferences.preferences_path) == OK and config.get_value("progress", "calibrated", false), "記住已校準")
	check(config.get_value("progress", "intro_started", false) and config.get_value("audio", "Music") == 75 and not config.get_value("interface", "subtitles"), "其他進度、音量與字幕未變")


func check_first_start() -> void:
	await fresh()
	await start(false, false)
	await key(KEY_ESCAPE)
	await down(4)
	await key(KEY_ENTER)
	check(await entered(MENU) and not ACCESS.new(preferences.preferences_path).calibrated, "中途離開不記錄")
	await start()
	await take()
	await play()
	await cross()
	await key(KEY_ENTER)
	check(events.has(&"alarm"), "閱讀完按確認才播放事故")
	await frames(110)
	check(room.sequence.visible and not room.echo_status.visible and room.sequence.screen_message() == "Chamber reset", "顯示設備復原")
	await key(KEY_ESCAPE)
	var stopped: float = room.elapsed
	await frames(48)
	check(paused and room.elapsed == stopped, "暫停凍結事故演出")
	await key(KEY_ESCAPE)
	await frames(396)
	check(events.count(&"power") == 3 and room.sequence.screen_message() == "Chamber reset", "兩輪相同燈聲後第三次出錯")
	await frames(74)
	check(room.sequence.screen_message() == "Reset loop", "控制螢幕交代復原失常")
	await frames(128)
	check(room.sequence.screen_message() == "Lockdown" and events.has(&"warning1"), "封鎖先交代通道關閉")
	var audio = room.get_node("LevelAudio")
	check(audio.music.volume_linear < 0.0001, "斷電後不再有配樂")
	await frames(32)
	check(is_equal_approx(audio.get_node("land").volume_db, audio.SFX_DB - 6)
		and is_equal_approx(audio.get_node("shut").volume_db, audio.SFX_DB - 6), "封鎖廣播期間閘門降低 6 dB")
	await frames(110)
	check(room.sequence.screen_message() == "Personnel remaining", "顯示尚未撤離人數")
	await frames(115)
	check(room.sequence.screen_message() == "Evacuate", "離開前交代路線")
	await check_walkout()
	await scene_changed
	await check_first()
	check(current_scene.get_node("EchoStatus").has_node("ArrivalFade"), "校準結束自然淡入第一關")
	await frames(40)
	check(not current_scene.get_node("EchoStatus").has_node("ArrivalFade"), "第一關進場淡入完成")
	await go(MENU)
	await key(KEY_ENTER)
	check(await entered(LEVELS[0].scene), "重開主選單後開始直進第一關")


func check_circuit() -> void:
	await fresh()
	await start()
	check(room.gate.plate_a.powered and not room.gate.plate_b.powered and not gate_open(), "箱子預壓 A")
	await key(KEY_M)
	check(paused and not room.display.is_visible_in_tree(), "總覽不殘留 Q 及跳過提示")
	await key(KEY_M)
	await key(KEY_V)
	check(room.echo_status.wide and room.display.is_visible_in_tree(), "全景可讀校準提示")
	await key(KEY_V)
	await key(KEY_2)
	check(room.selected_slot == 0 and room.echo_status.track(1).unavailable, "槽 2 鎖定")
	await key(KEY_Q)
	check(room.recording == null, "不在出生點錄製")
	await hold(KEY_A, 48)
	await key(KEY_E)
	check(gate_open(), "B 右緣在操作範圍內")
	await hold(KEY_D, 8)
	check(not gate_open(), "移離 B 立即關門")
	await hold(KEY_A, 36)
	check(not gate_open() and room.gate.plate_b.powered, "重新通電不自開")
	await key(KEY_E)
	check(gate_open() and absf(room.get_node("PlateBox").position.x - 204) < 0.1, "頂住箱子仍能按鈕且不推動箱子")
	# 先走到 B 中心，避免角色左腳仍壓到 A 的右緣。
	await hold(KEY_D, 8)
	check(gate_open(), "移到 B 中心保持供電")
	room.get_node("PlateBox").reset_to(Vector2(108, 468))
	await frames(2)
	check(not room.gate.plate_a.powered and not gate_open(), "失去 A 也斷電")
	await key(KEY_R)
	await frames(95)
	room = current_scene
	check(room.available_slots == 1 and room.gate.plate_a.powered and not gate_open(), "重來還原單槽與機關")


func check_mistakes() -> void:
	await origin()
	for mistake in ["漏按", "太遠", "未通電", "先錯後對"]:
		await key(KEY_Q)
		check(room.recording != null and not room.missed, "允許重錄 " + mistake)
		await key(KEY_2)
		check(room.selected_slot == 0 and room.slots[1].inputs.is_empty(), "錄製期間禁用第二槽")
		if mistake == "未通電":
			room.get_node("PlateBox").reset_to(Vector2(108, 468))
			await hold(KEY_A, 32)
			check(room.gate.plate_b.powered and not room.gate.plate_a.powered, "在操作範圍內但斷電")
		if mistake != "漏按":
			await key(KEY_E)
		if mistake == "先錯後對":
			await hold(KEY_A, 32)
			await key(KEY_E)
			await hold(KEY_D, 15)
		await key(KEY_Q)
		check(room.missed == (mistake != "先錯後對") and room.slots[0].is_ready(), "依實際啟動記錄 " + mistake)
		check(room.display.prompt.text.contains("Button not activated") == room.missed, "立即給予失誤回饋")
		var count := 0 if mistake == "漏按" else (2 if mistake == "先錯後對" else 1)
		check(room.echo_status.track(0).interactions.size() == count, "無效 E 仍留標記")
	await key(KEY_Q)
	await frames(600)
	check(room.missed and room.slots[0].inputs.size() == 600, "自動收錄也提醒")
	await key(KEY_F)
	check(room.executing and not room.missed and not room.display.prompt.text.contains("retry"), "錯誤錄製可回放並撤下重錄")
	await key(KEY_2)
	check(room.selected_slot == 0 and not room.slots[1].used, "回放期間不切換")


func check_simultaneous_input() -> void:
	await fresh()
	await start()
	await origin()
	for action in [&"record_echo", &"play_echo"]:
		Input.action_press(&"select_echo_2")
		Input.action_press(action)
		await frames(2)
		Input.action_release(action)
		Input.action_release(&"select_echo_2")
		await frames(2)
		check(room.selected_slot == 0 and not room.slots[1].used, "同時按 2 不切換槽位")
		if action == &"record_echo":
			check(room.recording != null, "鎖定的 2 不吃掉 Q")
			await key(KEY_Q)
		else:
			check(room.executing, "鎖定的 2 不吃掉 F")


func check_holding() -> void:
	await fresh()
	await start()
	await take()
	await hold(KEY_A, 32)
	await key(KEY_E)
	check(gate_open(), "首次 F 前先手動開門")
	await play()
	await frames(42)
	var echo = room.slots[0].echo
	check(echo.replay_frames_left() == 0 and echo.hold_frames_left() > 130 and gate_open(), "回放結束後停留壓板")
	await key(KEY_ESCAPE)
	var left: int = echo.hold_frames_left()
	await frames(190)
	check(paused and echo.hold_frames_left() == left and gate_open(), "暫停凍結停留")
	await key(KEY_ESCAPE)
	await frames(left)
	check(not is_instance_valid(echo) and not gate_open(), "停留滿三秒後失壓關門")


func check_crush() -> void:
	await fresh()
	await start()
	await take()
	await play()
	await hold(KEY_D, 18)
	await frames(220)
	check(paused and room.flow.game_over and focus_text() == "Restart Level", "本體在門檻被夾")
	await key(KEY_ENTER)
	check(await entered(ROOM) and not paused and not current_scene.gate.activated, "被夾後可重來")


func check_skips() -> void:
	for phase in ["開頭", "操作", "錄製", "回放", "能量傳遞", "解鎖", "事故", "封鎖後"]:
		await fresh()
		await start(false, phase != "開頭")
		if phase == "錄製":
			await origin()
			await key(KEY_Q)
		if phase in ["回放", "解鎖", "事故", "能量傳遞", "封鎖後"]:
			await take()
			await play()
		if phase == "能量傳遞":
			await hold(KEY_D, 64)
			await key(KEY_SPACE)
			await hold(KEY_D, 68)
			await frames(60)
			check(room.phase == room.Phase.UNLOCK and room.elapsed < room.REVEAL, "能量傳遞中可跳過")
		if phase in ["解鎖", "事故", "封鎖後"]:
			await cross()
		if phase in ["事故", "封鎖後"]:
			await key(KEY_ENTER)
			await frames(96 if phase == "事故" else 970)
		var changes := [0]
		var count := func(): changes[0] += 1
		scene_changed.connect(count)
		if phase == "開頭":
			await key(KEY_ESCAPE)
			await down(3)
			check(focus_text() == "Skip Tutorial", "可從暫停略過")
			await key(KEY_ENTER)
		else:
			await hold(KEY_K, 15)
		await check_first()
		check(changes[0] == 1, phase + "只切場一次")
		scene_changed.disconnect(count)


func check_replay() -> void:
	await fresh()
	await start(true, false)
	await key(KEY_R)
	check(await entered(ROOM) and current_scene != room and current_scene.flow.replay, "開頭可重來且保留重玩入口")
	await frames(96)
	await key(KEY_R)
	await frames(96)
	check(current_scene.flow.replay, "R 重來保留重玩入口")
	await key(KEY_K)
	check(await entered(MENU) and ACCESS.new(preferences.preferences_path).calibrated, "選關跳過回主選單")
	await start(true)
	await take()
	await play()
	await cross()
	await key(KEY_ENTER)
	await frames(960)
	check(not paused and room.flow.replay, "選關重玩正常播放撤離")
	await check_walkout()
	await scene_changed
	await check_first()
	check(focus_text().is_empty() and current_scene.get_node("EchoStatus").has_node("ArrivalFade"), "重玩也直接淡入第一關，沒有通關選單")


func check_walkout() -> void:
	var sprite: Sprite2D = room.player.rescuer
	var x := sprite.get_global_transform_with_canvas().origin.x
	var step := false
	var seen_edge := false
	var continuous := true
	while room.elapsed < room.sequence.FADE:
		await physics_frame
		var bounds := sprite.get_global_transform_with_canvas() * sprite.get_rect()
		var center := bounds.get_center().x
		if room.elapsed > room.sequence.WALK + 0.14:
			continuous = continuous and center > x and sprite.frame_coords.y == 2
			step = true
		seen_edge = seen_edge or (bounds.position.x < root.get_visible_rect().end.x and bounds.end.x > root.get_visible_rect().end.x)
		x = center
	check(continuous and step and seen_edge, "主角連續走到畫面右緣")
	var last := sprite.get_global_transform_with_canvas() * sprite.get_rect()
	check(last.position.x > root.get_visible_rect().end.x and not paused and not room.flow.level_completed, "整個人走出畫面才淡出")
