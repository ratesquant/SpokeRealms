class_name GraphCell
extends PanelContainer
## HUD hexagon with a small graph above a number and its unit.

const AREA := Vector2(78, 36)  # px, graph size; fits between the slanted sides
const AREA_TOP := 19.0         # px from the top of the hexagon
const NUMBER_SIZE := 16

var _area := Control.new()     # graph parts go in here
var _number: Label


func _init(unit: String) -> void:
	size = HudCell.SIZE
	add_theme_stylebox_override("panel", HexTheme.panel(HudCell.FILL, 0.0, 0.0))
	var holder := Control.new()  # the panel stretches this to its full size
	add_child(holder)
	_area.position = Vector2((HudCell.SIZE.x - AREA.x) / 2.0, AREA_TOP)
	holder.add_child(_area)

	var column := VBoxContainer.new()
	column.position.y = AREA_TOP + AREA.y
	column.custom_minimum_size.x = HudCell.SIZE.x
	column.add_theme_constant_override("separation", -4)
	holder.add_child(column)
	_number = HexTheme.make_label("--", NUMBER_SIZE)
	for label: Label in [_number, HexTheme.make_label(unit, HudCell.UNIT_SIZE)]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", HudCell.FONT)
		column.add_child(label)


func set_number(text: String) -> void:
	_number.text = text


## Square-root scale: small values stay visible and `full` fills the height.
static func height_share(value: float, full: float) -> float:
	return sqrt(clampf(value / full, 0.0, 1.0))
