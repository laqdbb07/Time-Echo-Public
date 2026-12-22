extends SceneTree
## godot --headless --path GAME --fixed-fps 60 --script res://tests/audio_test.gd

var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	for bus in [&"Music", &"SFX", &"Voice"]:
		check(AudioServer.get_bus_index(bus) > 0, "%s 獨立音量" % bus)
	var lengths := {"cold": 90, "dawn": 68, "calibration": 69, "first_echo": 96,
		"double_echo": 96, "shoulder_switch": 108, "final_echo": 132,
		"exit_01": 2.75, "exit_02": 2.75, "exit_03": 2.75}
	for cue in lengths:
		check_track(cue, lengths[cue])
	await test_door()
	await test_warnings()
	await test_gain()
	await test_objects()
	await test_lethal_jam()
	await test_listening()
	await test_exits()
	await test_recording()
	await test_echo_order()
	await test_regeneration()
	await test_result()
	var last_music: AudioStreamPlayer = current_scene.get_node("LevelAudio").music
	paused = false
	change_scene_to_file("res://main_menu.tscn")
	await scene_changed
	await ticks(3)
	check(not is_instance_valid(last_music), "返回選單後關卡配樂移除")
	print("Audio: %d checks, %d failures" % [checks, failures])
	await preload("res://tests/audio_cleanup.gd").finish(self, failures)


func load_level(level: String) -> void:
	paused = false
	change_scene_to_file("res://%s.tscn" % level)
	await scene_changed
	await ticks(4)


func ticks(count: int) -> void:
	for i in count:
		await physics_frame


func test_door() -> void:
	await load_level("first_echo")
	var audio := current_scene.get_node_or_null("LevelAudio")
	check(audio != null, "正式關卡有音訊")
	if audio == null:
		return
	var door = current_scene.timed_door
	var cues: Array[StringName] = []
	audio.cue_played.connect(func(cue, source):
		cues.append(cue)
		if String(cue).begins_with("warning"):
			check(source == door and door.warning_flash(), "警告與本門紅閃同幀"))
	current_scene.test_button.press(current_scene.player)
	check(cues.is_empty(), "未達 C 板條件的按鈕無成功音")
	door.open()
	await ticks(244)
	check(cues == [&"pulse", &"lift", &"warning1"], "首次開啟與第一聲提示")
	paused = true
	await ticks(65)
	paused = false
	current_scene.test_button.press(current_scene.player)
	await ticks(32)
	check(cues.slice(3) == [&"warning2"], "暫停、恢復與重按只剩第二聲")
	current_scene.exit_box.reset_to(Vector2(850, 468))
	await ticks(30)
	current_scene.test_button.press(current_scene.player)
	await ticks(5)
	check(cues.slice(4) == [&"jam"], "卡箱只撞停一次")
	current_scene.exit_box.reset_to(Vector2(970, 468))
	await ticks(4)
	current_scene.test_button.press(current_scene.player)
	check(cues.slice(5) == [&"land", &"pulse", &"lift"], "清空門檻落底才可重開")


func check_track(cue: String, seconds: float) -> void:
	var track := load("res://audio/music/%s.ogg" % cue) as AudioStreamOggVorbis
	check(track != null and absf(track.get_length() - seconds) < 0.12, cue + " 曲長")
	check(track.loop == (not cue.begins_with("exit_")) and track.loop_offset == 0, cue + " 循環設定")


func test_listening() -> void:
	for room in ["calibration", "first_echo", "double_echo", "shoulder_switch", "final_echo"]:
		await load_level(room)
		var flow := current_scene.get_node("LevelFlow")
		var song: AudioStreamPlayer = current_scene.get_node("LevelAudio").music
		var playback := song.get_stream_playback()
		var initial := song.volume_db
		check(song.stream is AudioStreamOggVorbis and song.playing, room + " 單軌播放")
		flow.pause_level()
		await ticks(20)
		check(paused and not song.stream_paused and is_equal_approx(song.volume_db, initial - 5.25)
			and song.bus == &"MusicGlass", room + " 隔窗聆聽")
		var glass := AudioServer.get_bus_index(song.bus)
		check(AudioServer.get_bus_send(glass) == &"Music"
			and is_equal_approx(AudioServer.get_bus_effect(glass, 0).cutoff_hz, 770), "隔窗仍受音樂音量控制")
		flow.resume_level()
		await ticks(28)
		check(is_equal_approx(song.volume_db, initial) and song.bus == &"Music", "恢復原增益和頻寬")
		var overview := InputEventAction.new()
		overview.action = &"level_overview"
		overview.pressed = true
		flow._unhandled_input(overview)
		await ticks(20)
		check(paused and song.bus == &"Music" and is_equal_approx(song.volume_db, initial - 5.0), "總覽僅降低音量")
		flow._unhandled_input(overview)
		await ticks(28)
		flow.restart_level()
		await scene_changed
		await ticks(4)
		check(current_scene.get_node("LevelAudio").music == song and song.get_stream_playback() == playback,
			room + " 重試沿用同一播頭")


func test_exits() -> void:
	await load_level("first_echo")
	for i in range(1, 4):
		var music = current_scene.get_node("LevelAudio").music
		current_scene.get_node("LevelFlow").complete_level()
		await ticks(3)
		var cue := root.get_node("ExitMusic") as AudioStreamPlayer
		check(music.ending and cue.playing and cue.bus == &"Music"
			and cue.stream.resource_path.ends_with("exit_0%d.ogg" % i), "出口接力 %d" % i)
		await scene_changed
		await ticks(4)
		check(not is_instance_valid(music) and current_scene.get_node("LevelAudio").music.playing,
			"換景後新曲接續")
		# Dummy 音訊使用實際秒數，快速執行不等待聲尾的實時間長。
		if is_instance_valid(cue):
			cue.finished.emit()
			await ticks(2)
			check(not is_instance_valid(cue), "尾音播畢釋放")


func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", description)


func test_result() -> void:
	await load_level("final_echo")
	var music: AudioStreamPlayer = current_scene.get_node("LevelAudio").music
	current_scene.timed_doors[0].open()
	await ticks(128)
	check(is_equal_approx(music.volume_db, music.track_db - 4.15), "警告降低音量")
	current_scene.get_node("LevelFlow").restart_level()
	await scene_changed
	await ticks(8)
	var next: AudioStreamPlayer = current_scene.get_node("LevelAudio").music
	check(is_instance_valid(music) and next == music and next.playing, "R 使用同一播頭")
	check(is_equal_approx(next.volume_db, next.track_db) and not next.ducked, "重試清除警告")
	current_scene.start_recording()
	await ticks(14)
	current_scene.player.crush()
	await ticks(21)
	check(paused and not next.stream_paused and next.bus == &"MusicGlass"
		and is_equal_approx(next.volume_db, next.track_db - 7.6), "失敗隔窗續播")
	current_scene.get_node("LevelFlow").restart_level()
	await scene_changed
	await ticks(28)
	check(next.bus == &"Music" and is_equal_approx(next.volume_db, next.track_db), "失敗重試解除濾波")
	var retry: AudioStreamPlayer = current_scene.get_node("LevelAudio").music
	check(is_instance_valid(next) and next == retry and retry.playing, "失敗重試接續旋律")
	prepare(0, 40)
	launch(0)
	current_scene.slots[0].echo.reset_to(current_scene.get_node("Exit").global_position)
	await ticks(6)
	check(not paused and not retry.ending, "Echo 抵達不觸發結尾")
	current_scene.slots[0].echo.reset_to(Vector2(650, 584))
	current_scene.player.reset_to(current_scene.get_node("Exit").global_position)
	await ticks(6)
	check(paused and retry.ending and retry.playing and not retry.stream_paused, "本體抵達，最後一段弦樂淡出")
	await ticks(72)
	check(not retry.playing, "進片尾前收完關卡配樂")


func test_objects() -> void:
	await load_level("first_echo")
	var room := current_scene
	var cues: Array[StringName] = []
	room.get_node("LevelAudio").cue_played.connect(func(cue, _source): cues.append(cue))
	room.player.reset_to(Vector2(250, 468))
	await ticks(3)
	room.plate_box.reset_to(Vector2(350, 468))
	await ticks(3)
	check(cues.count(&"plate_down") == 2 and cues.count(&"power") == 1,
		"雙板實際下沉兩次、通電一次")
	room.player.reset_to(Vector2(100, 468))
	await ticks(70)
	check(cues.count(&"plate_up") == 1 and cues.count(&"shut") == 1
		and not cues.has(&"warning1"), "離板關門沒有倒數")
	cues.clear()
	room.plate_box.reset_to(Vector2(185, 468))
	await ticks(3)
	Input.action_press(&"move_right")
	await ticks(25)
	Input.action_release(&"move_right")
	await ticks(6)
	check(cues.count(&"slide") == 1 and cues.count(&"stop") == 1, "推動才有摩擦與停箱聲")
	cues.clear()
	room.plate_box.reset_to(Vector2(396, 468))
	room.player.reset_to(Vector2(364, 468))
	await ticks(4)
	Input.action_press(&"move_right")
	await ticks(22)
	Input.action_release(&"move_right")
	await ticks(3)
	check(not cues.has(&"slide"), "抵住關門不重播摩擦聲")


func test_lethal_jam() -> void:
	await load_level("first_echo")
	var room := current_scene
	var audio := room.get_node("LevelAudio")
	var cues: Array[StringName] = []
	audio.cue_played.connect(func(cue, _source): cues.append(cue))
	room.timed_door.open()
	room.exit_box.reset_to(Vector2(850, 468))
	room.player.reset_to(Vector2(850, 436))
	room.timed_door.close()
	await ticks(3)
	check(paused and room.timed_door.state == room.timed_door.State.JAMMED, "夾死本體同時卡箱")
	check(cues.count(&"jam") == 1 and audio.get_node("jam").playing
		and not audio.get_node("jam").stream_paused, "失敗畫面保留撞箱那一聲")


func test_warnings() -> void:
	for level in ["shoulder_switch", "final_echo"]:
		await load_level(level)
		var room := current_scene
		var audio := room.get_node("LevelAudio")
		var song: AudioStreamPlayer = audio.music
		var initial := song.volume_db
		if level == "shoulder_switch":
			check(is_equal_approx(initial, -13.8), "第三關弦樂保留機關音量空間")
		var pulses: Array[StringName] = []
		audio.cue_played.connect(func(cue, door):
			if String(cue).begins_with("warning"):
				check(door.warning_flash(), "警告跟隨門上的紅閃")
				pulses.append(cue))
		var one = room.get_node("TimedDoor1")
		var two = room.get_node("TimedDoor2")
		one.open()
		await ticks(15)
		two.open()
		await ticks(126)
		check(pulses == [&"warning1", &"warning_high1"], "兩門各自進入警告")
		check(is_equal_approx(song.volume_db, initial - 4.15), "重疊只壓低一次")
		await ticks(44)
		check(not one.is_warning() and two.is_warning() and is_equal_approx(song.volume_db, initial - 4.15),
			"第一扇門關閉時維持降幅")
		check(pulses.slice(2) == [&"warning2", &"warning_high2"], "兩門各自完成第二聲")
		await ticks(35)
		check(is_equal_approx(song.volume_db, initial), "最後一扇門關閉後恢復")
		pulses.clear()
		one.open()
		two.open()
		await ticks(156)
		check(pulses == [&"warning1", &"warning_high1", &"warning2", &"warning_high2"],
			"同幀紅閃，兩門仍各有兩聲")
		var one_gain: float = audio.get_node("warning2").volume_linear
		var two_gain: float = audio.get_node("warning_high2").volume_linear
		check(is_equal_approx(one_gain * one_gain + two_gain * two_gain, pow(db_to_linear(-4.0), 2)),
			"兩門不同音高同幀時維持單門的合計功率")
		room.reset_mechanisms()
		check(not audio.get_node("warning2").playing and not audio.get_node("warning_high2").playing,
			"重置停止兩聲尾音")
		await ticks(25)
		check(is_equal_approx(song.volume_db, initial), "重置後音量恢復")
		one.open()
		two.open()
		await ticks(124)
		one.reset()
		check(not audio.get_node("warning1").playing and audio.get_node("warning_high1").playing,
			"單獨重置 T1 時清除本門尾音，T2 繼續")
		await ticks(32)
		check(pulses[-1] == &"warning_high2" and pulses.count(&"warning2") == 1,
			"只剩 T2 的下一聲")
		check(is_equal_approx(audio.get_node("warning_high2").volume_db, -4.0), "單門恢復正常音量")


func test_gain() -> void:
	await load_level("first_echo")
	var audio := current_scene.get_node("LevelAudio")
	check(audio.get_node("pulse").bus == &"SFX", "成功音在音效通道")
	check(audio.get_node("warning1").bus == &"SFX", "警告在音效通道")
	for index in 2:
		var low: AudioStreamWAV = audio.get_node("warning%d" % (index + 1)).stream
		var high: AudioStreamWAV = audio.get_node("warning_high%d" % (index + 1)).stream
		var base: float = [880.0, 739.99][index]
		var raised: float = [1174.66, 987.77][index]
		check(tone(low, base) > 5 * tone(low, raised), "第一關與 T1 保留原提示音高")
		check(tone(high, raised) > 5 * tone(high, base), "T2 的單聲道主音提高五個半音")
	var music := AudioServer.get_bus_index(&"Music")
	var voice := AudioServer.get_bus_index(&"Voice")
	var sfx := AudioServer.get_bus_index(&"SFX")
	# 設定可跨行程保存，音效不一定是預設的 100%。
	var music_muted := AudioServer.is_bus_mute(music)
	var voice_db := AudioServer.get_bus_volume_db(voice)
	var sfx_muted := AudioServer.is_bus_mute(sfx)
	var sfx_db := AudioServer.get_bus_volume_db(sfx)
	AudioServer.set_bus_mute(music, true)
	AudioServer.set_bus_volume_db(voice, -9.0)
	current_scene.timed_door.open()
	await ticks(244)
	check(AudioServer.is_bus_mute(music) and AudioServer.is_bus_mute(sfx) == sfx_muted
		and AudioServer.get_bus_volume_db(sfx) == sfx_db and AudioServer.get_bus_volume_db(voice) == -9.0,
		"降配樂時維持使用者的靜音、音效與廣播設定")
	AudioServer.set_bus_mute(music, music_muted)
	AudioServer.set_bus_volume_db(voice, voice_db)


func tone(wav: AudioStreamWAV, hz: float) -> float:
	# 合併左右聲道後，比對音頭前 100 毫秒在指定頻率上的振幅。
	var data := wav.data
	var sum := Vector2.ZERO
	for i in 4800:
		var mono := data.decode_s16(i * 4) + data.decode_s16(i * 4 + 2)
		sum += Vector2.from_angle(TAU * hz * i / wav.mix_rate) * mono
	return sum.length()


func test_recording() -> void:
	await load_level("final_echo")
	var room := current_scene
	var audio := room.get_node("LevelAudio")
	var score: AudioStream = audio.music.stream
	var cues: Array[StringName] = []
	audio.cue_played.connect(func(cue, _source): cues.append(cue))
	Input.action_press(&"record_echo")
	await ticks(2)
	Input.action_release(&"record_echo")
	await ticks(598)
	check(room.recording and audio.music.stream == score, "錄滿前保持單曲")
	await ticks(3)
	check(not room.recording and room.slots[0].inputs.size() == 600, "10 秒自動停止")
	room.start_recording()
	await ticks(12)
	check(audio.music.stream == score, "重錄仍維持同一軌")
	room.finish_recording(false)
	await ticks(22)
	check(cues.count(&"record") == 2 and cues.count(&"rewind") == 2
		and audio.music.stream == score, "自動與手動各回溯一次")


func prepare(index: int, frames: int) -> void:
	var slot = current_scene.slots[index]
	slot.origin = Vector2(650 + index * 70, 584)
	for i in frames:
		slot.inputs.append(EchoCharacter.IDLE_INPUT)


func launch(index: int) -> void:
	current_scene.selected_slot = index
	current_scene.start_echo()


func test_echo_order() -> void:
	for first in 2:
		await load_level("final_echo")
		var room := current_scene
		var audio := room.get_node("LevelAudio")
		var score: AudioStream = audio.music.stream
		var second := 1 - first
		launch(first)
		check(audio.live_echoes == 0, "空槽不生成")
		prepare(first, 360)
		prepare(second, 4)
		launch(first)
		launch(first)
		await ticks(20)
		check(audio.live_echoes == 1 and audio.music.stream == score, "任一槽先生成且重按無效")
		var origin: Vector2 = room.slots[second].origin
		room.slots[second].origin = room.slots[first].echo.position
		launch(second)
		check(room.slots[second].blocked and audio.live_echoes == 1, "第二槽受阻不生成")
		room.slots[second].origin = origin
		launch(second)
		await ticks(20)
		check(audio.live_echoes == 2 and room.slots[second].echo.hold_frames > 0
			and audio.music.stream == score, "第二槽短回放停留仍為同一曲")
		paused = true
		await ticks(40)
		check(not audio.music.stream_paused and audio.live_echoes == 2, "暫停凍結分身但保留音樂")
		paused = false
		await ticks(212)
		check(audio.live_echoes == 1 and is_instance_valid(room.slots[first].echo)
			and audio.music.stream == score,
			"晚生成先消失也不換曲")
		var door = room.timed_doors[0]
		door.open()
		room.slots[first].echo.reset_to(Vector2(door.position.x, 584))
		door.close()
		await ticks(50)
		check(audio.live_echoes == 0 and audio.music.stream == score
			and not audio.music.ending, "最後一個分身遭門夾仍不收尾")


func test_regeneration() -> void:
	for delay in [22, 52]:
		await load_level("final_echo")
		var audio := current_scene.get_node("LevelAudio")
		var score: AudioStream = audio.music.stream
		prepare(0, 3)
		prepare(1, 60)
		launch(0)
		await ticks(184 + delay)
		check(audio.live_echoes == 0 and audio.music.stream == score, "離場後同一配樂")
		launch(1)
		await ticks(18)
		check(audio.live_echoes == 1 and audio.music.stream == score, "換槽再生成不換曲")
	await load_level("final_echo")
	var audio := current_scene.get_node("LevelAudio")
	var score: AudioStream = audio.music.stream
	for index in 2:
		prepare(index, 32)
		launch(index)
	await ticks(206)
	check(audio.live_echoes == 2 and audio.music.stream == score, "同時停留至最後數幀")
	await ticks(26)
	check(audio.live_echoes == 0 and audio.music.stream == score, "同時消失仍維持原曲")
	await ticks(32)
	check(audio.music.stream == score
		and not audio.music.ending, "場上清空不收尾")
