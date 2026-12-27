class_name GameSound
extends RefCounted
## The audio buses, and the volume that the player chose.

const EFFECTS := &"Effects"
const CHOICES: Array[String] = ["Off", "Low", "Normal", "Loud"]
const NORMAL := 2
const DECIBELS: Array[float] = [-80.0, -12.0, -5.0, 0.0]


static func apply(settings: GameSettings) -> void:
	var bus := AudioServer.get_bus_index(EFFECTS)
	AudioServer.set_bus_volume_db(bus, DECIBELS[settings.effects_volume])
	AudioServer.set_bus_mute(bus, settings.effects_volume == 0)
