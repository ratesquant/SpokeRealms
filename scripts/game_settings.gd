class_name GameSettings
extends RefCounted
## Player options. They change only what is displayed, never the calculations.

var metric := false              # km and km/h instead of miles and mph
var exclude_zero_power := false  # leave coasting out of the average power

var _path: String


func _init(path: String = "user://settings.json") -> void:
	_path = path
	var saved := JsonFile.read(_path)
	metric = saved.get("metric", false) == true
	exclude_zero_power = saved.get("exclude_zero_power", false) == true


func save() -> void:
	var error := JsonFile.write(_path,
			{"metric": metric, "exclude_zero_power": exclude_zero_power})
	if error != OK:
		push_error("Could not save settings: %s" % error_string(error))
