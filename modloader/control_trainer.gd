extends "res://devices/sim/simulated_trainer.gd"
## Stands in for a smart trainer while a keyboard, a steering wheel or a gamepad
## rides the bike (controls.gd): the gas is told to the game as watts and rpm.
## It is a kind of the game's own simulator, so the game treats it as one: no
## auto-pause, and no real trainer turning up takes over in the middle of a ride.

const SEND_EVERY := 0.2          ## seconds between readings

var label := "Controller"
var watts := 0
var rpm := 0
var _clock := 0.0


func display_name() -> String:
	return label


## The game's simulator would pedal by itself here, once a second: say what the gas says instead.
func step(_dt: float) -> void:
	_send()


func _process(delta: float) -> void:
	_clock += delta
	if _clock >= SEND_EVERY and is_device_connected():
		_clock = 0.0
		_send()


func _send() -> void:
	power_changed.emit(watts)
	cadence_changed.emit(rpm)
	speed_changed.emit(_speed_for(float(watts)))


func current_power() -> float:
	return float(watts)
