class_name Hills
extends RefCounted
## Gentle hills around the track, from Perlin noise. They only shape the ground beside
## the road: the road itself, and the strip next to it, never change.

const FROM_ROAD := 9.0       # m from the road's centre line where hills begin
const FULL_FROM := 58.0      # m, where they reach their full height
const WIDTH := 170.0         # m, size of the largest hills
const FAR_GROWTH := 1.3      # hills on the horizon are this much higher again
const OUTER_END := Vector2(900.0, 2600.0)  # m, where they fade into flat land

var _height := 0.0
var _noise := FastNoiseLite.new()


func _init(track: TrackData) -> void:
	_height = track.hill_height
	_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	_noise.seed = hash(track.id + " hills") & 0xffff
	_noise.frequency = 1.0 / WIDTH
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 3
	_noise.fractal_gain = 0.35


## Metres to add to the ground at a place in the world, `offset` m beside the road.
func height(at: Vector2, offset: float) -> float:
	var away := absf(offset)
	if away <= FROM_ROAD:
		return 0.0
	var shape := clampf(0.42 + 1.1 * _noise.get_noise_2dv(at), 0.0, 1.0)
	return _height * shape * smoothstep(FROM_ROAD, FULL_FROM, away) \
			* (1.0 + FAR_GROWTH * smoothstep(80.0, 500.0, away)) \
			* (1.0 - smoothstep(OUTER_END.x, OUTER_END.y, away))
