extends Control
## Switches between the screens. Only one is loaded at a time.

const RIDE_SCENE := preload("res://scenes/ride.tscn")
const SCREEN_MARGIN := 24
const DEBUG_OPTION := "--debug-mode"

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
var _category := TrackLibrary.CATEGORIES[0]  # last tab, so Back returns to it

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
	add_child(_music)
	add_child(sensors)
	show_selection()


func show_selection() -> void:
	var screen := TrackSelectionScreen.new(_tracks, storage, settings, _category, debug_mode)
	screen.track_selected.connect(show_details)
	screen.category_shown.connect(func(category: String) -> void: _category = category)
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
	var screen := SettingsScreen.new(settings, sensors)
	screen.back_pressed.connect(show_selection)
	_switch_to(screen)


func show_ride_stats() -> void:
	var names: Dictionary[String, String] = {}
	for track in _tracks:
		names[track.id] = track.display_name
	var screen := RideStatsScreen.new(storage.load_all_rides(), names, settings)
	screen.back_pressed.connect(show_selection)
	_switch_to(screen)


## A paired meter is enough: it connects by itself.
func _has_power_source() -> bool:
	return debug_mode or BleSensors.POWER in sensors.paired


## A ride that never moved is not saved and has nothing to show.
func _after_ride(ride: Node) -> void:
	if ride.saved_ride.is_empty():
		show_details(ride.track)
		return
	var screen := RideSummaryScreen.new(ride.track, ride.saved_ride, ride.power_curve, ride.earlier_best, settings)
	screen.continue_pressed.connect(show_details.bind(ride.track))
	_switch_to(screen)


func start_ride(track: TrackData) -> void:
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


## A long track takes a few seconds to build, and nothing can be drawn during that time.
func _show_loading() -> void:
	_cover = LoadingCover.new()
	_cover.tip = LoadingTips.next(settings)
	add_child(_cover)
	await get_tree().process_frame
	await get_tree().process_frame


## The ride runs smoothly now, so the rider can see it and it may start.
func _uncover(ride: Node) -> void:
	_cover = null  # frees itself
	ride.is_covered = false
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
	if _screen != null:
		_screen.free()
	if _cover != null:  # left while loading
		_cover.free()
		_cover = null
	if _monitor != null:
		_monitor.ride = null
	_screen = screen
	if screen is not Control:
		await _show_loading()
	if screen is Control:
		_music.play_menu()
	else:
		_music.stop()  # the riding music starts with the clock
	_background.visible = screen is Control  # it would hide the 3D view
	if screen is Control:
		screen.set_anchors_preset(Control.PRESET_FULL_RECT)
		for side: String in ["left", "top", "right", "bottom"]:
			screen.add_theme_constant_override("margin_" + side, SCREEN_MARGIN)
	add_child(screen)
	GameLog.write("screen", "%s ready after %d ms" % [title, Time.get_ticks_msec() - start])
	if screen is not Control:
		_cover.lifted.connect(_uncover.bind(screen))
		_cover.lift_when_smooth()
