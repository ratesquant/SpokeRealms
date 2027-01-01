extends SceneTree
## Headless test of the hexagons on the HUD: road profile, graphs and icons.
## godot --headless --path <project> --script res://tests/test_profile.gd

var _failures := 0


func _initialize() -> void:
	_test_scaling()
	_test_progress()
	_test_ghost_line()
	_test_power_scale()
	_test_heart_graph()
	_test_icon_cells()
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _hill_height(track: TrackData) -> float:
	var top := INF
	var bottom := -INF
	for point in ProfileCell.make_outline(track):
		top = minf(top, point.y)
		bottom = maxf(bottom, point.y)
	return bottom - top


func _track(grade: float, length := 1609.344) -> SineTrack:
	var track := SineTrack.new()
	track.max_sin_slope = TrackData.sin_from_grade(grade)
	track.length = length
	return track


func _test_scaling() -> void:
	print("Scaling")
	_check(_hill_height(_track(0.0)) == 0.0, "flat road is flat")
	var last := 0.0
	for grade: float in [0.02, 0.05, 0.10, 0.20]:
		var height := _hill_height(_track(grade))
		_check(height > last + 4.0, "%.0f%% hill is %.1f px high" % [grade * 100.0, height])
		last = height
	_check(absf(_hill_height(_track(0.05)) - _hill_height(_track(0.05, 16093.44))) < 0.01,
			"same grade looks the same on a longer track")
	for track in TrackLibrary.load_all():
		var fits := true
		for point in ProfileCell.make_outline(track):
			# Inside the hexagon, measured from its center, with room for the pointer.
			var in_cell := point + Vector2((HudCell.SIZE.x - GraphCell.AREA.x) / 2.0, GraphCell.AREA_TOP)
			var at := (in_cell - HudCell.SIZE / 2.0).abs()
			var half_width := HudCell.SIZE.x / 2.0 - at.y / sqrt(3.0)
			fits = fits and at.y + ProfileCell.GHOST_TOP < HudCell.SIZE.y / 2.0 and at.x < half_width
		_check(fits, "%s fits in the hexagon" % track.display_name)


func _test_progress() -> void:
	print("Progress")
	var track: TrackData = load("res://tracks/climb_mile.tres")
	var hud: Node = load("res://scripts/hud.gd").new()
	hud.setup(GameSettings.new("user://no_such_settings.json"), track,
			ValueHistory.new(600.0))
	var cell: ProfileCell = hud._profile
	var width := ProfileCell.AREA.x
	for share: float in [0.0, 0.25, 0.5, 0.99]:
		hud.show_motion(0.0, 0.0, 0.0, share * track.length)
		_check(absf(cell._done_clip.size.x - share * width) < 0.01
				and absf(cell._marker.position.x - share * width) < 0.01,
				"%.0f%% of the lap is teal, point at its end" % (share * 100.0))
	hud.show_motion(0.0, 0.0, 0.0, 0.5 * track.length)
	var top := INF
	for point in cell._outline:
		top = minf(top, point.y)
	_check(absf(cell._marker.position.y - top) < 0.01, "point is on the summit at half a lap")
	_check(cell._number.text == "0.50", "0.50 mi to go at half a lap")
	hud.show_motion(0.0, 0.0, 0.0, 1.01 * track.length)
	_check(cell._number.text == "0.99", "distance to go starts again after a lap")
	_check(absf(cell._done_clip.size.x - 0.01 * width) < 0.01, "gray again after a full lap")
	hud.free()


func _test_ghost_line() -> void:
	print("Ghost")
	var cell := ProfileCell.new(_track(0.05), "mi")
	_check(not cell._ghost.visible, "no line without a ghost")
	cell.show_position(0.25)
	cell.show_ghost(0.5)
	_check(cell._ghost.visible and absf(cell._ghost.position.x - GraphCell.AREA.x / 2.0) < 0.01
			and absf(cell._marker.position.x - GraphCell.AREA.x / 4.0) < 0.01, "halfway, and the rider stays at a quarter")
	cell.show_ghost(1.0)
	_check(absf(cell._ghost.position.x - GraphCell.AREA.x) < 0.01, "waits at the finish")
	cell.show_ghost(NAN)
	_check(not cell._ghost.visible, "gone again")
	cell.free()


func _test_power_scale() -> void:
	print("Power graph")
	var top := GraphCell.AREA.y
	_check(PowerCell.graph_height(0.0) == 0.0 and PowerCell.graph_height(1000.0) == top,
			"0 W is empty, 1000 W is full")
	_check(PowerCell.graph_height(1500.0) == top, "more than 1000 W is capped")
	var low := PowerCell.graph_height(150.0)
	var high := PowerCell.graph_height(250.0)
	_check(high - low > 3.5 and high < 0.6 * top,
			"150 W is %.1f px, 250 W is %.1f px, with room for sprints" % [low, high])


func _test_heart_graph() -> void:
	print("Heart rate graph")
	var top := GraphCell.AREA.y
	_check(HeartCell.graph_height(100.0) == 0.0 and HeartCell.graph_height(150.0) == 0.5 * top,
			"100 bpm is the bottom, 150 bpm the middle")
	_check(HeartCell.graph_height(200.0) == top and HeartCell.graph_height(215.0) == top,
			"200 bpm is the top, more is capped")
	_check(is_nan(HeartCell.graph_height(99.0)), "below 100 bpm nothing is drawn")
	_check(HeartCell.graph_height(160.0) - HeartCell.graph_height(120.0) > 14.0,
			"120 and 160 bpm are well apart")
	var history := ValueHistory.new(600.0)
	var graph := HistoryGraph.new(history, HeartCell.graph_height, HexTheme.RED)
	_check(graph.lines().is_empty(), "no line at first")
	for second in 100:  # not connected from 40 to 60 s
		history.add_tick(NAN if second >= 40 and second < 60 else 130.0, 1.0)
	var lines := graph.lines()
	_check(lines.size() == 2, "a lost connection leaves a gap")
	_check(absf(lines[1][-1].x - GraphCell.AREA.x) < 0.01, "newest value is at the right edge")
	for second in 700:
		history.add_tick(130.0, 1.0)
	lines = graph.lines()
	_check(lines.size() == 1 and lines[0][0].x >= 0.0, "10 minutes fill the width")
	for second in 60:
		history.add_tick(90.0, 1.0)
	lines = graph.lines()
	_check(lines.size() == 1 and lines[0][-1].x < GraphCell.AREA.x - 5.0, "a rest below 100 bpm is left out")
	graph.free()


func _test_icon_cells() -> void:
	print("Icons")
	var hud: Node = load("res://scripts/hud.gd").new()
	var settings := GameSettings.new("user://no_such_settings.json")
	hud.setup(settings, load("res://tracks/flat_mile.tres"), ValueHistory.new(600.0), ValueHistory.new(600.0))
	var cells: Dictionary[String, Control] = {"grade": hud._cells["grade"],
			"speed": hud._cells["speed"], "distance": hud._cells["distance"], "cadence": hud._cells["cadence"], "lap": hud._cells["lap"],
			"lap time": hud._cells["time"], "best lap": hud._cells["best"],
			"power history": hud._power_graph, "heart rate": hud._heart_graph}
	for key in cells:
		_check(cells[key].get_children().any(func(part: Node) -> bool: return part is HudIcon), "%s has an icon" % key)
	_check(hud._power_graph._number.get_theme_font_size("font_size") == hud._heart_graph._number.get_theme_font_size("font_size"),
			"power and heart rate are equally large")
	var history_size: int = hud._power_graph._number.get_theme_font_size("font_size")
	# The digits reach furthest out at their edge away from the middle of the hexagon.
	var away := GraphCell.ICON_AREA_TOP + GraphCell.AREA.y + HudCell.FONT.get_height(history_size) / 2.0 \
			+ 0.37 * history_size - HudCell.SIZE.y / 2.0
	var width := HudCell.FONT.get_string_size("1000", HORIZONTAL_ALIGNMENT_LEFT, -1, history_size).x
	var room := HudCell.SIZE.x - 2.0 * away / sqrt(3.0)
	_check(width < room, "1000 W fits below the graph (%.0f of %.0f px)" % [width, room])
	_check("fps" not in hud._cells, "no frame rate by default")
	hud.show_cadence(86.4)
	_check(hud._cells["cadence"]._number.text == "86", "cadence in whole turns per minute")
	hud.show_cadence(NAN)
	_check(hud._cells["cadence"]._number.text == "--", "unknown cadence is not 0")

	settings.power_chart = false
	var plain: Node = load("res://scripts/hud.gd").new()
	plain.setup(settings, load("res://tracks/flat_mile.tres"), ValueHistory.new(600.0), ValueHistory.new(600.0))
	_check("power" not in hud._cells and plain._power_graph == null, "power is shown once: with a chart, or as a number")
	_check(plain._cells["power"].position == hud._power_graph.position, "both at the same place")
	_check(plain._cells["power"].get_children().any(func(part: Node) -> bool: return part is HudIcon), "the plain power has an icon")
	for each: Node in [hud, plain]:
		each.show_motion(214.0, 9.0, 0.0, 100.0)
		var shown: Label = each._power_graph._number if each._power_graph != null else each._cells["power"]._number
		_check(shown.text == "214", "214 W is shown")
		each.show_power_signal(false)
		_check(shown.text == "--", "and -- without a signal")
	hud.free()
	plain.free()
