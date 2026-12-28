class_name HexTheme
extends RefCounted
## Colors and the shared look of all screens. Track tiles and the ride HUD are hexagons;
## buttons and menu panels are rectangles with rounded corners and a shadow.

const TEAL := Color("0f8b8d")
const DARK_TEAL := Color("0a5c5e")  # panels on teal, so light text is easy to read
const YELLOW := Color("f2c14e")
const ORANGE := Color("f07d2e")
const RED := Color("f2545b")        # heart rate
const LIGHT_GRAY := Color("e6e8ea")
const DARK_GRAY := Color("2b2f33")

# Button looks. The default Button is the orange primary button.
const SECONDARY := &"SecondaryButton"
const CHOICE := &"ChoiceButton"      # tabs and options: orange when selected
const TILE := &"TileButton"         # hexagon


static func create() -> Theme:
	var theme := Theme.new()
	theme.set_color("font_color", "Label", LIGHT_GRAY)
	_add_button(theme, &"Button", ORANGE, ORANGE, DARK_GRAY, DARK_GRAY)
	_add_button(theme, SECONDARY, DARK_TEAL, DARK_TEAL, LIGHT_GRAY, LIGHT_GRAY)
	_add_button(theme, CHOICE, DARK_TEAL, ORANGE, LIGHT_GRAY, DARK_GRAY)
	_add_button(theme, TILE, LIGHT_GRAY, LIGHT_GRAY, DARK_GRAY, DARK_GRAY)
	theme.set_stylebox("panel", "PanelContainer", card(DARK_TEAL, 24.0, 16.0))
	return theme


## Rounded rectangle for menu panels.
static func card(color: Color, side_margin: float, top_margin: float) -> RoundedStyleBox:
	var box := RoundedStyleBox.new(color)
	_set_margins(box, side_margin, top_margin)
	return box


## Hexagon for the ride HUD.
static func panel(color: Color, side_margin: float, top_margin: float) -> HexStyleBox:
	var box := HexStyleBox.new(color)
	_set_margins(box, side_margin, top_margin)
	return box


static func make_button(text: String, look: StringName, action: Callable) -> Button:
	var button: Button = TrackTile.new() if look == TILE else Button.new()
	button.text = text
	button.theme_type_variation = look
	button.pressed.connect(action)
	return button


static func make_label(text: String, font_size: int, color := LIGHT_GRAY) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


static func _add_button(theme: Theme, type: StringName, normal: Color, selected: Color,
		text: Color, selected_text: Color) -> void:
	if type != &"Button":
		theme.set_type_variation(type, &"Button")
	var pressed := selected if selected != normal else normal.darkened(0.12)
	var boxes: Dictionary[String, StyleBox] = {}
	if type == TILE:
		boxes = {
			"normal": HexStyleBox.new(normal),
			"hover": HexStyleBox.new(normal.lightened(0.12), ORANGE, 3.0),
			"pressed": HexStyleBox.new(pressed),
			"hover_pressed": HexStyleBox.new(selected, ORANGE, 3.0),
			"focus": HexStyleBox.new(Color.TRANSPARENT, ORANGE, 3.0),
		}
	else:
		boxes = {
			"normal": RoundedStyleBox.new(normal),
			"hover": RoundedStyleBox.new(normal.lightened(0.12), YELLOW, 3),
			"pressed": RoundedStyleBox.new(pressed),
			"hover_pressed": RoundedStyleBox.new(selected, YELLOW, 3),
			"focus": RoundedStyleBox.new(Color.TRANSPARENT, YELLOW, 3),
		}
	for state in boxes:
		_set_margins(boxes[state], 24.0, 9.0)
		theme.set_stylebox(state, type, boxes[state])
	for state: String in ["font_color", "font_hover_color", "font_focus_color"]:
		theme.set_color(state, type, text)
	for state: String in ["font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(state, type, selected_text)
	theme.set_font_size("font_size", type, 18)


static func _set_margins(box: StyleBox, side: float, top: float) -> void:
	box.content_margin_left = side
	box.content_margin_right = side
	box.content_margin_top = top
	box.content_margin_bottom = top
