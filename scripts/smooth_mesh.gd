class_name SmoothMesh
extends RefCounted
## Builds one smooth, vertex-colored mesh out of tapered tubes, balls and wheels.
## A color is a Color, or a function (position along the shape 0 to 1, angle) -> Color.
## Color alpha is the roughness, see rider.gdshader.

const CAP_RINGS := 3

static var _material: ShaderMaterial

var _surface := SurfaceTool.new()


func _init() -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_smooth_group(0)


## Tube through `points` with rounded ends. `radii` are half the width and half the depth
## at each point; width is measured along x where possible. `cuts` are places along the
## tube (0 to 1) where the color changes sharply.
func tube(points: Array[Vector3], radii: Array[Vector2], color: Variant, sides := 12,
		steps := 5, cuts: Array[float] = []) -> SmoothMesh:
	var last := points.size() - 1
	var places: Array[float] = []
	for i in last * steps + 1:
		places.append(float(i) / (last * steps))
	for cut in cuts:
		places.append(cut - 0.0005)
		places.append(cut + 0.0005)
	places.sort()

	var centers: Array[Vector3] = []
	var sizes: Array[Vector2] = []
	for place in places:
		var i := mini(int(place * last), last - 1)
		var share := place * last - i
		var before := maxi(0, i - 1)
		var after := mini(last, i + 2)
		centers.append(points[i].cubic_interpolate(points[i + 1], points[before], points[after], share))
		sizes.append(radii[i].cubic_interpolate(radii[i + 1], radii[before], radii[after], share))

	var rings: Array = []
	var middles: Array[Vector3] = []
	var colors: Array = []
	var right := Vector3.RIGHT
	var count := places.size()
	for k in count:
		var along := (centers[mini(k + 1, count - 1)] - centers[maxi(k - 1, 0)]).normalized()
		if k == 0 and absf(along.x) > 0.9:
			right = Vector3.UP
		right = (right - along * along.dot(right)).normalized()
		var other := along.cross(right)
		var size := sizes[k]
		var shades := _shades(color, places[k], sides)
		if k == 0:
			for cap in CAP_RINGS:
				var angle := PI / 2.0 * (1.0 - float(cap) / CAP_RINGS)
				_add_ring(rings, middles, colors, centers[k] - along * sin(angle) * minf(size.x, size.y),
						right, other, size * maxf(cos(angle), 0.001), shades, sides)
		_add_ring(rings, middles, colors, centers[k], right, other, size, shades, sides)
		if k == count - 1:
			for cap in CAP_RINGS:
				var angle := PI / 2.0 * float(cap + 1) / CAP_RINGS
				_add_ring(rings, middles, colors, centers[k] + along * sin(angle) * minf(size.x, size.y),
						right, other, size * maxf(cos(angle), 0.001), shades, sides)
	_connect(rings, middles, colors, false)
	return self


## Straight round bar.
func bar(from: Vector3, to: Vector3, radius: float, color: Color, sides := 8) -> SmoothMesh:
	return tube([from, to], [Vector2.ONE * radius, Vector2.ONE * radius], color, sides, 1)


## Stretched ball. The part below `lowest` (-1 to 1, share of its half height) is left out.
func ball(center: Vector3, radii: Vector3, color: Variant, turn := Basis.IDENTITY, sides := 16,
		rows := 10, lowest := -1.0) -> SmoothMesh:
	var rings: Array = []
	var middles: Array[Vector3] = []
	var colors: Array = []
	for row in rows + 1:
		var up := lerpf(asin(lowest), PI / 2.0, float(row) / rows)
		var wide := maxf(cos(up), 0.001)
		var ring := PackedVector3Array()
		for i in sides:
			var angle := TAU * i / sides
			ring.append(center + turn * (radii * Vector3(cos(angle) * wide, sin(up), sin(angle) * wide)))
		rings.append(ring)
		middles.append(center)
		colors.append(_shades(color, float(row) / rows, sides))
	_connect(rings, middles, colors, false)
	return self


## Ring around the x axis, for wheels. The cross-section is an ellipse at `radius`,
## `half_width` wide along x and `half_depth` deep.
func hoop(center: Vector3, radius: float, half_width: float, half_depth: float, color: Color,
		segments := 40, sides := 8) -> SmoothMesh:
	var rings: Array = []
	var middles: Array[Vector3] = []
	var colors: Array = []
	for segment in segments:
		var out := Vector3.UP.rotated(Vector3.RIGHT, TAU * segment / segments)
		_add_ring(rings, middles, colors, center + out * radius, Vector3.RIGHT, out,
				Vector2(half_width, half_depth), _shades(color, 0.0, sides), sides)
	_connect(rings, middles, colors, true)
	return self


func commit() -> ArrayMesh:
	_surface.generate_normals()
	_surface.index()
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/rider.gdshader")
	_surface.set_material(_material)
	return _surface.commit()


func _shades(color: Variant, place: float, sides: int) -> PackedColorArray:
	var shades := PackedColorArray()
	for i in sides:
		shades.append(color if color is Color else color.call(place, TAU * i / sides))
	return shades


func _add_ring(rings: Array, middles: Array[Vector3], colors: Array, center: Vector3,
		right: Vector3, other: Vector3, size: Vector2, shades: PackedColorArray, sides: int) -> void:
	var ring := PackedVector3Array()
	for i in sides:
		var angle := TAU * i / sides
		ring.append(center + right * cos(angle) * size.x + other * sin(angle) * size.y)
	rings.append(ring)
	middles.append(center)
	colors.append(shades)


func _connect(rings: Array, middles: Array[Vector3], colors: Array, closed: bool) -> void:
	for k in rings.size() if closed else rings.size() - 1:
		var next := (k + 1) % rings.size()
		var inside := (middles[k] + middles[next]) / 2.0
		for i in rings[k].size():
			var j: int = (i + 1) % rings[k].size()
			var corners := [[rings[k][i], colors[k][i]], [rings[k][j], colors[k][j]],
					[rings[next][j], colors[next][j]], [rings[next][i], colors[next][i]]]
			_triangle(corners[0], corners[1], corners[2], inside)
			_triangle(corners[0], corners[2], corners[3], inside)


## Turns the triangle so that its front faces away from `inside`.
func _triangle(a: Array, b: Array, c: Array, inside: Vector3) -> void:
	var out: Vector3 = (a[0] - c[0]).cross(a[0] - b[0])
	if out.length_squared() < 1e-18:
		return
	var is_front: bool = out.dot((a[0] + b[0] + c[0]) / 3.0 - inside) > 0.0
	for corner: Array in ([a, b, c] if is_front else [a, c, b]):
		_surface.set_color(corner[1])
		_surface.add_vertex(corner[0])
