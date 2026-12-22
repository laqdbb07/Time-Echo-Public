extends "res://test_room.gd"

signal slot_unlocked
signal lockdown_started

enum Phase { BOOT, PRACTICE, UNLOCK, LOCKDOWN }
const DISPLAY := preload("res://calibration_display.gd")

var phase := Phase.BOOT
var elapsed := 0.0
var unlock_time := 0.0
const SEQUENCE := preload("res://calibration_sequence.gd")
const REVEAL := 3.5
const CONTINUE_DELAY := 4.0
const UNLOCK_CUES := [[0.50, &"record"], [1.80, &"plate_up"], [1.82, &"pulse_high"], [2.08, &"spawn"], [2.82, &"pulse_high"]]
const INCIDENT_CUES := [
	[0.8, &"power"], [1.6, &"lift"], [3.52, &"select"],
	[4.05, &"power"], [4.85, &"lift"], [6.77, &"select"],
	[7.30, &"power"], [8.10, &"lift"], [9.34, &"rewind"],
	[10.48, &"stop"], [11.15, &"warning1"], [11.82, &"shut"], [12.1, &"land"],
	[12.65, &"warning2"], [13.65, &"pulse"], [15.35, &"power"], [16.13, &"select"]
]
var next_cue := 0
@onready var sequence := SEQUENCE.new()
const RECORD_LIMIT_X := 421.0
var recorded_activation := false
var missed := false
var replay_activated := false
@onready var gate := $PressurePlateDoor
@onready var flow := $LevelFlow
@onready var display := DISPLAY.new()


func _ready() -> void:
	available_slots = 1
	super._ready()
	$PlateBox.can_push = func(_actor): return false
	test_button.pressed.connect(on_activation)
	$Exit.can_complete = func(): return executing and replay_activated
	add_child(sequence)
	$EchoStatus.add_child(display)
	player.set_physics_process(false)


func _physics_process(delta: float) -> void:
	elapsed += delta
	if phase in [Phase.UNLOCK, Phase.LOCKDOWN]:
		unlock_time += delta
		var gain := -4.5 * (1.0 - smoothstep(4.36, 5.54, unlock_time))
		if phase == Phase.LOCKDOWN:
			gain += linear_to_db(maxf(0.00001, 1.0 - smoothstep(9.34, 10.48, elapsed)))
		$LevelAudio.music.set_calibration_gain(gain)
	match phase:
		Phase.BOOT:
			if elapsed >= 1.5:
				phase = Phase.PRACTICE
				player.set_physics_process(true)
		Phase.PRACTICE:
			if feedback_key == "Move left of the start before recording." and player.position.x <= RECORD_LIMIT_X:
				feedback_key = ""
			super._physics_process(delta)
		Phase.UNLOCK:
			play_cues(UNLOCK_CUES)
			sequence.unlock_shot(elapsed)
			if elapsed >= 2.93:
				$LevelAudio.announce(&"calibrated")
			if elapsed <= REVEAL + 0.10:
				echo_status.strips[1].animate_transfer(elapsed)
			if elapsed >= 2.08 and available_slots == 1:
				available_slots = 2
				slot_unlocked.emit()
		Phase.LOCKDOWN:
			play_cues(INCIDENT_CUES)
			sequence.update_shot(elapsed)
			if elapsed >= SEQUENCE.ALARM:
				$LevelAudio.announce(&"lockdown")
			if elapsed >= SEQUENCE.END:
				flow.finish_tutorial()


func play_cues(cues: Array) -> void:
	while next_cue < cues.size() and elapsed >= cues[next_cue][0]:
		$LevelAudio.play(cues[next_cue][1], self)
		next_cue += 1


func _unhandled_input(event: InputEvent) -> void:
	if flow.transition_pending or get_tree().paused:
		return
	if phase != Phase.PRACTICE and event.is_action_pressed("restart"):
		get_viewport().set_input_as_handled()
		flow.restart_level()
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_K or event.keycode == KEY_K):
		get_viewport().set_input_as_handled()
		flow.finish_tutorial(true)
		return
	if phase == Phase.UNLOCK and elapsed >= CONTINUE_DELAY and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		phase = Phase.LOCKDOWN
		elapsed = 0
		next_cue = 0
		sequence.begin()
		lockdown_started.emit()


func start_recording() -> void:
	if player.position.x > RECORD_LIMIT_X:
		feedback_key = "Move left of the start before recording."
		return
	recorded_activation = false
	missed = false
	super.start_recording()


func on_activation() -> void:
	if recording:
		recorded_activation = true
	elif executing:
		# 玩家回到 B 板也能開門，只有 Echo 自己的 E 才算示範成功。
		var echo := slots[0].echo
		if is_instance_valid(echo) and gate.last_actor == echo:
			replay_activated = true


func finish_recording(before_player_step: bool) -> void:
	missed = not recorded_activation
	super.finish_recording(before_player_step)


func start_echo() -> void:
	super.start_echo()
	if executing:
		missed = false


func unlock() -> void:
	if phase != Phase.PRACTICE:
		return
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO
	phase = Phase.UNLOCK
	elapsed = 0
	feedback_key = ""
	echo_status.strips[1].animate_transfer(0)
	sequence.prepare()
	$LevelAudio.play(&"pulse_high", self)


func instruction() -> String:
	if phase == Phase.BOOT:
		return "Wrist device detected. Calibrating..."
	if phase != Phase.PRACTICE:
		return ""
	if recording:
		if gate.activated and recorded_activation:
			return "Stay on B for a moment. Press Q again to save."
		if gate.plate_a.powered and gate.plate_b.powered:
			return "Both plates are powered. Press E to open the gate."
		return "Walk to B beside the crate. Stop there and press E."
	if executing:
		if player.position.x > gate.position.x + 20:
			return "Jump onto the step with Space and walk to the exit."
		if gate.activated and replay_activated:
			return "Hold D to walk through while your Echo holds B."
		if not is_instance_valid(slots[0].echo) or slots[0].echo.replay_frames_left() == 0:
			return "The gate is closed. Press R to try again."
		return "Watch your Echo. Walk right when the gate opens."
	if missed:
		return "Button not activated. Q to retry, F to replay. Press E on B."
	if slots[0].is_ready():
		return "Press F. Your Echo will repeat your actions."
	if player.position.x > RECORD_LIMIT_X:
		return "Hold A to walk left to the Q sign."
	if player.position.x < 304:
		return "Walk right with D to the Q sign."
	return "Press Q to start recording, then walk left to B."
