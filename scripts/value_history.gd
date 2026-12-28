class_name ValueHistory
extends RefCounted
## Average of a value, such as power or heart rate, in equal time slots over the last part
## of a ride. SI units, no scene dependencies.

const SLOTS := 60

var slot_duration: float               # s
var elapsed := 0.0                     # s
var _finished: Array[float] = []       # oldest first, NAN where the value was unknown
var _sum := 0.0                        # value times seconds, in the current slot
var _time := 0.0                       # s, in the current slot
var _known_time := 0.0                 # s of it with a known value


## window: how many seconds to remember.
func _init(window: float) -> void:
	slot_duration = window / SLOTS


## value: NAN if unknown, for example while a sensor is not connected.
func add_tick(value: float, dt: float) -> void:
	elapsed += dt
	_time += dt
	if not is_nan(value):
		_sum += value * dt
		_known_time += dt
	if _time >= slot_duration - 0.5 * dt:
		_finished.append(_average())
		if _finished.size() > SLOTS - 1:  # leaves room for the current slot
			_finished.pop_front()
		_sum = 0.0
		_time = 0.0
		_known_time = 0.0


## Average per slot, oldest first. The last one is still filling up.
func averages() -> Array[float]:
	var all := _finished.duplicate()
	if _time > 0.0:
		all.append(_average())
	return all


func _average() -> float:
	return _sum / _known_time if _known_time > 0.0 else NAN
