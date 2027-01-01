extends SceneTree
## Headless test: the cloud image is seamless and matches the cloud amount.
## godot --headless --path <project> --script res://tests/test_clouds.gd

var _failures := 0


func _initialize() -> void:
	_test_image()
	_test_drift()
	_test_tracks()
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _test_image() -> void:
	print("Noise image")
	var image := Clouds.NOISE.get_image()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_L8)
	var size := image.get_width()
	var bytes := image.get_data()
	var edge := 0.0
	var inside := 0.0
	for i in size:
		edge += absi(bytes[i * size] - bytes[i * size + size - 1])
		edge += absi(bytes[i] - bytes[(size - 1) * size + i])
		inside += absi(bytes[i * size + size / 2] - bytes[i * size + size / 2 - 1])
		inside += absi(bytes[size / 2 * size + i] - bytes[(size / 2 - 1) * size + i])
	_check(edge < 1.5 * inside, "no seam: step %.2f at the edges, %.2f inside" % [
			edge / size / 2.0, inside / size / 2.0])
	for amount: float in [0.2, 0.5, 0.8]:
		var covered := 0
		for value in bytes:
			if value / 255.0 > 1.0 - amount:
				covered += 1
		var share := float(covered) / bytes.size()
		_check(absf(share - amount) < 0.01, "amount %.1f covers %.3f" % [amount, share])


func _test_drift() -> void:
	print("Drift")
	_check(Clouds.LOW_DRIFT != Clouds.HIGH_DRIFT, "layers drift differently")
	var clouds := Clouds.new()
	clouds.setup(0.4, Vector3.UP)
	var material: ShaderMaterial = clouds.material_override
	_check(material.get_shader_parameter("time_period") > 0.0, "drift period is set")
	_check(clouds.visible, "clouds are visible")
	clouds.setup(0.0, Vector3.UP)
	_check(not clouds.visible, "no clouds, nothing drawn")
	clouds.free()


func _test_tracks() -> void:
	print("Tracks")
	for track in TrackLibrary.load_all():
		_check(track.cloud_amount >= 0.0 and track.cloud_amount <= 1.0,
				"%s: cloud amount %.2f" % [track.display_name, track.cloud_amount])
		_check(track.sky == "clouds" or (track.sky in Clouds.PHOTOS and (track.sky == "evening") == track.evening), "%s: sky %s" % [track.display_name, track.sky])
	for sky in Clouds.PHOTOS:
		_test_photo(sky)


## The brightest part of a photographed sky is where the light comes from.
func _test_photo(sky: String) -> void:
	var image: Image = (load(Clouds.PHOTOS[sky][0]) as Texture2D).get_image()
	image.decompress()
	image.resize(256, 64, Image.INTERPOLATE_LANCZOS)
	var sun := Vector2.ZERO  # middle of the brightest pixels, in columns from the wanted place
	var total := 0.0
	var toward := Basis.from_euler((Daylight.EVENING_SUN if sky == "evening" else Daylight.DAY_SUN) * PI / 180.0).z
	var wanted := fposmod(atan2(toward.x, -toward.z) / TAU + 0.5, 1.0) * 256.0
	for y in 64:
		for x in 256:
			var weight := maxf(image.get_pixel(x, y).get_luminance() - 0.93, 0.0)
			sun += weight * Vector2(wrapf(x + 0.5 - wanted, -128.0, 128.0), y)
			total += weight
	_check(total > 0.0 and absf(sun.x / total) * 360.0 / 256.0 < 15.0, "%s: sun %.0f degrees beside the light" % [sky, sun.x / maxf(total, 1e-6) * 360.0 / 256.0])
