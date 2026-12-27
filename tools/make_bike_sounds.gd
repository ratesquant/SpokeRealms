extends SceneTree
## Makes the sounds in sounds/bike/: tires on asphalt, freewheel clicks and wind.
## Only needed when changing them; the game just loads the results.
## godot --headless --path <project> --script res://tools/make_bike_sounds.gd -- <folder>
## <folder> holds the two recordings, 1282.wav and 0140.wav (see sounds/bike/SOURCE.txt).

const OUTPUT := "res://sounds/bike"
const OVERLAP := 0.6         # s, the end of a loop fades into its beginning

const TIRES_RATE := 32000
const TIRES_FROM := 20.0     # s, the bike rolls evenly here
const TIRES_LENGTH := 12.0   # s
const TIRES_LOUDNESS := 0.11 # average (RMS)
const BUMP_LIMIT := 0.3      # hard knocks of the mountain bike are softened to this

const CLICK_RATE := 32000
const CLICKS_FROM := 40.0    # s, the wheel turns slowly, so clicks stand apart
const CLICKS_TO := 58.0
const CLICK_LENGTH := 0.018  # s
const CLICK_START := 0.06    # a sample above this starts a click
const CLICK_PEAK := 0.5

const WIND_RATE := 24000
const WIND_LENGTH := 14.0    # s
const WIND_LOUDNESS := 0.14


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()
	if folder.size() != 1:
		print("Give the folder with the recordings.")
		quit(1)
		return
	_make_tires(folder[0].path_join("1282.wav"))
	_make_freewheel(folder[0].path_join("0140.wav"))
	_make_wind()
	quit()


func _make_tires(path: String) -> void:
	var sound := _read(path, TIRES_RATE)
	var from := int(TIRES_FROM * TIRES_RATE)
	sound = sound.slice(from, from + int((TIRES_LENGTH + OVERLAP) * TIRES_RATE))
	_cut_low(sound, 110.0, TIRES_RATE)
	_cut_low(sound, 110.0, TIRES_RATE)
	_set_loudness(sound, TIRES_LOUDNESS)
	# Turn the volume down just before a knock and slowly up again after it.
	var gain := PackedFloat32Array()
	gain.resize(sound.size())
	var now := 1.0
	for i in sound.size():
		now = minf(lerpf(now, 1.0, 1.0 / (0.04 * TIRES_RATE)), BUMP_LIMIT / maxf(absf(sound[i]), BUMP_LIMIT))
		gain[i] = now
	now = 1.0
	for i in range(sound.size() - 1, -1, -1):
		now = minf(lerpf(now, 1.0, 1.0 / (0.004 * TIRES_RATE)), gain[i])
		sound[i] *= now
	_save("tires", [_loop(sound, TIRES_RATE)], TIRES_RATE)


func _make_freewheel(path: String) -> void:
	var sound := _read(path, CLICK_RATE)
	var clicks: Array[PackedFloat32Array] = []
	var length := int(CLICK_LENGTH * CLICK_RATE)
	var i := int(CLICKS_FROM * CLICK_RATE)
	while i < CLICKS_TO * CLICK_RATE:
		if absf(sound[i]) < CLICK_START:
			i += 1
			continue
		var click := sound.slice(i - 40, i - 40 + length)
		var peak := 0.0
		for value in click:
			peak = maxf(peak, absf(value))
		for k in length:
			click[k] *= CLICK_PEAK / peak * minf(1.0, k / 20.0) * (1.0 - smoothstep(0.6, 1.0, float(k) / length))
		clicks.append(click)
		i += int(0.05 * CLICK_RATE)
	print("%d clicks found" % clicks.size())

	var random := RandomNumberGenerator.new()
	random.seed = 1
	for level in BikeSound.CLICK_LEVELS:
		var rate := BikeSound.SLOWEST_CLICKS * pow(2.0, level)
		var count := maxi(8, roundi(rate * 1.5))
		var loop := PackedFloat32Array()
		loop.resize(roundi(count / rate * CLICK_RATE))
		# Clicks add up when they are close together, so each one gets quieter.
		var volume := pow(2.0, -0.3 * level)
		for n in count:
			var click := clicks[random.randi() % clicks.size()]
			var at := int((n + random.randf_range(-0.03, 0.03)) / rate * CLICK_RATE) + loop.size()
			var strength := volume * random.randf_range(0.75, 1.0)
			for k in length:
				loop[(at + k) % loop.size()] += click[k] * strength
		_save("freewheel_%d" % level, [loop], CLICK_RATE)


## Air rushing past the ears: mostly low noise that swells a little, different in each ear.
func _make_wind() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 1
	var ears: Array[PackedFloat32Array] = []
	for ear in 2:
		var sound := PackedFloat32Array()
		sound.resize(int((WIND_LENGTH + OVERLAP) * WIND_RATE))
		var low := 0.0
		var lower := 0.0
		var high := 0.0
		for i in sound.size():
			var noise := random.randf_range(-1.0, 1.0)
			low += (noise - low) * 0.12       # below about 500 Hz
			lower += (low - lower) * 0.12
			high += (noise - high) * 0.4      # below about 2 kHz
			sound[i] = lower + 0.10 * high
		_cut_low(sound, 70.0, WIND_RATE)
		sound = _loop(sound, WIND_RATE)
		# Swells repeat a whole number of times, so the loop has no seam.
		for i in sound.size():
			var turn := TAU * i / sound.size()
			sound[i] *= 1.0 + 0.16 * sin(turn * 3.0 + ear) + 0.12 * sin(turn * 7.0 + 2.0 * ear) \
					+ 0.08 * sin(turn * 17.0 + 4.0 * ear)
		_set_loudness(sound, WIND_LOUDNESS)
		ears.append(sound)
	_save("wind", ears, WIND_RATE)


func _read(path: String, rate: int) -> PackedFloat32Array:
	var stream := AudioStreamWAV.load_from_file(path, {"compress/mode": 0, "force/mono": true,
			"force/max_rate": true, "force/max_rate_hz": rate})
	assert(stream.format == AudioStreamWAV.FORMAT_16_BITS and stream.mix_rate == rate and not stream.stereo)
	var bytes := stream.data
	var sound := PackedFloat32Array()
	sound.resize(bytes.size() / 2)
	for i in sound.size():
		sound[i] = bytes.decode_s16(i * 2) / 32768.0
	return sound


func _cut_low(sound: PackedFloat32Array, frequency: float, rate: int) -> void:
	var share := 1.0 - exp(-TAU * frequency / rate)
	var low := 0.0
	for i in sound.size():
		low += (sound[i] - low) * share
		sound[i] -= low


func _set_loudness(sound: PackedFloat32Array, loudness: float) -> void:
	var sum := 0.0
	for value in sound:
		sum += value * value
	var gain := loudness / sqrt(sum / sound.size())
	for i in sound.size():
		sound[i] *= gain


## Blends the last part over the first, so the sound can repeat without a click.
func _loop(sound: PackedFloat32Array, rate: int) -> PackedFloat32Array:
	var overlap := int(OVERLAP * rate)
	var length := sound.size() - overlap
	for i in overlap:
		var turn := 0.5 * PI * i / overlap
		sound[i] = sound[i] * sin(turn) + sound[length + i] * cos(turn)
	return sound.slice(0, length)


func _save(sound_name: String, channels: Array[PackedFloat32Array], rate: int) -> void:
	var count := channels.size()
	var bytes := PackedByteArray()
	bytes.resize(channels[0].size() * 2 * count)
	var peak := 0.0
	for c in count:
		for i in channels[c].size():
			peak = maxf(peak, absf(channels[c][i]))
			bytes.encode_s16((i * count + c) * 2, roundi(clampf(channels[c][i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = count == 2
	stream.data = bytes
	var error := stream.save_to_wav(OUTPUT.path_join(sound_name + ".wav"))
	print("%s: %.2f s, peak %.2f, %s" % [sound_name, stream.get_length(), peak, error_string(error)])
