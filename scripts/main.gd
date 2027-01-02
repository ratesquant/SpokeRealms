extends Control
## Switches between the screens. Only one is loaded at a time.

const RIDE_SCENE := preload("res://scenes/ride.tscn")
const SCREEN_MARGIN := 24
const DEBUG_OPTION := "--debug-mode"
const HELP_TIME := 8000      # us per frame for the core that builds a track, see _build

# Tests replace these before adding this scene, so they never touch real data.
var storage := RideStorage.new()
var settings := GameSettings.new()
var sensors := BleSensors.new()
## Set only when the game itself is started, or by a test with its own folder.
var log_folder := ""
## Started with --debug-mode: ride with the keyboard if no power meter is paired, and show
## keyboard rides and their records. Otherwise all power comes from the power meter.
var debug_mode := false

var _monitor: LogMonitor
var _music := Music.new()
var _tracks := TrackLibrary.load_all()
var _screen: Node
var _cover: LoadingCover     # null unless a ride is loading
var _builder: Thread         # null unless a track is being built
var _meter: SpeedMeter       # of the last ride, null before its first frame
var _meter_screen := ""     # see _screen_kind
var _realm := TrackLibrary.REALMS[0]  # last tab, so Back returns to it

@onready var _background: ColorRect = $Background


func _ready() -> void:
	if get_tree().current_scene == self:
		log_folder = "user://logs"
		debug_mode = DEBUG_OPTION in OS.get_cmdline_args() + OS.get_cmdline_user_args()
	storage.with_keyboard_rides = debug_mode
	if log_folder != "":
		GameLog.start(log_folder)
		_monitor = LogMonitor.new()
		_monitor.sensors = sensors
		add_child(_monitor)  # must be first, see there
		move_child(_monitor, 0)
		GameLog.write("game", "debug mode is %s" % ("on" if debug_mode else "off"))
	theme = HexTheme.create()
	_background.color = HexTheme.TEAL
	GameSound.apply(settings)
	_music.key_pressed.connect(_switch_music)
	add_child(_music)
	add_child(sensors)
	show_selection()


func show_selection() -> void:
	var screen := TrackSelectionScreen.new(_tracks, storage, settings, _realm, debug_mode)
	screen.track_selected.connect(show_details)
	screen.realm_shown.connect(func(realm: String) -> void: _realm = realm)
	screen.stats_pressed.connect(show_ride_stats)
	screen.settings_pressed.connect(show_settings)
	screen.exit_pressed.connect(get_tree().quit)
	_switch_to(screen)


func show_details(track: TrackData) -> void:
	var screen := TrackDetailsScreen.new(track, storage.load_rides(track.id), settings, _has_power_source())
	screen.ride_pressed.connect(start_ride.bind(track))
	screen.back_pressed.connect(show_selection)
	_switch_to(screen)


func show_settings() -> void:
	var screen := SettingsScreen.new(settings, sensors, settings.detail_tuner(_screen_kind()).level)
	screen.back_pressed.connect(show_selection)
	_switch_to(screen)


func show_ride_stats() -> void:
	var names: Dictionary[String, String] = {}
	for track in _tracks:
		names[track.id] = track.display_name
	var screen := RideStatsScreen.new(storage.load_all_rides(), names, settings)
	screen.back_pressed.connect(show_selection)
	_switch_to(screen)


func _switch_music() -> void:
	settings.switch_music()
	settings.save()
	GameSound.apply(settings)
	GameLog.write("game", "music %s" % GameSound.CHOICES[settings.music_volume])
	if _screen is SettingsScreen:
		_screen.show_music_volume()


## A paired meter is enough: it connects by itself.
func _has_power_source() -> bool:
	return debug_mode or BleSensors.POWER in sensors.paired


## The speed depends on both, so each pair has its own level of detail.
func _screen_kind() -> String:
	return "%s %dx%d" % [RenderingServer.get_video_adapter_name(), get_window().size.x, get_window().size.y]


## Chooses the level of detail of the next ride from the speed of this one.
func _adjust_detail() -> void:
	if not is_instance_valid(_meter) or settings.detail != GameSettings.DETAIL_AUTOMATIC:
		return
	if _screen_kind() != _meter_screen:
		GameLog.write("detail", "the size of the picture changed, so this ride does not count")
		return
	var result := DetailTuner.judge(_meter.seconds, _meter.slow_share(), _meter.gpu_share())
	var tuner := settings.detail_tuner(_meter_screen)
	tuner.learn(result)
	settings.detail_known[_meter_screen] = tuner.to_dictionary()
	settings.save()
	GameLog.write("detail", "level %d of %d was %s: %d of %d s slow, graphics card %.0f%%; next ride level %d (smooth %d, slow %s)" % [
			Detail.level, Detail.HIGHEST, DetailTuner.RESULTS[result], _meter.slow_seconds, _meter.seconds,
			100.0 * _meter.gpu_share(), tuner.level, tuner.smooth, str(tuner.slow) if tuner.slow <= Detail.HIGHEST else "unknown"])


## A ride that never moved is not saved and has nothing to show.
func _after_ride(ride: Node) -> void:
	_adjust_detail()
	if ride.saved_ride.is_empty():
		show_details(ride.track)
		return
	var screen := RideSummaryScreen.new(ride.track, ride.saved_ride, ride.power_curve, ride.earlier_best, settings)
	screen.continue_pressed.connect(show_details.bind(ride.track))
	_switch_to(screen)


func start_ride(track: TrackData) -> void:
	_meter_screen = _screen_kind()
	Detail.level = settings.detail_level(_meter_screen)
	GameLog.write("detail", "level %d of %d, %s, on %s" % [Detail.level, Detail.HIGHEST,
			GameSettings.DETAIL_CHOICES[settings.detail].to_lower(), _meter_screen])
	var ride := RIDE_SCENE.instantiate()
	ride.track = track
	ride.storage = storage
	ride.settings = settings
	ride.sensors = sensors
	ride.keyboard_power = debug_mode
	ride.show_fps = debug_mode
	ride.is_covered = true
	ride.chalk_message = ChalkMessage.next(settings, track)
	ride.clock_started.connect(_music.play_riding.bind(track.music))
	ride.ride_ended.connect(_after_ride.bind(ride))
	_switch_to(ride)


## Builds the track of a ride behind the loading screen. That takes some seconds, so another processor
## core does it, outside the scene tree. Returns false if the ride was left meanwhile.
func _build(ride: Node) -> bool:
	_cover = LoadingCover.new(ride.track, LoadingTips.next(settings))
	add_child(_cover)
	await get_tree().process_frame
	if not is_instance_valid(ride) or _screen != ride:
		return false
	var builder := Thread.new()
	_builder = builder
	builder.start(ride.prepare.bind(_cover.progress))
	while builder.is_alive():
		# It often waits until this core has taken over a mesh. Only once per frame would be slow.
		var start := Time.get_ticks_usec()
		while builder.is_alive() and Time.get_ticks_usec() - start < HELP_TIME:
			RenderingServer.force_sync()
			OS.delay_usec(500)
		await get_tree().process_frame
	if _builder != builder:
		return false
	_finish_building()
	_cover.show_built()
	for i in 2:  # until that is drawn
		await get_tree().process_frame
	return is_instance_valid(ride) and _screen == ride


## Waits for the other processor core. Call before the ride is removed.
func _finish_building() -> void:
	if _builder == null:
		return
	while _builder.is_alive():  # only waiting would freeze the game, see SectionLoader.finish
		RenderingServer.force_sync()
		OS.delay_msec(1)
	_builder.wait_to_finish()
	_builder = null


func _exit_tree() -> void:
	_finish_building()
	if is_instance_valid(_screen) and not _screen.is_inside_tree():
		_screen.free()  # closed while loading


## The ride runs smoothly now, so the rider can see it and it may start.
func _uncover(ride: Node) -> void:
	_cover = null  # frees itself
	ride.is_covered = false
	_meter = SpeedMeter.new()
	ride.add_child(_meter)
	if _monitor != null:
		_monitor.ride = ride


## Waits until the current event is handled, because it came from the old screen.
func _switch_to(screen: Node) -> void:
	_replace_screen.call_deferred(screen)


func _replace_screen(screen: Node) -> void:
	var start := Time.get_ticks_msec()
	var title: String = screen.get_script().resource_path.get_file().get_basename()
	if screen is not Control:
		title = "ride on " + screen.track.id
	GameLog.write("screen", "opening " + title)
	_finish_building()
	if _screen != null:
		_screen.free()
	if _cover != null:  # left while loading
		_cover.free()
		_cover = null
	if _monitor != null:
		_monitor.ride = null
	_screen = screen
	if screen is Control:
		_music.play_menu()
	else:
		_music.stop()  # the riding music starts with the clock
		if not await _build(screen):
			return
	_background.visible = screen is Control  # it would hide the 3D view
	if screen is Control:
		screen.set_anchors_preset(Control.PRESET_FULL_RECT)
		for side: String in ["left", "top", "right", "bottom"]:
			screen.add_theme_constant_override("margin_" + side, SCREEN_MARGIN)
	add_child(screen)
	GameLog.write("screen", "%s ready after %d ms" % [title, Time.get_ticks_msec() - start])
	if screen is not Control:
		if _cover.wants_to_leave:
			screen.ask_to_leave()
		_cover.lifted.connect(_uncover.bind(screen))
		_cover.lift_when_smooth()
