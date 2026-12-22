extends RefCounted
## 固定幀測試可能在混音執行緒收到停止事件前跑完，先卸載關卡再等混音完成。

static func finish(tree: SceneTree, failures: int) -> void:
	tree.unload_current_scene()
	preload("res://audio/afterimage.gd").clear_handoffs(tree)
	await tree.process_frame
	var deadline := Time.get_ticks_msec() + 500
	var previous := AudioServer.get_time_since_last_mix()
	var mixes := 0
	while mixes < 3 and Time.get_ticks_msec() < deadline:
		OS.delay_msec(2)
		var elapsed := AudioServer.get_time_since_last_mix()
		if elapsed < previous:
			mixes += 1
		previous = elapsed
		await tree.process_frame
	tree.quit(int(failures > 0))
