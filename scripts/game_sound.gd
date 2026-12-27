class_name GameSound
extends RefCounted
## The audio buses, and the volume that the player chose.

const EFFECTS := &"Effects"
const MUSIC := &"Music"
const CHOICES: Array[String] = ["Off", "Low", "Normal", "Loud"]
const NORMAL := 2
const DECIBELS: Array[float] = [-80.0, -12.0, -5.0, 0.0]


static func apply(settings: GameSettings) -> void:
	_set_volume(EFFECTS, settings.effects_volume)
	_set_volume(MUSIC, settings.music_volume)


static func _set_volume(bus_name: StringName, choice: int) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	AudioServer.set_bus_volume_db(bus, DECIBELS[choice])
	AudioServer.set_bus_mute(bus, choice == 0)
