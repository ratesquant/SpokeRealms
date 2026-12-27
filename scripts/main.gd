extends Control
## Switches between the screens. Only one is loaded at a time.

const RIDE_SCENE := preload("res://scenes/ride.tscn")
const SCREEN_MARGIN := 24

# Tests replace these before adding this scene, so they never touch real data.
var storage := RideStorage.new()
var settings := GameSettings.new()

var _tracks := TrackLibrary.load_all()
var _screen: Node
var _category := TrackLibrary.CATEGORIES[0]  # last tab, so Back returns to it

@onready var _background: ColorRect = $Background


func _ready() -> void:
	theme = HexTheme.create()
	_background.color = HexTheme.TEAL
	show_selection()


func show_selection() -> void:
	var screen := TrackSelectionScreen.new(_tracks, storage, settings, _category)
	screen.track_selected.connect(show_details)
	screen.category_shown.connect(func(category: String) -> void: _category = category)
	screen.settings_pressed.connect(show_settings)
	screen.exit_pressed.connect(get_tree().quit)
	_switch_to(screen)


func show_details(track: TrackData) -> void:
	var screen := TrackDetailsScreen.new(track, storage.load_rides(track.id), settings)
	screen.ride_pressed.connect(start_ride.bind(track))
	screen.back_pressed.connect(show_selection)
	_switch_to(screen)


func show_settings() -> void:
	var screen := SettingsScreen.new(settings)
	screen.back_pressed.connect(show_selection)
	_switch_to(screen)


func start_ride(track: TrackData) -> void:
	var ride := RIDE_SCENE.instantiate()
	ride.track = track
	ride.storage = storage
	ride.settings = settings
	ride.ride_ended.connect(show_details.bind(track))
	_switch_to(ride)


## Waits until the current event is handled, because it came from the old screen.
func _switch_to(screen: Node) -> void:
	_replace_screen.call_deferred(screen)


func _replace_screen(screen: Node) -> void:
	if _screen != null:
		_screen.free()
	_screen = screen
	_background.visible = screen is Control  # it would hide the 3D view
	if screen is Control:
		screen.set_anchors_preset(Control.PRESET_FULL_RECT)
		for side: String in ["left", "top", "right", "bottom"]:
			screen.add_theme_constant_override("margin_" + side, SCREEN_MARGIN)
	add_child(screen)
