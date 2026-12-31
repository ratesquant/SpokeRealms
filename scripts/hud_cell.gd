class_name HudCell
extends PanelContainer
## Regular hexagon on the ride HUD: a bold number in the middle, its unit below, and
## sometimes an icon at the top.

## All digits have the same width, so changing numbers do not jitter.
const FONT := preload("res://fonts/DejaVuSans-Bold.ttf")
const SIZE := Vector2(116, 100.5)  # flat-topped regular hexagon
const FILL := Color(HexTheme.DARK_GRAY, 0.65)
const NUMBER_SIZE := 28
const UNIT_SIZE := 11
const ICON_TOP := 13.0             # px from the top of the hexagon

var _number: Label
var _unit: Label


func _init(unit: String, color := HexTheme.LIGHT_GRAY, number_size := NUMBER_SIZE) -> void:
	size = SIZE
	add_theme_stylebox_override("panel", HexTheme.panel(FILL, 0.0, 0.0))
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", -2)
	add_child(column)
	# As high as the unit, so the number is exactly in the middle.
	var balance := Control.new()
	balance.custom_minimum_size.y = FONT.get_height(UNIT_SIZE)
	column.add_child(balance)
	_number = make_label("--", number_size, color)
	column.add_child(_number)
	_unit = make_label(unit, UNIT_SIZE)
	column.add_child(_unit)


func set_number(text: String) -> void:
	_number.text = text


func set_unit(text: String) -> void:
	_unit.text = text


func set_color(color: Color) -> void:
	_number.add_theme_color_override("font_color", color)


## Returns the cell, so it can be made in one line.
func with_icon(kind: HudIcon.Kind, color := HexTheme.LIGHT_GRAY) -> HudCell:
	add_child(HudIcon.new(kind, color, ICON_TOP))
	return self


static func make_label(text: String, font_size: int, color := HexTheme.LIGHT_GRAY) -> Label:
	var label := HexTheme.make_label(text, font_size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT)
	return label
