class_name GraphCell
extends PanelContainer
## HUD hexagon with a small graph above a number and its unit.

const AREA := Vector2(78, 36)  # px, graph size; fits between the slanted sides
const AREA_TOP := 19.0         # px from the top of the hexagon
const NUMBER_SIZE := 16

# With an icon at the top, the number is larger and has its unit beside it.
const ICON_TOP := 5.0          # px from the top of the hexagon
const ICON_AREA_TOP := 22.0
const ICON_NUMBER_SIZE := 22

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

	_number = HexTheme.make_label("--", ICON_NUMBER_SIZE if has_icon else NUMBER_SIZE)
	var box := HudCell.number_with_unit(_number, unit, -4, has_icon)
	box.position.y = top + AREA.y
	box.custom_minimum_size.x = HudCell.SIZE.x
	holder.add_child(box)


func set_number(text: String) -> void:
	_number.text = text


## Square-root scale: small values stay visible and `full` fills the height.
static func height_share(value: float, full: float) -> float:
	return sqrt(clampf(value / full, 0.0, 1.0))
