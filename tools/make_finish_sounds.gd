extends "res://tools/make_sounds.gd"
## Makes the sounds in sounds/finish/: the bell before the finish line, the fanfare at the
## line, the confetti cannon and fireworks far away. All are calculated here, without any recording.
## godot --headless --path <project> --script res://tools/make_finish_sounds.gd

const RATE := 44100

const BELL_TONE := 830.0     # Hz
const BELL_STROKES := 11
const BELL_EVERY := 0.33     # s
const BELL_END := 1.6        # s after the last stroke
## Pitch compared to the tone, loudness, and s until the partial has faded to a third.
const BELL_PARTIALS: Array[Vector3] = [Vector3(0.5, 0.35, 1.3), Vector3(1.0, 1.0, 0.9), Vector3(1.19, 0.6, 0.7),
		Vector3(1.506, 0.45, 0.55), Vector3(2.0, 0.7, 0.5), Vector3(2.66, 0.45, 0.3), Vector3(3.01, 0.35, 0.25),
		Vector3(4.17, 0.3, 0.14), Vector3(5.43, 0.2, 0.09), Vector3(6.8, 0.12, 0.05)]

## Chords of three horns: s from the start, s long, and notes in semitones from A (440 Hz).
const FANFARE: Array[Array] = [
	[0.00, 0.11, [-9, -5, -2]], [0.16, 0.11, [-9, -5, -2]], [0.32, 0.11, [-9, -5, -2]],
	[0.48, 0.30, [-4, 0, 3]], [0.83, 0.12, [-2, 2, 5]], [1.00, 1.15, [-2, 3, 7, 10]],
]
const FANFARE_LENGTH := 3.0  # s, with the echo


func _initialize() -> void:
	_make_bell()
	_make_fanfare()
	_make_cannon()
	_make_firework()
	quit()


## A bell swung by hand, like the one for the last lap of a race.
func _make_bell() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 1
	var sound := PackedFloat32Array()
	sound.resize(int((BELL_STROKES * BELL_EVERY + BELL_END) * RATE))
	for stroke in BELL_STROKES:
		var start := int((stroke * BELL_EVERY + random.randf_range(0.0, 0.02)) * RATE)
		var strength := random.randf_range(0.8, 1.0) * (1.0 if stroke % 2 == 0 else 0.75)
		for partial in BELL_PARTIALS:
			# The clapper hits two sides, which do not sound quite the same.
			var turn := TAU * BELL_TONE * partial.x * (1.0 + 0.0015 * (stroke % 2)) / RATE
			var loud := partial.y * strength * random.randf_range(0.8, 1.2)
			for i in mini(int(6.0 * partial.z * RATE), sound.size() - start):
				sound[start + i] += loud * sin(turn * i) * exp(-i / (partial.z * RATE)) * minf(1.0, i / 40.0)
	_finish("finish/bell", [sound], 0.75, 0.4)


func _make_fanfare() -> void:
	var ears: Array[PackedFloat32Array] = []
	for ear in 2:
		var sound := PackedFloat32Array()
		sound.resize(int(FANFARE_LENGTH * RATE))
		for chord in FANFARE:
			var notes: Array = chord[2]
			for k in notes.size():
				# Each horn stands somewhere else, and none is perfectly in tune.
				var place := float(k) / (notes.size() - 1)
				var loud := lerpf(0.6, 1.0, place if ear == 1 else 1.0 - place)
				for detune: float in [0.9985, 1.0013]:
					_blow(sound, chord[0], chord[1], 440.0 * pow(2.0, notes[k] / 12.0) * detune, loud)
		ears.append(_add_echo(sound, ear))
	_finish("finish/fanfare", ears, 0.8, 0.3)


## One horn. The louder it blows, the brighter it sounds.
func _blow(sound: PackedFloat32Array, from: float, length: float, tone: float, loud: float) -> void:
	var start := int(from * RATE)
	var turn := 0.0
	var harmonics := mini(14, int(9000.0 / tone))
	for i in int((length + 0.09) * RATE):
		var time := float(i) / RATE
		var breath := smoothstep(0.0, 0.035, time) * (1.0 - smoothstep(length, length + 0.09, time))
		breath *= 0.82 + 0.18 * exp(-time / 0.08)
		# A small slide into the note, and vibrato on long ones.
		var bend := 1.0 - 0.02 * exp(-time / 0.018) + 0.004 * smoothstep(0.3, 0.7, time) * sin(TAU * 5.5 * time)
		turn += TAU * tone * bend / RATE
		var value := 0.0
		var share := 1.0
		for h in range(1, harmonics + 1):
			value += share * sin(turn * h)
			share *= lerpf(0.35, 0.8, breath)
		sound[start + i] += value * breath * loud


## The echo of an open place: a few late, soft copies that become duller.
func _add_echo(sound: PackedFloat32Array, ear: int) -> PackedFloat32Array:
	var result := sound.duplicate()
	for delay: float in [0.031, 0.047, 0.071, 0.113, 0.167, 0.239, 0.331, 0.457]:
		var late := int((delay + 0.006 * ear) * RATE)
		var low := 0.0
		for i in sound.size() - late:
			low += (sound[i] - low) * 0.22
			result[i + late] += low * 0.32 * exp(-delay * 4.0)
	return result


## A dull bang, then paper that rustles through the air.
func _make_cannon() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var sound := PackedFloat32Array()
	sound.resize(int(1.8 * RATE))
	var low := 0.0
	var soft := 0.0
	var turn := 0.0
	for i in sound.size():
		var time := float(i) / RATE
		var noise := random.randf_range(-1.0, 1.0)
		low += (noise - low) * lerpf(0.06, 0.6, exp(-time / 0.02))
		soft += (noise - soft) * 0.35
		turn += TAU * lerpf(55.0, 170.0, exp(-time / 0.03)) / RATE
		sound[i] = 1.6 * low * exp(-time / 0.045) + 0.9 * sin(turn) * exp(-time / 0.07)
		var rustle := smoothstep(0.03, 0.12, time) * exp(-time / 0.45)
		sound[i] += 0.10 * (noise - soft) * rustle * (0.6 + 0.4 * sin(TAU * 23.0 * time + 3.0 * sin(TAU * 7.0 * time)))
	_finish("finish/cannon", [sound], 0.85, 0.2)


## Heard from far away: a deep thump without its sharp edge, a crackle, and its echo from the hills.
func _make_firework() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var dry := PackedFloat32Array()
	dry.resize(int(3.4 * RATE))
	var low := 0.0
	var lower := 0.0
	var turn := 0.0
	for i in dry.size():
		var time := float(i) / RATE
		low += (random.randf_range(-1.0, 1.0) - low) * lerpf(0.035, 0.22, exp(-time / 0.05))
		lower += (low - lower) * 0.12
		turn += TAU * lerpf(38.0, 92.0, exp(-time / 0.06)) / RATE
		dry[i] = (1.5 * low * exp(-time / 0.11) + 2.6 * lower * exp(-time / 0.55) + 0.8 * sin(turn) * exp(-time / 0.16)) * minf(1.0, time / 0.004)
	# The sparks crackle softly at the end of their life.
	for k in 90:
		var start := int((0.75 + 1.25 * pow(random.randf(), 0.8)) * RATE)
		var loud := random.randf_range(0.02, 0.07)
		var soft := 0.0
		for i in 260:
			soft += (random.randf_range(-1.0, 1.0) - soft) * 0.45
			dry[start + i] += loud * soft * exp(-i / 60.0)
	var sound := dry.duplicate()
	for echo: Vector2 in [Vector2(0.19, 0.22), Vector2(0.43, 0.26), Vector2(0.71, 0.17), Vector2(1.08, 0.12), Vector2(1.52, 0.07)]:
		var late := int(echo.x * RATE)
		var dull := 0.0
		for i in dry.size() - late:
			dull += (dry[i] - dull) * 0.05
			sound[i + late] += dull * echo.y * 3.0
	_finish("finish/firework", [sound], 0.8, 0.6)


## Sets the highest peak, and fades out the last `fade` s.
func _finish(sound_name: String, channels: Array[PackedFloat32Array], peak: float, fade: float) -> void:
	var loudest := 0.0
	for sound in channels:
		for value in sound:
			loudest = maxf(loudest, absf(value))
	for sound in channels:
		for i in sound.size():
			sound[i] *= peak / loudest * minf(1.0, (sound.size() - 1 - i) / (fade * RATE))
	_save(sound_name, channels, RATE)
