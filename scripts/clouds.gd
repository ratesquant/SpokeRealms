class_name Clouds
extends MeshInstance3D
## Drifting clouds on a dome around the camera (clouds.gdshader), or a photographed sky
## (photo_sky.gdshader), whose sun stands where the light comes from, by day or in the evening.

const SHADER := preload("res://shaders/clouds.gdshader")
const PHOTO_SHADER := preload("res://shaders/photo_sky.gdshader")
## By TrackData.sky: the picture, and the color of the haze at the horizon.
const PHOTOS: Dictionary[String, Array] = {
	"tropical": ["res://textures/sky/tropical.jpg", Color(0.74, 0.88, 0.92)],
	"summer": ["res://textures/sky/summer.jpg", Color(0.78, 0.87, 0.92)],
	"autumn": ["res://textures/sky/autumn.jpg", Color(0.82, 0.87, 0.90)],
	"evening": ["res://textures/sky/evening.jpg", Daylight.EVENING["horizon"]],
}
const NOISE := preload("res://textures/sky/cloud_noise.png")

## Noise images passed per TIME period, about 11 m/s for the low clouds.
const LOW_DRIFT := Vector2i(8, 3)
const HIGH_DRIFT := Vector2i(3, 4)


## amount: share of the sky covered, 0 to 1. to_sun: direction towards the sun.
## photo: one of PHOTOS, instead of clouds.
func setup(amount: float, to_sun: Vector3, photo := "") -> void:
	visible = amount > 0.0 or photo in PHOTOS
	var dome := SphereMesh.new()
	dome.radius = 1.0
	dome.height = 1.0
	dome.is_hemisphere = true
	mesh = dome
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader moves the dome to the camera, so never hide it for being off screen.
	custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4)
	var material := ShaderMaterial.new()
	material.shader = PHOTO_SHADER if photo in PHOTOS else SHADER
	material.render_priority = -2  # behind the rainbow and everything else that is transparent
	material_override = material
	if photo in PHOTOS:
		material.set_shader_parameter("photo", load(PHOTOS[photo][0]))
		material.set_shader_parameter("haze_color", PHOTOS[photo][1])
		return
	var parameters: Dictionary[String, Variant] = {
		"noise_map": NOISE,
		"amount": amount,
		"to_sun": to_sun,
		"time_period": ProjectSettings.get_setting("rendering/limits/time/time_rollover_secs"),
		"low_drift": Vector2(LOW_DRIFT),
		"high_drift": Vector2(HIGH_DRIFT),
	}
	for key in parameters:
		material.set_shader_parameter(key, parameters[key])


func set_evening() -> void:
	for part: Array in [["haze_color", "horizon"], ["lit", "cloud_lit"], ["shaded", "cloud_shaded"]]:
		material_override.set_shader_parameter(part[0], Daylight.EVENING[part[1]])


## 0 = hidden by fog
func set_visibility(share: float) -> void:
	material_override.set_shader_parameter("visibility", share)
