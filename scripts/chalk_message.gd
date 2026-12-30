class_name ChalkMessage
extends MeshInstance3D
## A message of a fan in chalk on the road, near the end of the climb. At most one per ride, and
## only the first time the rider passes. The drawings are made by tools/make_chalk.gd.
## No slogans of a brand or a person: see "Chalk messages" in CLAUDE.md.

const WIDTH := 5.0           # m
const STRETCH := 1.35        # letters are longer than in the picture, to be read at a flat angle
const LEAST_CLIMB := 5.0     # m; on flatter tracks only messages that need no climb are used
const NEAR_TOP := 20.0       # m of height below the top, at most
const NEAR_TOP_SHARE := 0.15 # of the climb
const WITHOUT_CLIMB := 0.8   # share of the lap
const GONE_AFTER := 25.0     # m behind the rider

## In the order in which rides show them. `lines` are from far to near.
const MESSAGES: Array[Dictionary] = [
	{"name": "you_can_do_it", "lines": ["YOU CAN", "DO IT!"], "drawing": "flowers", "climb": false},
	{"name": "ride_up_grades", "lines": ["DON'T BUY", "UPGRADES,", "RIDE UP", "GRADES!"], "drawing": "", "climb": true},
	{"name": "breathe_smile_pedal", "lines": ["BREATHE", "SMILE", "PEDAL"], "drawing": "sun", "climb": false},
	{"name": "almost_there", "lines": ["ALMOST", "THERE!"], "drawing": "mountain", "climb": true},
	{"name": "strong_legs", "lines": ["STRONG LEGS", "HAPPY HEART"], "drawing": "heart", "climb": false},
	{"name": "the_view", "lines": ["THE VIEW", "IS WORTH IT"], "drawing": "flowers", "climb": true},
	{"name": "keep_spinning", "lines": ["KEEP", "SPINNING!"], "drawing": "bike", "climb": false},
]

var sample := -1.0           # of its near end
var length := 0.0            # m


## The message of the next ride, also after a restart. Every message has its turn.
static func next(settings: GameSettings, track: TrackData) -> String:
	var has_climb: bool = climb_of(track)["height"] >= LEAST_CLIMB
	for i in MESSAGES.size():
		var number := (settings.next_message + i) % MESSAGES.size()
		if has_climb or not MESSAGES[number]["climb"]:
			settings.next_message = (number + 1) % MESSAGES.size()
			settings.save()
			return MESSAGES[number]["name"]
	return ""


## The highest climb of the lap: height in m, and the share of the lap where the message belongs.
static func climb_of(track: TrackData) -> Dictionary:
	var steps := TrackData.SAMPLES
	var heights := PackedFloat64Array()
	for i in (2 * steps if track.is_loop else steps) + 1:
		var s := track.length * i / steps
		heights.append(track.height(fmod(s, track.length) if track.is_loop else s))
	var lowest := 0
	var best := 0.0
	var foot := 0
	var top := 0
	for i in heights.size():
		if heights[i] < heights[lowest]:
			lowest = i
		if heights[i] - heights[lowest] > best + 1e-6:
			best = heights[i] - heights[lowest]
			foot = lowest
			top = i
	if best < LEAST_CLIMB:
		return {"height": best, "share": WITHOUT_CLIMB}
	var goal := heights[top] - minf(NEAR_TOP, NEAR_TOP_SHARE * best)
	var at := top
	while at > foot and heights[at] > goal:
		at -= 1
	return {"height": best, "share": fposmod(float(at) / steps, 1.0)}


## The sample where a message begins, or -1 if there is no free piece of road nearby.
static func find_place(track: TrackData, view: TrackView) -> float:
	var wanted := roundi(float(climb_of(track)["share"]) * view.samples)
	return RoadChalk.nearest_place(track, view, wanted, 12.0, 400.0)


func build(track: TrackData, view: TrackView, name_of_message: String) -> void:
	var texture: Texture2D = load("%s/%s.png" % [RoadChalk.FOLDER, name_of_message])
	sample = view.message_at
	length = STRETCH * WIDTH * texture.get_height() / texture.get_width()
	mesh = RoadChalk.lay(view, sample, 0.0, Vector2(WIDTH, length))
	material_override = RoadChalk.material(track, texture)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## True when the rider, `distance` m after the start of the ride, has passed it.
func is_passed(distance: float, view: TrackView) -> bool:
	return distance > sample * view.sample_length() + length + GONE_AFTER
