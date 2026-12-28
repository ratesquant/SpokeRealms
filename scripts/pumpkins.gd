class_name Pumpkins
extends Node3D
## Fields of ripe pumpkins beside the road, for stretches with a `pumpkin_count`.

const VISIBLE := 110.0       # m
const NEAREST := 4.7         # m from the centre line
const FURTHEST := 15.0
const APART := 0.75          # m between the middles
const CHUNK := 50.0          # m of the lap drawn as one piece
const SIDES := 20
const ROWS := 5
const RIBS := 10
const COLORS: Array[Color] = [Color("d9661a"), Color("e08a24"), Color("a9502a")]
const STALK := Color("5d6b32")

static var _meshes: Array[ArrayMesh] = []

## For the tests.
var placed: Array[Transform3D] = []

var _grid := PlaceGrid.new()


func build(track: TrackData, view: TrackView, scenery: Scenery, part: TrackSection) -> void:
	for zone in track.zones:
		var from := maxf(zone.from * view.samples, part.from_sample)
		var to := minf(zone.to * view.samples, part.to_sample)
		if zone.pumpkin_count > 0 and to > from:
			_plant(track, view, scenery, part, zone, from, to)


func _plant(track: TrackData, view: TrackView, scenery: Scenery, part: TrackSection, zone: TrackZone,
		from: float, to: float) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash("%s pumpkins %.4f%s" % [track.id, zone.from, part.key])
	var wanted := roundi(zone.pumpkin_count * (to - from) / ((zone.to - zone.from) * view.samples))
	var groups: Dictionary[Vector2i, Array] = {}  # by color and chunk
	var count := 0
	for attempt in 10 * wanted:
		if count >= wanted:
			break
		var sample := random.randf_range(from, to)
		var offset := lerpf(NEAREST, FURTHEST, random.randf() ** 1.4) * (1.0 if random.randf() < 0.5 else -1.0)
		if view.distance_to_bridge(sample) < 6.0 or not view.is_free(sample, offset):
			continue
		var at := view.ground_at(sample, offset)
		if scenery.is_at_house(at, true, 0.6) or _is_taken(at):
			continue
		var size := random.randf_range(0.20, 0.42)
		var tilt := Basis(Vector3.RIGHT, random.randf_range(-0.25, 0.25))
		var place := Transform3D(Basis(Vector3.UP, random.randf() * TAU) * tilt * Basis.from_scale(
				Vector3(size, size * random.randf_range(0.7, 1.0), size)), at)
		_grid.add(at, placed.size())
		placed.append(place)
		count += 1
		var key := Vector2i(random.randi() % COLORS.size(), int(sample * view.sample_length() / CHUNK))
		groups.get_or_add(key, [] as Array[Transform3D]).append(place)
	for key in groups:
		TrackView.add_group(self, _mesh(key.x), groups[key], VISIBLE, true)


func _is_taken(at: Vector3) -> bool:
	for i in _grid.near(at):
		if placed[i].origin.distance_to(at) < APART:
			return true
	return false


## One m in radius, standing on the ground, with ribs and a stalk.
static func _mesh(kind: int) -> ArrayMesh:
	if _meshes.is_empty():
		for color in COLORS:
			_meshes.append(_make(color))
	return _meshes[kind]


static func _make(color: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var point := func(row: int, side: int) -> Vector3:
		var up := lerpf(-1.1, PI / 2.0, float(row) / ROWS)
		var angle := TAU * side / SIDES
		var rib := 1.0 - 0.10 * (0.5 - 0.5 * cos(RIBS * angle))
		var dent := 1.0 - 0.22 * maxf(0.0, sin(up)) ** 6  # sunk around the stalk
		return Vector3(cos(angle) * cos(up) * rib, (sin(up) * dent + 0.85) * 0.8, sin(angle) * cos(up) * rib)
	for row in ROWS:
		for side in SIDES:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var in_groove := (side + corner.y) % 2 == 1
				st.set_color(color.darkened(0.30 if in_groove else 0.0).darkened(0.25 * (1.0 - float(row + corner.x) / ROWS)))
				st.add_vertex(point.call(row + corner.x, side + corner.y))
	for side in 4:
		var a := Vector3(0.10, 0, 0).rotated(Vector3.UP, -TAU * side / 4.0)
		var b := Vector3(0.10, 0, 0).rotated(Vector3.UP, -TAU * (side + 1) / 4.0)
		var top := Vector3(0.08, 1.62, 0.0)
		for corner: Vector3 in [a + Vector3(0, 1.2, 0), top + a * 0.5, top + b * 0.5,
				a + Vector3(0, 1.2, 0), top + b * 0.5, b + Vector3(0, 1.2, 0)]:
			st.set_color(STALK)
			st.add_vertex(corner)
	st.index()
	st.generate_normals()
	st.set_material(LowPoly.material())
	return st.commit()
