extends "res://door_barrier.gd"

## One event at 1.0 s and one at 0.5 s, scoped to this door and opening.
signal warning_pulse(index: int)
signal countdown_reset

var pulses_sent := 0
var opened_since_reset := false

@onready var countdown: Label = $Countdown
@onready var timer: Timer = $Timer


func _ready() -> void:
	super._ready()
	# Sample the physics timer after its tick, even if several ticks share a render frame.
	process_physics_priority = timer.process_physics_priority + 1


func _physics_process(_delta: float) -> void:
	if state == State.JAMMED:
		close()
	elif state == State.OPEN:
		var left := timer.time_left
		countdown.text = tr("%d s") % ceili(left)
		if is_warning():
			var pulse := 1 if left > 0.5 else 2
			if pulses_sent < pulse:
				pulses_sent = pulse
				warning_pulse.emit(pulse)


func is_warning() -> bool:
	return state == State.OPEN and timer.time_left > 0.0 and timer.time_left <= 1.0


func warning_flash() -> bool:
	return is_warning() and fmod(1.0 - timer.time_left, 0.5) < 0.20


func open() -> void:
	if state != State.CLOSED:
		return

	pulses_sent = 0
	opened_since_reset = true
	timer.start()
	open_barrier()
	countdown.text = tr("%d s") % ceili(timer.time_left)


func close() -> void:
	timer.stop()
	close_barrier()
	show_closed_status()


func reset() -> void:
	opened_since_reset = false
	pulses_sent = 0
	timer.stop()
	close_barrier(false)
	show_closed_status()
	countdown_reset.emit()


func show_closed_status() -> void:
	countdown.text = "Box jammed" if state == State.JAMMED else "Closed"
