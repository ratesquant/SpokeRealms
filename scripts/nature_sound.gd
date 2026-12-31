class_name NatureSound
extends Node3D
## Sounds around the rider: birdsong and wind in the grass everywhere, and cows, sheep,
## herd bells, birds flying up, trees and the bridge from their own places. On an undersea track there
## are waves above the water, and a deep hum with bubbles below it.

const FOLDER := "res://sounds/nature/"
const COWS := 5              # different moos

const BIRDSONG_DB := -6.0
const EVENING_DB := -16.0    # few birds sing in the evening
const GRASS_DB := -9.0

const SEA_FOLDER := "res://sounds/sea/"
const WAVES_DB := -11.0
const DEEP_DB := -9.0
const SURFACE := 0.8         # m above and below the water where one sound becomes the other
const EARS := 1.9            # m above the road

const CALL_WITHIN := 65.0    # m
const CALL_WAIT := Vector2(2.5, 7.0)  # s between two animals
const BELLS_WITHIN := 60.0   # m
const BELLS_MOVE := 25.0     # m, a herd further away than this is another herd
const BELLS_FADE := 0.5      # s
const CHECK_EVERY := 0.25    # s, looking for animals

const WHOOSH_PEAK := 0.3     # s into the sound, when the object is beside the rider
const WHOOSH_FROM := 5.0     # m/s
const WHOOSH_FULL := 15.0    # m/s
const WHOOSH_REACH := 6.5    # m to the side
const WHOOSH_WAIT := 0.35    # s, more often would become a constant noise

## What was played, for the tests: "cow", "sheep", "wings", "tree", "bridge" or "ring" (of the tube).
signal played(kind: String, at: Vector3)

var _view: TrackView
var _calls: AudioStreamPlayer3D
var _wings: AudioStreamPlayer3D
var _bells: AudioStreamPlayer3D
var _whooshes: Array[AudioStreamPlayer3D] = []
var _next_whoosh := 0
var _until_call := 1.0
var _until_check := 0.0
var _until_whoosh := 0.0
var _herd := Vector3.INF     # nearest animal, INF if none is close
var _passed := Vector3.INF   # last tree that was heard
var _at_bridge := false
var _in_tube := false
var _waves: AudioStreamPlayer  # null on land
var _deep: AudioStreamPlayer


func setup(view: TrackView, evening: bool) -> void:
	_view = view
	if view.sea != null:
		_waves = _add_background(SEA_FOLDER + "waves", WAVES_DB)
		_deep = _add_background(SEA_FOLDER + "deep", -80.0)
		_in_tube = view.is_in_tube(0.0)
	else:
		_add_background(FOLDER + "birdsong", EVENING_DB if evening else BIRDSONG_DB)
		_add_background(FOLDER + "grass", GRASS_DB)
	_calls = _add_place(9.0, 110.0)
	_wings = _add_place(6.0, 60.0)
	_wings.stream = load(FOLDER + "wings.wav")
	_bells = _add_place(7.0, BELLS_WITHIN + 10.0)
	_bells.stream = load(FOLDER + "bells.wav")
	_bells.volume_db = -80.0
	for i in 4:
		var whoosh := _add_place(4.0, 40.0)
		whoosh.stream = load(FOLDER + "whoosh.wav")
		_whooshes.append(whoosh)
	view.birds_flew.connect(_fly_up)


## Call every frame. `rider` points in the riding direction (-Z); speed in m/s.
func follow(rider: Transform3D, sample: float, speed: float, delta: float) -> void:
	_until_check -= delta
	_until_call -= delta
	_until_whoosh -= delta
	if _until_check <= 0.0:
		_until_check = CHECK_EVERY
		_listen_to_animals(rider.origin)
	_ring_bells(delta)
	if _deep != null:
		_dive(rider, sample, speed)
	if speed > WHOOSH_FROM:
		_pass_trees(rider, speed)
		_pass_bridge(rider, sample, speed)


func _listen_to_animals(rider: Vector3) -> void:
	var near: Array[Dictionary] = []
	var nearest := BELLS_WITHIN
	_herd = Vector3.INF
	for section in _view.sections():
		for kind: String in ["cow", "sheep"]:
			for place: Transform3D in section.countryside.placed[kind]:
				var away := place.origin.distance_to(rider)
				if away < nearest:
					nearest = away
					_herd = place.origin
				if away < CALL_WITHIN:
					near.append({"kind": kind, "at": place.origin})
	if near.is_empty() or _until_call > 0.0 or _calls.playing:
		return
	_until_call = randf_range(CALL_WAIT.x, CALL_WAIT.y)
	var animal: Dictionary = near.pick_random()
	var is_cow: bool = animal["kind"] == "cow"
	_calls.stream = load(FOLDER + ("cow_%d.wav" % (randi() % COWS) if is_cow else "sheep.wav"))
	_calls.pitch_scale = randf_range(0.9, 1.08) if is_cow else randf_range(0.82, 1.15)
	_play(_calls, animal["kind"], animal["at"] + Vector3(0, 1.0, 0))


## One set of bells, at the nearest herd. It is silent while it moves to another herd.
func _ring_bells(delta: float) -> void:
	var is_here := _herd.is_finite() and _bells.position.distance_to(_herd) < BELLS_MOVE
	var volume := db_to_linear(_bells.volume_db)
	volume = move_toward(volume, 1.0 if is_here else 0.0, delta / BELLS_FADE)
	_bells.volume_db = linear_to_db(maxf(volume, 0.0001))
	if volume > 0.0002:
		if not _bells.playing:
			_bells.play(randf() * _bells.stream.get_length())
		return
	if _bells.playing:
		_bells.stop()
	if _herd.is_finite():
		_bells.position = _herd


func _pass_trees(rider: Transform3D, speed: float) -> void:
	if _until_whoosh > 0.0:
		return
	for section in _view.sections():
		if section.scenery.trees == null:
			continue
		for trunk in section.scenery.trees.near(rider.origin):
			var from_rider := (trunk - rider.origin) * rider.basis
			# The sound starts early, so it is loudest beside the tree.
			var time := -from_rider.z / speed
			if absf(from_rider.x) < WHOOSH_REACH and time > WHOOSH_PEAK - 0.1 and time < WHOOSH_PEAK \
					and trunk != _passed:
				_passed = trunk
				_until_whoosh = WHOOSH_WAIT
				_whoosh("tree", trunk + Vector3(0, 1.5, 0), speed, randf_range(-5.0, 0.0))
				return


func _dive(rider: Transform3D, sample: float, speed: float) -> void:
	var above := smoothstep(-SURFACE, SURFACE, rider.origin.y + EARS)
	_waves.volume_db = WAVES_DB + linear_to_db(maxf(above, 0.0001))
	_deep.volume_db = DEEP_DB + linear_to_db(maxf(1.0 - above, 0.0001))
	var is_inside := _view.is_in_tube(sample + WHOOSH_PEAK * speed / _view.sample_length())
	if is_inside != _in_tube and speed > WHOOSH_FROM:
		for side: float in [-1.0, 1.0]:
			_whoosh("ring", rider * Vector3(side * SeaTube.HALF_WIDTH, 2.0, -WHOOSH_PEAK * speed), speed, 3.0)
	_in_tube = is_inside


func _pass_bridge(rider: Transform3D, sample: float, speed: float) -> void:
	var is_near := _view.distance_to_bridge(sample) < Bridge.HALF_DEPTH + WHOOSH_PEAK * speed
	if is_near and not _at_bridge:
		for side: float in [-1.0, 1.0]:
			_whoosh("bridge", rider * Vector3(side * Bridge.OPENING, 2.0, -WHOOSH_PEAK * speed), speed, 3.0)
	_at_bridge = is_near


func _whoosh(kind: String, at: Vector3, speed: float, louder_db: float) -> void:
	var player := _whooshes[_next_whoosh]
	_next_whoosh = (_next_whoosh + 1) % _whooshes.size()
	player.volume_db = linear_to_db(minf(speed / WHOOSH_FULL, 1.0) ** 1.5) + louder_db
	player.pitch_scale = randf_range(0.9, 1.1)
	_play(player, kind, at)


func _fly_up(at: Vector3) -> void:
	_wings.pitch_scale = randf_range(0.9, 1.1)
	_play(_wings, "wings", at + Vector3(0, 1.5, 0))


func _play(player: AudioStreamPlayer3D, kind: String, at: Vector3) -> void:
	player.position = at
	player.play()
	played.emit(kind, at)


func _add_background(path: String, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = load(path + ".wav")
	player.volume_db = volume_db
	player.bus = GameSound.EFFECTS
	add_child(player)
	player.play(randf() * player.stream.get_length())
	return player


## `full_at` m: distance where the sound has its own volume.
func _add_place(full_at: float, silent_at: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.unit_size = full_at
	player.max_distance = silent_at
	player.max_db = 3.0
	player.panning_strength = 1.6  # clearly from one ear to the other
	player.bus = GameSound.EFFECTS
	add_child(player)
	return player
