class_name RideRecorder
extends RefCounted
## Writes one line per second of a ride to a CSV file, in SI units. Each line is on disk at
## once, so a crash loses at most a second. Also keeps the power for the power curve.

const HEADINGS: Array[String] = ["time_s", "distance_m", "speed_mps", "power_w", "heart_rate_bpm",
		"cadence_rpm", "grade_percent", "fps"]

const KEPT: Array[String] = ["distance_m", "speed_mps", "cadence_rpm"]

var powers := PackedFloat64Array()  # W, average of each second
var path: String

var _kept: Dictionary[String, PackedFloat64Array] = {}  # by heading, the values of each second
var _file: FileAccess
var _has_failed := false
var _is_finished := false
var _time := 0.0                    # s, in the current second
var _energy := 0.0                  # J


func _init(p_path: String) -> void:
	path = p_path
	for heading in KEPT:
		_kept[heading] = PackedFloat64Array()


## One physics tick, from the start of the clock. The other values are those at the end of a
## second. NAN leaves a value empty: it is unknown.
func add_tick(power: float, dt: float, now: Callable) -> void:
	if _is_finished:
		return  # the ride goes on for a tick after it was saved, and opening the file again empties it
	_time += dt
	_energy += power * dt
	if _time < 1.0 - 0.5 * dt:
		return
	powers.append(_energy / _time)
	_time = 0.0
	_energy = 0.0
	var values: Dictionary = now.call()
	for heading in KEPT:
		_kept[heading].append(values[heading])
	_write(values)


## What GhostLap needs, by heading, one value per second. The first one is of second 1.
func recorded() -> Dictionary:
	var values: Dictionary = _kept.duplicate()
	values["power_w"] = powers
	return values


## The same from the file of an earlier ride. Empty if there is none. Unknown power is 0.
static func read(file_path: String) -> Dictionary:
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		return {}
	var headings := file.get_csv_line()
	var columns: Dictionary[String, int] = {}
	var values: Dictionary[String, PackedFloat64Array] = {}
	for heading: String in KEPT + ["power_w"]:
		columns[heading] = headings.find(heading)
		values[heading] = PackedFloat64Array()
		if columns[heading] < 0:
			return {}
	while not file.eof_reached():
		var cells := file.get_csv_line()
		if cells.size() < headings.size():
			break  # the end, or a line that a crash cut off
		for heading in columns:
			var cell := cells[columns[heading]]
			values[heading].append(cell.to_float() if cell != "" else NAN if heading == "cadence_rpm" else 0.0)
	return Dictionary(values)


func finish() -> void:
	_is_finished = true
	if _file != null:
		_file.close()
		_file = null


## values: by heading, without time_s and power_w.
func _write(values: Dictionary) -> void:
	if _file == null:
		if _has_failed:
			return
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		_file = FileAccess.open(path, FileAccess.WRITE)
		if _file == null:
			_has_failed = true
			push_warning("Could not make %s: %s" % [path, error_string(FileAccess.get_open_error())])
			return
		_file.store_line(",".join(HEADINGS))
	var has_power: bool = values.get("has_power", true)
	var cells := PackedStringArray([str(powers.size()), _text(values["distance_m"], 2), _text(values["speed_mps"], 3),
			_text(powers[-1] if has_power else NAN, 1), _text(values["heart_rate_bpm"], 0),
			_text(values["cadence_rpm"], 0), _text(values["grade_percent"], 2), _text(values["fps"], 0)])
	_file.store_line(",".join(cells))
	_file.flush()


static func _text(value: float, decimals: int) -> String:
	return "" if is_nan(value) else String.num(value, decimals)
