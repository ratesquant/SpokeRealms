extends SceneTree
## Headless test of the screens: select, details, ride, leave question, settings.
## godot --headless --path <project> --script res://tests/test_screens.gd
## Writes only to a temporary folder, never to real ride history.

const FOLDER := "user://test_screens"

var _failures := 0
var _main: Control


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_clean_up()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.storage = RideStorage.new(FOLDER)
	_main.settings = GameSettings.new(FOLDER.path_join("settings.json"))
	_main.sensors.path = FOLDER.path_join("sensors.json")
	_main.sensors.manager = MadeUpSensors.new()
	root.add_child(_main)
	await _wait()

	print("Track selection")
	_check(_main._screen is TrackSelectionScreen, "game opens on track selection")
	_check(_has_text("Flat Mile") and _find_tile() != null, "opens on the first tab with its track")
	for tab: String in ["Flat", "Climbs"]:
		_click(tab)
		await _wait()
		_check(_has_text("%s Mile" % tab.trim_suffix("s")), "%s tab shows its track" % tab)
	_click("Rolling")
	await _wait()

	_check(_visible_buttons().any(func(b: Button) -> bool: return b.text == "Exit")
			and _main._screen.exit_pressed.is_connected(_main.get_tree().quit),
			"Exit button closes the game")

	print("Settings")
	_click("Settings")
	await _wait()
	_check(_main._screen is SettingsScreen, "Settings opens its own screen")
	_click("Kilometers, km/h")
	_click("Leave out zero power")
	var saved := GameSettings.new(FOLDER.path_join("settings.json"))
	_check(saved.metric and saved.exclude_zero_power, "choices are saved")
	var bus := AudioServer.get_bus_index(GameSound.EFFECTS)
	_click("Off")
	_check(AudioServer.is_bus_mute(bus), "Off silences the sound effects")
	_click("Low")
	saved = GameSettings.new(FOLDER.path_join("settings.json"))
	_check(not AudioServer.is_bus_mute(bus) and AudioServer.get_bus_volume_db(bus) < -6.0
			and saved.effects_volume == 1, "Low is quieter, and saved")
	_check(_has_text("Not paired."), "no sensors at first")
	_click_last("Pair")  # the heart rate strap comes after the power meter
	await create_timer(0.3).timeout
	_click("Made-up strap 2")
	await create_timer(1.0).timeout
	_check(_has_text("Made-up strap 2:  connected, 131 bpm"), "paired strap is shown with its value")
	_click("Change")
	await create_timer(0.3).timeout
	_click("Heart rate strap")
	await create_timer(1.0).timeout
	_check(_has_text("Heart rate strap:  connected, 130 bpm"), "Change picks another one")
	_click("Back")
	await _wait()
	_check(_has_text("1.61 km"), "tile shows kilometers")

	_check(_has_text("Rolling Mile"), "Back returns to the same tab")

	_check_tile_grid()

	print("Details")
	_find_tile().pressed.emit()
	await _wait()
	_check(_main._screen is TrackDetailsScreen, "tile opens track details")
	_check(_has_text("No rides yet"), "no history yet")
	_check(_has_text("26 m"), "climb in meters")
	_key(KEY_ESCAPE)
	await _wait()
	_check(_main._screen is TrackSelectionScreen, "Esc goes back")
	_find_tile().pressed.emit()
	await _wait()

	print("Ride")
	_click("Ride")
	await _wait()
	var ride: Node = _main._screen
	_check(ride.scene_file_path == "res://scenes/ride.tscn", "Ride starts the ride")
	_check(_visible_buttons().is_empty(), "no buttons during the ride")
	for i in 30:
		_key(KEY_UP)
	await create_timer(1.5).timeout
	_check(ride.physics.s > 1.0, "bike moves (%.1f m)" % ride.physics.s)
	_check(_has_text("130"), "heart rate is on the HUD")
	_check(ride._camera.view == FollowCamera.View.CHASE, "ride starts in view 1")
	_key(KEY_3)
	await _wait()
	_check(ride._camera.view == FollowCamera.View.FIRST_PERSON
			and _rider_parts_with(ride, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY),
			"key 3 is first person and hides the rider")
	_key(KEY_2)
	await _wait()
	_check(ride._camera.view == FollowCamera.View.CLOSE
			and _rider_parts_with(ride, GeometryInstance3D.SHADOW_CASTING_SETTING_ON),
			"key 2 is the closer view and shows the rider")

	_key(KEY_ESCAPE)
	await _wait()
	_check(_has_text("Leave the ride?") and _visible_buttons().size() == 2, "Esc asks first")
	var clock: float = ride.stats.duration
	_key(KEY_UP)
	await create_timer(0.5).timeout
	_check(ride.stats.duration == clock, "ride and clock are paused")
	_check(ride._power.get_power() == 300.0, "power cannot change while paused")
	_key(KEY_ESCAPE)
	await create_timer(0.3).timeout
	_check(_visible_buttons().is_empty() and ride.stats.duration > clock, "Esc again resumes")
	_key(KEY_ESCAPE)
	await _wait()
	_click("Keep riding")
	await _wait()
	_check(_main._screen == ride and not paused, "Keep riding resumes")
	_check(_main.storage.load_rides("rolling_mile").is_empty(), "nothing is saved yet")
	_key(KEY_ESCAPE)
	await _wait()
	_click("Leave ride")
	await _wait()
	_check(_main._screen is RideSummaryScreen and not paused, "Leave ride shows the summary")
	_check(_has_text("Power curve (keyboard power)") and _has_text("Best 5 s"), "with the power curve")
	_click("Continue")
	await _wait()
	_check(_main._screen is TrackDetailsScreen, "Continue goes to details")
	_check(_main.storage.load_rides("rolling_mile").size() == 1, "ride is saved once")
	_check(_has_text("300 W") and _has_text("130 bpm"), "ride is in the history, with heart rate")

	await _test_power_meter()

	_main.free()
	await create_timer(0.2).timeout  # lets the audio thread let go of the sounds
	_clean_up()
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_power_meter() -> void:
	print("Power meter")
	var made_up: MadeUpSensors = _main.sensors.manager
	_main.show_settings()
	await _wait()
	_click("Pair")
	await create_timer(0.3).timeout
	_click("Made-up power meter")
	await create_timer(1.0).timeout
	_check(_has_text("Made-up power meter:  connected, 200 W"), "paired meter is shown with its value")
	_click("Back")
	await _wait()
	_find_tile().pressed.emit()
	await _wait()
	_click("Ride")
	await _wait()
	var ride: Node = _main._screen
	_key(KEY_UP)
	await create_timer(1.5).timeout
	_check(ride._power is SensorPowerSource and ride._power.get_power() == 200.0, "the meter drives the bike, not the keys")
	_check(ride.physics.s > 1.0 and ride.stats.started, "bike moves (%.1f m)" % ride.physics.s)
	_check(ride._hud._cells["power"]._number.text == "200", "measured power is on the HUD")
	made_up.drop()
	await create_timer(0.3).timeout
	_check(ride._hud._cells["power"]._number.text == "--" and ride._power.get_power() == 0.0, "lost meter: -- and no drive")
	_key(KEY_UP)
	await _wait()
	_check(ride._power.get_power() == 0.0, "keys do not replace a lost meter")
	made_up.is_reachable = true
	await create_timer(4.0).timeout
	_check(ride._hud._cells["power"]._number.text == "200", "power is back by itself")
	ride.end_ride()
	await _wait()
	_check(_main._screen is RideSummaryScreen and _has_text("Power curve"), "summary of a ride with the meter")
	_check(_main._screen._best.is_empty(), "keyboard rides are not the best of the meter")


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _wait() -> void:
	for i in 4:
		await process_frame


func _key(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)


func _visible_buttons() -> Array[Button]:
	var found: Array[Button] = []
	for button: Button in _main.find_children("*", "Button", true, false):
		if button.is_visible_in_tree():
			found.append(button)
	return found


func _click(text: String) -> void:
	for button in _visible_buttons():
		if button.text == text:
			if button.toggle_mode:
				button.button_pressed = true
			button.pressed.emit()
			return
	_check(false, "button '%s' not found" % text)


func _click_last(text: String) -> void:
	var buttons := _visible_buttons().filter(func(button: Button) -> bool: return button.text == text)
	_check(not buttons.is_empty(), "button '%s' is there" % text)
	if not buttons.is_empty():
		buttons[-1].pressed.emit()


## Tiles interlock, so each point must belong to one tile at most.
func _check_tile_grid() -> void:
	var grid := HexGrid.new(TrackSelectionScreen.TILE_SIZE, TrackSelectionScreen.TILE_GAP, 4)
	for i in 8:
		grid.add_cell(TrackTile.new())
	var most := 0
	for x in range(0, int(grid.custom_minimum_size.x), 5):
		for y in range(0, int(grid.custom_minimum_size.y), 5):
			var point := Vector2(x, y)
			var owners := grid.get_children().filter(func(tile: TrackTile) -> bool:
				return tile._has_point(point - tile.position))
			most = maxi(most, owners.size())
	_check(most == 1, "tiles on the hex grid do not overlap")
	grid.free()


func _find_tile() -> Button:
	for button in _visible_buttons():
		if button.theme_type_variation == HexTheme.TILE:
			return button
	return null


func _has_text(text: String) -> bool:
	for label: Label in _main.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and label.text == text:
			return true
	return false


func _clean_up() -> void:
	if not DirAccess.dir_exists_absolute(FOLDER):
		return
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)


## Whether every part of the bike and rider has this shadow setting.
func _rider_parts_with(ride: Node, setting: GeometryInstance3D.ShadowCastingSetting) -> bool:
	var parts: Array[Node] = ride._rider_model.find_children("*", "MeshInstance3D", true, false)
	for part: MeshInstance3D in parts:
		if part.cast_shadow != setting:
			return false
	return parts.size() > 5
