class_name RideSummaryScreen
extends MarginContainer
## Shown after a ride: its numbers and power curve, compared with earlier rides.

signal continue_pressed

const KEY_LENGTHS: Array[int] = [5, 60, 300, 1200]  # s

var _track: TrackData
var _ride: Dictionary                # as saved
var _curve: Dictionary[int, float]
var _best: Dictionary[int, float]    # of earlier rides on all tracks
var _settings: GameSettings


func _init(track: TrackData, ride: Dictionary, curve: Dictionary[int, float],
		best: Dictionary[int, float], settings: GameSettings) -> void:
	_track = track
	_ride = ride
	_curve = curve
	_best = best
	_settings = settings


func _ready() -> void:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	add_child(page)
	var header := HBoxContainer.new()
	page.add_child(header)
	var button := HexTheme.make_button("Continue", &"", continue_pressed.emit)
	button.custom_minimum_size.x = 170
	var balance := Control.new()  # same width as the button, so the title is centered
	balance.custom_minimum_size.x = 170
	header.add_child(balance)
	var title := HexTheme.make_label("%s, ride saved" % _track.display_name, 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(button)

	var facts := _add_row(page)
	var laps: Array = _ride["lap_times_s"]
	var power_key := "average_power_excluding_zero_w" if _settings.exclude_zero_power else "average_power_w"
	_add_cell(facts, "Time", Units.duration(_ride["duration_s"]))
	_add_cell(facts, "Distance", Units.distance_text(_ride["distance_m"], _settings.metric))
	_add_cell(facts, "Avg speed", Units.speed_text(_ride["average_speed_mps"], _settings.metric))
	_add_cell(facts, "Avg power", "%.0f W" % _ride[power_key])
	if "average_heart_rate_bpm" in _ride:
		_add_cell(facts, "Avg heart rate", "%.0f bpm" % _ride["average_heart_rate_bpm"])
	_add_cell(facts, "Laps", str(laps.size()))

	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var from_keys: bool = _ride["power_source"] == PowerCurve.KEYBOARD
	var heading := HexTheme.make_label("Power curve" + (" (keyboard power)" if from_keys else ""), 20)
	var hint := HexTheme.make_label("Your highest average power for each length of time.", 14)
	for label: Label in [heading, hint]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
	if _curve.size() > 1:
		var graph := PowerCurveGraph.new(_curve, _best)
		graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_child(graph)
	else:
		hint.text = "This ride was too short for a power curve."

	var bests := _add_row(page)
	for length in KEY_LENGTHS:
		var is_new := is_new_best(length)
		_add_cell(bests, "Best %s%s" % [PowerCurve.length_text(length), ", new best!" if is_new else ""],
				"%.0f W" % _curve[length] if length in _curve else "--",
				HexTheme.YELLOW if is_new else HexTheme.LIGHT_GRAY)
	var ftp := PowerCurve.ftp(_curve)
	_add_cell(bests, "FTP estimate", "%.0f W" % ftp if ftp > 0.0 else "--",
			HexTheme.YELLOW if is_new_best(PowerCurve.FTP_LENGTH) else HexTheme.LIGHT_GRAY)
	button.grab_focus()


## Only if there is an earlier ride to beat.
func is_new_best(length: int) -> bool:
	return length in _curve and length in _best and _curve[length] > _best[length]


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		continue_pressed.emit()


func _add_row(page: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)
	return row


func _add_cell(row: Control, caption: String, value: String, color := HexTheme.LIGHT_GRAY) -> void:
	var cell := StatCell.new(caption, color)
	cell.set_value(value)
	row.add_child(cell)
