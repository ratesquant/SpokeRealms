class_name GraphCell
extends PanelContainer
## HUD hexagon with a small graph above a number. An icon at the top, or a unit below the
## number, tells what it is.

const AREA := Vector2(78, 36)  # px, graph size; fits between the slanted sides
const AREA_TOP := 19.0         # px from the top of the hexagon
const NUMBER_SIZE := 16

# With an icon there is no unit, so the number is larger.
const ICON_TOP := 5.0          # px from the top of the hexagon
const ICON_AREA_TOP := 22.0
const ICON_NUMBER_SIZE := 26

var _area := Control.new()     # graph parts go in here
var _number: Label


func _init(unit: String, icon: HudIcon = null) -> void:
	size = HudCell.SIZE
	add_theme_stylebox_override("panel", HexTheme.panel(HudCell.FILL, 0.0, 0.0))
	var holder := Control.new()  # the panel stretches this to its full size
	add_child(holder)
	var has_icon := icon != null
	if has_icon:
		add_child(icon)
	var top := ICON_AREA_TOP if has_icon else AREA_TOP
	_area.position = Vector2((HudCell.SIZE.x - AREA.x) / 2.0, top)
	holder.add_child(_area)

	_number = HudCell.make_label("--", ICON_NUMBER_SIZE if has_icon else NUMBER_SIZE)
	var column := VBoxContainer.new()
	column.position.y = top + AREA.y
	column.custom_minimum_size.x = HudCell.SIZE.x
	column.add_theme_constant_override("separation", -4)
	holder.add_child(column)
	column.add_child(_number)
	if not unit.is_empty():
		column.add_child(HudCell.make_label(unit, HudCell.UNIT_SIZE))


func set_number(text: String) -> void:
	_number.text = text


## Square-root scale: small values stay visible and `full` fills the height.
static func height_share(value: float, full: float) -> float:
	return sqrt(clampf(value / full, 0.0, 1.0))
