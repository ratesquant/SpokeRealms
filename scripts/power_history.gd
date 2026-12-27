class_name PowerHistory
extends RefCounted
## Average power in equal time slots over the last part of a ride.
## SI units, no scene dependencies.

const SLOTS := 60

var slot_duration: float               # s
var elapsed := 0.0                     # s
var _finished: Array[float] = []       # W, oldest first
var _energy := 0.0                     # J, in the current slot
var _time := 0.0                       # s, in the current slot


## window: how many seconds to remember.
func _init(window: float) -> void:
	slot_duration = window / SLOTS


func add_tick(power: float, dt: float) -> void:
	elapsed += dt
	_energy += power * dt
	_time += dt
	if _time >= slot_duration - 0.5 * dt:
		_finished.append(_energy / _time)
		if _finished.size() > SLOTS - 1:  # leaves room for the current slot
			_finished.pop_front()
		_energy = 0.0
		_time = 0.0


## Average power per slot in W, oldest first. The last one is still filling up.
func averages() -> Array[float]:
	var all := _finished.duplicate()
	if _time > 0.0:
		all.append(_energy / _time)
	return all
