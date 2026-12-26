class_name Units
extends RefCounted
## Display only. Everything else (physics, statistics, saved files) is in SI units.

const METERS_PER_MILE := 1609.344
const METERS_PER_KM := 1000.0
const SECONDS_PER_HOUR := 3600.0


static func distance(meters: float, metric: bool) -> float:
	return meters / (METERS_PER_KM if metric else METERS_PER_MILE)


static func speed(meters_per_second: float, metric: bool) -> float:
	return distance(meters_per_second * SECONDS_PER_HOUR, metric)


static func distance_name(metric: bool) -> String:
	return "km" if metric else "mi"


static func speed_name(metric: bool) -> String:
	return "km/h" if metric else "mph"


## Formats seconds as m:ss.hh, or "--" if there is no time yet (INF).
static func lap_time(seconds: float) -> String:
	if not is_finite(seconds):
		return "--"
	var hundredths := roundi(seconds * 100.0)
	@warning_ignore("integer_division")
	return "%d:%02d.%02d" % [hundredths / 6000, hundredths / 100 % 60, hundredths % 100]
