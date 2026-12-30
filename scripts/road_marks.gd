class_name RoadMarks
extends MeshInstance3D
## Harmless marks on the asphalt: repair patches, worn spots, stains and tire marks. Flat pictures
## that follow the road exactly, all in one mesh per section. The pictures are made by
## tools/make_road_marks.gd.

const BRIGHTNESS := 0.2      # average of the asphalt in the picture, linear
const FROM_START := 25.0     # m without marks on both sides of the start line
const FROM_MESSAGE := 14.0   # m, from a chalk message
const STRAIGHT := 1.0 / 40.0 # 1/m, no marks in tighter bends
const MIDDLE := 0.1          # m, clear of the line in the middle and of the line at the edge
const EDGE := 2.62

## Place in the picture, smallest and largest size in m (across, along), how often, how clearly
## it shows (least and most), how bright it is next to the road, and whether it may be turned by half.
const KINDS: Dictionary[String, Dictionary] = {
	"patch": {"uv": [Rect2(0, 0, 0.5, 0.5)], "size": [Vector2(1.3, 1.3), Vector2(2.0, 2.2)],
			"often": 3.0, "clear": Vector2(0.8, 0.95), "tone": Vector2(1.3, 1.6), "turns": true},
	"new_patch": {"uv": [Rect2(0.5, 0, 0.25, 0.5)], "size": [Vector2(1.1, 2.2), Vector2(1.7, 4.0)],
			"often": 2.5, "clear": Vector2(0.8, 0.95), "tone": Vector2(0.5, 0.65), "turns": true},
	"worn": {"uv": [Rect2(0.75, 0, 0.125, 0.5), Rect2(0.875, 0, 0.125, 0.5)],
			"size": [Vector2(0.45, 1.8), Vector2(0.7, 3.0)], "often": 2.5, "clear": Vector2(0.6, 0.85), "tone": Vector2(1.4, 1.7), "turns": true},
	"stain": {"uv": [Rect2(0, 0.5, 0.25, 0.25), Rect2(0.25, 0.5, 0.25, 0.25), Rect2(0.5, 0.5, 0.25, 0.25), Rect2(0.75, 0.5, 0.25, 0.25)],
			"size": [Vector2(0.9, 1.0), Vector2(1.9, 2.4)], "often": 4.0, "clear": Vector2(0.8, 1.0), "tone": Vector2.ONE, "turns": true},
	"tire": {"uv": [Rect2(0, 0.75, 0.125, 0.25), Rect2(0.125, 0.75, 0.125, 0.25), Rect2(0.25, 0.75, 0.125, 0.25), Rect2(0.375, 0.75, 0.125, 0.25)],
			"size": [Vector2(0.28, 6.0), Vector2(0.32, 13.0)], "often": 2.5, "clear": Vector2(0.75, 1.0), "tone": Vector2.ONE, "turns": false},
}
const WHEELS_APART := 1.45   # m, of a car

## One per mark, for the tests: kind, sample where it begins, offset of its middle, size.
var placed: Array[Dictionary] = []


func build(track: TrackData, view: TrackView, part: TrackSection) -> void:
	if track.road_mark_spacing <= 0.0:
		return
	var random := RandomNumberGenerator.new()
	random.seed = hash(track.id + " road marks" + part.key)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := ""
	for i in roundi(part.length() / track.road_mark_spacing):
		var kind := _choose(random)
		if kind == last:
			kind = _choose(random)
		var look := KINDS[kind]
		var share := random.randf()
		var size: Vector2 = look["size"][0].lerp(look["size"][1], share)
		var width := size.x if kind != "tire" else size.x + WHEELS_APART
		for attempt in 12:
			var sample := part.from_sample + (i + random.randf()) * track.road_mark_spacing / view.sample_length()
			var side := 1.0 if random.randf() < 0.5 else -1.0
			var offset := side * random.randf_range(MIDDLE + width / 2.0, EDGE - width / 2.0)
			if not is_place(track, view, sample, size.y, part):
				continue
			_add(st, view, kind, sample, offset, size, random)
			placed.append({"kind": kind, "sample": sample, "offset": offset, "size": Vector2(width, size.y)})
			last = kind
			break
	if placed.is_empty():
		return
	mesh = st.commit()
	material_override = _material(track)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Only on an ordinary piece of road, away from the start, the bridge and the chalk message.
static func is_place(track: TrackData, view: TrackView, sample: float, length: float, part: TrackSection = null) -> bool:
	var step := view.sample_length()
	var end := sample + length / step
	if sample < 0.0 or end > view.samples or (part != null and (sample < part.from_sample or end > part.to_sample)):
		return false
	if sample * step < FROM_START or track.length - end * step < FROM_START:
		return false
	for i in range(floori(sample), ceili(end) + 1):
		if view.road.is_joined(i) or view.road.is_repeated(i) or view.distance_to_bridge(i) < 8.0 \
				or absf(view.road.curvature_at(i)) > STRAIGHT:
			return false
		if part != null and view.message_at >= 0.0 and absf(i - view.message_at) * step < FROM_MESSAGE:
			return false
	return true


## Adds a flat picture that lies exactly on the asphalt. sample: where its near end is. uv: its
## place in the texture, with the top at the far end. drift: m to the right at the far end.
static func lay(st: SurfaceTool, view: TrackView, sample: float, offset: float, size: Vector2, uv: Rect2,
		color := Color.WHITE, drift := 0.0) -> void:
	var road := view.road
	var end := sample + size.y / road.spacing
	# The road is flat between samples, so there must be a row at each of them.
	var rows := PackedFloat64Array([sample])
	for i in range(floori(sample) + 1, ceili(end)):
		rows.append(i)
	rows.append(end)
	var points: Array[Vector3] = []
	for row in rows:
		var share := (row - sample) / (end - sample)
		for side: float in [-0.5, 0.5]:
			points.append(_on_road(road, row, offset + side * size.x + drift * share * share))
	for k in rows.size() - 1:
		for corner: int in [0, 2, 3, 0, 3, 1]:
			var i := 2 * k + corner
			@warning_ignore("integer_division")
			var row := rows[i / 2]
			var right := road.right(row)
			var share := (row - sample) / (end - sample)
			st.set_color(color)
			st.set_uv(uv.position + Vector2(i % 2, 1.0 - share) * uv.size)
			st.set_uv2(Vector2((i % 2 - 0.5) * size.x, row * road.spacing))
			st.set_normal(Vector3(right.x, 0, right.y).cross(road.forward(int(row))).normalized())
			st.set_tangent(Plane(right.x, 0.0, right.y, 1.0))
			st.add_vertex(points[i])


## Between two samples the asphalt is a straight line between their points.
static func _on_road(road: RoadLine, sample: float, offset: float) -> Vector3:
	var i := floori(sample)
	var from := road.plan_at(i, offset)
	var to := road.plan_at(i + 1, offset)
	var at := from.lerp(to, sample - i)
	return Vector3(at.x, lerpf(road.height_at(i), road.height_at(i + 1), sample - i) + 0.004, at.y)


static func _add(st: SurfaceTool, view: TrackView, kind: String, sample: float, offset: float,
		size: Vector2, random: RandomNumberGenerator) -> void:
	var look := KINDS[kind]
	var uv: Rect2 = look["uv"][random.randi() % look["uv"].size()]
	if look["turns"] and random.randf() < 0.5:
		uv = Rect2(uv.end, -uv.size)
	var tone := random.randf_range(look["tone"].x, look["tone"].y)
	# Half, because a vertex color cannot be above 1.
	var color := Color(0.5 * tone, 0.5 * tone, 0.5 * tone, random.randf_range(look["clear"].x, look["clear"].y))
	if kind != "tire":
		lay(st, view, sample, offset, size, uv, color)
		return
	var drift := random.randf_range(0.0, 0.2) * -signf(offset)
	for wheel: float in [-0.5, 0.5]:
		lay(st, view, sample, offset + wheel * WHEELS_APART, size, uv, color, drift)


static func _choose(random: RandomNumberGenerator) -> String:
	var total := 0.0
	for kind in KINDS:
		total += KINDS[kind]["often"]
	var number := random.randf() * total
	for kind in KINDS:
		number -= KINDS[kind]["often"]
		if number < 0.0:
			return kind
	return KINDS.keys()[0]


static func _material(track: TrackData) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/road_mark.gdshader")
	material.render_priority = -1  # below mist and everything else that is transparent
	material.set_shader_parameter("marks_map", preload("res://textures/road_marks/marks.png"))
	material.set_shader_parameter("marks_normal", preload("res://textures/road_marks/marks_normal.png"))
	material.set_shader_parameter("shade", RoadSurface.TEXTURES[track.road_texture]["average"] / BRIGHTNESS)
	return material
