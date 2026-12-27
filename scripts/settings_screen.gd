class_name SettingsScreen
extends MarginContainer
## Player options. Each change is saved right away.

signal back_pressed

var _settings: GameSettings


func _init(settings: GameSettings) -> void:
	_settings = settings


func _ready() -> void:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 28)
	add_child(page)

	var header := HBoxContainer.new()
	page.add_child(header)
	var back := HexTheme.make_button("Back", HexTheme.SECONDARY, back_pressed.emit)
	header.add_child(back)
	var title := HexTheme.make_label("Settings", 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var balance := Control.new()  # same width as Back, so the title is centered
	balance.custom_minimum_size.x = back.get_combined_minimum_size().x
	header.add_child(balance)

	_add_option(page, "Units", "Used for display everywhere in the game.",
			["Miles, mph", "Kilometers, km/h"], _settings.metric,
			func(second: bool) -> void: _settings.metric = second)
	_add_option(page, "Average power", "Zero power is time spent coasting or stopped.",
			["Include zero power", "Leave out zero power"], _settings.exclude_zero_power,
			func(second: bool) -> void: _settings.exclude_zero_power = second)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		back_pressed.emit()


## A pair of buttons. `apply` receives true when the second one is chosen.
func _add_option(page: Control, title: String, hint: String, choices: Array[String],
		second_selected: bool, apply: Callable) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	page.add_child(column)
	for label: Label in [HexTheme.make_label(title, 24), HexTheme.make_label(hint, 16)]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	var group := ButtonGroup.new()
	for i in choices.size():
		var button := HexTheme.make_button(choices[i], HexTheme.CHOICE, _choose.bind(apply, i == 1))
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size.x = 260
		button.set_pressed_no_signal((i == 1) == second_selected)
		row.add_child(button)


func _choose(apply: Callable, second: bool) -> void:
	apply.call(second)
	_settings.save()
