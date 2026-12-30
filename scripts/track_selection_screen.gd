class_name TrackSelectionScreen
extends MarginContainer
## First screen: a tab per realm, each with hexagon tiles on a hex grid.

signal track_selected(track: TrackData)
signal stats_pressed
signal settings_pressed
signal exit_pressed
signal realm_shown(realm: String)

const TILE_SIZE := Vector2(222, 192)
const TILE_COLUMNS := 6     # the six tracks of the game fit without scrolling
const TILE_GAP := 8.0      # px, as on the ride HUD

var _tracks: Array[TrackData]
var _storage: RideStorage
var _settings: GameSettings
var _realm: String           # tab to open first
var _debug_mode: bool
var _content: CenterContainer
var _tabs: Dictionary[String, Button] = {}


func _init(tracks: Array[TrackData], storage: RideStorage, settings: GameSettings,
		realm: String, debug_mode := false) -> void:
	_tracks = tracks
	_storage = storage
	_settings = settings
	_realm = realm
	_debug_mode = debug_mode


## Set in project.godot; raised by 0.01 with every push to main.
static func game_version() -> String:
	return ProjectSettings.get_setting("application/config/version")


func _ready() -> void:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 18)
	add_child(page)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	page.add_child(header)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 14)
	title.add_child(HexTheme.make_label("SpokeRealms", 40))
	var version := HexTheme.make_label("Version " + game_version(), 16, HexTheme.YELLOW)
	version.size_flags_vertical = Control.SIZE_SHRINK_END
	title.add_child(version)
	titles.add_child(title)
	if _debug_mode:
		titles.add_child(HexTheme.make_label("Debug mode: keyboard power is allowed and counts", 16, HexTheme.YELLOW))
	else:
		titles.add_child(HexTheme.make_label("Choose your realm. Ride your route. Beat your record.", 16))
	header.add_child(titles)
	_add_button(header, "Ride Stats", stats_pressed)
	_add_button(header, "Settings", settings_pressed)
	if not OS.has_feature("mobile"):  # iPad apps are closed by the system
		_add_button(header, "Exit", exit_pressed)

	var tab_row := HBoxContainer.new()
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_row.add_theme_constant_override("separation", 10)
	page.add_child(tab_row)
	var group := ButtonGroup.new()
	for realm in TrackLibrary.REALMS:
		var tab := HexTheme.make_button(realm, HexTheme.CHOICE, _show_realm.bind(realm))
		tab.toggle_mode = true
		tab.button_group = group
		tab.custom_minimum_size.x = 170
		tab_row.add_child(tab)
		_tabs[realm] = tab

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	_content = CenterContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)

	_show_realm(_realm)


func _add_button(header: Control, text: String, pressed: Signal) -> void:
	var button := HexTheme.make_button(text, HexTheme.SECONDARY, pressed.emit)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(button)


func _show_realm(realm: String) -> void:
	realm_shown.emit(realm)
	_tabs[realm].set_pressed_no_signal(true)
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	var grid := HexGrid.new(TILE_SIZE, TILE_GAP, TILE_COLUMNS)
	for track in _tracks:
		if track.realm == realm:
			grid.add_cell(_make_tile(track))
	if grid.get_child_count() > 0:
		_content.add_child(grid)
	else:
		grid.free()
		_content.add_child(HexTheme.make_label("Coming soon", 28))


func _make_tile(track: TrackData) -> Button:
	var tile := HexTheme.make_button("", HexTheme.TILE, track_selected.emit.bind(track))
	tile.accessibility_name = track.display_name
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(column)

	column.add_child(_tile_label(track.display_name, 19))
	var profile := ElevationProfile.new(track, _settings.metric, false)
	profile.line = HexTheme.DARK_TEAL
	profile.custom_minimum_size = Vector2(130, 42)
	profile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(profile)
	column.add_child(_tile_label(Units.distance_text(track.length, _settings.metric), 14))
	column.add_child(_tile_label("Climb: %s" % Units.elevation_text(track.total_climb(), _settings.metric), 14))
	var best := RideStorage.best_lap(_storage.load_rides(track.id))
	column.add_child(_tile_label("Best lap: %s" % Units.lap_time(best), 14))
	return tile


func _tile_label(text: String, font_size: int) -> Label:
	var label := HexTheme.make_label(text, font_size, HexTheme.DARK_GRAY)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label
