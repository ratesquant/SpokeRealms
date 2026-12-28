class_name RoundedStyleBox
extends StyleBox
## Rectangle with rounded corners and a soft shadow, for buttons and menu panels.
## Two boxes on top of each other: a StyleBoxFlat with a shadow shows thin gaps in its fill
## at some window sizes, and the second one covers them.

const CORNER := 8                   # px
const SHADOW := Color(0, 0, 0, 0.3)

var _face := StyleBoxFlat.new()
var _below: StyleBoxFlat            # null without a fill


## A transparent fill leaves only the border, to draw over a button.
func _init(fill: Color, border := Color.TRANSPARENT, border_width := 0) -> void:
	_face.bg_color = fill
	_face.draw_center = fill.a > 0.0
	_face.border_color = border
	_face.set_border_width_all(border_width)
	_face.set_corner_radius_all(CORNER)
	if _face.draw_center:
		_below = _face.duplicate()
		_below.shadow_color = SHADOW
		_below.shadow_size = 5
		_below.shadow_offset = Vector2(0, 3)


func _draw(canvas_item: RID, rect: Rect2) -> void:
	if _below != null:
		_below.draw(canvas_item, rect)
	_face.draw(canvas_item, rect)
