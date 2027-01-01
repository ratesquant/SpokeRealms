class_name BuildProgress
extends RefCounted
## How far the building of a track is, for the loading screen. Another processor core builds the
## track and calls `done` after every part; the main one only reads `share`.

## ms of each part on the reference PC, about. Only their proportions count, so that the percentage
## grows evenly. Measure them again when a part becomes much slower or faster.
const AT_ONCE: Dictionary[String, float] = {"line": 30, "land": 185, "junctions": 5, "sky": 40}
const LAND: Dictionary[String, float] = {"blocks": 660, "road": 75, "places": 45, "trees": 500, "houses": 260,
		"shrubs": 150, "rocks": 85, "tufts": 445, "fences": 45, "flowers": 1275, "countryside": 100, "details": 345}
const LONG_AT_ONCE: Dictionary[String, float] = {"line": 400, "land": 475, "junctions": 20, "sky": 45}
const LONG_LAND: Dictionary[String, float] = {"blocks": 990, "road": 690, "places": 115, "trees": 260, "houses": 5,
		"shrubs": 65, "rocks": 55, "tufts": 465, "fences": 85, "flowers": 1380, "countryside": 80, "details": 255}
const SEA_AT_ONCE: Dictionary[String, float] = {"line": 195, "land": 560, "junctions": 0, "sky": 35}
const SEA: Dictionary[String, float] = {"blocks": 1790, "road": 255, "places": 0, "trees": 40, "houses": 0,
		"shrubs": 0, "rocks": 0, "countryside": 0, "details": 20, "reefs": 920, "animals": 30, "crabs": 35, "meshes": 1250}

var share := 0.0             # 0 to 1, of the work that is done
var sections := 1            # built before the ride starts, known after "land"

var _at_once: Dictionary[String, float]  # parts of the whole track
var _in_sections: Dictionary[String, float]  # parts that every section has
var _total := 0.0


func _init(track: TrackData) -> void:
	_at_once = SEA_AT_ONCE if track.is_sea else AT_ONCE if track.length <= TrackSection.ONE_UP_TO else LONG_AT_ONCE
	_in_sections = SEA if track.is_sea else LAND if track.length <= TrackSection.ONE_UP_TO else LONG_LAND
	for parts: Dictionary[String, float] in [_at_once, _in_sections]:
		for part in parts:
			_total += parts[part]


## amount: 1 for the whole part, or less for a piece of it.
func done(part: String, amount := 1.0) -> void:
	var time: float = _at_once[part] if part in _at_once else _in_sections[part] / sections
	share = minf(share + time * amount / _total, 1.0)
