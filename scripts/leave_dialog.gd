class_name LeaveDialog
extends CanvasLayer
## Esc during a ride pauses it and asks whether to leave. Esc again resumes.

signal leave_confirmed

var _keep_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # must work while the ride is paused
	layer = 3  # above "Loading"
	hide()
	var root := Control.new()
	root.theme = HexTheme.create()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.5)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", HexTheme.card(HexTheme.TEAL, 56.0, 32.0))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)
	for label: Label in [HexTheme.make_label("Leave the ride?", 30),
			HexTheme.make_label("The ride is paused. It will be saved if you leave.", 16)]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	_keep_button = HexTheme.make_button("Keep riding", &"", _set_open.bind(false))
	row.add_child(_keep_button)
	row.add_child(HexTheme.make_button("Leave ride", HexTheme.SECONDARY, _leave))


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_set_open(not visible)
		get_viewport().set_input_as_handled()


func _set_open(open: bool) -> void:
	visible = open
	get_tree().paused = open
	if open:
		_keep_button.grab_focus()


func _leave() -> void:
	_set_open(false)
	leave_confirmed.emit()
