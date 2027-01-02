class_name SensorPicker
extends VBoxContainer
## Settings row for one kind of sensor. Shows the one in use as confirmation, with a button
## to pair or change it, which opens a list of the sensors found nearby. Several heart rate
## straps can be paired; each one can be unpaired on its own.

var _sensors: BleSensors
var _kind: String
var _hint: String
var _status: Label
var _buttons := HBoxContainer.new()
var _list := HFlowContainer.new()
var _is_open := false
var _shown := ""             # what the buttons were made for


func _init(sensors: BleSensors, kind: String, title: String, hint: String) -> void:
	_sensors = sensors
	_kind = kind
	_hint = hint
	add_theme_constant_override("separation", 4)
	_status = HexTheme.make_label("", 16)
	for label: Label in [HexTheme.make_label(title, 24), _status]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(label)
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 12)
	add_child(_buttons)
	_list.alignment = FlowContainer.ALIGNMENT_CENTER
	_list.add_theme_constant_override("h_separation", 12)
	_list.add_theme_constant_override("v_separation", 12)
	add_child(_list)


func _process(_delta: float) -> void:
	_status.text = _status_text()
	# Sensors report several times a second. New buttons only when something changed,
	# because a button that is replaced while it is held down does nothing.
	var names := PackedStringArray()
	for sensor in _sensors.found(_kind):
		names.append(sensor.address + sensor.name)
	var now := str([_is_open, _sensors.is_scanning, _sensors.paired.get(_kind), _straps(), names])
	if now != _shown:
		_shown = now
		_make_buttons()


func _status_text() -> String:
	if _sensors.problem != "":
		return _sensors.problem
	if _is_open:
		if _sensors.is_scanning:
			return "Searching ...  " + _hint
		return "Choose one, or search again." if not _sensors.found(_kind).is_empty() \
				else "Nothing found.  " + _hint
	if _kind not in _sensors.paired:
		return "Not paired."
	var sensor := _sensors.paired_sensor(_kind)
	var state := "searching ..."
	if sensor != null:
		match sensor.state:
			BleSensors.State.CONNECTING:
				state = "connecting ..."
			BleSensors.State.READY:
				state = "connected"
				if _kind == BleSensors.HEART and _sensors.get_heart_rate() > 0:
					state += ", %d bpm" % _sensors.get_heart_rate()
				elif _kind == BleSensors.POWER and _sensors.is_connected_to_sensor():
					state += ", %.0f W" % _sensors.get_power()
	var name_shown: String = _sensors.paired[_kind]["name"]
	if sensor == null and _straps().size() > 1:
		name_shown = " or ".join(_straps().map(func(strap: Dictionary) -> String: return strap["name"]))
	return "%s:  %s" % [name_shown, state]


## All paired straps, none in the row of the power meter.
func _straps() -> Array[Dictionary]:
	return _sensors.straps if _kind == BleSensors.HEART else [] as Array[Dictionary]


func _make_buttons() -> void:
	for box: Control in [_buttons, _list]:
		for button in box.get_children():
			box.remove_child(button)
			button.queue_free()
	var is_paired := _kind in _sensors.paired
	if not _is_open:
		_add(_buttons, "Pair" if not is_paired else "Add or change" if _kind == BleSensors.HEART else "Change", HexTheme.SECONDARY, _open)
		return
	if not _sensors.is_scanning:
		_add(_buttons, "Search again", HexTheme.SECONDARY, _sensors.scan)
	if is_paired and _straps().size() < 2:
		_add(_buttons, "Unpair", HexTheme.SECONDARY, _unpair)
	_add(_buttons, "Close", HexTheme.SECONDARY, _close)
	for sensor in _sensors.found(_kind):
		var is_this: bool = is_paired and _sensors.paired[_kind]["address"] == sensor.address
		_add(_list, sensor.name, &"" if is_this else HexTheme.SECONDARY, _choose.bind(sensor.address))
	if _straps().size() > 1:
		for strap in _straps():
			_add(_list, "Unpair " + strap["name"], HexTheme.SECONDARY, _unpair.bind(strap["address"]))


func _add(box: Control, text: String, look: StringName, action: Callable) -> void:
	var button := HexTheme.make_button(text, look, action)
	button.custom_minimum_size.x = 160
	box.add_child(button)


func _open() -> void:
	_is_open = true
	_sensors.scan()


func _close() -> void:
	_is_open = false


func _choose(address: String) -> void:
	_is_open = false
	if _kind not in _sensors.paired or _sensors.paired[_kind]["address"] != address:
		_sensors.pair(_kind, address)


func _unpair(address := "") -> void:
	_is_open = false
	_sensors.unpair(_kind, address)
