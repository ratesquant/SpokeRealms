class_name BikeSound
extends Node
## Sound of the bike itself: tires, wind in the ears and the freewheel while coasting.
## Fades out while the ride is paused.

const FOLDER := "res://sounds/bike/"
const FADE := 0.12           # s, for every change of volume
const SILENT := 0.001        # volume below which a sound is stopped

const TIRES_FULL := 14.0     # m/s at which the tires have full volume
const WIND_FULL := 20.0      # m/s at which the wind has full volume
const WIND_VOLUME := 0.7     # at full strength, so wind and tires together never distort
const FREEWHEEL_VOLUME := 0.35

const CLICKS_PER_M := 24.0 / (TAU * BikeModel.WHEEL_RADIUS)  # 24 clicks per wheel turn
const COAST_FROM := 0.3      # m/s, slower than this the wheel makes no clicks
## Each loop has twice as many clicks per second as the one before. Changing the pitch of
## one loop from walking speed to a fast descent would sound wrong.
const CLICK_LEVELS := 7
const SLOWEST_CLICKS := 3.5  # per second, in the first loop

var speed := 0.0             # m/s, set by the ride every frame
var coasting := false

var _players: Dictionary[String, AudioStreamPlayer] = {}
var _volumes: Dictionary[String, float] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # to fade out when the ride is paused
	var names: Array[String] = ["tires", "wind"]
	for level in CLICK_LEVELS:
		names.append("freewheel_%d" % level)
	for sound in names:
		var player := AudioStreamPlayer.new()
		player.stream = load(FOLDER + sound + ".wav")
		player.bus = GameSound.EFFECTS
		add_child(player)
		_players[sound] = player
		_volumes[sound] = 0.0


func _process(delta: float) -> void:
	var wanted: Dictionary[String, float] = {}
	if not get_tree().paused:
		wanted = volumes(speed, coasting)
	for sound in _players:
		var player := _players[sound]
		var volume := move_toward(_volumes[sound], wanted.get(sound, 0.0), delta / FADE)
		_volumes[sound] = volume
		if volume < SILENT:
			if player.playing:
				player.stop()
			continue
		player.volume_db = linear_to_db(volume)
		player.pitch_scale = pitch(sound, speed)
		if not player.playing:
			player.play()


## Volume (0 to 1) of each sound that should be heard. The tires grow with the speed.
static func volumes(at_speed: float, is_coasting: bool) -> Dictionary[String, float]:
	var result: Dictionary[String, float] = {
		"tires": minf(at_speed / TIRES_FULL, 1.0),
		# The force of the wind grows with the square of the speed.
		"wind": WIND_VOLUME * minf(at_speed * at_speed / (WIND_FULL * WIND_FULL), 1.0),
	}
	if is_coasting and at_speed > COAST_FROM:
		result["freewheel_%d" % click_level(at_speed)] = FREEWHEEL_VOLUME
	return result


## The loop with the click rate closest to the real one.
static func click_level(at_speed: float) -> int:
	var clicks := maxf(at_speed * CLICKS_PER_M, 0.01)
	return clampi(roundi(log(clicks / SLOWEST_CLICKS) / log(2.0)), 0, CLICK_LEVELS - 1)


static func pitch(sound: String, at_speed: float) -> float:
	match sound:
		"tires":
			return lerpf(0.75, 1.15, minf(at_speed / TIRES_FULL, 1.0))
		"wind":
			return lerpf(0.7, 1.3, minf(at_speed / WIND_FULL, 1.0))
	var level := sound.trim_prefix("freewheel_").to_int()
	return clampf(at_speed * CLICKS_PER_M / (SLOWEST_CLICKS * pow(2.0, level)), 0.5, 2.0)
