class_name RideStats
extends RefCounted
## Lap times and averages for one ride. SI units, no scene dependencies.
## The clock starts at the first tick with non-zero power and then keeps running.

## Power below this counts as zero, W. Raise it if a real power meter is noisy.
const ZERO_POWER_THRESHOLD := 0.01

var lap_length: float
var started := false
var duration := 0.0          # s
var distance := 0.0          # m
var lap_times: Array[float] = []
var max_heart_rate := 0      # bpm, 0 if never known

var _lap_start := 0.0        # s, ride time when the current lap began
var _energy := 0.0           # J
var _pedaling_energy := 0.0  # J, only while power is non-zero
var _pedaling_time := 0.0    # s
var _heart_beats := 0.0      # bpm times s
var _heart_time := 0.0       # s with a known heart rate


func _init(p_lap_length: float) -> void:
	lap_length = p_lap_length


## Records one physics tick that moved the bike from s_before to s_after.
## heart_rate: bpm, 0 if unknown.
func add_tick(s_before: float, s_after: float, power: float, dt: float, heart_rate := 0) -> void:
	var pedaling := power >= ZERO_POWER_THRESHOLD
	started = started or pedaling
	if not started:
		return
	var line := lap_length * (lap_times.size() + 1)
	if s_after >= line:
		# Find the moment within the tick when the bike crossed the line.
		var crossed := duration + dt * (line - s_before) / (s_after - s_before)
		lap_times.append(crossed - _lap_start)
		_lap_start = crossed
	duration += dt
	distance += s_after - s_before
	_energy += power * dt
	if pedaling:
		_pedaling_energy += power * dt
		_pedaling_time += dt
	if heart_rate > 0:
		_heart_beats += heart_rate * dt
		_heart_time += dt
		max_heart_rate = maxi(max_heart_rate, heart_rate)


func current_lap_time() -> float:
	return duration - _lap_start


## Ride time when the last full lap began, s.
func lap_start() -> float:
	return _lap_start - last_lap()


func last_lap() -> float:
	return INF if lap_times.is_empty() else lap_times[-1]


func average_power(exclude_zero: bool) -> float:
	if exclude_zero:
		return _pedaling_energy / _pedaling_time if _pedaling_time > 0.0 else 0.0
	return _energy / duration if duration > 0.0 else 0.0


## bpm, over the time with a known heart rate. 0 if it was never known.
func average_heart_rate() -> float:
	return _heart_beats / _heart_time if _heart_time > 0.0 else 0.0


## Includes any time spent stopped after the clock started.
func average_speed() -> float:
	return distance / duration if duration > 0.0 else 0.0


## Of all laps, also the first one with its standing start. INF if there is none.
static func best_lap(laps: Array) -> float:
	var best := INF
	for lap: float in laps:
		best = minf(best, lap)
	return best


## Lap 1 is a standing start, so it also has a best of its own. INF if there is none.
static func best_standing_lap(laps: Array) -> float:
	return INF if laps.is_empty() else float(laps[0])


## Data for the ride history. Names carry the unit. Both power averages are
## saved, so the display option can change later without losing anything.
func to_dictionary() -> Dictionary:
	var ride := {
		"date": Time.get_datetime_string_from_system(),
		"duration_s": duration,
		"distance_m": distance,
		"average_power_w": average_power(false),
		"average_power_excluding_zero_w": average_power(true),
		"zero_power_threshold_w": ZERO_POWER_THRESHOLD,
		"average_speed_mps": average_speed(),
		"lap_times_s": lap_times,
	}
	if _heart_time > 0.0:
		ride["average_heart_rate_bpm"] = average_heart_rate()
		ride["max_heart_rate_bpm"] = max_heart_rate
	return ride
