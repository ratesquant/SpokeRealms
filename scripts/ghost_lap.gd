class_name GhostLap
extends RefCounted
## One lap of an earlier ride, or of this one, second by second: where the rider was, and with how
## much power. Made from the lines per second that RideRecorder writes. SI units, no scene.

const POWER_OVER := 3        # s, the shown power is the average over these
const MOST_ERROR := 5.0      # m between the start line and the recorded place, or the recording does not fit

var seconds := 0.0           # lap time

# At the start of the lap, at each full second of the ride, and at the finish.
var _times := PackedFloat64Array()      # s since the start of the lap
var _distances := PackedFloat64Array()  # m since the start line
var _speeds := PackedFloat64Array()     # m/s
var _powers := PackedFloat64Array()     # W
var _cadences := PackedFloat64Array()   # rpm, NAN if unknown


## The fastest lap of these rides that has a recording: only the first ones of each ride
## if is_first, because they have a standing start. Null if there is none.
static func best_of(rides: Array[Dictionary], storage: RideStorage, is_first: bool, length: float) -> GhostLap:
	var laps: Array[Dictionary] = []
	for ride in rides:
		var start := 0.0
		var times: Array = ride.get("lap_times_s", [])
		for i in times.size():
			if (i == 0 or not is_first) and ride.has("seconds_file"):
				laps.append({"time": float(times[i]), "start": start, "number": i, "file": ride["seconds_file"]})
			start += float(times[i])
	laps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["time"] < b["time"])
	for lap in laps:
		var ghost := make(RideRecorder.read(storage.seconds_path(lap["file"])), lap["start"], lap["time"], lap["number"], length)
		if ghost != null:
			return ghost
	return null


## recorded: as from RideRecorder.recorded(). start: s, ride time when the lap began. number: from 0.
## The recording may end up to a second before the lap. Null if it does not fit.
static func make(recorded: Dictionary, start: float, lap_time: float, number: int, length: float) -> GhostLap:
	var distances: PackedFloat64Array = recorded.get("distance_m", PackedFloat64Array())
	var speeds: PackedFloat64Array = recorded.get("speed_mps", PackedFloat64Array())
	if lap_time <= 0.0 or distances.size() < floori(start + lap_time):
		return null
	var ghost := GhostLap.new()
	ghost.seconds = lap_time
	# The first line of the file is second 1.
	var before := floori(start)
	var from := number * length
	var d0 := distances[before - 1] if before > 0 else 0.0
	var v0 := speeds[before - 1] if before > 0 else 0.0
	if before < distances.size():
		var there := _between(d0, v0, distances[before], speeds[before], 1.0, start - before)
		if absf(there - from) > MOST_ERROR:
			return null
		v0 = lerpf(v0, speeds[before], start - before)
	ghost._add(0.0, 0.0, v0, recorded, before - 1)
	for second in range(before + 1, ceili(start + lap_time)):
		ghost._add(second - start, clampf(distances[second - 1] - from, ghost._distances[-1], length), speeds[second - 1], recorded, second - 1)
	if absf(length - ghost._distances[-1]) > maxf(ghost._speeds[-1], 1.0) * 1.5 + MOST_ERROR:
		return null
	ghost._add(lap_time, length, ghost._speeds[-1], recorded,
			mini(ceili(start + lap_time), distances.size()) - 1)
	return ghost


func _add(time: float, distance: float, speed: float, recorded: Dictionary, line: int) -> void:
	_times.append(time)
	_distances.append(distance)
	_speeds.append(speed)
	var power := 0.0
	var first := maxi(line - POWER_OVER + 1, 0)
	for i in range(first, line + 1):
		power += recorded["power_w"][i] / (line + 1 - first)
	_powers.append(power)
	_cadences.append(recorded["cadence_rpm"][line] if line >= 0 else NAN)


## m since the start line. After the finish it goes on at the same speed.
func distance_at(time: float) -> float:
	if time >= seconds:
		return _distances[-1] + _speeds[-1] * (time - seconds)
	return _distance_in(_part_at(time), maxf(time, 0.0))


## When the ghost was at this place, s since the start of the lap.
func time_at(distance: float) -> float:
	if distance <= 0.0:
		return 0.0
	if distance >= _distances[-1]:
		return seconds
	var i := clampi(_distances.bsearch(distance) - 1, 0, _times.size() - 2)
	var early := _times[i]
	var late := _times[i + 1]
	for k in 16:
		var middle := (early + late) / 2.0
		if _distance_in(i, middle) < distance:
			early = middle
		else:
			late = middle
	return (early + late) / 2.0


func speed_at(time: float) -> float:
	var i := _part_at(time)
	return lerpf(_speeds[i], _speeds[i + 1], clampf((time - _times[i]) / (_times[i + 1] - _times[i]), 0.0, 1.0))


## W, the average of the last seconds. Changes once per second.
func power_at(time: float) -> float:
	return _powers[_part_at(time) + (1 if time >= seconds else 0)]


## rpm, NAN if unknown.
func cadence_at(time: float) -> float:
	return _cadences[_part_at(time) + 1]


func _part_at(time: float) -> int:
	return clampi(_times.bsearch(time, false) - 1, 0, _times.size() - 2)


func _distance_in(i: int, time: float) -> float:
	var length := _times[i + 1] - _times[i]
	return _between(_distances[i], _speeds[i], _distances[i + 1], _speeds[i + 1], length, (time - _times[i]) / length)


## A smooth way between two places with known speeds. share: 0 to 1 of the time between them.
static func _between(d0: float, v0: float, d1: float, v1: float, time: float, share: float) -> float:
	var a := share * share * (3.0 - 2.0 * share)
	var b := share * (1.0 - share) * (1.0 - share) * time
	var c := share * share * (share - 1.0) * time
	return clampf(lerpf(d0, d1, a) + b * v0 + c * v1, d0, maxf(d0, d1))
