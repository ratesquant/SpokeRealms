class_name StatCell
extends PanelContainer
## Small hexagon with a value and a caption below it.

var _value: Label


func _init(caption: String, value_color := HexTheme.LIGHT_GRAY, opacity := 1.0) -> void:
	custom_minimum_size = Vector2(150, 64)
	add_theme_stylebox_override("panel",
			HexTheme.panel(Color(HexTheme.DARK_TEAL, opacity), 14.0, 4.0))
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", -4)
	add_child(column)
	_value = HexTheme.make_label("--", 26, value_color)
	var caption_label := HexTheme.make_label(caption, 13)
	for label: Label in [_value, caption_label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)


func set_value(text: String) -> void:
	_value.text = text
