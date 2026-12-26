extends CanvasLayer
## Basic ride HUD. Restyled with the hexagon theme in a later step.

signal end_ride_pressed

const MPS_TO_MPH := 3600.0 / 1609.344
const METERS_PER_MILE := 1609.344
const TEAL := Color("0f8b8d")
const LIGHT_GRAY := Color("e6e8ea")

var _values: Dictionary[String, Label] = {}


func _ready() -> void:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(TEAL, 0.85)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	for caption: String in ["Power (W)", "Speed (mph)", "Grade (%)", "Distance (mi)", "Lap"]:
		row.add_child(_make_column(caption))

	var button := Button.new()
	button.text = "End ride (Esc)"
	button.focus_mode = Control.FOCUS_NONE  # so Space brakes instead of clicking it
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	button.pressed.connect(end_ride_pressed.emit)
	add_child(button)


func show_ride(power: float, speed: float, sin_slope: float, distance: float, lap: int) -> void:
	_values["Power (W)"].text = "%.0f" % power
	_values["Speed (mph)"].text = "%.1f" % (speed * MPS_TO_MPH)
	_values["Grade (%)"].text = "%+.1f" % (sin_slope * 100.0)
	_values["Distance (mi)"].text = "%.2f" % (distance / METERS_PER_MILE)
	_values["Lap"].text = str(lap)


func _make_column(caption: String) -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 110
	for font_size: int in [32, 14]:
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", font_size)
		label.add_theme_color_override("font_color", LIGHT_GRAY)
		column.add_child(label)
	_values[caption] = column.get_child(0)
	(column.get_child(1) as Label).text = caption
	return column
