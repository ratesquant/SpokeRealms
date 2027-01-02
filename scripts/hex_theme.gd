class_name HexTheme
extends RefCounted
## Colors and the shared look of all screens. The ride HUD is made of hexagons;
## buttons, track cards and menu panels are rectangles with rounded corners and a shadow.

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
const SMALL_CHOICE := &"SmallChoiceButton"  # where many options share a row
const CARD := &"CardButton"          # track cards, slightly see-through
const LIGHT_CARD := &"LightCardButton"


static func create() -> Theme:
	var theme := Theme.new()
	theme.set_color("font_color", "Label", LIGHT_GRAY)
	_add_button(theme, &"Button", ORANGE, ORANGE, DARK_GRAY, DARK_GRAY)
	_add_button(theme, SECONDARY, DARK_TEAL, DARK_TEAL, LIGHT_GRAY, LIGHT_GRAY)
	_add_button(theme, CHOICE, DARK_TEAL, ORANGE, LIGHT_GRAY, DARK_GRAY)
	_add_button(theme, SMALL_CHOICE, DARK_TEAL, ORANGE, LIGHT_GRAY, DARK_GRAY, 8.0)
	_add_card(theme, CARD, Color(DARK_TEAL, 0.8))
	_add_card(theme, LIGHT_CARD, Color(LIGHT_GRAY, 0.82))
	theme.set_stylebox("panel", "PanelContainer", card(DARK_TEAL, 24.0, 16.0))
	_add_table(theme)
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
	var button := Button.new()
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
		text: Color, selected_text: Color, side_margin := 24.0) -> void:
	if type != &"Button":
		theme.set_type_variation(type, &"Button")
	var pressed := selected if selected != normal else normal.darkened(0.12)
	var boxes: Dictionary[String, StyleBox] = {
		"normal": RoundedStyleBox.new(normal),
		"hover": RoundedStyleBox.new(normal.lightened(0.12), YELLOW, 3),
		"pressed": RoundedStyleBox.new(pressed),
		"hover_pressed": RoundedStyleBox.new(selected, YELLOW, 3),
		"focus": RoundedStyleBox.new(Color.TRANSPARENT, YELLOW, 3),
		"disabled": RoundedStyleBox.new(Color(DARK_TEAL, 0.6)),
	}
	for state in boxes:
		_set_margins(boxes[state], side_margin, 9.0)
		theme.set_stylebox(state, type, boxes[state])
	for state: String in ["font_color", "font_hover_color", "font_focus_color"]:
		theme.set_color(state, type, text)
	for state: String in ["font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(state, type, selected_text)
	theme.set_color("font_disabled_color", type, Color(LIGHT_GRAY, 0.45))
	theme.set_font_size("font_size", type, 18)


## Less see-through under the mouse, so the card comes forward.
static func _add_card(theme: Theme, type: StringName, fill: Color) -> void:
	theme.set_type_variation(type, &"Button")
	var solid := Color(fill, 0.93)
	theme.set_stylebox("normal", type, _card_box(fill))
	theme.set_stylebox("hover", type, _card_box(solid, ORANGE))
	theme.set_stylebox("pressed", type, _card_box(solid.darkened(0.12), ORANGE))
	theme.set_stylebox("hover_pressed", type, _card_box(solid.darkened(0.12), ORANGE))
	theme.set_stylebox("focus", type, RoundedStyleBox.new(Color.TRANSPARENT, ORANGE, 3))


## A RoundedStyleBox draws its fill twice, which would make it less see-through.
static func _card_box(fill: Color, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(RoundedStyleBox.CORNER)
	box.shadow_color = Color(0, 0, 0, 0.25)
	box.shadow_size = 5
	box.shadow_offset = Vector2(0, 3)
	if border.a > 0.0:
		box.border_color = border
		box.set_border_width_all(3)
	return box


## Tables with rows to choose from (Tree).
static func _add_table(theme: Theme) -> void:
	for state: String in ["panel", "focus", "title_button_normal", "title_button_hover", "title_button_pressed"]:
		theme.set_stylebox(state, "Tree", StyleBoxEmpty.new())
	for state: String in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
		theme.set_stylebox(state, "Tree", _row(ORANGE))
	for state: String in ["hovered", "hovered_dimmed"]:
		theme.set_stylebox(state, "Tree", _row(Color(LIGHT_GRAY, 0.12)))
	for state: String in ["cursor", "cursor_unfocused"]:
		theme.set_stylebox(state, "Tree", StyleBoxEmpty.new())
	theme.set_color("font_color", "Tree", LIGHT_GRAY)
	theme.set_color("font_hovered_color", "Tree", LIGHT_GRAY)
	theme.set_color("font_selected_color", "Tree", DARK_GRAY)
	theme.set_color("font_hovered_selected_color", "Tree", DARK_GRAY)
	theme.set_color("title_button_color", "Tree", YELLOW)
	theme.set_color("guide_color", "Tree", Color(LIGHT_GRAY, 0.1))
	theme.set_font_size("font_size", "Tree", 15)
	theme.set_font_size("title_button_font_size", "Tree", 15)
	theme.set_constant("v_separation", "Tree", 8)
	theme.set_constant("item_margin", "Tree", 0)  # no space for the arrows of a real tree


static func _row(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(4)
	return box


static func _set_margins(box: StyleBox, side: float, top: float) -> void:
	box.content_margin_left = side
	box.content_margin_right = side
	box.content_margin_top = top
	box.content_margin_bottom = top
