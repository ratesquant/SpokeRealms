extends SceneTree
## Makes the photographed skies in textures/sky/ from panoramas of Poly Haven (see
## textures/sky/SOURCE.txt): the upper half, turned until the sun stands where the light of the game
## comes from, and with the bright range of a photograph made fit for a screen.
## Only needed when changing the look; the game just loads the image.
## godot --headless --path <project> --script res://tools/make_photo_sky.gd -- <folder with the .hdr files> [names]

const OUTPUT := "res://textures/sky/%s.jpg"
## color: more than 1 = deeper colors. tropical: 1 = from violet to the blue of the tropics, 0 = as it is.
const SKIES: Dictionary[String, Dictionary] = {
	"tropical": {"file": "kloofendal_48d_partly_cloudy_puresky", "exposure": 1.3, "color": 1.12, "tropical": 1.0, "sun": Daylight.DAY_SUN},
	"summer": {"file": "sunflowers_puresky", "exposure": 1.75, "color": 1.55, "tropical": 0.0, "sun": Daylight.DAY_SUN},
	"autumn": {"file": "kloofendal_38d_partly_cloudy_puresky", "exposure": 1.9, "color": 1.45, "tropical": 0.15, "sun": Daylight.DAY_SUN},
	"evening": {"file": "table_mountain_2_puresky", "exposure": 2.0, "color": 1.25, "tropical": 0.0, "sun": Daylight.EVENING_SUN},
}


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	var is_fine := true
	for name in SKIES:
		var file := "%s/%s_4k.hdr" % [arguments[0], SKIES[name]["file"]]
		if (arguments.size() == 1 and FileAccess.file_exists(file)) or name in arguments.slice(1):
			is_fine = _make(name, file) and is_fine
	quit(0 if is_fine else 1)


func _make(name: String, file: String) -> bool:
	var sky: Dictionary = SKIES[name]
	var exposure: float = sky["exposure"]
	var strength: float = sky["color"]
	var photo := Image.load_from_file(file)
	if photo == null:
		return false
	photo.convert(Image.FORMAT_RGBF)
	var width := photo.get_width()
	@warning_ignore("integer_division")
	var height := photo.get_height() / 2
	var values := photo.get_data().to_float32_array()
	var brightest := 0
	for i in range(1, width * height * 3, 3):
		if values[i] > values[brightest * 3 + 1]:
			@warning_ignore("integer_division")
			brightest = i / 3
	var sun := Vector2i(brightest % width, brightest / width)
	var light := Basis.from_euler((sky["sun"] as Vector3) * PI / 180.0).z
	var wanted := roundi(column(light) * width)
	print(name + ": sun %.1f degrees high in the photograph, %.1f in the game" % [90.0 * (1.0 - float(sun.y) / height), rad_to_deg(asin(light.y))])
	var bytes := PackedByteArray()
	bytes.resize(width * height * 3)
	for y in height:
		for x in width:
			var from := 3 * (y * width + posmod(x - wanted + sun.x, width))
			var color := Vector3(values[from], values[from + 1], values[from + 2]) * exposure
			var grey := color.dot(Vector3(0.21, 0.72, 0.07))
			color = (Vector3.ONE * grey).lerp(color, strength).max(Vector3.ZERO)
			var blue := clampf(1.0 - color.x / maxf(color.z, 1e-4), 0.0, 1.0) * float(sky["tropical"])
			color *= Vector3(1.0 - 0.25 * blue, 1.0 + 0.22 * blue, 1.0 + 0.10 * blue)
			# Bright parts get closer and closer to white.
			var low := Vector3(_curve(color.x), _curve(color.y), _curve(color.z))
			var to := 3 * (y * width + x)
			for k in 3:
				bytes[to + k] = clampi(roundi(255.0 * Color(low[k], 0, 0).linear_to_srgb().r), 0, 255)
	var error := Image.create_from_data(width, height, false, Image.FORMAT_RGB8, bytes).save_jpg(OUTPUT % name, 0.93)
	print("Saved " + OUTPUT % name if error == OK else error_string(error))
	return error == OK


## Column of the picture (0 to 1) that shows a direction, as in shaders/photo_sky.gdshader.
static func column(direction: Vector3) -> float:
	return fposmod(atan2(direction.x, -direction.z) / TAU + 0.5, 1.0)


func _curve(value: float) -> float:
	return value * (1.0 + value / 9.0) / (1.0 + value)
