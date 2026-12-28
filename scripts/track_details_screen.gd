class_name TrackDetailsScreen
extends MarginContainer
## One track: facts, elevation profile, best times and ride history.

signal ride_pressed
signal back_pressed

const MAX_ROWS := 100

var _track: TrackData
var _rides: Array[Dictionary]
var _settings: GameSettings
var _can_ride: bool          # there is something to get the power from


func _init(track: TrackData, rides: Array[Dictionary], settings: GameSettings,
		can_ride := true) -> void:
	_track = track
	_rides = rides
	_settings = settings
	_can_ride = can_ride


func _ready() -> void:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 16)
	add_child(page)

	var header := HBoxContainer.new()
	page.add_child(header)
	var back_button := HexTheme.make_button("Back", HexTheme.SECONDARY, back_pressed.emit)
	header.add_child(back_button)
	var title := HexTheme.make_label(_track.display_name, 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var ride_button := HexTheme.make_button("Ride", &"", ride_pressed.emit)
	ride_button.custom_minimum_size.x = 170
	ride_button.add_theme_font_size_override("font_size", 24)
	header.add_child(ride_button)
	if not _can_ride:
		ride_button.disabled = true
		var hint := HexTheme.make_label("To ride, pair your power meter in Settings.", 18, HexTheme.YELLOW)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		page.add_child(hint)

	var facts := HBoxContainer.new()
	facts.alignment = BoxContainer.ALIGNMENT_CENTER
	facts.add_theme_constant_override("separation", 10)
	page.add_child(facts)
	var metric := _settings.metric
	_add_fact(facts, "Length" if _track.is_loop else "Length, one way", Units.distance_text(_track.length, metric))
	_add_fact(facts, "Max grade", "%.1f %%" % (_track.max_grade() * 100.0))
	_add_fact(facts, "Climb per lap", Units.elevation_text(_track.total_climb(), metric))
	_add_fact(facts, "Best lap",
			Units.lap_time(RideStorage.best_lap(_rides)), HexTheme.YELLOW)
	_add_fact(facts, "Best first lap",
			Units.lap_time(RideStorage.best_standing_lap(_rides)), HexTheme.YELLOW)

	var profile_panel := PanelContainer.new()
	page.add_child(profile_panel)
	var profile := ElevationProfile.new(_track, metric)
	profile.custom_minimum_size.y = 120
	profile_panel.add_child(profile)

	page.add_child(_make_history())
	(ride_button if _can_ride else back_button).grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		back_pressed.emit()


func _add_fact(row: Control, caption: String, value: String,
		color := HexTheme.LIGHT_GRAY) -> void:
	var cell := StatCell.new(caption, color)
	cell.custom_minimum_size.x = 180
	cell.set_value(value)
	row.add_child(cell)


func _make_history() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	panel.add_child(column)
	var heading := HexTheme.make_label("Ride history", 20)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	if _rides.is_empty():
		var empty := HexTheme.make_label("No rides yet", 16)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(empty)
		return panel

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var table := GridContainer.new()
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(table)
	var headings: Array[String] = [
			"Date", "Time", "Distance", "Avg power", "Avg speed", "Laps", "Best lap"]
	var has_heart := _rides.any(func(ride: Dictionary) -> bool: return "average_heart_rate_bpm" in ride)
	if has_heart:
		headings.insert(4, "Avg heart rate")
	table.columns = headings.size()
	for text in headings:
		_add_table_cell(table, text, HexTheme.YELLOW)
	# Newest first.
	for i in range(_rides.size() - 1, maxi(-1, _rides.size() - 1 - MAX_ROWS), -1):
		_add_ride(table, _rides[i], has_heart)
	return panel


func _add_ride(table: Control, ride: Dictionary, has_heart: bool) -> void:
	var power_key := "average_power_excluding_zero_w" if _settings.exclude_zero_power \
			else "average_power_w"
	var laps: Array = ride.get("lap_times_s", [])
	_add_table_cell(table, str(ride.get("date", "")).replace("T", " ").left(16))
	_add_table_cell(table, Units.duration(ride.get("duration_s", 0.0)))
	_add_table_cell(table, Units.distance_text(ride.get("distance_m", 0.0), _settings.metric))
	_add_table_cell(table, "%.0f W" % ride.get(power_key, 0.0))
	if has_heart:
		var bpm: float = ride.get("average_heart_rate_bpm", 0.0)
		_add_table_cell(table, "%.0f bpm" % bpm if bpm > 0.0 else "--")
	_add_table_cell(table, Units.speed_text(ride.get("average_speed_mps", 0.0), _settings.metric))
	_add_table_cell(table, str(laps.size()))
	_add_table_cell(table, Units.lap_time(RideStats.best_lap(laps)))


func _add_table_cell(table: Control, text: String, color := HexTheme.LIGHT_GRAY) -> void:
	var label := HexTheme.make_label(text, 15, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.add_child(label)
