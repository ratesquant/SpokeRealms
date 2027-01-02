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
	_main.debug_mode = true  # first with power from the keyboard
	_main.storage = RideStorage.new(FOLDER)
	_main.settings = GameSettings.new(FOLDER.path_join("settings.json"))
	_main.sensors.path = FOLDER.path_join("sensors.json")
	_main.sensors.manager = MadeUpSensors.new()
	root.add_child(_main)
	await _wait()

	print("Track selection")
	_check(_main._screen is TrackSelectionScreen, "game opens on track selection")
	var version: String = ProjectSettings.get_setting("application/config/version")
	_check(version.is_valid_float() and _has_text("Version " + version), "shows version %s" % version)
	for realm in TrackLibrary.REALMS:
		_click(realm)
		await _wait()
		var in_realm: Array = _main._tracks.filter(func(track: TrackData) -> bool: return track.realm == realm)
		_check(not in_realm.is_empty() and in_realm.all(func(track: TrackData) -> bool: return _has_text(track.display_name)),
				"%s shows all its %d tracks" % [realm, in_realm.size()])
	_click(TrackLibrary.REALMS[0])
	await _wait()
	var climbs: Array = _main._tracks.map(func(track: TrackData) -> float: return track.total_climb())
	var sorted := climbs.duplicate()
	sorted.sort()
	_check(climbs == sorted, "from the least climbing to the most")
	_check(_has_text("84 ft"), "card shows the climb in feet")
	_check(_card_values(_find_card()) == ["Rolling Mile", "1.00 mi", "84 ft", "--", "0"], "card before the first ride")
	_check_view()
	await _check_cards_fit("small")

	_check(_visible_buttons().any(func(b: Button) -> bool: return b.text == "Exit")
			and _main._screen.exit_pressed.is_connected(_main.get_tree().quit),
			"Exit button closes the game")

	_check(ProjectSettings.get_setting("display/window/size/enable_toggle_fullscreen_shortcut")
			and InputMap.has_action("ui_toggle_fullscreen"), "Godot switches to full screen with Alt+Enter, as a tip says")

	print("Settings")
	_click("Settings")
	await _wait()
	_check(_main._screen is SettingsScreen, "Settings opens its own screen")
	_click("Km, km/h")
	_click("No zeros")
	var saved := GameSettings.new(FOLDER.path_join("settings.json"))
	_check(saved.metric and saved.exclude_zero_power, "choices are saved")
	_check(saved.ghost == GameSettings.GHOST_OFF, "no ghost rider by default")
	_click("+ watts")
	_check(GameSettings.new(FOLDER.path_join("settings.json")).ghost == GameSettings.GHOST_WITH_WATTS, "a ghost with watts can be chosen")
	_click("Off")
	_check(GameSettings.new(FOLDER.path_join("settings.json")).ghost == GameSettings.GHOST_OFF, "and turned off")
	_check(not saved.large_cards and not saved.light_cards, "small teal cards by default")
	_click("Large")
	_click("Light gray")
	saved = GameSettings.new(FOLDER.path_join("settings.json"))
	_check(saved.large_cards and saved.light_cards, "size and color of the cards are saved")
	_click("Number only")
	_check(not GameSettings.new(FOLDER.path_join("settings.json")).power_chart, "a plain power number can be chosen")
	_click("With chart")
	_check(GameSettings.new(FOLDER.path_join("settings.json")).power_chart, "and the chart again")
	_check_settings_fit()
	var bus := AudioServer.get_bus_index(GameSound.EFFECTS)
	_click("Off", 1)  # the first one is that of the ghost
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
	_click("Add or change")
	await create_timer(0.3).timeout
	_click("Heart rate strap")
	await create_timer(1.0).timeout
	_check(_has_text("Heart rate strap:  connected, 130 bpm"), "Change picks another one")
	_click("Back")
	await _wait()
	_check(_has_text("1.61 km"), "card shows kilometers")
	_check(_has_text("26 m"), "and the climb in meters")

	_check(_has_text("Rolling Mile"), "Back returns to the same tab")

	_check(_find_card().theme_type_variation == HexTheme.LIGHT_CARD, "cards are light gray now")
	await _check_cards_fit("large")

	print("Details")
	_find_card().pressed.emit()
	await _wait()
	_check(_main._screen is TrackDetailsScreen, "card opens track details")
	_check(_has_text("No rides yet"), "no history yet")
	_check(_has_text("26 m"), "climb in meters")
	_key(KEY_ESCAPE)
	await _wait()
	_check(_main._screen is TrackSelectionScreen, "Esc goes back")
	_find_card().pressed.emit()
	await _wait()

	print("Ride")
	_click("Ride")
	await _test_loading()
	var ride: Node = _main._screen
	_check(ride.scene_file_path == "res://scenes/ride.tscn", "Ride starts the ride")
	_check(_visible_buttons().is_empty(), "no buttons during the ride")
	_check(ride.is_covered and _main._cover._is_built, "the loading screen stays over the first frames")
	var tips := LoadingTips.read()
	_check(_has_text(tips[0]), "with the first tip: %s" % tips[0])
	for i in 30:
		_key(KEY_UP)
	await _test_cover(ride)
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

	await _test_leaving_while_covered()
	await _test_power_meter()
	await _test_ride_stats()
	await _test_without_debug_mode()

	_main.free()
	await create_timer(0.2).timeout  # lets the audio thread let go of the sounds
	_clean_up()
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


## The percentage comes from the building of the track and only grows.
func _test_loading() -> void:
	await _wait()
	var cover: LoadingCover = _main._cover
	var last := 0.0
	var moves := 0
	var is_real := true
	while _main._cover == cover and not cover._is_built:
		var share := cover._picture.share
		is_real = is_real and share >= last and share <= LoadingCover.BUILT * cover.progress.share + LoadingCover.AHEAD + 1e-6
		moves += 1 if share > last else 0
		last = share
		await process_frame
	_check(moves > 20 and last > 0.5, "the picture moves while the track is built (%d times, to %.0f%%)" % [moves, 100.0 * last])
	_check(is_real, "only forward, and never far ahead of the work")
	_check(absf(cover.progress.share - 1.0) < 0.01, "all parts are counted (%.3f)" % cover.progress.share)
	_check(_has_text("Preparing graphics 90%"), "then it says that the graphics are prepared")
	_check(LoadingCover.LEAST_TIME == 2000, "at least 2 s to read the tip")
	await _until_built()


func _until_built() -> void:
	while not _main._screen is Node3D or not _main._screen.is_inside_tree():  # the ride is the only one in 3D
		await process_frame
	await process_frame


## Power is on already, but nothing may happen behind the cover.
func _test_cover(ride: Node) -> void:
	var limit := Time.get_ticks_msec() + LoadingCover.TIME_LIMIT + 5000
	var has_started := false
	while ride.is_covered and Time.get_ticks_msec() < limit:
		has_started = has_started or ride.stats.started or ride.physics.s > 0.0
		await process_frame
	_check(ride._power.get_power() == 300.0 and not has_started, "ride and clock wait for it, also with power")
	await _wait()
	_check(not ride.is_covered and _main._cover == null, "the loading screen goes away by itself")


func _test_leaving_while_covered() -> void:
	_click("Ride")
	await _wait()
	var ride: Node = _main._screen
	_check(not ride.is_inside_tree(), "the track is still being built")
	_key(KEY_ESCAPE)
	await _until_built()
	_check(ride.is_covered and _has_text("Leave the ride?"), "Esc meanwhile: asks as soon as the track is there")
	_key(KEY_ESCAPE)
	await process_frame
	_check(not _has_text("Leave the ride?"), "Esc again goes on")
	_key(KEY_ESCAPE)
	await process_frame
	_check(ride.is_covered and _has_text("Leave the ride?"), "Esc also asks while the graphics are prepared")
	_check(_has_text(LoadingTips.read()[1]), "the second ride shows the second tip")
	_click("Leave ride")
	await _wait()
	_check(_main._screen is TrackDetailsScreen and not paused and _main._cover == null, "and leaves, with nothing to save")
	_check(_main.storage.load_rides("rolling_mile").size() == 1, "and nothing saved")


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
	_find_card().pressed.emit()
	await _wait()
	_click("Ride")
	await _until_built()
	var ride: Node = _main._screen
	_key(KEY_UP)
	await create_timer(1.5).timeout
	_check(ride._power is SensorPowerSource and ride._power.get_power() == 200.0, "the meter drives the bike, not the keys")
	_check(ride.physics.s > 1.0 and ride.stats.started, "bike moves (%.1f m)" % ride.physics.s)
	_check(ride._hud._power_graph._number.text == "200", "measured power is on the HUD")
	_check("fps" in ride._hud._cells, "debug mode shows the frame rate")
	_check(absf(float(ride._hud._cells["cadence"]._number.text) - 90.0) < 3.0, "cadence is on the HUD")
	_check(ride._hud._cells.values().all(func(cell: HudCell) -> bool: return _is_centered(cell)), "numbers are in the middle of their hexagons")
	made_up.drop()
	await create_timer(0.3).timeout
	_check(ride._hud._power_graph._number.text == "--" and ride._power.get_power() == 0.0, "lost meter: -- and no drive")
	_check(ride._hud._cells["cadence"]._number.text == "--", "and no cadence")
	_key(KEY_UP)
	await _wait()
	_check(ride._power.get_power() == 0.0, "keys do not replace a lost meter")
	made_up.is_reachable = true
	await create_timer(4.0).timeout
	_check(ride._hud._power_graph._number.text == "200", "power is back by itself")
	ride.end_ride()
	await _wait()
	_check(_main._screen is RideSummaryScreen and _has_text("Power curve"), "summary of a ride with the meter")
	_check(_main._screen._best.is_empty(), "keyboard rides are not the best of the meter")


func _test_ride_stats() -> void:
	print("Ride stats")
	# A long ride with a power meter, on another track.
	var powers := PackedFloat64Array()
	powers.resize(1500)
	powers.fill(260.0)
	_main.storage.add_ride("old_track", {"date": "2020-01-02T03:04:05", "duration_s": 1500.0, "distance_m": 15000.0,
			"average_power_w": 260.0, "average_power_excluding_zero_w": 260.0, "lap_times_s": [],
			"power_source": "power_meter", "power_curve_w": PowerCurve.to_saved(PowerCurve.from_powers(powers))})
	_main.show_selection()
	await _wait()
	_check(_has_text("Debug mode: keyboard power is allowed and counts"), "the first screen says that it is debug mode")
	_click("Ride Stats")
	await _wait()
	_check(_main._screen is RideStatsScreen and _main._screen._rides.size() == 3, "debug mode shows all 3 rides")
	_main.debug_mode = false
	_main.storage.with_keyboard_rides = false
	_main.show_ride_stats()
	await _wait()
	var screen: RideStatsScreen = _main._screen
	_check(screen._rides.size() == 2, "otherwise only the 2 with a power meter")
	_check(_has_text("260 W") and _has_text("247 W"), "best 20 minutes and FTP estimate")
	_check("Old Track on 2020-01-02" in screen.ftp_text(), "tells where the FTP estimate comes from")
	var rows := screen._table.get_root().get_children()
	_check(rows[0].get_text(1) == "Rolling Mile" and rows[0].is_selected(0) and rows[1].get_text(5) == "247 W",
			"newest ride is first and selected, FTP in the row")
	rows[1].select(0)
	await _wait()
	_check(_has_text("Old Track, 2020-01-02 03:04") and screen._graph_place.get_child_count() == 1, "choosing a ride shows its curve")
	_key(KEY_ESCAPE)
	await _wait()
	_check(_main._screen is TrackSelectionScreen, "Esc goes back")
	_check(_card_values(_find_card())[4] == "1", "the card counts only rides with a power meter")
	_check(_has_text("Choose your realm. Ride your route. Beat your record."), "no word about debug mode")


func _test_without_debug_mode() -> void:
	print("Without debug mode")
	_find_card().pressed.emit()
	await _wait()
	var can_ride := func() -> bool: return _visible_buttons().any(func(b: Button) -> bool: return b.text == "Ride" and not b.disabled)
	_check(can_ride.call() and _main._screen._rides.size() == 1, "paired meter: may ride, keyboard rides are not in the history")
	_main.sensors.unpair(BleSensors.POWER)
	_main.show_details(_main._screen._track)
	await _wait()
	_check(not can_ride.call() and _has_text("To ride, pair your power meter in Settings."), "without a meter the game asks for one")
	_main.start_ride(_main._screen._track)
	await _until_built()
	for i in 10:
		_key(KEY_UP)
	await create_timer(0.5).timeout
	var ride: Node = _main._screen
	_check(ride._power.get_power() == 0.0 and not ride.stats.started, "the keys give no power")
	_check(ride._hud._power_graph._number.text == "--", "and the HUD says that it is unknown")
	_check("fps" not in ride._hud._cells, "no frame rate on the HUD")
	ride.end_ride()
	await _wait()
	_check(_main._screen is TrackDetailsScreen, "nothing to save")


func _is_centered(cell: HudCell) -> bool:
	var number := cell._number.get_global_rect().get_center()
	return number.distance_to(cell.get_global_rect().get_center()) < 1.5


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


## skip: how many buttons with this text to pass over.
func _click(text: String, skip := 0) -> void:
	for button in _visible_buttons():
		if button.text == text:
			skip -= 1
			if skip >= 0:
				continue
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


## The picture of the realm fills the screen below the tabs.
func _check_view() -> void:
	for realm in TrackLibrary.REALMS:
		_check(ResourceLoader.exists(TrackSelectionScreen.VIEWS % realm.to_lower()), "%s has a picture" % realm)
	var screen: TrackSelectionScreen = _main._screen
	_check(screen._view != null and screen.get_global_rect() == _main.get_global_rect(), "and it is behind the cards")


## The public tracks must fit without scrolling, with every text inside its card.
func _check_cards_fit(look: String) -> void:
	var all: Array[TrackData] = _main._tracks
	_main._tracks = TrackLibrary.load_all(false)
	_main.show_selection()
	await _wait()
	var cards := _visible_buttons().filter(func(button: Button) -> bool: return button is TrackCard)
	var cut_off := PackedStringArray()
	for card: TrackCard in cards:
		var labels := card.find_children("*", "Label", true, false)
		for label: Label in labels:
			var width := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
			if width > label.size.x or not card.get_global_rect().encloses(label.get_global_rect()):
				cut_off.append(label.text)
	_check(cut_off.is_empty(), "%s cards: texts are not cut off %s" % [look, cut_off])
	var scroll: ScrollContainer = _main._screen._scroll
	var needed: Vector2 = _main._screen._content.get_combined_minimum_size()
	var place := scroll.size - Vector2(0.0, _main.size.y - 648.0)  # the test window is higher than a 16:9 screen
	var in_realm: Array = _main._tracks.filter(func(track: TrackData) -> bool: return track.realm == TrackLibrary.REALMS[0])
	_check(cards.size() == in_realm.size() and needed.y <= place.y and needed.x <= place.x,
			"%s cards fit without scrolling (%s in %s)" % [look, needed, place])
	var rows: Dictionary[float, int] = {}
	for card: TrackCard in cards:
		rows[card.position.y] = rows.get(card.position.y, 0) + 1
	_check(rows.size() == (1 if look == "small" else 2), "%s cards stand in straight rows" % look)
	_main._tracks = all
	_main.show_selection()
	await _wait()


func _check_settings_fit() -> void:
	var scroll: ScrollContainer = _main._screen.find_children("*", "ScrollContainer", true, false)[0]
	var needed: float = scroll.get_child(0).get_combined_minimum_size().y
	var place := scroll.size.y - (_main.size.y - 648.0)
	_check(needed <= place, "all settings fit without scrolling (%.0f in %.0f)" % [needed, place])
	var right := 0.0
	for button in _visible_buttons():
		right = maxf(right, button.get_global_rect().end.x)
	_check(right <= _main.size.x - 20.0, "and inside the screen from side to side")


## Name, distance, climb, best time and number of rides.
func _card_values(card: TrackCard) -> Array:
	var texts := card.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	return [texts[0], texts[2], texts[4], texts[6], texts[8]]


## The card of Rolling Mile if it is on the tab, otherwise the first one.
func _find_card() -> TrackCard:
	var cards := _visible_buttons().filter(func(button: Button) -> bool: return button is TrackCard)
	for card: TrackCard in cards:
		if card.accessibility_name == "Rolling Mile":
			return card
	return cards[0]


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
