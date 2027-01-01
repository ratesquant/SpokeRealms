class_name TrackSection
extends Node3D
## A part of the lap with everything that stands beside it. Short tracks have one section.
## Long tracks have many, and only those near the rider exist (see SectionLoader).

const LENGTH := 500.0        # m, about
const ONE_UP_TO := 2000.0    # m, shorter tracks are one section
const PIECE := 40            # objects added to the scene at a time

var number := 0
var count := 1
var from_s := 0.0            # m along the lap
var to_s := 0.0
var from_sample := 0
var to_sample := 0
var key := ""                # makes the random numbers of each section different
var blocks: Array[Vector3i] = []  # of the terrain, see Terrain

var scenery: Scenery
var countryside: Countryside
var leaves: AutumnLeaves     # null without falling leaves
var lamps: StreetLamps
var birds: Birds
var sea_life: SeaLife        # null on land

## The objects in groups, so adding them can be spread over many frames.
var pieces: Array[Node3D] = []


static func divide(track: TrackData) -> Array[TrackSection]:
	var amount := 1 if track.length <= ONE_UP_TO else roundi(track.length / LENGTH)
	var sections: Array[TrackSection] = []
	for i in amount:
		sections.append(create(track, i, amount))
	return sections


static func create(track: TrackData, i: int, amount: int) -> TrackSection:
	var section := TrackSection.new()
	section.number = i
	section.count = amount
	@warning_ignore("integer_division")
	section.from_sample = track.samples() * i / amount
	@warning_ignore("integer_division")
	section.to_sample = track.samples() * (i + 1) / amount
	section.from_s = section.from_sample * track.length / track.samples()
	section.to_s = section.to_sample * track.length / track.samples()
	section.key = " %d" % i if amount > 1 else ""
	return section


func build(track: TrackData, view: TrackView) -> void:
	scenery = Scenery.new()
	add_child(scenery)
	scenery.build(track, view, self)
	countryside = Countryside.new()
	add_child(countryside)
	countryside.build(track, view, scenery.trees, scenery, self)
	view.done("countryside")
	if track.has_falling_leaves() and scenery.trees != null:
		leaves = AutumnLeaves.new()
		add_child(leaves)
		leaves.build(track, view, scenery.trees, self)
	lamps = StreetLamps.new()
	add_child(lamps)
	lamps.build(track, view, scenery.trees, scenery, self)
	birds = Birds.new()
	add_child(birds)
	birds.build(track, view, scenery.trees, scenery, self)
	view.done("details")
	if track.is_sea:
		sea_life = SeaLife.new()
		add_child(sea_life)
		sea_life.build(track, view, self)


## This section's part of an amount for the whole lap.
func share(amount: float) -> int:
	return floori(amount * (number + 1) / count + 1e-6) - floori(amount * number / count + 1e-6)


func length() -> float:
	return to_s - from_s


## True if a place belongs to this section and not to another one that comes near it.
func owns(view: TrackView, at: Vector3) -> bool:
	if count == 1:
		return true
	var sample := view.along_road(at).x
	return sample >= from_sample and sample < to_sample


## Takes all drawn objects out of their parents, into groups of PIECE.
func cut_into_pieces() -> void:
	var group: Node3D = null
	for drawn: Node in find_children("*", "VisualInstance3D", true, false):
		if group == null or group.get_child_count() >= PIECE:
			group = Node3D.new()
			pieces.append(group)
		drawn.get_parent().remove_child(drawn)
		group.add_child(drawn)
