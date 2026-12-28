class_name PowerCurve
extends RefCounted
## The highest average power over any stretch of a ride, by the length of the stretch.
## Curves are dictionaries from seconds to watts, without lengths longer than the ride.

const LENGTHS: Array[int] = [1, 2, 3, 5, 7, 10, 15, 20, 30, 45, 60, 90, 120, 180, 240, 300, 420,
		600, 900, 1200, 1800, 2700, 3600, 5400, 7200, 10800, 14400]  # s
const METER := "power_meter"
const KEYBOARD := "keyboard"


## powers: average power of each second, W.
static func from_powers(powers: PackedFloat64Array) -> Dictionary[int, float]:
	var energy := PackedFloat64Array([0.0])  # J until each second
	for power in powers:
		energy.append(energy[-1] + power)
	var curve: Dictionary[int, float] = {}
	for length in LENGTHS:
		if length > powers.size():
			break
		var best := 0.0
		for end in range(length, energy.size()):
			best = maxf(best, energy[end] - energy[end - length])
		curve[length] = best / length
	return curve


## Saved rides have text keys, because of JSON.
static func to_saved(curve: Dictionary[int, float]) -> Dictionary:
	var saved := {}
	for length in curve:
		saved[str(length)] = curve[length]
	return saved


## Best of all rides whose power came from `source`. Power from the keyboard is not real, so
## it never counts as the best of a power meter.
static func best_of(rides: Array[Dictionary], source: String) -> Dictionary[int, float]:
	var best: Dictionary[int, float] = {}
	for ride in rides:
		var saved: Variant = ride.get("power_curve_w")
		if ride.get("power_source") != source or saved is not Dictionary:
			continue
		for length in LENGTHS:
			var power: Variant = saved.get(str(length))
			if power is float:
				best[length] = maxf(best.get(length, 0.0), power)
	return best


static func length_text(seconds: int) -> String:
	if seconds < 60:
		return "%d s" % seconds
	if seconds < 3600:
		return "%s min" % String.num(seconds / 60.0, 1).trim_suffix(".0")
	return "%s h" % String.num(seconds / 3600.0, 1).trim_suffix(".0")
