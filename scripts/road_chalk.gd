class_name RoadChalk
## What all chalk on the road shares: where there is room for it, a flat mesh that follows the
## asphalt exactly, and the look of chalk.

const FOLDER := "res://textures/chalk"
const FROM_START := 25.0     # m without chalk on both sides of the start line
const STRAIGHT := 1.0 / 40.0 # 1/m, no chalk in tighter bends


## Only on an ordinary piece of road, away from the start and the bridge.
static func is_place(track: TrackData, view: TrackView, sample: float, length: float) -> bool:
	var step := view.sample_length()
	var end := sample + length / step
	if sample * step < FROM_START or track.length - end * step < FROM_START:
		return false
	for i in range(floori(sample), ceili(end) + 1):
		if view.road.is_joined(i) or view.road.is_repeated(i) or view.distance_to_bridge(i) < 8.0 \
				or absf(view.road.curvature_at(i)) > STRAIGHT:
			return false
	return true


## The free place nearest to `wanted`, at most `reach` m away, or -1.
static func nearest_place(track: TrackData, view: TrackView, wanted: float, length: float, reach: float) -> float:
	for step in int(reach / view.sample_length()):
		for side: int in [-1, 1]:
			if is_place(track, view, wanted + side * step, length):
				return wanted + side * step
	return -1.0


## A flat picture that lies exactly on the asphalt. sample: where its near end is. offset: m to the
## right of the middle of the road. uv: its place in the texture, with the top at the far end.
static func lay(view: TrackView, sample: float, offset: float, size: Vector2, uv := Rect2(0, 0, 1, 1)) -> ArrayMesh:
	var road := view.road
	var end := sample + size.y / road.spacing
	# The road is flat between samples, so there must be a row at each of them.
	var rows := PackedFloat64Array([sample])
	for i in range(floori(sample) + 1, ceili(end)):
		rows.append(i)
	rows.append(end)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in rows:
		var right := road.right(row)
		st.set_normal(Vector3(right.x, 0, right.y).cross(road.forward(int(row))).normalized())
		for side in 2:
			st.set_uv(uv.position + Vector2(side, 1.0 - (row - sample) / (end - sample)) * uv.size)
			st.set_uv2(Vector2((side - 0.5) * size.x, row * road.spacing))
			st.add_vertex(_on_road(road, row, offset + (side - 0.5) * size.x))
	for k in rows.size() - 1:
		for corner: int in [0, 2, 3, 0, 3, 1]:
			st.add_index(2 * k + corner)
	return st.commit()


## Between two samples the asphalt is a straight line between their points.
static func _on_road(road: RoadLine, sample: float, offset: float) -> Vector3:
	var i := floori(sample)
	var at := road.plan_at(i, offset).lerp(road.plan_at(i + 1, offset), sample - i)
	return Vector3(at.x, lerpf(road.height_at(i), road.height_at(i + 1), sample - i) + 0.004, at.y)


static func material(track: TrackData, drawing: Texture2D) -> ShaderMaterial:
	var look: Dictionary = RoadSurface.TEXTURES[track.road_texture]
	var chalk := ShaderMaterial.new()
	chalk.shader = preload("res://shaders/chalk.gdshader")
	chalk.render_priority = -1  # below mist and everything else that is transparent
	chalk.set_shader_parameter("drawing", drawing)
	chalk.set_shader_parameter("road_map", load("%s/%s/color.jpg" % [RoadSurface.FOLDER, track.road_texture]))
	chalk.set_shader_parameter("tile_size", look["tile_size"])
	chalk.set_shader_parameter("road_average", look["average"] / look["brightness"])
	chalk.set_shader_parameter("glow", 0.32 if track.evening else 0.0)
	return chalk
