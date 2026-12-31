class_name Rainbow
extends MeshInstance3D
## The one rainbow of a track (rainbow.gdshader). It stands at a fixed place in the landscape and
## always faces the rider, like a real one. It fades in and out on one stretch of the lap.

const BEFORE := 280.0        # m of road before `rainbow_at` where it begins to show
const AFTER := 170.0         # m after it where it is gone
const FADE := 110.0          # m of road to fade in or out
const BAND := 0.13           # width of the colors, share of the radius
const STRENGTH := 0.42
const SEGMENTS := 72
const SUNK := 0.12           # share of the radius, its middle is at most this far below the road
const BELOW := 0.5           # rad, each end goes on below its middle, because the land is not flat
const FROM_BRIDGE := Vector2(-120.0, 330.0)  # m along the road from the bridge, too near for a rainbow

var at_sample := 0.0

var _view: TrackView
var _material: ShaderMaterial


func build(track: TrackData, view: TrackView) -> void:
	visible = false
	_view = view
	if track.rainbow_at < 0.0:
		return
	at_sample = track.rainbow_at * view.samples
	var from := view.road.plan_at(at_sample, 0.0)
	var ahead := Vector2(0, -1).rotated(-view.road.yaw_at(at_sample))
	var middle := from + ahead * track.rainbow_distance
	var foot := ahead.orthogonal() * track.rainbow_radius
	var land := minf(view.terrain.height(middle - foot), view.terrain.height(middle + foot))
	# Seen from a mountain, most of it would be below the horizon.
	var road := view.road.height_at(at_sample)
	position = Vector3(middle.x, clampf(land, road - SUNK * track.rainbow_radius, road), middle.y)
	mesh = _arch(track.rainbow_radius)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material = ShaderMaterial.new()
	_material.shader = preload("res://shaders/rainbow.gdshader")
	material_override = _material


## How well it can be seen from a place on the lap: 0 to 1.
func strength_at(sample: float) -> float:
	if _material == null:
		return 0.0
	var past := (sample - at_sample) * _view.sample_length()
	if _view.road.is_loop:
		var lap := _view.samples * _view.sample_length()
		past = fposmod(past + lap / 2.0, lap) - lap / 2.0
	return smoothstep(-BEFORE, -BEFORE + FADE, past) * (1.0 - smoothstep(AFTER - FADE, AFTER, past))


## fog: 0 outside a fog bank to 1 in the middle of one. dusk: 1 when it is dark for the fireworks.
func follow(sample: float, eye: Vector3, fog: float, dusk := 0.0) -> void:
	var strength := strength_at(sample) * (1.0 - 0.85 * fog) * (1.0 - dusk)
	visible = strength > 0.004
	if visible:
		rotation.y = atan2(eye.x - position.x, eye.z - position.z)
		_material.set_shader_parameter("strength", strength * STRENGTH)


## The best place on a track for one: riding away from the sun, on level road or downhill, and
## not in front of the bridge. Share of the lap. to_sun: direction towards the sun.
static func find_place(view: TrackView, to_sun: Vector3) -> float:
	var away := Vector2(-to_sun.x, -to_sun.z).normalized()
	var best := -1.0
	var most := -INF
	var step := maxi(1, roundi(10.0 / view.sample_length()))
	for i in range(0, view.samples, step):
		var s := i * view.sample_length()
		if not view.road.is_loop and (s < BEFORE or s > view.samples * view.sample_length() - AFTER):
			continue
		if view.road.is_repeated(i) or is_hidden_by_bridge(view, i):
			continue
		var forward := view.road.forward(i)
		# Straight road ahead shows it longer.
		var later := view.road.forward(view.wrap_sample(i + 60.0 / view.sample_length()))
		var worth := Vector2(forward.x, forward.z).dot(away) + 0.5 * Vector2(later.x, later.z).dot(away) - 3.0 * maxf(forward.y, 0.0)
		if worth > most:
			most = worth
			best = float(i) / view.samples
	return best


## True if the bridge is between the rider and the rainbow, or right behind the rider.
static func is_hidden_by_bridge(view: TrackView, sample: float) -> bool:
	for s in range(int(FROM_BRIDGE.x), int(FROM_BRIDGE.y), 10):
		if view.distance_to_bridge(view.wrap_sample(sample + s / view.sample_length())) < 10.0:
			return true
	return false


## Upright half ring, open to +Z. UV.x: along it, from one end to the other. UV.y: 0 at the inner
## edge of the colors to 1 at the outer one, below 0 for the bright sky inside. UV2.x: height / radius.
static func _arch(radius: float) -> ArrayMesh:
	var rows: Array[float] = [-1.6, 0.0, 1.0]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGMENTS + 1:
		var along := float(i) / SEGMENTS
		var angle := lerpf(-BELOW, PI + BELOW, along)
		for row in rows:
			var out := Vector3(cos(angle), sin(angle), 0) * (1.0 + (row - 1.0) * BAND)
			st.set_uv(Vector2(along, row))
			st.set_uv2(Vector2(out.y, 0))
			st.add_vertex(out * radius)
	for i in SEGMENTS:
		for k in rows.size() - 1:
			var a := i * rows.size() + k
			var b := a + rows.size()
			for index: int in [a, a + 1, b, b, a + 1, b + 1]:
				st.add_index(index)
	return st.commit()
