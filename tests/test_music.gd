extends SceneTree
## Headless test of the music: files, seams, and what plays on which screen.
## godot --headless --path <project> --script res://tests/test_music.gd
## Writes only to a temporary folder, never to real ride history.

const FOLDER := "user://test_music"
const FADED := 2.0 * Music.FADE + 0.6  # s, one piece out and the next one in

var _failures := 0
var _main: Control


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_pieces()
	_test_seam()
	await _test_screens()
	_clean_up()
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _test_pieces() -> void:
	print("Pieces")
	_check(AudioServer.get_bus_index(GameSound.MUSIC) > 0, "music has its own bus")
	for music: String in Music.RIDING:
		var list := Music.playlist(Music.RIDING[music])
		_check(list != null and list.stream_count == Music.RIDING[music].size() and list.loop,
				"%s is complete and repeats" % music)
	_check(Music.playlist(["no such file"]) == null, "a missing file is left out")
	for track in TrackLibrary.load_all(false):
		_check(track.music in Music.RIDING, "%s: %s" % [track.display_name, track.music])
	_check(Music.playlist(Music.MENU) != null, "menu music is there")


## Mixes the first two pieces and looks for a silence between them.
func _test_seam() -> void:
	print("Pure Raceway")
	var list := Music.playlist(Music.RIDING["pure_raceway"])
	var seam := list.get_list_stream(0).get_length()
	var rate := AudioServer.get_mix_rate()
	var playback := list.instantiate_playback()
	playback.start(0.0)
	playback.mix_audio(1.0, int((seam - 0.5) * rate))
	var quietest := INF
	for k in 50:  # one second in steps of 20 ms
		var sum := 0.0
		for frame in playback.mix_audio(1.0, int(0.02 * rate)):
			sum += frame.length_squared()
		quietest = minf(quietest, sqrt(sum / (0.02 * rate)))
	_check(quietest > 0.02, "no gap where it starts again (quietest 20 ms: %.3f)" % quietest)


func _test_screens() -> void:
	print("Screens")
	_clean_up()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.debug_mode = true  # power from the keyboard
	_main.storage = RideStorage.new(FOLDER)
	_main.settings = GameSettings.new(FOLDER.path_join("settings.json"))
	_main.sensors.path = FOLDER.path_join("sensors.json")
	root.add_child(_main)
	var music: Music = _main._music
	await create_timer(FADED).timeout
	_check(music.playing == "menu" and music._player.playing and music._volume == 1.0, "calm music in the menus")
	_main.start_ride(load("res://tracks/flat_mile.tres"))
	while not _main._screen is Node3D or not _main._screen.is_inside_tree() or _main._cover != null:
		await process_frame
	await create_timer(FADED).timeout
	var ride: Node = _main._screen
	_check(music.playing == "" and not music._player.playing, "silent before the first pedal stroke")
	ride._power._power = 200.0
	await create_timer(FADED).timeout
	_check(ride.stats.started and music.playing == "pure_raceway" and music._player.playing
			and music._volume == 1.0, "riding music starts with the clock")
	paused = true
	await create_timer(1.0).timeout
	_check(music._player.stream_paused, "silent while paused")
	paused = false
	await create_timer(1.6).timeout
	_check(music._volume == 1.0 and not music._player.stream_paused, "goes on after the pause")
	await _test_key()
	ride.end_ride()
	await create_timer(FADED).timeout
	_check(music.playing == "menu", "calm music again after the ride")
	_main.free()
	await create_timer(0.2).timeout  # lets the audio thread let go of the sounds


## M: off and back to the volume from before, also while paused and after a restart.
func _test_key() -> void:
	var bus := AudioServer.get_bus_index(GameSound.MUSIC)
	_main.settings.music_volume = 3
	await _press(KEY_M)
	_check(AudioServer.is_bus_mute(bus) and _main.settings.music_volume == 0, "M turns the music off")
	var saved := GameSettings.new(FOLDER.path_join("settings.json"))
	_check(saved.music_volume == 0 and saved.music_before_off == 3, "and that is saved")
	paused = true
	await _press(KEY_M)
	_check(not AudioServer.is_bus_mute(bus) and _main.settings.music_volume == 3, "M turns it on as loud as before, also while paused")
	paused = false
	await _press(KEY_M, true)
	_check(_main.settings.music_volume == 3, "Command+M does nothing")
	var screen := SettingsScreen.new(_main.settings, _main.sensors)
	_main.add_child(screen)
	_main.settings.switch_music()
	screen.show_music_volume()
	_check(screen._music_buttons.get_pressed_button().text == "Off", "the settings screen shows it")
	_main.settings.switch_music()
	screen.show_music_volume()
	_check(screen._music_buttons.get_pressed_button().text == "Loud", "also when it is on again")
	screen.free()


func _press(key: Key, command := false) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = is_down
		event.meta_pressed = command
		root.push_input(event)
	await process_frame


func _clean_up() -> void:
	if not DirAccess.dir_exists_absolute(FOLDER):
		return
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)
