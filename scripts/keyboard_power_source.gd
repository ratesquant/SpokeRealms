class_name KeyboardPowerSource
extends PowerSource
## Up / Down change the power by 10 W. Holding a key repeats.

const STEP := 10.0           # W
const MAX_POWER := 1000.0    # W

var _power := 0.0


func get_power() -> float:
	return _power


func _unhandled_key_input(event: InputEvent) -> void:
	# Holding a key sends repeated "echo" events, which also count as pressed.
	if not event.is_pressed():
		return
	match (event as InputEventKey).keycode:
		KEY_UP:
			_power = minf(_power + STEP, MAX_POWER)
		KEY_DOWN:
			_power = maxf(_power - STEP, 0.0)
