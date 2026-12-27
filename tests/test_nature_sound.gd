extends SceneTree
## Headless test of the sounds around the rider: animals, bells, wings, trees and bridge.
## godot --headless --path <project> --script res://tests/test_nature_sound.gd

const SPEED := 12.0          # m/s
const DT := 1.0 / 60.0

var _failures := 0
var _rider := Transform3D.IDENTITY
var _heard: Dictionary[String, Array] = {}  # places seen from the rider, by kind


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_files()
	await _test_lap(load("res://tracks/flat_mile.tres"))
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _test_files() -> void:
	print("Files")
	for sound: String in ["birdsong", "grass", "bells"]:
		var stream: AudioStreamWAV = load(NatureSound.FOLDER + sound + ".wav")
		_check(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s repeats" % sound)
	var calls: Array[String] = ["sheep", "wings", "whoosh"]
	for i in NatureSound.COWS:
		calls.append("cow_%d" % i)
	for sound in calls:
		var stream: AudioStreamWAV = load(NatureSound.FOLDER + sound + ".wav")
		_check(stream.loop_mode == AudioStreamWAV.LOOP_DISABLED and not stream.stereo,
				"%s plays once and is mono, so it can come from a place" % sound)


## Rides one lap, 12 times faster than real time.
func _test_lap(track: TrackData) -> void:
	print("One lap of " + track.display_name)
	var view := TrackView.new()
	root.add_child(view)
	view.build(track, Daylight.DAY_FOG, true)
	var nature := NatureSound.new()
	root.add_child(nature)
	nature.setup(view, false)
	var sample := 0.0
	nature.played.connect(func(kind: String, at: Vector3) -> void:
		_heard.get_or_add(kind, []).append(_rider.affine_inverse() * at))
	var bells := 0
	var frames := int(track.length / SPEED / DT)
	for i in frames:
		sample = i * SPEED * DT / view.sample_length()
		_rider = Transform3D(view.facing(sample), view.surface_at(sample, 1.0))
		view.animate(sample / view.samples, _rider.origin, DT)
		nature._calls.stop()  # the lap is faster than the sounds
		nature.follow(_rider, sample, SPEED, DT)
		bells += int(nature._bells.volume_db > -20.0)
	for kind: String in ["cow", "sheep", "wings", "tree", "bridge"]:
		_heard.get_or_add(kind, [])
	_check(_heard["cow"].size() + _heard["sheep"].size() in range(3, 40),
			"%d cows and %d sheep call" % [_heard["cow"].size(), _heard["sheep"].size()])
	_check(_heard["cow"].all(func(at: Vector3) -> bool: return at.length() < NatureSound.CALL_WITHIN + 2.0),
			"only animals close by")
	_check(bells > 0 and bells < frames, "herd bells for %d s of %d s" % [bells * DT, frames * DT])
	_check(_heard["wings"].size() >= track.bird_groups - 2, "%d groups of birds fly up" % _heard["wings"].size())
	_check(_heard["bridge"].size() == 2 and _heard["bridge"][0].x * _heard["bridge"][1].x < 0.0,
			"bridge passes once, on both sides")
	var trees: Array = _heard["tree"]
	var worst := 0.0
	for at: Vector3 in trees:
		worst = maxf(worst, absf(-at.z / SPEED - NatureSound.WHOOSH_PEAK))
	_check(trees.size() > 30 and worst < 0.11, "%d trees rush past, loudest beside the rider (within %.2f s)"
			% [trees.size(), worst])
	_check(trees.any(func(at: Vector3) -> bool: return at.x < 0.0)
			and trees.any(func(at: Vector3) -> bool: return at.x > 0.0), "trees on both sides")

	_heard.clear()
	for i in 600:
		nature.follow(_rider, sample, 0.0, DT)
	_check(not _heard.has("tree") and not _heard.has("bridge"), "no rushing air when stopped")
	nature.free()
	view.free()
	await create_timer(0.2).timeout  # lets the audio thread let go of the sounds
