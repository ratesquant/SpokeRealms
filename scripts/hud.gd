extends CanvasLayer
## Ride HUD. Receives SI values and converts them only for display.

const COLUMNS := 5
const OPACITY := 0.85

var _settings: GameSettings
var _cells: Dictionary[String, StatCell] = {}


func setup(settings: GameSettings) -> void:
	_settings = settings
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	grid.offset_top = 8
	grid.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(grid)

	var captions: Dictionary[String, String] = {
		"power": "Power (W)",
		"speed": "Speed (%s)" % Units.speed_name(settings.metric),
		"grade": "Grade (%)",
		"distance": "Distance (%s)" % Units.distance_name(settings.metric),
		"average": "Avg power (W)",
		"lap": "Lap",
		"time": "Lap time",
		"last": "Last lap",
		"best": "Best lap",
		"best_standing": "Best first lap",
	}
	for key in captions:
		var color := HexTheme.YELLOW if key.begins_with("best") else HexTheme.LIGHT_GRAY
		_cells[key] = StatCell.new(captions[key], color, OPACITY)
		grid.add_child(_cells[key])


func show_motion(power: float, speed: float, sin_slope: float, distance: float) -> void:
	_cells["power"].set_value("%.0f" % power)
	_cells["speed"].set_value("%.1f" % Units.speed(speed, _settings.metric))
	_cells["grade"].set_value("%+.1f" % (sin_slope * 100.0))
	_cells["distance"].set_value("%.2f" % Units.distance(distance, _settings.metric))


## Lap times are in seconds; INF means there is none yet.
func show_stats(stats: RideStats, best_lap: float, best_standing_lap: float) -> void:
	_cells["average"].set_value("%.0f" % stats.average_power(_settings.exclude_zero_power))
	_cells["lap"].set_value(str(stats.lap_times.size() + 1))
	_cells["time"].set_value(Units.lap_time(stats.current_lap_time()))
	_cells["last"].set_value(Units.lap_time(stats.last_lap()))
	_cells["best"].set_value(Units.lap_time(best_lap))
	_cells["best_standing"].set_value(Units.lap_time(best_standing_lap))
