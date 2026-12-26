extends CanvasLayer
## Basic ride HUD. Receives SI values and converts them only for display.
## Restyled with the hexagon theme in a later step.

signal end_ride_pressed

const TEAL := Color("0f8b8d")
const LIGHT_GRAY := Color("e6e8ea")
const YELLOW := Color("f2c14e")
const COLUMNS := 5
const BEST_TIMES: Array[String] = ["best", "best_standing"]

var _settings: GameSettings
var _values: Dictionary[String, Label] = {}
var _captions: Dictionary[String, Label] = {}
var _units_button: Button
var _average_button: Button


func setup(settings: GameSettings) -> void:
	_settings = settings
	_add_values()
	var end_button := _make_button(end_ride_pressed.emit)
	end_button.text = "End ride (Esc)"
	end_button.set_anchors_and_offsets_preset(
			Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	add_child(end_button)

	var options := VBoxContainer.new()
	options.position = Vector2(12, 12)
	add_child(options)
	_units_button = _make_button(_toggle_units)
	options.add_child(_units_button)
	_average_button = _make_button(_toggle_average)
	options.add_child(_average_button)
	_update_option_texts()


func show_motion(power: float, speed: float, sin_slope: float, distance: float) -> void:
	_values["power"].text = "%.0f" % power
	_values["speed"].text = "%.1f" % Units.speed(speed, _settings.metric)
	_values["grade"].text = "%+.1f" % (sin_slope * 100.0)
	_values["distance"].text = "%.2f" % Units.distance(distance, _settings.metric)


## Lap times are in seconds; INF means there is none yet.
func show_stats(stats: RideStats, best_lap: float, best_standing_lap: float) -> void:
	_values["average"].text = "%.0f" % stats.average_power(_settings.exclude_zero_power)
	_values["lap"].text = str(stats.lap_times.size() + 1)
	_values["time"].text = Units.lap_time(stats.current_lap_time())
	_values["last"].text = Units.lap_time(stats.last_lap())
	_values["best"].text = Units.lap_time(best_lap)
	_values["best_standing"].text = Units.lap_time(best_standing_lap)


func _toggle_units() -> void:
	_settings.metric = not _settings.metric
	_settings.save()
	_update_option_texts()


func _toggle_average() -> void:
	_settings.exclude_zero_power = not _settings.exclude_zero_power
	_settings.save()
	_update_option_texts()


func _update_option_texts() -> void:
	var speed_name := Units.speed_name(_settings.metric)
	var distance_name := Units.distance_name(_settings.metric)
	_captions["speed"].text = "Speed (%s)" % speed_name
	_captions["distance"].text = "Distance (%s)" % distance_name
	_units_button.text = "Units: %s, %s" % [distance_name, speed_name]
	_average_button.text = "Avg power: %s" % (
			"without zeros" if _settings.exclude_zero_power else "with zeros")


func _add_values() -> void:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(TEAL, 0.85)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(panel)

	var grid := GridContainer.new()
	grid.columns = COLUMNS
	panel.add_child(grid)
	var captions: Dictionary[String, String] = {
		"power": "Power (W)", "speed": "", "grade": "Grade (%)", "distance": "",
		"average": "Avg power (W)", "lap": "Lap", "time": "Lap time", "last": "Last lap",
		"best": "Best lap", "best_standing": "Best first lap",
	}
	for key in captions:
		var column := VBoxContainer.new()
		column.custom_minimum_size.x = 120
		column.add_theme_constant_override("separation", -4)
		_values[key] = _add_label(column, 28, YELLOW if key in BEST_TIMES else LIGHT_GRAY)
		_captions[key] = _add_label(column, 14, LIGHT_GRAY)
		_captions[key].text = captions[key]
		grid.add_child(column)


func _add_label(parent: Control, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _make_button(action: Callable) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE  # so Space brakes instead of clicking it
	button.pressed.connect(action)
	return button
