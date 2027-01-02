class_name SettingsScreen
extends MarginContainer
## Player options. Each change is saved right away.

signal back_pressed

const WIDE := 240.0          # px, buttons where two options share a row
const NARROW := 156.0        # px, where three do
const SAMPLE_LENGTH := 0.8   # s of freewheel sound after choosing a volume

var _settings: GameSettings
var _detail_level: int       # of the next ride, if it is chosen automatically
var _sensors: BleSensors
var _music_buttons: ButtonGroup
var _sample: AudioStreamPlayer
var _sample_end: Timer


func _init(settings: GameSettings, sensors: BleSensors, detail_level := 0) -> void:
	_detail_level = detail_level
	_settings = settings
	_sensors = sensors


func _ready() -> void:
	var screen := VBoxContainer.new()
	screen.add_theme_constant_override("separation", 14)
	add_child(screen)

	var header := HBoxContainer.new()
	screen.add_child(header)
	var back := HexTheme.make_button("Back", HexTheme.SECONDARY, back_pressed.emit)
	header.add_child(back)
	var title := HexTheme.make_label("Settings", 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var balance := Control.new()  # same width as Back, so the title is centered
	balance.custom_minimum_size.x = back.get_combined_minimum_size().x
	header.add_child(balance)

	var scroll := ScrollContainer.new()  # the list of found sensors can be long
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	screen.add_child(scroll)
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 14)
	scroll.add_child(page)
	var display := HBoxContainer.new()
	page.add_child(display)

	_add_option(display, "Units", "Everywhere in the game.",
			["Miles, mph", "Km, km/h"], int(_settings.metric),
			func(choice: int) -> void: _settings.metric = choice == 1, NARROW)
	_add_option(display, "Average power", "Zero power is coasting or stopped.",
			["With zeros", "No zeros"], int(_settings.exclude_zero_power),
			func(choice: int) -> void: _settings.exclude_zero_power = choice == 1, NARROW)
	_add_option(display, "Ghost rider", "Repeats your best lap next to you.",
			GameSettings.GHOST_CHOICES, _settings.ghost,
			func(choice: int) -> void: _settings.ghost = choice)
	var cards := HBoxContainer.new()
	page.add_child(cards)
	_add_option(cards, "Track cards", "Small ones show more of the realm.",
			["Small", "Large"], int(_settings.large_cards),
			func(choice: int) -> void: _settings.large_cards = choice == 1, NARROW)
	_add_option(cards, "Card color", "On the first screen.",
			["Dark teal", "Light gray"], int(_settings.light_cards),
			func(choice: int) -> void: _settings.light_cards = choice == 1, NARROW)
	_add_option(cards, "Power display", "On the screen during a ride.",
			["With chart", "Number only"], int(not _settings.power_chart),
			func(choice: int) -> void: _settings.power_chart = choice == 0, NARROW)
	var pickers := HBoxContainer.new()
	page.add_child(pickers)
	for picker: SensorPicker in [
			SensorPicker.new(_sensors, BleSensors.POWER, "Power meter",
					"Turn the pedals first, it sleeps when it is not used."),
			SensorPicker.new(_sensors, BleSensors.HEART, "Heart rate strap",
					"Put on the strap first, it sleeps when it is not used.")]:
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picker.size_flags_stretch_ratio = 1.0
		picker.custom_minimum_size.x = 420  # the same width for both
		pickers.add_child(picker)
	var sounds := HBoxContainer.new()
	page.add_child(sounds)
	_add_option(sounds, "Sound effects", "Choose one to hear it.",
			GameSound.CHOICES, _settings.effects_volume, _set_effects_volume)
	_music_buttons = _add_option(sounds, "Music", "Press M to turn it off or on.",
			GameSound.CHOICES, _settings.music_volume, _set_music_volume)
	_add_option(sounds, "Graphics", "Auto adapts after rides, now %d of %d." % [_detail_level, Detail.HIGHEST],
			GameSettings.DETAIL_CHOICES, _settings.detail,
			func(choice: int) -> void: _settings.detail = choice)

	_sample = AudioStreamPlayer.new()
	_sample.stream = load(BikeSound.FOLDER + "freewheel_4.wav")
	_sample.bus = GameSound.EFFECTS
	_sample.volume_db = linear_to_db(BikeSound.FREEWHEEL_VOLUME)
	add_child(_sample)
	_sample_end = Timer.new()
	_sample_end.one_shot = true
	_sample_end.wait_time = SAMPLE_LENGTH
	_sample_end.timeout.connect(_sample.stop)
	add_child(_sample_end)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		back_pressed.emit()


func _set_effects_volume(choice: int) -> void:
	_settings.effects_volume = choice
	GameSound.apply(_settings)
	_sample.play()
	_sample_end.start()


func _set_music_volume(choice: int) -> void:
	_settings.music_volume = choice
	GameSound.apply(_settings)


## After the key M.
func show_music_volume() -> void:
	for button: Button in _music_buttons.get_buttons():
		button.set_pressed_no_signal(button.text == GameSound.CHOICES[_settings.music_volume])


## A row of buttons. `apply` receives the number of the chosen one, from 0.
func _add_option(page: Control, title: String, hint: String, choices: Array[String],
		selected: int, apply: Callable, width := WIDE) -> ButtonGroup:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 4)
	page.add_child(column)
	for label: Label in [HexTheme.make_label(title, 24), HexTheme.make_label(hint, 16)]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12 if choices.size() < 4 else 8)
	column.add_child(row)
	var group := ButtonGroup.new()
	for i in choices.size():
		var button := HexTheme.make_button(choices[i], HexTheme.CHOICE if choices.size() < 4 else HexTheme.SMALL_CHOICE, _choose.bind(apply, i))
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size.x = [width, 100.0, 76.0][choices.size() - 2]
		button.set_pressed_no_signal(i == selected)
		row.add_child(button)
	return group


func _choose(apply: Callable, choice: int) -> void:
	apply.call(choice)
	_settings.save()
