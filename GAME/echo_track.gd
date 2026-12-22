extends RefCounted
## Read-only presentation of one take. Frame zero is the first sampled input.
## Only index new samples. Saving a take keeps the same object, overwriting swaps it.

enum State { EMPTY, RECORDING, READY, REPLAYING, HOLDING, USED }

var interactions := PackedInt32Array()
var jumps := PackedInt32Array()
var duration := 0
var remaining := 0
var state := State.EMPTY
var selected := false
var blocked := false
var locked := false
var unavailable := false
var unlocked := false
var limit := 0
var _take: RefCounted


func sync(level: Node, index: int) -> bool:
	var active: bool = level.selected_slot == index
	var recording: bool = active and level.recording != null
	var take = level.recording if recording else level.slots[index]
	var changed: bool = _take != take or selected != active or locked != level.executing or blocked != take.blocked
	if unavailable != (index >= level.available_slots):
		unavailable = index >= level.available_slots
		changed = true
	unlocked = index == 1 and not unavailable and level.scene_file_path == "res://calibration.tscn"
	if _take != take:
		_take = take
		interactions.clear()
		jumps.clear()
		duration = 0
	selected = active
	locked = level.executing
	blocked = take.blocked
	limit = level.RECORDING_SECONDS * Engine.physics_ticks_per_second
	var length: int = take.inputs.size()
	if duration != length:
		for frame in range(duration, length):
			var sample: Dictionary = take.inputs[frame]
			if sample.interact:
				interactions.append(frame)
			if sample.jump:
				jumps.append(frame)
		duration = length
		changed = true
	var previous := state
	var before := remaining
	remaining = 0
	if recording:
		state = State.RECORDING
		remaining = limit - duration
	elif is_instance_valid(take.echo) and not take.echo.is_queued_for_deletion():
		remaining = take.echo.replay_frames_left()
		if remaining > 0:
			state = State.REPLAYING
		else:
			state = State.HOLDING
			remaining = take.echo.hold_frames_left()
	elif take.used:
		state = State.USED
	else:
		state = State.READY if take.is_ready() else State.EMPTY
	return changed or state != previous or remaining != before


func title(include_time := false) -> String:
	if unlocked:
		return tr("Unlocked")
	if unavailable:
		return tr("Locked")
	match state:
		State.RECORDING:
			return tr("Recording %s") % time_left() if include_time else tr("Recording")
		State.REPLAYING:
			return tr("Replaying %s") % time_left() if include_time else tr("Replaying")
		State.HOLDING:
			return tr("Holding %s") % time_left() if include_time else tr("Holding")
		State.READY:
			return tr("Ready · Blocked") if blocked else tr("Ready")
		State.USED:
			return tr("Already used")
		_:
			return tr("Empty · Locked") if locked else tr("Empty")


func elapsed_text() -> String:
	var rate := float(Engine.physics_ticks_per_second)
	if state == State.REPLAYING:
		return tr("Played   %.3f s") % ((duration - remaining) / rate)
	if state == State.HOLDING:
		return tr("Held   %.3f s") % (EchoCharacter.HOLD_SECONDS - remaining / rate)
	return ""


func time_left() -> String:
	var seconds := float(remaining) / Engine.physics_ticks_per_second
	return tr("%.1f s") % (ceilf(seconds * 10.0) / 10.0)


func length_text() -> String:
	return tr("%.2f s") % (float(duration) / Engine.physics_ticks_per_second)


func progress() -> float:
	if state == State.HOLDING:
		return float(remaining) / (EchoCharacter.HOLD_SECONDS * Engine.physics_ticks_per_second)
	if state == State.RECORDING:
		return float(duration) / limit
	if state == State.REPLAYING:
		return float(duration - remaining) / duration
	return 1.0 if duration else 0.0
