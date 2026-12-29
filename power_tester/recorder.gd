class_name Recorder
extends RefCounted
## Writes one line per second with the power and cadence of every meter. Each value is the
## average over that second, however often the meter sends. Empty means no signal.

const SAVE_EVERY := 10                  # s, so that not much is lost if the program crashes

## Of one meter during the current second.
class Second:
	var power := 0.0                    # W * s
	var power_s := 0.0
	var cadence := 0.0
	var cadence_s := 0.0

var path := ""
var error := OK                         # of the last save
var rows: Array[Dictionary] = []        # by address: Vector2(power, cadence); NAN = unknown

var _names: Dictionary[String, String] = {}  # by address, of the meters that sent a value
var _started := 0.0                     # Unix time, local
var _passed := 0.0                      # s of the current second
var _now: Dictionary[String, Second] = {}


func _init(folder: String) -> void:
	_started = Time.get_unix_time_from_datetime_dict(Time.get_datetime_dict_from_system())
	DirAccess.make_dir_recursive_absolute(folder)
	path = folder.path_join("power_%s.csv" % Time.get_datetime_string_from_unix_time(int(_started)).replace(":", "-").replace("T", "_"))


## Call every frame with the time since the last call.
func add(meters: Array, delta: float) -> void:
	while delta > 0.0:
		var part := minf(delta, 1.0 - _passed)
		for meter: PowerMeters.Meter in meters:
			var second: Second = _now.get_or_add(meter.address, Second.new())
			var power := meter.get_power()
			var cadence := meter.get_cadence()
			if not is_nan(power):
				_names[meter.address] = meter.name
				second.power += power * part
				second.power_s += part
			if not is_nan(cadence):
				second.cadence += cadence * part
				second.cadence_s += part
		_passed += part
		delta -= part
		if _passed > 0.99999:
			_end_second()


func _end_second() -> void:
	var row := {}
	for address in _now:
		var second := _now[address]
		row[address] = Vector2(second.power / second.power_s if second.power_s > 0.0 else NAN,
				second.cadence / second.cadence_s if second.cadence_s > 0.0 else NAN)
	rows.append(row)
	_now.clear()
	_passed = 0.0
	if rows.size() % SAVE_EVERY == 0:
		save()


## Average power and cadence of a meter, over the seconds in which every meter had a signal,
## so that the averages can be compared. NAN if unknown.
func average(address: String) -> Vector2:
	var sum := Vector2.ZERO
	var count := 0
	var turning := 0
	for row in rows:
		if address not in _names or not _names.keys().all(func(other: String) -> bool:
				return other in row and not is_nan(row[other].x)):
			continue
		count += 1
		sum.x += row[address].x
		if not is_nan(row[address].y):
			turning += 1
			sum.y += row[address].y
	return Vector2(sum.x / count if count > 0 else NAN, sum.y / turning if turning > 0 else NAN)


func save() -> void:
	var text := "time_s,clock"
	var used: Array[String] = []
	for address in _names:
		var name := _names[address].replace("\"", "'")
		var unique := name
		var number := 2
		while unique in used:
			unique = "%s (%d)" % [name, number]
			number += 1
		used.append(unique)
		text += ",\"%s power_w\",\"%s cadence_rpm\"" % [unique, unique]
	text += "\n"
	for i in rows.size():
		text += "%d,%s" % [i + 1, Time.get_datetime_string_from_unix_time(int(_started) + i + 1, true)]
		for address in _names:
			var values: Vector2 = rows[i].get(address, Vector2(NAN, NAN))
			text += ",%s,%s" % [_number(values.x), _number(values.y)]
		text += "\n"
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		error = FileAccess.get_open_error()
		return
	file.store_string(text)
	file.close()
	error = file.get_error()


static func _number(value: float) -> String:
	return "" if is_nan(value) else "%.1f" % value
