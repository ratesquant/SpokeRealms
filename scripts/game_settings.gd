class_name GameSettings
extends RefCounted
## Player options. They change only what is displayed and heard, never the calculations.

var metric := false              # km and km/h instead of miles and mph
var exclude_zero_power := false  # leave coasting out of the average power
var power_chart := true          # power on the HUD: number with a chart, or only a large number
var power_history_s := 600.0     # length of the power graph; no menu for it yet
var effects_volume := GameSound.NORMAL  # one of GameSound.CHOICES
var music_volume := GameSound.NORMAL:
	set(choice):
		music_volume = choice
		if choice > 0:
			music_before_off = choice
var music_before_off := GameSound.NORMAL  # what the key M goes back to
var large_cards := false         # track cards on the first screen: two rows of large ones
var light_cards := false         # light gray instead of teal
var next_tip := 0                # number of the tip on the next loading screen; not in the menu
var next_message := 0            # number of the chalk message of the next ride; not in the menu
var next_drawing := 0            # number of the next small chalk drawing; not in the menu

enum { GHOST_OFF, GHOST_ON, GHOST_WITH_WATTS }
const GHOST_CHOICES: Array[String] = ["Off", "On", "+ watts"]

var ghost := GHOST_OFF           # a gray rider that repeats the best lap

enum { DETAIL_AUTOMATIC, DETAIL_BASIC, DETAIL_BEST }
const DETAIL_CHOICES: Array[String] = ["Auto", "Basic", "Best"]

var detail := DETAIL_AUTOMATIC
## What DetailTuner knows, by graphics card and size of the picture; not in the menu.
var detail_known := {}

var _path: String


func _init(path: String = "user://settings.json") -> void:
	_path = path
	var saved := JsonFile.read(_path)
	metric = saved.get("metric", false) == true
	exclude_zero_power = saved.get("exclude_zero_power", false) == true
	power_chart = saved.get("power_chart", true) == true
	var window: Variant = saved.get("power_history_s")
	if window is float:  # all JSON numbers load as float
		power_history_s = clampf(window, 60.0, 7200.0)
	effects_volume = _volume(saved.get("effects_volume"))
	music_before_off = maxi(_volume(saved.get("music_before_off")), 1)
	music_volume = _volume(saved.get("music_volume"))
	large_cards = saved.get("large_cards", false) == true
	light_cards = saved.get("light_cards", false) == true
	var choice: Variant = saved.get("ghost")
	if choice is float:
		ghost = clampi(int(choice), GHOST_OFF, GHOST_WITH_WATTS)
	var wanted: Variant = saved.get("detail")
	if wanted is float:
		detail = clampi(int(wanted), DETAIL_AUTOMATIC, DETAIL_BEST)
	var known: Variant = saved.get("detail_known")
	if known is Dictionary:
		detail_known = known
	var tip: Variant = saved.get("next_tip")
	if tip is float:
		next_tip = maxi(int(tip), 0)
	var message: Variant = saved.get("next_message")
	if message is float:
		next_message = maxi(int(message), 0)
	var drawing: Variant = saved.get("next_drawing")
	if drawing is float:
		next_drawing = maxi(int(drawing), 0)


func detail_tuner(screen: String) -> DetailTuner:
	var known: Variant = detail_known.get(screen)
	return DetailTuner.new(known if known is Dictionary else {})


## The level of the next ride.
func detail_level(screen: String) -> int:
	return [detail_tuner(screen).level, 0, Detail.HIGHEST][detail]


func switch_music() -> void:
	music_volume = music_before_off if music_volume == 0 else 0


func save() -> void:
	var error := JsonFile.write(_path, {
		"metric": metric,
		"exclude_zero_power": exclude_zero_power,
		"power_chart": power_chart,
		"power_history_s": power_history_s,
		"effects_volume": effects_volume,
		"music_volume": music_volume,
		"music_before_off": music_before_off,
		"large_cards": large_cards,
		"light_cards": light_cards,
		"ghost": ghost,
		"detail": detail,
		"detail_known": detail_known,
		"next_tip": next_tip,
		"next_message": next_message,
		"next_drawing": next_drawing,
	})
	if error != OK:
		push_error("Could not save settings: %s" % error_string(error))


static func _volume(saved: Variant) -> int:
	return clampi(int(saved), 0, GameSound.CHOICES.size() - 1) if saved is float else GameSound.NORMAL
