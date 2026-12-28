extends SceneTree
## Makes the rider and the bike frame from the Mint models (see models/rider/SOURCE.txt): a
## leaner body with new joints and a painted team kit, and the frame without its wheels, chain
## and cranks. Only needed after changing this script, for example the colors of the kit:
## godot --headless --path <project> --script res://tools/convert_rider.gd -- <folder> [rider|frame] [draft]
## <folder> holds the downloaded files rider_rigged.glb and bike.glb.

const MESHES := "res://models/rider/%s.res"
const PICTURES := "res://textures/rider/%s"
# With "draft" as the last word the pictures have half this size, which is much faster.
const SIZE := 2048
const FRAME_SIZE := 1024
const STRIPS := 8  # of the picture, painted at the same time
const CORNERS: Array[Vector2] = [Vector2(-0.25, -0.25), Vector2(0.25, -0.25), Vector2(-0.25, 0.25),
		Vector2(0.25, 0.25)]
const SKIN := Color(0.80, 0.585, 0.46)
const ORANGE := Color("f07d2e")
const TEAL := Color("0f8b8d")
const DARK_TEAL := Color("0a4f52")
const WHITE := Color(0.93, 0.94, 0.94)
const BLACK := Color(0.055, 0.058, 0.065)

var _share := 1.0


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	if "draft" in arguments:
		_share = 0.5
	if "frame" not in arguments:
		_rider(arguments[0] + "/rider_rigged.glb")
	if "rider" not in arguments:
		_frame(arguments[0] + "/bike.glb")
	quit()


func _read(path: String) -> GLTFState:
	var state := GLTFState.new()
	GLTFDocument.new().append_from_buffer(FileAccess.get_file_as_bytes(path), "", state)
	return state


func _picture(state: GLTFState, index: int) -> Image:
	var image: Image = state.get_images()[index].get_image()
	image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	return image


# The rider. In the file he stands upright, facing +z, with his left side at +x.

func _rider(path: String) -> void:
	var state := _read(path)
	var arrays := state.get_meshes()[0].mesh.get_surface_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var original := points.duplicate()
	var new_bones := PackedInt32Array()
	var new_weights := PackedFloat32Array()
	var shaped := PackedVector3Array()
	var arms := _arm_shares(points, arrays[Mesh.ARRAY_INDEX])
	for i in points.size():
		var arm := arms[i]
		shaped.append(shape(points[i], arm))
		var found := _weights(points[i], arm)
		var order := found.keys()
		order.sort_custom(func(a: int, b: int) -> bool: return found[a] > found[b])
		var sum := 0.0
		for k in mini(4, order.size()):
			sum += found[order[k]]
		for k in 4:
			new_bones.append(order[k] if k < order.size() else 0)
			new_weights.append(found[order[k]] / sum if k < order.size() else 0.0)
	var made := []
	made.resize(Mesh.ARRAY_MAX)
	made[Mesh.ARRAY_VERTEX] = shaped
	made[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
	made[Mesh.ARRAY_TEX_UV] = arrays[Mesh.ARRAY_TEX_UV]
	made[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
	made[Mesh.ARRAY_BONES] = new_bones
	made[Mesh.ARRAY_WEIGHTS] = new_weights
	var surface := SurfaceTool.new()
	surface.create_from_arrays(made)
	surface.generate_tangents()
	ResourceSaver.save(surface.commit(), MESHES % "rider", ResourceSaver.FLAG_COMPRESS)
	var picture := _picture(state, 0)
	_paint(made, original, arms, SIZE, "rider_color.png", func(at: Vector3, uv: Vector2, arm: float) -> Color:
		return kit(at, arm, picture.get_pixelv(Vector2i((uv * SIZE).clamp(Vector2.ZERO, Vector2.ONE * (SIZE - 1))))))
	_picture(state, 2).save_jpg(PICTURES % "rider_normal.jpg", 0.92)


## Averaged a few times with the neighbours on the skin, so the skin of the armpit stretches evenly.
func _arm_shares(points: PackedVector3Array, index: PackedInt32Array) -> PackedFloat32Array:
	var number: Dictionary[Vector3, int] = {}
	var corners := PackedInt32Array()
	var shares := PackedFloat32Array()
	for point in points:  # corners at the same place count as one
		var at := point.snappedf(1e-5)
		if at not in number:
			number[at] = shares.size()
			shares.append(arm_share(point))
		corners.append(number[at])
	for round in 8:
		var sums := shares.duplicate()
		var counts := PackedFloat32Array()
		counts.resize(shares.size())
		counts.fill(1.0)
		for t in range(0, index.size(), 3):
			for k in 3:
				var here := corners[index[t + k]]
				sums[here] += shares[corners[index[t + (k + 1) % 3]]]
				counts[here] += 1.0
		for i in shares.size():
			shares[i] = sums[i] / counts[i]
	var found := PackedFloat32Array()
	for corner in corners:
		found.append(shares[corner])
	return found


## 0 on the body, 1 on an arm. The line between them runs from the armpit to the top of the
## shoulder; below the armpit there is a gap. (The bones in the file mix up arm and chest.)
static func arm_share(at: Vector3) -> float:
	if at.y > 1.5 or at.y < 0.65:
		return 0.0
	var border := 0.162 + (1.25 - at.y) * 0.1 if at.y > 1.25 else minf(0.222, 0.162 + maxf(0.0, 1.1 - at.y) * 0.28)
	var soft := lerpf(0.010, 0.050, smoothstep(1.10, 1.24, at.y))
	return smoothstep(border - soft, border + soft, absf(at.x))


## Leaner, with longer legs and forearms: the build of a road racer.
static func shape(at: Vector3, arm: float) -> Vector3:
	var side := signf(at.x)
	var hips := smoothstep(0.80, 0.90, at.y) * smoothstep(1.12, 0.98, at.y)
	var belly := smoothstep(1.35, 1.1, at.y) * smoothstep(0.85, 1.0, at.y)
	var body := Vector3(at.x * (0.93 - 0.04 * hips), at.y, at.z * (1.0 - 0.08 * belly))
	if at.y < 0.875:
		body.y = 0.875 - (0.875 - maxf(at.y, 0.114)) * 1.09 - maxf(0.0, 0.114 - at.y)
	if at.y > 1.5:
		body = _head(at, body)
	# Slimmer upper arms, around the line from shoulder to elbow.
	var down := (1.385 - at.y) / 0.265
	var line := Vector3(side * lerpf(0.175, 0.25, down), at.y, lerpf(-0.045, -0.062, down))
	var slim := 1.0 - 0.17 * smoothstep(1.02, 1.12, at.y)
	var limb := line + (at - line) * Vector3(slim, 1.0, slim) - Vector3(side * 0.012, 0, 0)
	limb.y -= 0.15 * clampf(1.12 - at.y, 0.0, 0.215)
	return body.lerp(limb, arm)



## A lower and rounder helmet without a peak, on a slightly smaller head.
static func _head(at: Vector3, body: Vector3) -> Vector3:
	const MIDDLE := Vector3(0, 1.62, -0.01)
	var made := at
	made.y -= 0.24 * maxf(0.0, at.y - 1.67)
	if at.y > 1.625 and at.z > 0.085:
		made.z = 0.085 + 0.45 * (at.z - 0.085)
	made = MIDDLE + (made - MIDDLE) * 0.94
	return body.lerp(made, smoothstep(1.5, 1.56, at.y))


# Bones: 0 hips, 1 spine, 2 chest, 3 neck, 4 head, then for each side: 5 half shoulder,
# 6 upper arm, 7 half elbow, 8 forearm, 9 hand, 10 half hip, 11 thigh, 12 half knee, 13 shin,
# 14 foot. A half bone makes half of the turn of its joint, which keeps the bend round.
func _weights(at: Vector3, arm: float) -> Dictionary:
	var found := {}
	var side := 0 if at.x >= 0.0 else 10
	var body := maxf(0.0, 1.0 - 2.0 * arm)
	var rest := maxf(0.0, 2.0 * arm - 1.0)
	# down the arm
	var elbow := smoothstep(1.17, 1.07, at.y)
	var wrist := smoothstep(0.935, 0.885, at.y)
	_give(found, 5 + side, 1.0 - absf(2.0 * arm - 1.0))
	_give(found, 6 + side, rest * maxf(0.0, 1.0 - 2.0 * elbow))
	_give(found, 7 + side, rest * (1.0 - absf(2.0 * elbow - 1.0)))
	_give(found, 8 + side, rest * maxf(0.0, 2.0 * elbow - 1.0) * (1.0 - wrist))
	_give(found, 9 + side, rest * wrist)
	# down the leg
	var hip := smoothstep(0.985, 0.77, at.y)
	var knee := smoothstep(0.575, 0.42, at.y)
	var ankle := smoothstep(0.15, 0.085, at.y)
	# Near the middle both legs share the skin, so it is not pulled apart when one goes up and
	# the other down. Lower, the legs are apart.
	var shared := lerpf(0.004, 0.055, smoothstep(0.71, 0.79, at.y))
	var left := smoothstep(-shared, shared, at.x)
	for leg: Array in [[0, left], [10, 1.0 - left]]:
		var first: int = leg[0]
		var part: float = body * leg[1]
		_give(found, 10 + first, part * (1.0 - absf(2.0 * hip - 1.0)))
		part *= maxf(0.0, 2.0 * hip - 1.0)
		_give(found, 11 + first, part * maxf(0.0, 1.0 - 2.0 * knee))
		_give(found, 12 + first, part * (1.0 - absf(2.0 * knee - 1.0)))
		_give(found, 13 + first, part * maxf(0.0, 2.0 * knee - 1.0) * (1.0 - ankle))
		_give(found, 14 + first, part * ankle)
	# up the back
	var up := body * maxf(0.0, 1.0 - 2.0 * hip)
	var spine := smoothstep(0.94, 1.14, at.y)
	var chest := smoothstep(1.12, 1.34, at.y)
	var neck := smoothstep(1.44, 1.535, at.y)
	var head := smoothstep(1.525, 1.585, at.y)
	_give(found, 0, up * (1.0 - spine))
	_give(found, 1, up * spine * (1.0 - chest))
	_give(found, 2, up * chest * (1.0 - neck))
	_give(found, 3, up * neck * (1.0 - head))
	_give(found, 4, up * head)
	return found


func _give(found: Dictionary, bone: int, weight: float) -> void:
	found[bone] = maxf(0.0, weight)


## The team kit: color of a place on the body, with the roughness in alpha.
static func kit(at: Vector3, arm: float, was: Color) -> Color:
	var is_blue := was.b > was.r + 0.06
	if at.y > 1.5:
		var rim := 1.585 + clampf((at.z + 0.13) / 0.29, 0.0, 1.0) * 0.085
		if at.y > rim or (is_blue and at.y > 1.54):
			return _helmet(at)
		if is_blue or at.y < 1.512:
			return Color(TEAL, 0.8)
		return Color(was, 0.55)
	if arm > 0.5:
		var wide := absf(at.x)
		# The end of the sleeve is square to the arm.
		var sleeve := at.y + (wide - 0.24) * 0.25
		if sleeve > 1.135:
			if sleeve < 1.145:
				return Color(WHITE, 0.8)
			return Color(TEAL, 0.8) if sleeve < 1.180 else Color(ORANGE, 0.8)
		if at.y < 0.945 and was.get_luminance() < 0.25:
			return Color(BLACK, 0.8)
		return Color(was.lerp(SKIN, 0.35) if was.r > was.b + 0.12 else SKIN, 0.55)
	if at.y > 0.985:
		return _jersey(at)
	if at.y > 0.565:
		if at.y < 0.605:
			return Color(TEAL, 0.75)
		return Color(BLACK, 0.7) if at.y > 0.612 else Color(WHITE, 0.75)
	if at.y > 0.315:
		return Color(was.lerp(SKIN, 0.3) if was.r > was.b + 0.12 else SKIN, 0.5)
	var top := 0.098 + maxf(0.0, -at.z - 0.06) * 0.25  # of the shoe, higher at the heel
	if at.y > top:
		return Color(ORANGE, 0.85) if at.y > 0.285 and at.y < 0.302 else Color(WHITE, 0.85)
	if at.y < 0.017 or at.y > top - 0.007:
		return Color(BLACK, 0.6)
	return Color(ORANGE, 0.3) if at.z < -0.098 else Color(WHITE * 0.97, 0.3)


static func _jersey(at: Vector3) -> Color:
	var wide := absf(at.x)
	var is_back := at.z < 0.0
	if at.y > 1.478:
		return Color(TEAL, 0.8)
	# Three pockets on the lower back: seams, and the darker opening at the top.
	if is_back and wide < 0.118 and at.y < 1.142:
		if at.y > 1.130:
			return Color(WHITE, 0.8)
		if at.y > 1.124 or absf(wide - 0.040) < 0.0014:
			return Color(DARK_TEAL * 0.55, 0.9)
	if at.y < 0.995:
		return Color(DARK_TEAL * 0.6, 0.85)
	# Lower part teal, with two rising stripes above it.
	var line := at.y - 1.150 - wide * 0.55
	if line < 0.0:
		return Color(TEAL, 0.8)
	if line < 0.016:
		return Color(WHITE, 0.8)
	if line > 0.030 and line < 0.038:
		return Color(WHITE, 0.8)
	return Color(ORANGE, 0.8)


static func _helmet(at: Vector3) -> Color:
	var turn := rad_to_deg(atan2(at.z + 0.01, at.y - 1.655))  # 0 = top, -90 = back
	for slot: float in [0.0, 0.037, 0.072]:
		for part: Vector2 in [Vector2(-88, -58), Vector2(-46, -8), Vector2(4, 44)]:
			var across := (absf(at.x) - slot) / 0.0105
			var along := maxf(0.0, maxf(part.x + 8.0 - turn, turn - part.y + 8.0)) / 8.0
			if across * across + along * along < 1.0:
				return Color(BLACK * 0.7, 0.9)
	if absf(absf(at.x) - 0.0545) < 0.0045:
		return Color(ORANGE, 0.3)
	return Color(WHITE, 0.28)


## Colors every pixel of the picture by its place on the model, one strip per processor core.
## Each pixel is the average of four places in it, so stripes have smooth edges.
func _paint(arrays: Array, places: PackedVector3Array, extra: PackedFloat32Array, size: int, file: String,
		color: Callable) -> void:
	size = int(size * _share)
	var strips: Array[Image] = []
	strips.resize(STRIPS)
	var task := WorkerThreadPool.add_group_task(func(strip: int) -> void:
		strips[strip] = _paint_strip(arrays, places, extra, size, strip, color), STRIPS)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for strip in STRIPS:
		image.blit_rect(strips[strip], Rect2i(0, 0, size, size / STRIPS), Vector2i(0, strip * size / STRIPS))
	image.save_png(PICTURES % file)


## A first round paints five pixels past the edge of each triangle, so no old color shows at
## the seams.
func _paint_strip(arrays: Array, places: PackedVector3Array, extra: PackedFloat32Array, size: int,
		strip: int, color: Callable) -> Image:
	var first := strip * size / STRIPS
	var image := Image.create(size, size / STRIPS, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.1, 0.1, 0.1, 0.7))
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for margin: float in [5.0, 0.0]:
		for t in range(0, index.size(), 3):
			var i := index[t]
			var j := index[t + 1]
			var k := index[t + 2]
			var a := uvs[i] * size
			var b := uvs[j] * size
			var c := uvs[k] * size
			var low := (a.min(b).min(c) - Vector2.ONE * margin).floor().max(Vector2(0, first))
			var high := (a.max(b).max(c) + Vector2.ONE * margin).floor().min(
					Vector2(size - 1, first + size / STRIPS - 1))
			var area := (b - a).cross(c - a)
			if low.y > high.y or absf(area) < 1e-6:
				continue
			var slack := Vector3((c - b).length(), (a - c).length(), (b - a).length()) * margin / absf(area) \
					+ Vector3.ONE * 1e-4
			for y in range(int(low.y), int(high.y) + 1):
				for x in range(int(low.x), int(high.x) + 1):
					var middle := Vector2(x + 0.5, y + 0.5)
					var u := (b - middle).cross(c - middle) / area
					var v := (c - middle).cross(a - middle) / area
					if u < -slack.x or v < -slack.y or 1.0 - u - v < -slack.z:
						continue
					if margin > 0.0 and u > 0.0 and v > 0.0 and u + v < 1.0:
						continue
					var sum := Color(0, 0, 0, 0)
					for part: Vector2 in ([Vector2.ZERO] if _share < 1.0 or margin > 0.0 else CORNERS):
						var p := middle + part
						u = (b - p).cross(c - p) / area
						v = (c - p).cross(a - p) / area
						var w := 1.0 - u - v
						sum += color.call(places[i] * u + places[j] * v + places[k] * w, p / size,
								extra[i] * u + extra[j] * v + extra[k] * w)
					var count := 1.0 if _share < 1.0 or margin > 0.0 else 4.0
					image.set_pixel(x, y - first, Color(sum.r / count, sum.g / count, sum.b / count, sum.a / count))
	return image


# The frame. In the file the bike faces +z; places below are in the units of the file.

func _frame(path: String) -> void:
	var state := _read(path)
	var arrays := state.get_meshes()[0].mesh.get_surface_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var picture := _picture(state, 0)
	var kept := PackedInt32Array()
	for t in range(0, index.size(), 3):
		var middle := (points[index[t]] + points[index[t + 1]] + points[index[t + 2]]) / 3.0
		var uv := (uvs[index[t]] + uvs[index[t + 1]] + uvs[index[t + 2]]) / 3.0
		if is_frame(middle, picture.get_pixelv(Vector2i(uv * (picture.get_width() - 1))).get_luminance()):
			kept.append_array([index[t], index[t + 1], index[t + 2]])
	kept = _large_pieces(kept, points)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in kept:
		surface.set_normal(Vector3(-normals[i].x, normals[i].y, -normals[i].z))
		surface.set_uv(uvs[i])
		surface.add_vertex(place(points[i]))
	surface.index()
	surface.generate_tangents()
	ResourceSaver.save(surface.commit(), MESHES % "frame", ResourceSaver.FLAG_COMPRESS)
	print("frame triangles ", kept.size() / 3)
	arrays[Mesh.ARRAY_INDEX] = kept
	var none := PackedFloat32Array()
	none.resize(points.size())
	_paint(arrays, points, none, FRAME_SIZE, "frame_color.png",
			func(at: Vector3, _uv: Vector2, _extra: float) -> Color: return paint(at))


## Without the scraps that are left of the parts that were taken off.
func _large_pieces(index: PackedInt32Array, points: PackedVector3Array) -> PackedInt32Array:
	var number: Dictionary[Vector3, int] = {}
	var parent: Array[int] = []
	var find := func(i: int) -> int:
		while parent[i] != i:
			parent[i] = parent[parent[i]]
			i = parent[i]
		return i
	var corners: Array[int] = []
	for i in index:
		var at := points[i].snappedf(1e-5)
		if at not in number:
			number[at] = parent.size()
			parent.append(parent.size())
		corners.append(number[at])
	for t in range(0, index.size(), 3):
		parent[find.call(corners[t])] = find.call(corners[t + 1])
		parent[find.call(corners[t + 1])] = find.call(corners[t + 2])
	var sizes: Dictionary[int, int] = {}
	for t in range(0, index.size(), 3):
		var piece: int = find.call(corners[t])
		sizes[piece] = sizes.get(piece, 0) + 1
	var kept := PackedInt32Array()
	for t in range(0, index.size(), 3):
		if sizes[find.call(corners[t])] >= 150:
			kept.append_array(index.slice(t, t + 3))
	return kept


## Leaves out the wheels, chain, gears and cranks: those are made in code, so they can turn.
static func is_frame(at: Vector3, light: float) -> bool:
	for axle: Vector2 in [Vector2(-0.55, -0.22), Vector2(0.537, -0.219)]:
		var out := ((Vector2(at.z, at.y) - axle) / Vector2(0.397, 0.43)).length()
		if out < 1.04 and light < (0.62 if absf(at.x) < 0.03 else 0.72):
			return false
	if at.z < 0.05 and at.y < -0.13:  # the lower part is made in code, up to the rear axle
		return at.z < -0.46 and at.y > -0.235 and light > 0.72
	if at.y < 0.31 and at.z > -0.36 and at.z < 0.0:  # seat tube, also made in code
		if absf(at.z - lerpf(-0.155, -0.305, (at.y + 0.15) / 0.45)) < 0.055 and absf(at.x) < 0.045:
			return false
	return at.z < -0.25 or at.y + at.z > -0.02


## From the file to the game: real size, the front towards -z, a lower and nearer handlebar
## and the saddle a little further forward.
static func place(at: Vector3) -> Vector3:
	var x := -at.x * 0.82
	var y := (at.y + 0.22) * 0.77 + 0.34
	var z := 0.5 - (at.z + 0.55) * 0.92
	var front := smoothstep(0.26, 0.30, at.z)
	y -= 0.075 * front * smoothstep(0.44, 0.53, at.y)
	z += 0.075 * smoothstep(0.31, 0.42, at.z) * smoothstep(0.30, 0.42, at.y)
	x *= 1.0 - 0.13 * smoothstep(0.38, 0.46, at.z) * smoothstep(0.30, 0.42, at.y)
	var back := smoothstep(-0.10, -0.26, at.z)
	z -= 0.055 * back * smoothstep(0.0, 0.5, at.y)
	y -= 0.02 * back * smoothstep(0.36, 0.5, at.y)
	return Vector3(x, y, z)


static func paint(at: Vector3) -> Color:
	if at.y > (0.345 if at.z < -0.275 else 0.45) and at.z < -0.15:  # saddle and seat post
		return Color(BLACK, 0.55)
	if at.y > 0.445 and at.z > 0.26:
		return Color(BLACK, 0.6)
	if at.z > 0.49 and at.y > 0.3:
		return Color(BLACK, 0.75)
	return Color(TEAL * 0.9, 0.22)
