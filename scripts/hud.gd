extends CanvasLayer
## Ride HUD: hexagons on a hex grid in both top corners, so the road stays clear.
## Receives SI values and converts them only for display.

const GAP := 8.0             # px between neighboring hexagons
const EDGE := 12.0           # px from the screen edges
const COLUMNS := 3
const TIME_SIZE := 20        # lap times are longer than the other numbers

var _settings: GameSettings
var _cells: Dictionary[String, HudCell] = {}
var _profile: ProfileCell
var _power_graph: PowerCell
var _heart_graph: HeartCell    # null without a paired heart rate strap
var _lap_length := 0.0       # m


## heart_history: null leaves out the heart rate.
func setup(settings: GameSettings, track: TrackData, power_history: ValueHistory,
		heart_history: ValueHistory = null) -> void:
	_settings = settings
	_lap_length = track.length
	var left := _add_cluster(Control.PRESET_TOP_LEFT)
	_add_cell(left, 0, 0, "power", HudCell.new("W"))
	_add_cell(left, 1, 0, "speed", HudCell.new(Units.speed_name(settings.metric)))
	_add_cell(left, 2, 0, "grade", HudCell.new("% grade"))
	_add_cell(left, 0, 1, "average", HudCell.new("avg W"))
	_add_cell(left, 1, 1, "distance", HudCell.new(Units.distance_name(settings.metric)))
	_add_cell(left, 2, 1, "fps", HudCell.new("fps"))

	var right := _add_cluster(Control.PRESET_TOP_RIGHT)
	_add_cell(right, 0, 0, "lap", HudCell.new("lap"))
	_add_cell(right, 1, 0, "time", _time_cell("lap time"))
	_add_cell(right, 2, 0, "last", _time_cell("last lap"))
	_add_cell(right, 1, 1, "best", _time_cell("best lap", HexTheme.YELLOW))
	_profile = ProfileCell.new(track, Units.distance_name(settings.metric))
	_place(right, 2, 1, _profile)
	_power_graph = PowerCell.new(power_history)
	_place(right, 2, 2, _power_graph)
	if heart_history != null:  # below the power, with the same time scale
		_heart_graph = HeartCell.new(heart_history)
		_place(right, 2, 3, _heart_graph)


func show_motion(power: float, speed: float, sin_slope: float, distance: float) -> void:
	_cells["power"].set_number("%.0f" % power)
	_cells["speed"].set_number("%.1f" % Units.speed(speed, _settings.metric))
	_cells["grade"].set_number(Units.grade_text(sin_slope))
	_cells["distance"].set_number("%.2f" % Units.distance(distance, _settings.metric))
	var in_lap := fmod(distance, _lap_length)
	_profile.show_position(in_lap / _lap_length)
	_profile.set_number("%.2f" % Units.distance(_lap_length - in_lap, _settings.metric))
	_power_graph.show_power(power)
	_cells["fps"].set_number("%.0f" % Engine.get_frames_per_second())


## Without a signal from the power meter the power is unknown, which is not the same as 0.
func show_power_signal(has_signal: bool) -> void:
	if not has_signal:
		_cells["power"].set_number("--")
		_power_graph.set_number("--")


## bpm: 0 if unknown.
func show_heart_rate(bpm: int) -> void:
	if _heart_graph != null:
		_heart_graph.show_heart_rate(bpm)


## Lap times are in seconds; INF means there is none yet.
func show_stats(stats: RideStats, best_lap: float) -> void:
	_cells["average"].set_number("%.0f" % stats.average_power(_settings.exclude_zero_power))
	_cells["lap"].set_number(str(stats.lap_times.size() + 1))
	_cells["time"].set_number(Units.lap_time(stats.current_lap_time()))
	_cells["last"].set_number(Units.lap_time(stats.last_lap()))
	_cells["best"].set_number(Units.lap_time(best_lap))


func _time_cell(unit: String, color := HexTheme.LIGHT_GRAY) -> HudCell:
	return HudCell.new(unit, color, TIME_SIZE)


func _add_cluster(corner: Control.LayoutPreset) -> Control:
	var cluster := Control.new()
	cluster.custom_minimum_size.x = HudCell.SIZE.x + (COLUMNS - 1) * _column_step()
	cluster.set_anchors_and_offsets_preset(corner, Control.PRESET_MODE_MINSIZE, int(EDGE))
	add_child(cluster)
	return cluster


func _add_cell(cluster: Control, column: int, row: int, key: String, cell: HudCell) -> void:
	_place(cluster, column, row, cell)
	_cells[key] = cell


## Flat-topped hex grid: every second column is half a row lower.
func _place(cluster: Control, column: int, row: int, cell: Control) -> void:
	var row_step := HudCell.SIZE.y + GAP
	cell.position = Vector2(column * _column_step(), (row + 0.5 * (column % 2)) * row_step)
	cluster.add_child(cell)


## Columns interlock; this keeps GAP between the slanted sides too.
func _column_step() -> float:
	return 0.75 * HudCell.SIZE.x + GAP * sqrt(3.0) / 2.0
