class_name Daylight
extends RefCounted
## Sun, sky and haze of a ride: a clear day, or an evening with a low sun.

const HAZE := 0.0005         # fog density everywhere, so far hills look far away
const BANK := 0.009          # extra density in the middle of a fog bank

const DAY_FOG := Color(0.75, 0.83, 0.87)
const EVENING: Dictionary[String, Color] = {
	"top": Color(0.20, 0.32, 0.52),
	"horizon": Color(0.93, 0.66, 0.47),
	"ground": Color(0.42, 0.36, 0.34),
	"ambient": Color(0.62, 0.62, 0.76),
	"sun": Color(1.0, 0.66, 0.38),
	"fog": Color(0.74, 0.61, 0.55),
	"cloud_lit": Color(1.0, 0.79, 0.62),
	"cloud_shaded": Color(0.50, 0.44, 0.54),
}
const DUSK_FOG := Color(0.33, 0.29, 0.37)
const DAY_SUN := Vector3(-50, 40, 0)      # degrees
const EVENING_SUN := Vector3(-13, 62, 0)

var fog_color := DAY_FOG

var _environment: Environment
var _sun: DirectionalLight3D
var _sun_energy := 1.0
var _ambient_energy := 1.0


func _init(track: TrackData, world: WorldEnvironment, sun: DirectionalLight3D) -> void:
	# A copy, because the original is shared by every ride.
	_environment = world.environment.duplicate(true)
	world.environment = _environment
	_sun = sun
	fog_color = fog_of(track)
	_sun_energy = sun.light_energy
	sun.rotation_degrees = EVENING_SUN if track.evening else DAY_SUN
	if track.evening:
		var sky: ProceduralSkyMaterial = _environment.sky.sky_material
		sky.sky_top_color = EVENING["top"]
		sky.sky_horizon_color = EVENING["horizon"]
		sky.ground_horizon_color = EVENING["horizon"]
		sky.ground_bottom_color = EVENING["ground"]
		_environment.ambient_light_color = EVENING["ambient"]
		_environment.ambient_light_energy = 0.8
		sun.light_color = EVENING["sun"]
	_ambient_energy = _environment.ambient_light_energy
	_environment.fog_enabled = true
	_environment.fog_light_color = fog_color
	_environment.fog_sky_affect = 0.0
	set_fog(0.0)


static func fog_of(track: TrackData) -> Color:
	return EVENING["fog"] if track.evening else DAY_FOG


## Direction towards the sun of a track.
static func to_sun(track: TrackData) -> Vector3:
	return Basis.from_euler((EVENING_SUN if track.evening else DAY_SUN) * PI / 180.0).z


## height: of the camera, above the sea. Under water there is less light the deeper it is. Materials
## of the sea have their own fog; this is for all others.
func set_sea(height: float) -> void:
	var dark := Sea.darkness(height)
	var is_under := height < 0.0
	_sun.light_energy = lerpf(_sun_energy, 0.45 * _sun_energy, dark)
	_environment.ambient_light_color = Color(0.8, 0.8, 0.82).lerp(Color(0.42, 0.70, 0.85), smoothstep(0.0, 6.0, -height))
	_environment.ambient_light_energy = lerpf(1.0, 0.7, dark)
	_environment.fog_light_color = Sea.water_color(height) if is_under else fog_color
	_environment.fog_density = Sea.THICKNESS if is_under else HAZE


## How dark it is during a firework show, 0 to 1 (see Fireworks).
func set_dusk(dusk: float) -> void:
	var dark := smoothstep(0.0, 1.0, dusk)
	_sun.light_energy = _sun_energy * lerpf(1.0, 0.4, dark)
	_environment.ambient_light_energy = _ambient_energy * lerpf(1.0, 0.6, dark)
	_environment.fog_light_color = fog_color.lerp(DUSK_FOG, dark)


## thickness: 0 outside a fog bank to 1 in the middle of one.
func set_fog(thickness: float) -> void:
	_environment.fog_density = HAZE + BANK * thickness
	_environment.fog_sky_affect = 0.75 * thickness
