class_name DetailTuner
extends RefCounted
## Finds the highest level of detail (see Detail) that a computer draws smoothly, by halving the range
## between the highest level that was smooth and the lowest one that was not. One small step after each
## ride. Never below level 0, which is for the slowest computer we support, and never above the highest.

enum { TOO_SHORT, SMOOTH, FULL, UNSURE, SLOW }
const RESULTS: Array[String] = ["too short to judge", "smooth", "smooth, but the graphics card is full", "nearly smooth", "not smooth"]

const LEAST_SECONDS := 120   # measured, or the ride says too little
const SMOOTH_BELOW := 0.015  # share of the seconds that were slow
const SLOW_ABOVE := 0.05
const FULL_FROM := 0.80      # of the time for one frame, used by the graphics card
const FIRST_STEPS := 2       # up to this level one at a time, then two
const TRY_AGAIN_AFTER := 8   # smooth rides at the best level; a slow ride can have had another reason

var level := 0
var smooth := 0              # the highest level known to be smooth
var slow := Detail.HIGHEST + 1  # the lowest one known not to be
var rides := 0               # smooth ones in a row with nothing left to try


func _init(saved: Dictionary = {}) -> void:
	level = _number(saved, "level", 0, Detail.HIGHEST)
	smooth = mini(_number(saved, "smooth", 0, Detail.HIGHEST), level)
	slow = maxi(_number(saved, "slow", Detail.HIGHEST + 1, Detail.HIGHEST + 1), level + 1)
	rides = _number(saved, "rides", 0, TRY_AGAIN_AFTER)


func to_dictionary() -> Dictionary:
	return {"level": level, "smooth": smooth, "slow": slow, "rides": rides}


## slow_share: of the seconds. gpu_share: of the time for one frame, in the busiest parts of the ride; 0 = unknown.
static func judge(seconds: int, slow_share: float, gpu_share: float) -> int:
	if seconds < LEAST_SECONDS:
		return TOO_SHORT
	if slow_share > SLOW_ABOVE:
		return SLOW
	if slow_share > SMOOTH_BELOW:
		return UNSURE
	return FULL if gpu_share > FULL_FROM else SMOOTH


## Chooses the level of the next ride.
func learn(result: int) -> void:
	match result:
		SLOW:
			rides = 0
			slow = maxi(level, 1)
			smooth = clampi(smooth, 0, maxi(level - 1, 0))  # another track may have been easier
			level = mini((smooth + slow) / 2, slow - 1)
		SMOOTH:
			smooth = level
			if slow > level + 1:
				var step := 1 if level < FIRST_STEPS else 2
				level = mini(level + step, (level + slow) / 2)
			elif slow <= Detail.HIGHEST:
				rides += 1
				if rides >= TRY_AGAIN_AFTER:
					rides = 0
					slow += 1
					level += 1


static func _number(saved: Dictionary, key: String, usual: int, most: int) -> int:
	var value: Variant = saved.get(key)
	return clampi(int(value), 0, most) if value is float or value is int else usual
