extends Control
## The only screen: a line for each power meter, and the buttons Record, Open folder and Exit.

const TEXT := Color("e6e8ea")
const QUIET := Color("9aa3ab")
const TEAL := Color("0a5c5e")
const ORANGE := Color("f07d2e")
const RED := Color("f2545b")
const COLUMNS: Array[String] = ["Power meter", "Power", "Cadence", "Average", "State"]

var meters := PowerMeters.new()
var recorder: Recorder                  # null when not recording
var folder := ProjectSettings.globalize_path("res://recordings")

var _table := GridContainer.new()
var _rows: Dictionary[String, Array] = {}  # labels of each meter, by address
var _averages: Dictionary[String, Vector2] = {}
var _status := _label("", 20, QUIET)
var _message := _label("", 18, TEXT)
var _record := _button("Record", ORANGE)
var _last := 0                          # microseconds
var _shown_s := -1


func _ready() -> void:
	get_tree().auto_accept_quit = false
	if DisplayServer.get_name() != "headless":
		var scale_by := DisplayServer.screen_get_scale()  # 2 on many Mac screens
		if scale_by > 1.0:
			get_window().size = Vector2i(get_window().size * scale_by)
			get_window().move_to_center()
	if "--demo" in OS.get_cmdline_user_args():
		meters.manager = MadeUpMeters.new()
	_make_screen()
	add_child(meters)
	_last = Time.get_ticks_usec()


func _make_screen() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	margin.add_child(box)
	box.add_child(_label("PowerTester", 34, TEXT))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_table.columns = COLUMNS.size()
	_table.size_flags_horizontal = SIZE_EXPAND_FILL
	_table.add_theme_constant_override("h_separation", 24)
	_table.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_table)
	for column in COLUMNS:
		_add_cell(_label(column, 18, QUIET), column)

	_message.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	box.add_child(_message)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	box.add_child(buttons)
	_record.pressed.connect(_on_record)
	buttons.add_child(_record)
	var open := _button("Open folder", TEAL)
	open.pressed.connect(func() -> void:
		DirAccess.make_dir_recursive_absolute(folder)
		OS.shell_open(folder))
	buttons.add_child(open)
	var space := Control.new()
	space.size_flags_horizontal = SIZE_EXPAND_FILL
	buttons.add_child(space)
	var exit := _button("Exit", TEAL)
	exit.pressed.connect(_exit)
	buttons.add_child(exit)


func _process(_delta: float) -> void:
	# The clock of the computer, because Godot shortens long frames.
	var now := Time.get_ticks_usec()
	var passed := (now - _last) / 1e6
	_last = now
	if recorder != null:
		recorder.add(meters.meters.values(), passed)
		if recorder.rows.size() != _shown_s:
			_shown_s = recorder.rows.size()
			for address in meters.meters:
				_averages[address] = recorder.average(address)
			_message.text = "Recording  %d:%02d" % [_shown_s / 60, _shown_s % 60]
			_message.modulate = TEXT
			if recorder.error != OK:
				_show_error()
	_show_meters()


func _show_meters() -> void:
	var has_power := false
	for address in meters.meters:
		var meter := meters.meters[address]
		if address not in _rows:
			var labels: Array[Label] = [_label("", 26, TEXT), _label("", 48, TEXT), _label("", 48, TEXT),
					_label("", 26, TEXT), _label("", 18, QUIET)]
			for i in labels.size():
				_add_cell(labels[i], COLUMNS[i])
			_rows[address] = labels
		has_power = has_power or not is_nan(meter.get_power())
		var average: Vector2 = _averages.get(address, Vector2(NAN, NAN))
		var texts: Array[String] = [meter.name, _text(meter.get_power(), "%.0f W"),
				_text(meter.get_cadence(), "%.0f rpm"),
				"%s\n%s" % [_text(average.x, "%.1f W"), _text(average.y, "%.0f rpm")], _state(meter)]
		for i in texts.size():
			_rows[address][i].text = texts[i]
	_record.disabled = recorder == null and not has_power
	if meters.problem != "":
		_status.text = meters.problem
	elif meters.meters.is_empty():
		_status.text = "Searching for power meters. Turn the pedals to wake them up, and close other apps that use them."
	elif recorder != null:
		_status.text = "Averages count only the seconds in which every power meter had a signal."
	else:
		_status.text = "Still searching for more. Press Record when all your power meters are here."


func _state(meter: PowerMeters.Meter) -> String:
	match meter.state:
		PowerMeters.State.CONNECTING:
			return "connecting ..."
		PowerMeters.State.READY:
			if is_nan(meter.get_power()):
				return "connected, no power yet"
			return "connected" + (", as fitness machine" if meter.power_source == 1 else "")
		PowerMeters.State.USELESS:
			return "sends no power"
	return "no connection, trying again" if meter.tries < 3 \
			else "no connection, is another app using it?"


func _on_record() -> void:
	if recorder == null:
		recorder = Recorder.new(folder)
		meters.may_search = false
		_averages.clear()
		_shown_s = -1
		_record.text = "Stop"
		_color(_record, RED)
	else:
		_stop()


func _stop() -> void:
	if recorder == null:
		return
	recorder.save()
	_message.text = "Saved %d:%02d in %s" % [recorder.rows.size() / 60, recorder.rows.size() % 60, recorder.path]
	_message.modulate = TEXT
	if recorder.error != OK:
		_show_error()
	recorder = null
	meters.may_search = true
	_record.text = "Record"
	_color(_record, ORANGE)


func _show_error() -> void:
	_message.text = "Could not save %s: %s" % [recorder.path, error_string(recorder.error)]
	_message.modulate = RED


## Saves a recording that is still running. If that fails, the program stays open to show it.
func _exit() -> void:
	if recorder != null:
		var running := recorder
		_stop()
		if running.error != OK:
			return
	if meters.manager != null:
		meters.disconnect_all()
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_exit()


func _add_cell(label: Label, column: String) -> void:
	if column == "Power meter":
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		label.custom_minimum_size.x = {"Power": 170.0, "Cadence": 200.0, "Average": 110.0, "State": 230.0}[column]
	if column in ["Power", "Cadence", "Average"]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if column == "State":
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_table.add_child(label)


static func _text(value: float, format: String) -> String:
	return "--" if is_nan(value) else format % value


static func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = SIZE_FILL
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


static func _button(text: String, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(190, 64)
	button.add_theme_font_size_override("font_size", 26)
	_color(button, color)
	return button


static func _color(button: Button, color: Color) -> void:
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = {"normal": color, "hover": color.lightened(0.12), "pressed": color.darkened(0.15),
				"disabled": Color("454b51")}[state]
		box.set_corner_radius_all(8)
		button.add_theme_stylebox_override(state, box)
