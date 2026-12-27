class_name HudCell
extends PanelContainer
## Regular hexagon on the ride HUD: a bold number with its unit below.

## All digits have the same width, so changing numbers do not jitter.
const FONT := preload("res://fonts/DejaVuSans-Bold.ttf")
const SIZE := Vector2(116, 100.5)  # flat-topped regular hexagon
const FILL := Color(HexTheme.DARK_GRAY, 0.65)
const NUMBER_SIZE := 28
const UNIT_SIZE := 11

var _number: Label


func _init(unit: String, color := HexTheme.LIGHT_GRAY, number_size := NUMBER_SIZE) -> void:
	size = SIZE
	add_theme_stylebox_override("panel", HexTheme.panel(FILL, 0.0, 0.0))
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", -2)
	add_child(column)
	_number = HexTheme.make_label("--", number_size, color)
	for label: Label in [_number, HexTheme.make_label(unit, UNIT_SIZE)]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", FONT)
		column.add_child(label)


func set_number(text: String) -> void:
	_number.text = text
