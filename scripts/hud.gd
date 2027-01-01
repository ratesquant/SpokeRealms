extends CanvasLayer
## Ride HUD: hexagons on a hex grid in both top corners, so the road stays clear.
## Receives SI values and converts them only for display.

const GAP := 8.0             # px between neighboring hexagons
const EDGE := 12.0           # px from the screen edges
const COLUMNS := 3
const TIME_SIZE := 20        # lap times are longer than the other numbers
const POWER_SIZE := 30

var _settings: GameSettings
var _cells: Dictionary[String, HudCell] = {}
var _profile: ProfileCell
var _power_graph: PowerCell    # null if the settings ask for a plain number
var _heart_graph: HeartCell    # null without a paired heart rate strap
var _lap_length := 0.0       # m


## heart_history: null leaves out the heart rate. show_fps: only for testing.
func setup(settings: GameSettings, track: TrackData, power_history: ValueHistory,
		heart_history: ValueHistory = null, show_fps := false) -> void:
	_settings = settings
	_lap_length = track.length
	var left := _add_cluster(Control.PRESET_TOP_LEFT)
	if settings.power_chart:
		_power_graph = PowerCell.new(power_history)
		_place(left, 0, 0, _power_graph)
	else:
		_add_cell(left, 0, 0, "power", HudCell.new("W", HexTheme.LIGHT_GRAY, POWER_SIZE)
				.with_icon(HudIcon.Kind.POWER, HexTheme.YELLOW))
	_add_cell(left, 1, 0, "speed", HudCell.new(Units.speed_name(settings.metric))
			.with_icon(HudIcon.Kind.SPEED))
	_add_cell(left, 2, 0, "grade", HudCell.new("% grade").with_icon(HudIcon.Kind.GRADE))
	_add_cell(left, 0, 1, "average", HudCell.new("avg W"))
	_add_cell(left, 1, 1, "distance", HudCell.new(Units.distance_name(settings.metric))
			.with_icon(HudIcon.Kind.DISTANCE))
	_add_cell(left, 2, 1, "cadence", HudCell.new("rpm").with_icon(HudIcon.Kind.CADENCE))
	if show_fps:
		_add_cell(left, 0, 2, "fps", HudCell.new("fps"))

	var right := _add_cluster(Control.PRESET_TOP_RIGHT)
	_add_cell(right, 0, 0, "lap", HudCell.new("lap").with_icon(HudIcon.Kind.LAP))
	_add_cell(right, 1, 0, "time", _time_cell("lap time").with_icon(HudIcon.Kind.STOPWATCH))
	_add_cell(right, 2, 0, "last", _time_cell("last lap"))
	_add_cell(right, 1, 1, "best", _time_cell("best lap", HexTheme.YELLOW)
			.with_icon(HudIcon.Kind.CUP, HexTheme.YELLOW))
	_profile = ProfileCell.new(track, Units.distance_name(settings.metric))
	_place(right, 2, 1, _profile)
	if settings.ghost != GameSettings.GHOST_OFF:
		_add_cell(right, 0, 1, "gap", _time_cell("best lap").with_icon(HudIcon.Kind.GHOST))
	if heart_history != null:
		_heart_graph = HeartCell.new(heart_history)
		_place(right, 2, 2, _heart_graph)


func show_motion(power: float, speed: float, sin_slope: float, distance: float) -> void:
	if _power_graph != null:
		_power_graph.show_power(power)
	else:
		_cells["power"].set_number("%.0f" % power)
	_cells["speed"].set_number("%.1f" % Units.speed(speed, _settings.metric))
	_cells["grade"].set_number(Units.grade_text(sin_slope))
	_cells["distance"].set_number("%.2f" % Units.distance(distance, _settings.metric))
	var in_lap := fmod(distance, _lap_length)
	_profile.show_position(in_lap / _lap_length)
	_profile.set_number("%.2f" % Units.distance(_lap_length - in_lap, _settings.metric))
	if "fps" in _cells:
		_cells["fps"].set_number("%.0f" % Engine.get_frames_per_second())


## Without a signal from the power meter the power is unknown, which is not the same as 0.
func show_power_signal(has_signal: bool) -> void:
	if has_signal:
		return
	if _power_graph != null:
		_power_graph.set_number("--")
	else:
		_cells["power"].set_number("--")


## rpm: NAN if unknown.
func show_cadence(rpm: float) -> void:
	_cells["cadence"].set_number("--" if is_nan(rpm) else "%.0f" % rpm)


## bpm: 0 if unknown.
func show_heart_rate(bpm: int) -> void:
	if _heart_graph != null:
		_heart_graph.show_heart_rate(bpm)


## Time between the rider and the ghost at the same place: above 0 if the rider is later, NAN
## without a ghost. The words say where the ghost is, and yellow is good, as everywhere.
func show_gap(seconds: float) -> void:
	if "gap" not in _cells:
		return
	var cell := _cells["gap"]
	var is_even := absf(seconds) < 0.05
	cell.set_number("--" if is_nan(seconds) else ("%.1f" if absf(seconds) < 100.0 else "%.0f") % absf(seconds))
	cell.set_unit("no ghost" if is_nan(seconds) else "s, even" if is_even else "s ahead" if seconds > 0.0 else "s behind")
	cell.set_color(HexTheme.YELLOW if seconds <= -0.05 else HexTheme.LIGHT_GRAY)


## Position of the ghost within the lap, from 0 to 1, NAN without a ghost.
func show_ghost_position(lap_share: float) -> void:
	_profile.show_ghost(lap_share)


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
	cluster.custom_minimum_size.x = HudCell.SIZE.x + (COLUMNS - 1) * HexGrid.column_step(HudCell.SIZE, GAP)
	cluster.set_anchors_and_offsets_preset(corner, Control.PRESET_MODE_MINSIZE, int(EDGE))
	add_child(cluster)
	return cluster


func _add_cell(cluster: Control, column: int, row: int, key: String, cell: HudCell) -> void:
	_place(cluster, column, row, cell)
	_cells[key] = cell


func _place(cluster: Control, column: int, row: int, cell: Control) -> void:
	cell.position = HexGrid.cell_position(column, row, HudCell.SIZE, GAP)
	cluster.add_child(cell)
