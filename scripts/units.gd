class_name Units
extends RefCounted
## Display only. Everything else (physics, statistics, saved files) is in SI units.

const METERS_PER_MILE := 1609.344
const METERS_PER_KM := 1000.0
const METERS_PER_FOOT := 0.3048
const SECONDS_PER_HOUR := 3600.0


static func distance(meters: float, metric: bool) -> float:
	return meters / (METERS_PER_KM if metric else METERS_PER_MILE)


static func speed(meters_per_second: float, metric: bool) -> float:
	return distance(meters_per_second * SECONDS_PER_HOUR, metric)


static func distance_name(metric: bool) -> String:
	return "km" if metric else "mi"


static func speed_name(metric: bool) -> String:
	return "km/h" if metric else "mph"


## Formats seconds as m:ss.hh, from an hour on as h:mm:ss, or "--" if there is no time yet (INF).
static func lap_time(seconds: float) -> String:
	if not is_finite(seconds):
		return "--"
	var hundredths := roundi(seconds * 100.0)
	if hundredths >= 360000:
		return duration(seconds)
	@warning_ignore("integer_division")
	return "%d:%02d.%02d" % [hundredths / 6000, hundredths / 100 % 60, hundredths % 100]


## Formats a longer time as h:mm:ss.
static func duration(seconds: float) -> String:
	var whole := roundi(seconds)
	@warning_ignore("integer_division")
	return "%d:%02d:%02d" % [whole / 3600, whole / 60 % 60, whole % 60]


static func distance_text(meters: float, metric: bool) -> String:
	return "%.2f %s" % [distance(meters, metric), distance_name(metric)]


static func speed_text(meters_per_second: float, metric: bool) -> String:
	return "%.1f %s" % [speed(meters_per_second, metric), speed_name(metric)]


static func elevation_text(meters: float, metric: bool) -> String:
	var value := meters if metric else meters / METERS_PER_FOOT
	return "%.0f %s" % [roundf(value) + 0.0, "m" if metric else "ft"]  # + 0.0 avoids "-0"


## Grade in percent as rise / horizontal distance, like road signs.
static func grade_text(sin_slope: float) -> String:
	return "%+.1f" % (snappedf(TrackData.grade_from_sin(sin_slope) * 100.0, 0.1) + 0.0)
