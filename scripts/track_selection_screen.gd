class_name TrackSelectionScreen
extends MarginContainer
## First screen: a tab per realm, each with the cards of its tracks in straight rows, in front of a
## picture of the realm (tools/make_realm_view.gd). The settings choose size and color of the cards.

signal track_selected(track: TrackData)
signal stats_pressed
signal settings_pressed
signal exit_pressed
signal realm_shown(realm: String)

# Both sizes show the six tracks of the game without scrolling.
const SMALL_SIDE := 170.0  # px
const SMALL_COLUMNS := 6
const LARGE_SIDE := 204.0
const LARGE_COLUMNS := 3
const CARD_GAP := 14
const SHADOW_ROOM := 6     # px around the cards, or the scroll area cuts off their shadow
const VIEW_ABOVE := 12.0   # px of the picture above the cards area
const VIEWS := "res://images/realms/%s.jpg"

static var _views: Dictionary[String, Texture2D] = {}  # loading one takes about 0.3 s

var _tracks: Array[TrackData]
var _storage: RideStorage
var _settings: GameSettings
var _realm: String           # tab to open first
var _debug_mode: bool
var _content: MarginContainer
var _scroll: ScrollContainer
var _view: Texture2D         # null for a realm without a picture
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
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # the picture is made for 4K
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

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(_scroll)
	_content = MarginContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "right", "top", "bottom"]:
		_content.add_theme_constant_override("margin_" + side, SHADOW_ROOM)
	_scroll.add_child(_content)
	_scroll.resized.connect(queue_redraw)
	_scroll.item_rect_changed.connect(queue_redraw)

	_show_realm(_realm)


## The picture fills everything below the tabs, behind the margins too. What does not fit is
## cut off on both sides, or at the top.
func _draw() -> void:
	if _view == null:
		return
	var top := _scroll.global_position.y - global_position.y - VIEW_ABOVE
	var place := Rect2(0.0, top, size.x, size.y - top)
	var part := place.size / maxf(place.size.x / _view.get_width(), place.size.y / _view.get_height())
	var from := Vector2((_view.get_width() - part.x) / 2.0, _view.get_height() - part.y)
	draw_texture_rect_region(_view, place, Rect2(from, part))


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
	if realm not in _views:
		var picture := VIEWS % realm.to_lower()
		_views[realm] = load(picture) if ResourceLoader.exists(picture) else null
	_view = _views[realm]
	queue_redraw()

	var grid := GridContainer.new()
	grid.columns = LARGE_COLUMNS if _settings.large_cards else SMALL_COLUMNS
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# Small cards stand at the bottom, so the trees and buildings stay in sight.
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER if _settings.large_cards else Control.SIZE_SHRINK_END
	for direction: String in ["h_separation", "v_separation"]:
		grid.add_theme_constant_override(direction, CARD_GAP)
	for track in _tracks:
		if track.realm == realm:
			var card := TrackCard.new(track, _storage.load_rides(track.id), _settings.metric,
					LARGE_SIDE if _settings.large_cards else SMALL_SIDE, _settings.light_cards)
			card.pressed.connect(track_selected.emit.bind(track))
			grid.add_child(card)
	if grid.get_child_count() > 0:
		_content.add_child(grid)
	else:
		grid.free()
		var label := HexTheme.make_label("Coming soon", 28)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_content.add_child(label)
