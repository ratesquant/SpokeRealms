extends SceneTree
## Makes the sailing boat of Reefhaven from the "Sailboat" of Mint (see models/sea/SOURCE.txt): real
## size, bow towards -z, the surface of the water at height 0. Its white sails and thin ropes are left
## out, and sails for shaders/sea/boat.gdshader, a boom and a keel are added.
## The hull of the model is flat below and hardly reaches into the water, so it gets a belly of ours
## and sits deeper: seen from the tube, a boat must not float on top of the water.
## Only needed after changing this script:
## godot --headless --path <project> --script res://tools/convert_boat.gd -- <folder>/white-sailboat.glb

const SCALE := 7.7           # m per unit in the file: a hull of 12 m
const WATERLINE := -0.825    # in the file, where the dark paint ends
const MAST := 0.066          # in the file, towards the bow
const MOST := 4200           # triangles
const PICTURE := 1024

const MAIN_FOOT := Vector2(-0.38, 3.0)  # m, lower front corner: z and height
const MAIN_TOP := 13.1
const MAIN_LENGTH := 4.85
const FORE_FOOT := Vector2(-5.3, 1.85)
const FORE_TOP := Vector2(-0.72, 12.2)
const FORE_BACK := Vector2(-0.75, 2.25)  # lower back corner
const SINK := 0.3            # m, deeper in the water than the model; the heights above do not know it
## Below the hull: z, half the width, and how deep it goes below BELLY_TOP (m).
const BELLY: Array[Vector3] = [Vector3(-5.45, 0.02, 0.05), Vector3(-5.0, 0.22, 0.34), Vector3(-4.0, 0.44, 0.62),
		Vector3(-2.5, 0.60, 0.86), Vector3(-1.0, 0.76, 0.99), Vector3(0.5, 0.92, 1.0), Vector3(2.0, 1.05, 0.88),
		Vector3(3.5, 1.10, 0.66), Vector3(4.7, 1.05, 0.42), Vector3(5.5, 0.95, 0.22)]
const BELLY_TOP := 0.25
const ACROSS := 8
const UP := 12

var _st := SurfaceTool.new()


func _initialize() -> void:
	var state := GLTFState.new()
	if GLTFDocument.new().append_from_file(OS.get_cmdline_user_args()[0], state) != OK:
		push_error("Could not read the boat")
		quit(1)
		return
	var image: Image = state.get_images()[0].get_image()
	image.decompress()
	image.resize(PICTURE, PICTURE, Image.INTERPOLATE_LANCZOS)
	image.save_jpg("res://textures/sea/yacht_color.jpg", 0.9)
	var arrays: Array = state.get_meshes()[0].mesh.get_surface_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in range(0, index.size(), 3):
		var at := Vector2i(uvs[index[i]] * PICTURE).clamp(Vector2i.ZERO, Vector2i.ONE * (PICTURE - 1))
		if not _is_rigging(points[index[i]], points[index[i + 1]], points[index[i + 2]], image.get_pixelv(at)):
			kept.append_array([index[i], index[i + 1], index[i + 2]])
	for i in points.size():
		points[i] = Vector3(-points[i].x, points[i].y - WATERLINE, -points[i].z) * SCALE
		normals[i] = Vector3(-normals[i].x, normals[i].y, -normals[i].z)
	var full: Array = []
	full.resize(Mesh.ARRAY_MAX)
	full[Mesh.ARRAY_VERTEX] = points
	full[Mesh.ARRAY_NORMAL] = normals
	full[Mesh.ARRAY_TEX_UV] = uvs
	full[Mesh.ARRAY_INDEX] = kept
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, full)
	mesh.generate_lods(60.0, -1.0, [])
	var all := kept.size() / 3
	for lod in mesh.get_surface_lod_count(0):
		if kept.size() / 3 <= MOST:
			break
		kept = mesh.get_surface_lod_indices(0, lod)
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in kept:
		_corner(points[i], normals[i], uvs[i], Vector2.ZERO)
	_add_sail(1.0, func(up: float) -> Vector2: return Vector2(MAIN_FOOT.x, lerpf(MAIN_FOOT.y, MAIN_TOP, up)),
			func(up: float) -> Vector2: return Vector2(MAIN_FOOT.x + MAIN_LENGTH * (1.0 - up + 0.34 * up * (1.0 - up)) + 0.06, lerpf(MAIN_FOOT.y, MAIN_TOP, up)))
	_add_sail(2.0, func(up: float) -> Vector2: return FORE_FOOT.lerp(FORE_TOP, up),
			func(up: float) -> Vector2: return FORE_BACK.lerp(FORE_TOP + Vector2(0.05, 0), up) - Vector2(0.5 * up * (1.0 - up), 0))
	_add_boom()
	_add_belly()
	_add_keel()
	_st.index()
	var boat := _st.commit()
	print("yacht: %d triangles of %d, %s" % [_st.commit_to_arrays()[Mesh.ARRAY_INDEX].size() / 3, all, boat.get_aabb()])
	ResourceSaver.save(boat, "res://models/sea/yacht.res", ResourceSaver.FLAG_COMPRESS)
	quit()


## Sails, boom and ropes, but not the mast.
func _is_rigging(a: Vector3, b: Vector3, c: Vector3, color: Color) -> bool:
	var low := minf(a.y, minf(b.y, c.y))
	var middle := (a + b + c) / 3.0
	var is_mast := [a, b, c].all(func(p: Vector3) -> bool: return Vector2(p.x, p.z - MAST).length() < 0.021)
	if is_mast and color.v < 0.5:
		return false
	if low > -0.50:
		return true
	# The foresail reaches lower, in front of the mast.
	var foot := remap(middle.z, MAST, 0.70, -0.585, -0.625)
	return middle.z > MAST + 0.01 and middle.z < 0.72 and middle.y > foot and absf(middle.x) < 0.135 \
			and color.v > 0.6 and color.s < 0.15


func _corner(at: Vector3, normal: Vector3, uv: Vector2, part: Vector2) -> void:
	_st.set_normal(normal)
	_st.set_uv(uv)
	_st.set_uv2(part)
	_st.add_vertex(at - Vector3(0, SINK, 0))


## front, back: z and height of its edges, from 0 below to 1 above. The shader moves it to the side.
func _add_sail(part: float, front: Callable, back: Callable) -> void:
	for row in UP:
		for column in ACROSS:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var up := float(row + corner.y) / UP
				var across := float(column + corner.x) / ACROSS
				var from: Vector2 = front.call(up)
				var at := from.lerp(back.call(up), across)
				_corner(Vector3(0, at.y, at.x), Vector3.RIGHT, Vector2(across, up), Vector2(part, at.x - from.x))


func _add_boom() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.13, 0.17, MAIN_LENGTH + 0.2)
	var arrays := box.get_mesh_arrays()
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		var at: Vector3 = arrays[Mesh.ARRAY_VERTEX][i] + Vector3(0, MAIN_FOOT.y - 0.12, MAIN_FOOT.x + MAIN_LENGTH / 2.0)
		_corner(at, arrays[Mesh.ARRAY_NORMAL][i], Vector2.ZERO, Vector2(3.0, at.z - MAIN_FOOT.x))


## Half an ellipse below every place of BELLY, closed at the stern.
func _add_belly() -> void:
	var around := 12
	var point := func(row: int, i: int) -> Vector3:
		var angle := PI * i / around
		return Vector3(cos(angle) * BELLY[row].y, BELLY_TOP - sin(angle) * BELLY[row].z, BELLY[row].x)
	var normal := func(row: int, i: int) -> Vector3:
		var along: Vector3 = point.call(mini(row + 1, BELLY.size() - 1), i) - point.call(maxi(row - 1, 0), i)
		var across: Vector3 = point.call(row, mini(i + 1, around)) - point.call(row, maxi(i - 1, 0))
		return along.cross(across).normalized()
	for row in BELLY.size() - 1:
		for i in around:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				_corner(point.call(row + corner.y, i + corner.x), normal.call(row + corner.y, i + corner.x), Vector2.ZERO, Vector2.ZERO)
	for i in range(1, around - 1):
		for k: int in [0, i, i + 1]:
			_corner(point.call(BELLY.size() - 1, k), Vector3.BACK, Vector2.ZERO, Vector2.ZERO)


## A fin with a heavy bulb. Its color comes from the shader, like all paint below the water.
func _add_keel() -> void:
	# height, z of the front and of the back, half the thickness
	var rows: Array[Vector4] = [Vector4(-0.6, -1.25, 0.95, 0.13), Vector4(-1.6, -0.75, 0.75, 0.09)]
	_loft(rows, 10)
	var ball := SphereMesh.new()
	ball.radius = 0.2
	ball.height = 0.4
	ball.radial_segments = 10
	ball.rings = 6
	var arrays := ball.get_mesh_arrays()
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		var at: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
		_corner(Vector3(at.x, at.y, at.z * 5.0) + Vector3(0, -1.7, 0.05), (arrays[Mesh.ARRAY_NORMAL][i] * Vector3(1, 1, 0.2)).normalized(), Vector2.ZERO, Vector2.ZERO)


func _loft(rows: Array[Vector4], corners: int) -> void:
	for i in corners:
		for step: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
			var angle := TAU * (i + step.x) / corners
			var row := rows[step.y]
			var at := Vector3(sin(angle) * row.w, row.x, lerpf(row.y, row.z, 0.5 - 0.5 * cos(angle)))
			_corner(at, Vector3(sin(angle), 0, -0.1 * cos(angle)).normalized(), Vector2.ZERO, Vector2.ZERO)
