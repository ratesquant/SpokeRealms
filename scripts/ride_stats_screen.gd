class_name RideStatsScreen
extends MarginContainer
## All rides on all tracks: totals, best power, FTP estimate, and the power curve of each ride.

signal back_pressed

const COLUMNS: Array[String] = ["Date", "Track", "Time", "Distance", "Avg power", "FTP", ""]
## The empty last column keeps the numbers away from the scroll bar.
const COLUMN_WIDTHS: Array[int] = [132, 114, 62, 76, 80, 54, 10]  # px

var _rides: Array[Dictionary]              # oldest first, with "track_id"
var _track_names: Dictionary[String, String]
var _settings: GameSettings
var _best: Dictionary[int, float]
var _table: Tree
var _title: Label
var _graph_place: MarginContainer


func _init(rides: Array[Dictionary], track_names: Dictionary[String, String], settings: GameSettings) -> void:
	_rides = rides
	_track_names = track_names
	_settings = settings
	_best = PowerCurve.best_of(rides)


func _ready() -> void:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	add_child(page)
	var header := HBoxContainer.new()
	page.add_child(header)
	var back_button := HexTheme.make_button("Back", HexTheme.SECONDARY, back_pressed.emit)
	back_button.custom_minimum_size.x = 110
	header.add_child(back_button)
	var title := HexTheme.make_label("Ride Stats", 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var balance := Control.new()  # same width as the button, so the title is centered
	balance.custom_minimum_size.x = 110
	header.add_child(balance)

	_add_totals(page)
	page.add_child(_centered(ftp_text(), 14))
	if _rides.is_empty():
		var panel := PanelContainer.new()
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.add_child(_centered("No rides with a power meter yet", 20))
		page.add_child(panel)
		back_button.grab_focus()
		return

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	page.add_child(row)
	row.add_child(_make_table())
	row.add_child(_make_graph_panel())
	_table.get_root().get_first_child().select(0)  # the newest ride
	_table.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		back_pressed.emit()


## Says where the FTP estimate comes from, because an old one may no longer be true.
func ftp_text() -> String:
	var ftp := PowerCurve.ftp(_best)
	if ftp <= 0.0:
		return "FTP estimate: 95% of your best average power over 20 minutes. It needs a ride of at least 20 minutes."
	var source: Dictionary = {}
	for ride in _rides:
		if PowerCurve.ftp(PowerCurve.from_saved(ride)) == ftp:
			source = ride  # the newest one, if there are more
	return "FTP estimate: 95%% of your best average power over 20 minutes, ridden on %s on %s." % [
			_track_name(source), str(source.get("date", "")).left(10)]


func _add_totals(page: Control) -> void:
	var distance := 0.0
	var time := 0.0
	for ride in _rides:
		distance += ride.get("distance_m", 0.0)
		time += ride.get("duration_s", 0.0)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)
	_add_cell(row, "Rides", str(_rides.size()))
	_add_cell(row, "Distance", Units.distance_text(distance, _settings.metric))
	_add_cell(row, "Time", Units.duration(time))
	_add_cell(row, "Max power, 1 s", _watts(_best.get(1, 0.0)))
	_add_cell(row, "Best 20 min", _watts(_best.get(PowerCurve.FTP_LENGTH, 0.0)))
	_add_cell(row, "FTP estimate", _watts(PowerCurve.ftp(_best)), HexTheme.YELLOW)


func _add_cell(row: Control, caption: String, value: String, color := HexTheme.LIGHT_GRAY) -> void:
	var cell := StatCell.new(caption, color)
	cell.set_value(value)
	row.add_child(cell)


func _make_table() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", HexTheme.card(HexTheme.DARK_TEAL, 12.0, 10.0))
	_table = Tree.new()
	_table.hide_root = true
	_table.select_mode = Tree.SELECT_ROW
	_table.columns = COLUMNS.size()
	_table.column_titles_visible = true
	_table.scroll_horizontal_enabled = false
	var width := 12  # room for the scroll bar
	for i in COLUMNS.size():
		_table.set_column_title(i, COLUMNS[i])
		_table.set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT if i < 2 else HORIZONTAL_ALIGNMENT_RIGHT)
		_table.set_column_custom_minimum_width(i, COLUMN_WIDTHS[i])
		_table.set_column_clip_content(i, true)
		_table.set_column_expand(i, i == 1)
		width += COLUMN_WIDTHS[i]
	_table.custom_minimum_size.x = width
	var root := _table.create_item()
	var power_key := "average_power_excluding_zero_w" if _settings.exclude_zero_power else "average_power_w"
	for i in range(_rides.size() - 1, -1, -1):
		var ride := _rides[i]
		var texts: Array[String] = [
			str(ride.get("date", "")).replace("T", " ").left(16),
			_track_name(ride),
			Units.duration(ride.get("duration_s", 0.0)),
			Units.distance_text(ride.get("distance_m", 0.0), _settings.metric),
			_watts(ride.get(power_key, 0.0)),
			_watts(PowerCurve.ftp(PowerCurve.from_saved(ride)))]
		var line := _table.create_item(root)
		line.set_metadata(0, i)
		for column in texts.size():
			line.set_text(column, texts[column])
			line.set_text_alignment(column, HORIZONTAL_ALIGNMENT_LEFT if column < 2 else HORIZONTAL_ALIGNMENT_RIGHT)
	_table.item_selected.connect(func() -> void: _show_ride(_rides[_table.get_selected().get_metadata(0)]))
	panel.add_child(_table)
	return panel


func _make_graph_panel() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", HexTheme.card(HexTheme.DARK_TEAL, 12.0, 10.0))
	var column := VBoxContainer.new()
	panel.add_child(column)
	column.add_child(_centered("Power curve", 20))
	_title = _centered("", 14)
	column.add_child(_title)
	_graph_place = MarginContainer.new()
	_graph_place.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_graph_place)
	return panel


func _show_ride(ride: Dictionary) -> void:
	for old in _graph_place.get_children():
		_graph_place.remove_child(old)
		old.queue_free()
	var curve := PowerCurve.from_saved(ride)
	_title.text = "%s, %s" % [_track_name(ride), str(ride.get("date", "")).replace("T", " ").left(16)]
	if ride.get("power_source") != PowerCurve.METER:
		_title.text += " (keyboard power)"
	if curve.is_empty():
		_title.text += ": no power curve"
	_graph_place.add_child(PowerCurveGraph.new(curve, _best, "Best of all rides", true))


## A track that was removed is still in the history.
func _track_name(ride: Dictionary) -> String:
	var id: String = ride.get("track_id", "")
	return _track_names.get(id, id.capitalize())


static func _watts(power: float) -> String:
	return "%.0f W" % power if power > 0.0 else "--"


static func _centered(text: String, font_size: int) -> Label:
	var label := HexTheme.make_label(text, font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label
