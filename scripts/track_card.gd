class_name TrackCard
extends Button
## Square card of a track on the first screen: name, elevation profile, distance, climb, best
## time and number of rides. Slightly see-through, because the realm is shown behind it.

const DESIGN_SIDE := 170.0  # px; all places below are for a card of this size

var _scale: float
var _is_light: bool
var _text: Color
var _accent: Color          # icons and the line of the profile


func _init(track: TrackData, rides: Array[Dictionary], metric: bool, side: float, is_light: bool) -> void:
	_scale = side / DESIGN_SIDE
	_is_light = is_light
	_text = HexTheme.DARK_GRAY if is_light else HexTheme.LIGHT_GRAY
	_accent = HexTheme.DARK_TEAL if is_light else HexTheme.YELLOW
	custom_minimum_size = Vector2(side, side)
	theme_type_variation = HexTheme.LIGHT_CARD if is_light else HexTheme.CARD
	accessibility_name = track.display_name

	_add_label(track.display_name, 18, _text, Rect2(12, 7, 146, 26))
	var profile := ElevationProfile.new(track, metric, false)
	profile.position = Vector2(12, 36) * _scale
	profile.size = Vector2(146, 34) * _scale
	profile.fill = Color(HexTheme.TEAL, 0.9) if is_light else Color(HexTheme.LIGHT_GRAY, 0.35)
	profile.line = _accent
	add_child(profile)
	_add_row(0, HudIcon.Kind.DISTANCE, "distance", Units.distance_text(track.length, metric))
	_add_row(1, HudIcon.Kind.GRADE, "climb", Units.elevation_text(track.total_climb(), metric))
	_add_row(2, HudIcon.Kind.CUP, "best", Units.lap_time(RideStorage.best_time(rides)), true)
	_add_row(3, HudIcon.Kind.LAP, "rides", str(rides.size()))


func _add_row(row: int, kind: HudIcon.Kind, title: String, value: String, is_record := false) -> void:
	var top := 74.0 + row * 22.5
	var icon := HudIcon.new(kind, _accent, 0.0)
	icon.position = Vector2(12, top + 5) * _scale
	icon.size = Vector2(18, 18)
	add_child(icon)
	_add_label(title, 13, Color(_text, 0.8), Rect2(37, top + 1, 60, 20))
	var color := HexTheme.YELLOW if is_record and not _is_light else _text
	_add_label(value, 15, color, Rect2(80, top, 78, 20)).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _add_label(text_shown: String, font_size: int, color: Color, place: Rect2) -> Label:
	var label := HexTheme.make_label(text_shown, int(font_size * _scale), color)
	label.position = place.position * _scale
	label.size = place.size * _scale
	label.clip_text = true  # or a long name would make the label wider
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(label)
	return label
