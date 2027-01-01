class_name ChalkDrawings
extends MeshInstance3D
## Small pastel drawings on the road, as if children made them: about two per mile. The places are
## always the same for a track, but every place shows the next drawing each time the rider comes by.
## Only the drawing ahead exists. The pictures are made by tools/make_chalk_drawings.gd.

## In the order in which they appear, and row by row in the picture.
const NAMES: Array[String] = [
	"flower", "hot_air_balloon", "starfish", "cupcake", "bike", "sunflower",
	"octopus", "rainbow", "cat", "ice_cream", "butterfly", "crab",
	"house", "sun", "snail", "strawberry", "turtle", "kite",
	"whale", "tulips", "smile", "ladybug", "boat", "heart",
	"jellyfish", "tree", "duck", "mushroom", "star", "palm_island",
	"umbrella", "bee", "apple", "fish", "hopscotch", "cloud",
]
const COLUMNS := 6
const WIDTH := 2.4           # m
const LENGTH := 5.2          # m, longer than wide, to be recognized at a flat angle
const OFFSET := -1.42        # m, the middle of the left lane: in the right one the rider would hide it
const SHIFT := 60.0          # m, how irregular the distances are
const REACH := 300.0         # m, how far a drawing moves to a free piece of road
const SEEN_FROM := 130.0     # m
const GONE_AFTER := 25.0     # m behind the rider

var places := PackedFloat64Array()   # samples where they begin, in the order of the lap
var shown := 0                       # drawings that the rider has come near in this ride

var _track: TrackData
var _view: TrackView
var _first := 0
var _passed := 0


## first: number of the first drawing, so that a new ride goes on where the last one stopped.
func build(track: TrackData, view: TrackView, first: int) -> void:
	_track = track
	_view = view
	_first = first
	find_places(track, view)
	material_override = RoadChalk.material(track, preload("res://textures/chalk/drawings.png"))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Evenly between two passes of the chalk message, so they are never close to it.
func find_places(track: TrackData, view: TrackView) -> void:
	if track.chalk_spacing <= 0.0:
		return
	var random := RandomNumberGenerator.new()
	random.seed = hash(track.id + " chalk drawings")
	var count := maxi(floori(track.length / track.chalk_spacing), 1)
	for i in count:
		var from_message := (i + 0.5) * track.length / count + random.randf_range(-SHIFT, SHIFT)
		var wanted := fposmod(view.message_at + from_message / view.sample_length(), view.samples)
		var at := RoadChalk.nearest_place(track, view, wanted, LENGTH, REACH)
		if at >= 0.0:
			places.append(at)
	places.sort()


## distance: m since the start of the ride, over all laps.
func follow(distance: float) -> void:
	if places.is_empty():
		return
	while distance > _distance_of(_passed) + LENGTH + GONE_AFTER:
		_passed += 1
		shown = maxi(shown, _passed)
		mesh = null
	if mesh == null and distance > _distance_of(_passed) - SEEN_FROM:
		var place := _passed % places.size()
		mesh = RoadChalk.lay(_view, places[place], OFFSET, Vector2(WIDTH, LENGTH), picture((_first + _passed) % NAMES.size()))
		shown = _passed + 1


## The number of the first drawing for the next ride.
func next() -> int:
	return (_first + shown) % NAMES.size()


## Place of a drawing in the texture.
static func picture(number: int) -> Rect2:
	var size := Vector2(1.0 / COLUMNS, 1.0 / ceilf(float(NAMES.size()) / COLUMNS))
	@warning_ignore("integer_division")
	return Rect2(Vector2(number % COLUMNS, number / COLUMNS) * size, size)


func _distance_of(number: int) -> float:
	@warning_ignore("integer_division")
	return (number / places.size()) * _track.length + places[number % places.size()] * _view.sample_length()
