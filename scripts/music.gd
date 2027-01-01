class_name Music
extends Node
## Music: calm in the menus, energetic while riding. Every change is a slow fade.
## A piece without its file is left out, so the game also works without the music.

signal key_pressed            # M, on every screen and while paused

const FOLDER := "res://sounds/music/"
const MENU: Array[String] = ["sunset_plains"]
## What plays while riding, by the `music` of the track. The files are played in this
## order, then again from the start. Both parts of Pure Raceway are made to follow each
## other without a gap.
const RIDING: Dictionary[String, Array] = {
	"pure_raceway": ["pure_raceway_bpm160", "pure_raceway_bpm160", "pure_raceway_climax_bpm175"],
	"midnight_cruiser": ["midnight_cruiser"],
}
const TYPES: Array[String] = [".ogg", ".mp3", ".wav"]

const MENU_DB := -7.0       # Sunset Plains is recorded more quietly than the others
const RIDING_DB := -13.0     # quieter than the bike
const FADE := 1.2            # s
const PAUSE_FADE := 0.4      # s
const LONGEST_FRAME := 0.05  # s, loading a track must not skip the fade

var playing := ""            # name of the menu or riding music, empty for none

var _player := AudioStreamPlayer.new()
var _volume := 0.0
var _loudness_db := 0.0
var _next := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # to fade out when the ride is paused
	_player.bus = GameSound.MUSIC
	add_child(_player)


func _unhandled_key_input(event: InputEvent) -> void:
	# The printed letter, or its place on keyboards with other letters. Command+M hides a window on a Mac.
	var key := event as InputEventKey
	if key.pressed and not key.echo and KEY_M in [key.keycode, key.physical_keycode] \
			and not (key.ctrl_pressed or key.alt_pressed or key.meta_pressed):
		key_pressed.emit()
		get_viewport().set_input_as_handled()


func play_menu() -> void:
	_next = "menu"


## `music` is one of RIDING.
func play_riding(music: String) -> void:
	_next = music


func stop() -> void:
	_next = ""


func _process(delta: float) -> void:
	delta = minf(delta, LONGEST_FRAME)
	var is_paused := get_tree().paused
	var wanted := 1.0 if playing == _next and playing != "" and not is_paused else 0.0
	_volume = move_toward(_volume, wanted, delta / (PAUSE_FADE if is_paused else FADE))
	if _volume == 0.0 and playing != _next:
		_change()
	_player.volume_db = linear_to_db(maxf(_volume, 0.0001)) + _loudness_db
	_player.stream_paused = is_paused and _volume == 0.0


func _change() -> void:
	_player.stop()
	playing = _next
	if playing == "":
		return
	_loudness_db = MENU_DB if playing == "menu" else RIDING_DB
	_player.stream = playlist(MENU if playing == "menu" else RIDING[playing])
	if _player.stream != null:
		_player.play()


## The pieces after each other, without end. Null if no file was found.
static func playlist(names: Array) -> AudioStreamPlaylist:
	var pieces: Array[AudioStream] = []
	for piece: String in names:
		for type in TYPES:
			if ResourceLoader.exists(FOLDER + piece + type):
				pieces.append(load(FOLDER + piece + type))
				break
	if pieces.is_empty():
		return null
	var list := AudioStreamPlaylist.new()
	list.fade_time = 0.0
	list.loop = true
	list.stream_count = pieces.size()
	for i in pieces.size():
		list.set_list_stream(i, pieces[i])
	return list
