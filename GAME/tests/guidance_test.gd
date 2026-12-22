extends "res://tests/menu_test.gd"
## 正式場景中跨過舊提示的切換位置，確認同一關只揭露三層。

const GUIDE := preload("res://guidance.gd")
const TYPE := preload("res://fonts/pixel_type.gd")

var guide: GUIDE


func run() -> void:
	# 此測試由主選單開始，首次啟動另由過場測試涵蓋。
	root.get_node("Language").starting_up = false
	create_timer(600.0).timeout.connect(func(): quit(1))
	preferences = root.get_node("Language")
	preferences.preferences_path = "user://guidance-test-%s.cfg" % Time.get_ticks_usec()
	preferences.load_preference()
	check(GUIDE.HINTS.size() == LEVELS.size(), "每個正式關卡各有一組提示")
	for i in LEVELS.size():
		await select_level(i)
		await verify_hints(i)
		await views_and_pause(i)
		await restart(i)
		await key(KEY_ESCAPE)
		await down(3)
		await key(KEY_ENTER)
		check(await entered(MENU) and not paused, "主選單不殘留提示")
	await verify_second_slot()
	await verify_reminder()
	check_translations()
	print("Guidance: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func select_level(index: int) -> void:
	await go(MENU)
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	check(focus_text() == "Calibration", "直選清單從校準開始")
	await down(index + 1)
	await key(KEY_ENTER)
	check(await entered(LEVELS[index].scene), "直選第 %d 關" % (index + 1))
	guide = current_scene.get_node("EchoStatus/Guidance")
	var badge = current_scene.get_node("EchoStatus/LevelBadge")
	check(badge.number == "%02d" % (index + 1) and badge.hud.title == LEVELS[index].title, "左上角正式關卡編號及名稱")
	check(guide.depth == 0 and guide.message().is_empty() and not guide.panel.visible, "進場無解答")
	check(not ACCESS.new(preferences.preferences_path).calibrated, "直選不寫校準進度")


func verify_hints(index: int) -> void:
	var title: String = LEVELS[index].title
	var hints: Array = GUIDE.HINTS.get(title, [])
	check(hints.size() == 3, title + " 有且只有三層")
	if hints.size() != 3:
		return
	for i in 3:
		await key(KEY_H)
		var prefix := "H   %d/3    " % (i + 1)
		check(guide.depth == i + 1 and guide.panel.visible, "%s 第 %d 層" % [title, i + 1])
		for locale in ["zh_TW", "en"]:
			TranslationServer.set_locale(locale)
			await frames(3)
			var expected := prefix + String(TranslationServer.translate(hints[i]))
			check(guide.panel.text.get_slice("\n", 0) == expected, title + " " + locale + " 只顯示當層")
			check(guide.panel.get_visible_line_count() == guide.panel.get_line_count(), "提示文字完整顯示")
			check(guide.panel.get_rect().end.y < guide.size.y - 114 and guide.panel.size.y >= 28, "提示不遮底部 HUD")
		if i == 0:
			await change_context(index)
			check(guide.depth == 1 and guide.remaining > 0 and hints[0] in guide.panel.text, "關內進展不清除提示 " + title)
	await key(KEY_H)
	check(guide.depth == 3 and hints[2] in guide.panel.text, "重看最末一層不越界")


func change_context(index: int) -> void:
	match index:
		0:
			await key(KEY_2)
		1:
			await key(KEY_Q)
			await key(KEY_Q)
		2:
			await at_x(1040)
		3:
			await at_x(196)


func views_and_pause(index: int) -> void:
	await key(KEY_V)
	check(guide.hud.wide and guide.panel.is_visible_in_tree(), "全景保留提示")
	await key(KEY_M)
	var left := guide.remaining
	await key(KEY_H)
	await frames(32)
	check(paused and not guide.panel.is_visible_in_tree() and guide.remaining == left, "總覽不遮擋，倒數凍結")
	await key(KEY_M)
	await key(KEY_V)
	await key(KEY_ESCAPE)
	left = guide.remaining
	await key(KEY_H)
	check(paused and not guide.panel.is_visible_in_tree() and guide.remaining == left and focus_text() == "Resume", "暫停保留焦點及閱讀時間")
	TranslationServer.set_locale("zh_TW")
	await key(KEY_ESCAPE)
	check(not paused and guide.panel.is_visible_in_tree() and guide.depth == 3, "恢復閱讀原層")
	var hints: Array = GUIDE.HINTS.get(LEVELS[index].title, [])
	if hints.size() == 3:
		check(TranslationServer.translate(hints[2]) in guide.panel.text, "暫停切換語言後更新文案")
	TranslationServer.set_locale("en")


func restart(index: int) -> void:
	var old := current_scene.get_instance_id()
	await key(KEY_R)
	check(await entered(LEVELS[index].scene, old), "重來成功")
	guide = current_scene.get_node("EchoStatus/Guidance")
	check(guide.depth == 0 and guide.message().is_empty() and guide.idle < 1, "重來重置提示狀態")


func at_x(x: float) -> void:
	var player: EchoCharacter = current_scene.player
	player.reset_to(Vector2(x, player.position.y))
	await frames(3)


func verify_second_slot() -> void:
	await select_level(0)
	for locked in [false, true]:
		Input.action_press(&"move_right")
		await frames(14)
		Input.action_release(&"move_right")
		await frames(3)
		await key(KEY_Q)
		await key(KEY_H)
		check(guide.depth == 1 and current_scene.recording != null, "錄製期間可按 H")
		await key(KEY_Q)
		check(guide.teach_second() and current_scene.echo_status.track(0).interactions.is_empty(), "H 不記成 E")
		await frames(550)
		check(GUIDE.SECOND in guide.panel.text and "locks both slots" in guide.panel.text, "提示切槽且提醒鎖定")
		if locked:
			await key(KEY_F)
			check(current_scene.executing and not guide.teach_second() and not guide.panel.visible, "一槽先 F 立即移除提示")
			await key(KEY_H)
			check(guide.depth == 2 and "H   2/3" in guide.message(), "錄製時的提示進度延續到回放")
			current_scene.timed_door.open()
			await frames(4)
			await key(KEY_H)
			check(guide.depth == 3 and "H   3/3" in guide.message(), "開門後仍接續第三層")
			break
		await key(KEY_2)
		check(guide.teach_second() and GUIDE.SECOND in guide.panel.text, "只按 2 仍可讀到 Q")
		await key(KEY_Q)
		check(current_scene.recording != null and not guide.teach_second() and not GUIDE.SECOND in guide.panel.text, "開始第二段立即移除")
		await key(KEY_Q)
		await key(KEY_1)
		check(not guide.teach_second() and not GUIDE.SECOND in guide.panel.text, "第二段就緒不再提示")
		await restart(0)


func verify_reminder() -> void:
	await select_level(1)
	check(guide.REMINDER_DELAY == 120 and guide.REPEAT_DELAY == 120, "首次及後續間隔都是兩分鐘")
	await frames(7150)
	check(guide.depth == 0 and not guide.panel.visible, "未按 H 不給解答")
	await frames(65)
	check(guide.depth == 0 and guide.panel.text == GUIDE.REMINDER and guide.panel.visible, "停滯只提醒 H")
	await frames(260)
	check(not guide.panel.visible, "四秒提醒已收起")
	await frames(6900)
	check(not guide.panel.visible, "第二次提醒不提早")
	await frames(50)
	check(guide.panel.visible and guide.panel.text == GUIDE.REMINDER, "相隔 120 秒再提醒，沒有額外四秒")
	await key(KEY_H)
	var held := InputEventKey.new()
	held.physical_keycode = KEY_H
	held.pressed = true
	held.echo = true
	Input.parse_input_event(held)
	await frames(4)
	held.pressed = false
	held.echo = false
	Input.parse_input_event(held)
	check(guide.depth == 1 and "H   1/3" in guide.message(), "長按 H 只揭露一層")
	await key(KEY_ESCAPE)
	await key(KEY_H)
	await key(KEY_ESCAPE)
	check(guide.depth == 1, "暫停期間按 H 不會推進")
	await frames(560)
	check(guide.message().is_empty() and not guide.panel.visible, "逾時收起")
	guide.idle = 119.8
	await key(KEY_M)
	var clock := guide.idle
	await frames(45)
	check(guide.idle == clock, "總覽不累計時間")
	await key(KEY_M)
	await frames(20)
	check(guide.panel.visible and guide.message() == GUIDE.REMINDERS[1], "詢問過後仍卡關可再提醒")
	await key(KEY_H)
	check(guide.depth == 2 and guide.idle < 1, "再次主動詢問才進到下一層")
	await frames(550)
	guide.idle = 120.0
	await frames(2)
	check(guide.panel.text == GUIDE.REMINDERS[2], "第三層前只提醒按鍵")
	await key(KEY_H)
	await frames(550)
	guide.idle = 121.0
	await frames(5)
	check(guide.message().is_empty(), "三層全看完後不再催促")
	await key(KEY_H)
	check(guide.depth == 3 and guide.remaining > 0, "仍可重看")
	await select_level(2)
	guide.idle = 119.9
	current_scene.get_node("TimedDoor1").open()
	await frames(12)
	check(guide.idle < 1 and not guide.reminded, "首次開門視為進展")
	guide.idle = 119.9
	await frames(12)
	check(guide.reminded, "維持開門不會重複刷新進展")


func check_translations() -> void:
	TranslationServer.set_locale("zh_TW")
	for group in GUIDE.HINTS.values() + [GUIDE.REMINDERS]:
		for english in group:
			var localized := String(TranslationServer.translate(english))
			check(localized != english, "繁中翻譯 " + english)
			for value: String in [english, localized]:
				var missing := ""
				for ch in value:
					if not TYPE.BODY.has_char(ch.unicode_at(0)):
						missing += ch
				check(missing.is_empty(), "A++ 字型缺字 " + missing)
	TranslationServer.set_locale("en")
