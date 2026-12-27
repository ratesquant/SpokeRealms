extends SceneTree
## Makes the sounds in sounds/bike/ (tires, freewheel, wind) and sounds/nature/ (birdsong,
## wind in grass, cows, sheep, herd bells, wings, and the air at things that rush past).
## Only needed when changing them; the game just loads the results.
## godot --headless --path <project> --script res://tools/make_sounds.gd -- <folder>
## <folder> holds the recordings, named by number: 1282.wav is bigsoundbank.com sound 1282.
## The numbers are in the SOURCE.txt files.

const OUTPUT := "res://sounds"
const OVERLAP := 0.6         # s, the end of a loop fades into its beginning

const TIRES_RATE := 32000
const TIRES_FROM := 20.0     # s, the bike rolls evenly here
const TIRES_LENGTH := 12.0   # s
const TIRES_LOUDNESS := 0.11 # average (RMS)
const BUMP_LIMIT := 0.3      # hard knocks are softened to this

const CLICK_RATE := 32000
const CLICKS_FROM := 40.0    # s, the wheel turns slowly, so clicks stand apart
const CLICKS_TO := 58.0
const CLICK_LENGTH := 0.018  # s
const CLICK_START := 0.06    # a sample above this starts a click
const CLICK_PEAK := 0.5

const WIND_RATE := 24000
const WIND_LENGTH := 14.0    # s
const WIND_LOUDNESS := 0.14

const NATURE_RATE := 32000
const MOO_SILENCE := 0.012   # a moo lasts until the sound stays below this
const SHORTEST_MOO := 0.8    # s


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()
	if folder.size() != 1:
		print("Give the folder with the recordings.")
		quit(1)
		return
	_make_tires(folder[0].path_join("1282.wav"))
	_make_freewheel(folder[0].path_join("0140.wav"))
	_make_wind()
	# From, length, low sounds to cut and loudness. The start of each is chosen so that no
	# gust or loud knock is in it.
	_make_background("birdsong", folder[0].path_join("0097.wav"), 78.0, 25.0, 300.0, 0.05, false)
	_make_background("grass", folder[0].path_join("0908.wav"), 27.0, 16.0, 150.0, 0.05, false)
	_make_background("bells", folder[0].path_join("3220.wav"), 64.0, 20.0, 300.0, 0.06, true)
	_make_moos(folder[0].path_join("0546.wav"))
	_make_bleat(folder[0].path_join("2343.wav"))
	_make_wings()
	_make_whoosh()
	quit()


func _make_tires(path: String) -> void:
	var sound := _read(path, TIRES_RATE)
	var from := int(TIRES_FROM * TIRES_RATE)
	sound = sound.slice(from, from + int((TIRES_LENGTH + OVERLAP) * TIRES_RATE))
	_cut_low(sound, 110.0, TIRES_RATE)
	_cut_low(sound, 110.0, TIRES_RATE)
	_set_loudness(sound, TIRES_LOUDNESS)
	_soften(sound, BUMP_LIMIT, TIRES_RATE)
	_save("bike/tires", [_loop(sound, TIRES_RATE)], TIRES_RATE)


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
		_save("bike/freewheel_%d" % level, [loop], CLICK_RATE)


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
	_save("bike/wind", ears, WIND_RATE)


## A long recording that repeats. Mono if it comes from a place beside the road.
func _make_background(sound_name: String, path: String, from: float, length: float,
		cut: float, loudness: float, mono: bool) -> void:
	var channels: Array[PackedFloat32Array] = []
	for channel in ([-1] if mono else [0, 1]):
		var sound := _read(path, NATURE_RATE, channel)
		sound = sound.slice(int(from * NATURE_RATE), int((from + length + OVERLAP) * NATURE_RATE))
		_cut_low(sound, cut, NATURE_RATE)
		_cut_low(sound, cut, NATURE_RATE)
		_set_loudness(sound, loudness)
		_soften(sound, BUMP_LIMIT, NATURE_RATE)
		channels.append(_loop(sound, NATURE_RATE))
	_save("nature/" + sound_name, channels, NATURE_RATE)


## The recording has several moos with silence between them.
func _make_moos(path: String) -> void:
	var sound := _read(path, NATURE_RATE)
	_cut_low(sound, 60.0, NATURE_RATE)
	var window := NATURE_RATE / 20
	var from := -1
	var found := 0
	for k in sound.size() / window + 1:
		var peak := 0.0
		for i in range(k * window, mini((k + 1) * window, sound.size())):
			peak = maxf(peak, absf(sound[i]))
		if peak > MOO_SILENCE:
			if from < 0:
				from = k * window
		elif from >= 0:
			if k * window - from > SHORTEST_MOO * NATURE_RATE:
				_save_call("cow_%d" % found, sound.slice(from, k * window), 0.7)
				found += 1
			from = -1


func _make_bleat(path: String) -> void:
	var sound := _read(path, NATURE_RATE)
	_cut_low(sound, 100.0, NATURE_RATE)
	_save_call("sheep", sound, 0.6)


## One call, with soft ends.
func _save_call(sound_name: String, sound: PackedFloat32Array, peak: float,
		rate := NATURE_RATE) -> void:
	var loudest := 0.0
	for value in sound:
		loudest = maxf(loudest, absf(value))
	var soft := 0.01 * rate
	for i in sound.size():
		sound[i] *= peak / loudest * minf(1.0, minf(i, sound.size() - 1 - i) / soft)
	_save("nature/" + sound_name, [sound], rate)


## A group of birds taking off: every wing beat is a short puff of noise.
func _make_wings() -> void:
	const BIRDS := 7
	const LENGTH := 2.2      # s
	const PUFF := 0.035      # s
	var random := RandomNumberGenerator.new()
	random.seed = 1
	var sound := PackedFloat32Array()
	sound.resize(int(LENGTH * WIND_RATE))
	for bird in BIRDS:
		var at := random.randf_range(0.0, 0.35)
		var beat := random.randf_range(0.075, 0.1)
		var strength := random.randf_range(0.5, 1.0)
		while at < LENGTH - 0.1:
			var low := 0.0
			var lower := 0.0
			var start := int(at * WIND_RATE)
			for i in int(PUFF * WIND_RATE):
				low += (random.randf_range(-1.0, 1.0) - low) * 0.45
				lower += (low - lower) * 0.12
				sound[start + i] += (low - lower) * strength * sin(PI * i / (PUFF * WIND_RATE)) \
						* exp(-2.2 * at)
			at += beat * random.randf_range(0.93, 1.07)
			beat *= 1.02
	_save_call("wings", sound, 0.5, WIND_RATE)


## The air at a tree or wall that rushes past. Loudest at NatureSound.WHOOSH_PEAK.
func _make_whoosh() -> void:
	const LENGTH := 0.9      # s
	var random := RandomNumberGenerator.new()
	random.seed = 2
	var sound := PackedFloat32Array()
	sound.resize(int(LENGTH * WIND_RATE))
	var low := 0.0
	var lower := 0.0
	for i in sound.size():
		var time := float(i) / WIND_RATE
		var away := (time - NatureSound.WHOOSH_PEAK) / (0.11 if time < NatureSound.WHOOSH_PEAK else 0.2)
		var near := exp(-away * away)
		# Closer sounds brighter.
		low += (random.randf_range(-1.0, 1.0) - low) * lerpf(0.06, 0.26, near)
		lower += (low - lower) * 0.03
		sound[i] = (low - lower) * near
	_save_call("whoosh", sound, 0.6, WIND_RATE)


## `channel` 0 is left and 1 is right, -1 mixes them.
func _read(path: String, rate: int, channel := -1) -> PackedFloat32Array:
	var stream := AudioStreamWAV.load_from_file(path, {"compress/mode": 0, "force/mono": channel < 0,
			"force/max_rate": true, "force/max_rate_hz": rate})
	assert(stream.format == AudioStreamWAV.FORMAT_16_BITS and stream.mix_rate == rate)
	assert(stream.stereo == (channel >= 0))
	var bytes := stream.data
	var step := 2 if channel < 0 else 4
	var first := maxi(channel, 0) * 2
	var sound := PackedFloat32Array()
	sound.resize(bytes.size() / step)
	for i in sound.size():
		sound[i] = bytes.decode_s16(first + i * step) / 32768.0
	return sound


func _cut_low(sound: PackedFloat32Array, frequency: float, rate: int) -> void:
	var share := 1.0 - exp(-TAU * frequency / rate)
	var low := 0.0
	for i in sound.size():
		low += (sound[i] - low) * share
		sound[i] -= low


## Turns the volume down just before a loud knock and slowly up again after it.
func _soften(sound: PackedFloat32Array, limit: float, rate: int) -> void:
	var gain := PackedFloat32Array()
	gain.resize(sound.size())
	var now := 1.0
	for i in sound.size():
		now = minf(lerpf(now, 1.0, 1.0 / (0.04 * rate)), limit / maxf(absf(sound[i]), limit))
		gain[i] = now
	now = 1.0
	for i in range(sound.size() - 1, -1, -1):
		now = minf(lerpf(now, 1.0, 1.0 / (0.004 * rate)), gain[i])
		sound[i] *= now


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
