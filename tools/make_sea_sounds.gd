extends SceneTree
## Makes sounds/sea/waves.wav and deep.wav from noise and pure tones, without recordings. Both are
## loops: everything in them goes on at the start when it reaches the end.
## godot --headless --path <project> --script res://tools/make_sea_sounds.gd

const RATE := 24000
const WAVES_LENGTH := 16.0   # s
const DEEP_LENGTH := 20.0
const BUBBLE_GROUPS := 7

var _random := RandomNumberGenerator.new()


func _initialize() -> void:
	_random.seed = 5
	DirAccess.make_dir_recursive_absolute("res://sounds/sea")
	_make_waves()
	_make_deep()
	quit()


## Small waves that run up a beach, one after the other, on both sides.
func _make_waves() -> void:
	var channels: Array[PackedFloat32Array] = []
	for side in 2:
		var hiss := _noise(WAVES_LENGTH, 700.0, 5200.0)
		var body := _noise(WAVES_LENGTH, 90.0, 520.0)
		var sound := PackedFloat32Array()
		sound.resize(hiss.size())
		for i in sound.size():
			var time := i / float(RATE)
			var strength := 0.16
			for wave: Array in [[0.5, 1.0], [6.1, 0.75], [10.9, 0.9]]:
				var since := fposmod(time - wave[0] - 0.35 * side, WAVES_LENGTH)
				# Comes up in 1.3 s and runs back slowly.
				strength += wave[1] * (smoothstep(0.0, 1.3, since) * exp(-maxf(since - 1.3, 0.0) / 1.5))
			sound[i] = hiss[i] * strength * strength * 0.7 + body[i] * strength * 0.6
		channels.append(sound)
	_save("waves", channels, 0.5)


## A deep hum that slowly swells, and small groups of bubbles.
func _make_deep() -> void:
	var channels: Array[PackedFloat32Array] = []
	for side in 2:
		var hum := _noise(DEEP_LENGTH, 35.0, 170.0)
		var water := _noise(DEEP_LENGTH, 200.0, 480.0)
		for i in hum.size():
			var turn := TAU * i / hum.size()
			hum[i] = hum[i] * (0.75 + 0.25 * sin(3.0 * turn + side)) + water[i] * 0.16 * (0.6 + 0.4 * sin(5.0 * turn + 2.0 * side))
		channels.append(hum)
	for group in BUBBLE_GROUPS:
		var start := (group + _random.randf_range(0.1, 0.7)) * DEEP_LENGTH / BUBBLE_GROUPS
		var left := _random.randf_range(0.25, 0.75)
		for k in _random.randi_range(4, 9):
			start += _random.randf_range(0.04, 0.16)
			_add_bubble(channels, start, _random.randf_range(320.0, 1050.0), left, _random.randf_range(0.04, 0.13))
	_save("deep", channels, 0.5)


## A bubble rings with a tone that rises a little while it dies away.
func _add_bubble(channels: Array[PackedFloat32Array], start: float, tone: float, left: float, loud: float) -> void:
	var length := 0.12
	var phase := 0.0
	for i in int(length * RATE):
		var time := i / float(RATE)
		phase += TAU * tone * (1.0 + 2.2 * time) / RATE
		var value := sin(phase) * exp(-time * 34.0) * minf(1.0, time / 0.004) * loud
		var at := (int(start * RATE) + i) % channels[0].size()
		channels[0][at] += value * left
		channels[1][at] += value * (1.0 - left)


## Noise between two frequencies, without a seam at the end. Loudness (RMS) 0.2.
func _noise(length: float, from: float, to: float) -> PackedFloat32Array:
	var count := int(length * RATE)
	var overlap := int(1.0 * RATE)
	var long := PackedFloat32Array()
	long.resize(count + overlap)
	var a := exp(-TAU * to / RATE)
	var b := exp(-TAU * from / RATE)
	var low := Vector2.ZERO
	var slow := Vector2.ZERO
	for i in long.size() + RATE:
		low.x = lerpf(_random.randf_range(-1.0, 1.0), low.x, a)
		low.y = lerpf(low.x, low.y, a)
		slow.x = lerpf(low.y, slow.x, b)
		slow.y = lerpf(low.y - slow.x, slow.y, b)
		if i >= RATE:
			long[i - RATE] = low.y - slow.x - slow.y
	var sum := 0.0
	for i in count:
		if i < overlap:
			var share := i / float(overlap)
			long[i] = long[i] * sqrt(share) + long[count + i] * sqrt(1.0 - share)
		sum += long[i] * long[i]
	long.resize(count)
	var louder := 0.2 / sqrt(sum / count)
	for i in count:
		long[i] *= louder
	return long


func _save(sound_name: String, channels: Array[PackedFloat32Array], peak: float) -> void:
	var loudest := 0.0
	for channel in channels:
		for value in channel:
			loudest = maxf(loudest, absf(value))
	var bytes := PackedByteArray()
	bytes.resize(channels[0].size() * 4)
	for c in 2:
		for i in channels[c].size():
			bytes.encode_s16((i * 2 + c) * 2, roundi(channels[c][i] / loudest * peak * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = true
	stream.data = bytes
	print(sound_name, " ", stream.get_length(), " s, ", error_string(stream.save_to_wav("res://sounds/sea/%s.wav" % sound_name)))
