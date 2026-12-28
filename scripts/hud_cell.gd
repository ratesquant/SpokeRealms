class_name HudCell
extends PanelContainer
## Regular hexagon on the ride HUD: a bold number with its unit below or beside it,
## and sometimes an icon at the top.

## All digits have the same width, so changing numbers do not jitter.
const FONT := preload("res://fonts/DejaVuSans-Bold.ttf")
const SIZE := Vector2(116, 100.5)  # flat-topped regular hexagon
const FILL := Color(HexTheme.DARK_GRAY, 0.65)
const NUMBER_SIZE := 28
const UNIT_SIZE := 11
const UNIT_GAP := 3                # px between a number and the unit beside it
const ICON_TOP := 9.0              # px from the top of the hexagon

var _number: Label


func _init(unit: String, color := HexTheme.LIGHT_GRAY, number_size := NUMBER_SIZE,
		unit_beside := false) -> void:
	size = SIZE
	add_theme_stylebox_override("panel", HexTheme.panel(FILL, 0.0, 0.0))
	_number = HexTheme.make_label("--", number_size, color)
	add_child(number_with_unit(_number, unit, -2, unit_beside))


func set_number(text: String) -> void:
	_number.text = text


## Returns the cell, so it can be made in one line.
func with_icon(kind: HudIcon.Kind, color := HexTheme.LIGHT_GRAY) -> HudCell:
	add_child(HudIcon.new(kind, color, ICON_TOP))
	return self


## Puts the unit below the number, or beside it on the same baseline.
static func number_with_unit(number: Label, unit: String, separation: int, beside: bool) -> BoxContainer:
	var box := BoxContainer.new()
	box.vertical = not beside
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", UNIT_GAP if beside else separation)
	var unit_label := HexTheme.make_label(unit, UNIT_SIZE)
	for label: Label in [number, unit_label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", FONT)
	box.add_child(number)
	if beside:
		var number_size := number.get_theme_font_size("font_size")
		var lift := MarginContainer.new()
		lift.size_flags_vertical = SIZE_SHRINK_CENTER
		# Both are centered, so this moves the small text down to the baseline of the number.
		var number_base := (FONT.get_ascent(number_size) - FONT.get_descent(number_size)) / 2.0
		var unit_base := (FONT.get_ascent(UNIT_SIZE) - FONT.get_descent(UNIT_SIZE)) / 2.0
		lift.add_theme_constant_override("margin_top", roundi(2.0 * (number_base - unit_base)))
		lift.add_child(unit_label)
		box.add_child(lift)
	else:
		box.add_child(unit_label)
	return box
