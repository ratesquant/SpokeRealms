class_name SeaTube
extends RefCounted
## The hexagonal tube that keeps the road dry wherever it is lower than the sea: slim ribs, a bar
## along every edge, and panes that can hardly be seen. A wide ring stands at each end.

const ENDS_AT := 0.4         # m, height of the road where the tube ends
const HALF_WIDTH := 4.6      # m, half the width of the hexagon
const MIDDLE := 1.4          # m above the road
const TOP := MIDDLE + HALF_WIDTH * 0.8660254
const RIB_EVERY := 6.25      # m
const PIECE := 100.0         # m of bars and panes in one mesh
const STEP := 2              # samples between two cross sections of them
const BOTTOM := -0.45        # m

const METAL := Color(0.72, 0.86, 0.87, 1.0)
const RING := Color(0.06, 0.40, 0.42, 1.0)
const LAMP := Color(1.0, 0.80, 0.48, 0.0)       # alpha 0 = shines
const RING_LAMP := Color(1.0, 0.52, 0.20, 0.0)

static var _rib: ArrayMesh
static var _ring: ArrayMesh


static func is_needed(road_height: float) -> bool:
	return road_height < ENDS_AT


## Corners from the ground on the right, over the top, to the ground on the left.
static func corners(larger := 0.0) -> PackedVector2Array:
	var a := HALF_WIDTH + larger
	var ground := a - (MIDDLE - BOTTOM) / 1.7320508
	var top := MIDDLE + a * 0.8660254
	return PackedVector2Array([Vector2(ground, BOTTOM), Vector2(a, MIDDLE), Vector2(a / 2.0, top),
			Vector2(-a / 2.0, top), Vector2(-a, MIDDLE), Vector2(-ground, BOTTOM)])


## Half the inner width of the tube y m above the road; 0 above its top.
static func half_width_at(y: float) -> float:
	if y >= TOP:
		return 0.0
	return HALF_WIDTH - absf(y - MIDDLE) / 1.7320508


## Adds the tube to a section of the track.
static func build(section: TrackSection, view: TrackView) -> void:
	var road := view.road
	var ribs: Array[Transform3D] = []
	var rib_samples := RIB_EVERY / road.spacing
	for k in range(ceili(section.from_sample / rib_samples), ceili(section.to_sample / rib_samples)):
		if is_needed(road.height_at(k * rib_samples)):
			ribs.append(_place(view, k * rib_samples))
	if _rib == null:
		_rib = _hexagon(0.0, Vector2(0.085, 0.11), METAL, LAMP)
		_ring = _hexagon(0.34, Vector2(0.75, 1.1), RING, RING_LAMP)
	var step := maxi(1, roundi(PIECE / RIB_EVERY))
	for i in range(0, ribs.size(), step):
		_add(section, view, _rib, ribs.slice(i, i + step))
	var rings: Array[Transform3D] = []
	for i in range(section.from_sample, section.to_sample):
		if is_needed(road.height_at(i)) != is_needed(road.height_at(i + 1)):
			rings.append(_place(view, i + 0.5))
	_add(section, view, _ring, rings)
	var piece := maxi(STEP, roundi(PIECE / road.spacing / STEP) * STEP)
	for from in range(section.from_sample, section.to_sample, piece):
		_add_panes(section, view, from, mini(from + piece, section.to_sample))


static func _place(view: TrackView, sample: float) -> Transform3D:
	var at := view.road.plan_at(sample, 0.0)
	return Transform3D(view.facing(sample), Vector3(at.x, view.road.height_at(sample), at.y))


static func _add(section: TrackSection, _view: TrackView, mesh: Mesh, places: Array[Transform3D]) -> void:
	var group := TrackView.add_group(section, mesh, places, 0.0, false)
	if group != null:
		group.material_override = SeaLook.shared("frame", SeaLook.FRAME)


## The panes and the bars along their edges.
static func _add_panes(section: TrackSection, view: TrackView, from: int, to: int) -> void:
	var shape := corners()
	var glass := SurfaceTool.new()
	var bars := SurfaceTool.new()
	for tool: SurfaceTool in [glass, bars]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var is_empty := true
	for i in range(from, to, STEP):
		var next := mini(i + STEP, to)
		if not is_needed(view.road.height_at(i)) or not is_needed(view.road.height_at(next)):
			continue
		is_empty = false
		var a := _place(view, i)
		var b := _place(view, next)
		var along := i * view.road.spacing
		var further := next * view.road.spacing
		var around := 0.0
		for k in shape.size() - 1:
			var width := shape[k].distance_to(shape[k + 1])
			var outward := Vector3(shape[k + 1].y - shape[k].y, shape[k].x - shape[k + 1].x, 0.0).normalized()
			_quad(glass, [_at(a, shape[k]), _at(a, shape[k + 1]), _at(b, shape[k + 1]), _at(b, shape[k])],
					a.basis * outward, Color.WHITE, [Vector2(around, along), Vector2(around + width, along),
					Vector2(around + width, further), Vector2(around, further)])
			around += width
		for k in range(1, shape.size() - 1):
			const HALF := 0.032
			var square: Array[Vector2] = [Vector2(-HALF, -HALF), Vector2(HALF, -HALF), Vector2(HALF, HALF), Vector2(-HALF, HALF)]
			for side in 4:
				var p := shape[k] + square[side]
				var q := shape[k] + square[(side + 1) % 4]
				var outward := Vector3(q.y - p.y, p.x - q.x, 0.0).normalized()
				_quad(bars, [_at(a, p), _at(a, q), _at(b, q), _at(b, p)], a.basis * outward, METAL, [])
	if is_empty:
		return
	for part: Array in [[glass, "glass", SeaLook.GLASS], [bars, "frame", SeaLook.FRAME]]:
		var instance := MeshInstance3D.new()
		instance.mesh = part[0].commit()
		instance.material_override = SeaLook.shared(part[1], part[2])
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		section.add_child(instance)


static func _at(place: Transform3D, point: Vector2) -> Vector3:
	return place * Vector3(point.x, point.y, 0.0)


## A hexagonal frame of beams. size: of a beam, outward and along the road.
static func _hexagon(larger: float, size: Vector2, color: Color, lamp: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer := corners(larger + size.x / 2.0)
	var inner := corners(larger - size.x / 2.0)
	for k in outer.size() - 1:
		_beam(st, [inner[k], inner[k + 1], outer[k + 1], outer[k]], size.y / 2.0, color)
		if k == 1 or k == 3:  # a strip of light on both slanting sides
			var from := inner[k].lerp(inner[k + 1], 0.32)
			var to := inner[k].lerp(inner[k + 1], 0.68)
			var inward := (Vector2(0, MIDDLE) - (from + to) / 2.0).normalized() * 0.03
			_beam(st, [from + inward, to + inward, to, from], size.y * 0.22, lamp)
	return st.commit()


## A bar with four corners seen along the road, `half` m to both sides.
static func _beam(st: SurfaceTool, shape: Array, half: float, color: Color) -> void:
	for i in 4:
		var p: Vector2 = shape[i]
		var q: Vector2 = shape[(i + 1) % 4]
		_quad(st, [Vector3(p.x, p.y, half), Vector3(q.x, q.y, half), Vector3(q.x, q.y, -half), Vector3(p.x, p.y, -half)],
				Vector3(p.y - q.y, q.x - p.x, 0.0).normalized(), color, [])
	for z: float in [-half, half]:
		_quad(st, [Vector3(shape[0].x, shape[0].y, z), Vector3(shape[1].x, shape[1].y, z),
				Vector3(shape[2].x, shape[2].y, z), Vector3(shape[3].x, shape[3].y, z)], Vector3(0, 0, signf(z)), color, [])


## Turned so that its front is on the side of `normal`.
static func _quad(st: SurfaceTool, points: Array, normal: Vector3, color: Color, uvs: Array) -> void:
	var is_front := (points[2] - points[0] as Vector3).cross(points[1] - points[0]).dot(normal) > 0.0
	for i: int in ([0, 1, 2, 0, 2, 3] if is_front else [0, 2, 1, 0, 3, 2]):
		st.set_normal(normal)
		st.set_color(color)
		if not uvs.is_empty():
			st.set_uv(uvs[i])
		st.add_vertex(points[i])
