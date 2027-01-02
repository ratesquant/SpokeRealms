class_name Detail
extends RefCounted
## How much is drawn, as one level for the whole game: 0 is for the slowest computer we support (GT 1030),
## and at the highest one that computer falls to 20 to 30 fps. DetailTuner chooses it after each ride.
## Most of it is `reach`: how many times further away trees, palms, plants and corals are detailed, and
## grass and flowers are seen. The change to a simpler version is soft (shaders/detail.gdshaderinc).

const SOFT := 0.12           # of the distance, to each side of it; as in the shader

const HIGHEST := 8
const MOST_REACH := 8.0      # at the highest level; every level has the same factor to the next
const SHADOWS_TO := 60.0     # m, at level 0
const MOST_SHADOWS_TO := 120.0
const FINE_SHADOWS_FROM := 1  # level, 4096 instead of 2048 pixels
const SMOOTH_EDGES_FROM := 5  # level, 4 samples per pixel instead of 2

## Set before a track is built.
static var level := 0:
	set(value):
		level = clampi(value, 0, HIGHEST)
		reach = pow(MOST_REACH, level / float(HIGHEST))
## Shaders read it too.
static var reach := 1.0:
	set(value):
		reach = value
		RenderingServer.global_shader_parameter_set("detail_reach", value)


## The part that belongs to the view and the sun of a ride.
static func apply_to(viewport: Viewport, sun: DirectionalLight3D) -> void:
	viewport.msaa_3d = Viewport.MSAA_4X if level >= SMOOTH_EDGES_FROM else Viewport.MSAA_2X
	RenderingServer.directional_shadow_atlas_set_size(4096 if level >= FINE_SHADOWS_FROM else 2048, true)
	sun.directional_shadow_max_distance = minf(SHADOWS_TO * sqrt(reach), MOST_SHADOWS_TO)


## Godot measures from the middle of the box, the shader from the foot of each plant: m between them.
## `box`: in the world, around the object or the whole group. `feet`: the places in it.
static func apart_of(box: AABB, feet: Array[Transform3D]) -> float:
	var middle := box.get_center()
	var apart := 0.0
	for foot in feet:
		apart = maxf(apart, middle.distance_to(foot.origin))
	return apart


## Draws an object only where the shader shows any of it. `shown`: m, as in the shader.
static func limit(instance: GeometryInstance3D, shown: Vector2, apart: float) -> void:
	if shown.x > 0.0:
		instance.visibility_range_begin = maxf(0.0, shown.x * reach * (1.0 - SOFT) - apart)
	if shown.y > 0.0:
		instance.visibility_range_end = shown.y * reach * (1.0 + SOFT) + apart


## The ranges of distance in which some of a version is changing, and the one in between where none of it
## is. A shader that leaves out pixels is slower, so it is used only where it must be.
static func parts_of(shown: Vector2, apart: float, is_split := true) -> Array[Dictionary]:
	var from := shown.x * reach
	var to := shown.y * reach
	var first := maxf(0.0, from * (1.0 - SOFT) - apart)
	var last := to * (1.0 + SOFT) + apart if to > 0.0 else 0.0
	var calm_from := from + apart if from > 0.0 else 0.0
	var calm_to := to - apart if to > 0.0 else INF
	if calm_from >= calm_to or not is_split:
		return [{"range": Vector2(first, last), "is_changing": true}]
	var parts: Array[Dictionary] = [{"range": Vector2(calm_from, calm_to if to > 0.0 else 0.0), "is_changing": false}]
	if from > 0.0:
		parts.append({"range": Vector2(first, calm_from), "is_changing": true})
	if to > 0.0:
		parts.append({"range": Vector2(calm_to, last), "is_changing": true})
	return parts


static func box_of(mesh: Mesh, places: Array[Transform3D]) -> AABB:
	var own := mesh.get_aabb()
	var box := places[0] * own
	for place in places:
		box = box.merge(place * own)
	return box
