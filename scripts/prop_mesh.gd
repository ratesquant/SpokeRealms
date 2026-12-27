class_name PropMesh
extends RefCounted
## Boxes and round posts with one seamless texture (wood or hay), the grain along the
## longest side.

static var _materials: Dictionary[String, StandardMaterial3D] = {}

var _surface := SurfaceTool.new()
var _tile := 1.0  # m covered by one copy of the texture


func _init(tile: float) -> void:
	_tile = tile
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func box(size: Vector3, center: Vector3, shade := 1.0) -> PropMesh:
	var grain := size.max_axis_index()
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = side
			# `along` follows the grain, except on the ends.
			var long := grain if grain != axis else (axis + 1) % 3
			var along := Vector3.ZERO
			along[long] = 1.0
			var across := along.cross(out)
			var half_across := absf(across.dot(size)) / 2.0
			var half_along: float = size[long] / 2.0
			var middle := center + out * size[axis] / 2.0
			_quad([middle - across * half_across - along * half_along,
					middle + across * half_across - along * half_along,
					middle + across * half_across + along * half_along,
					middle - across * half_across + along * half_along],
					[out, out, out, out], [Vector2(0, 0), Vector2(2.0 * half_across, 0),
					Vector2(2.0 * half_across, 2.0 * half_along), Vector2(0, 2.0 * half_along)], shade)
	return self


## Round post from one point to another, with flat ends.
func post(from: Vector3, to: Vector3, start: float, end: float, sides := 8, shade := 1.0) -> PropMesh:
	var along := (to - from).normalized()
	var right := (Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.BACK)
	right = (right - along * along.dot(right)).normalized()
	var other := along.cross(right)
	var length := from.distance_to(to)
	for i in sides:
		var outs: Array[Vector3] = []
		for k: int in [i, i + 1]:
			var angle := TAU * k / sides
			outs.append(right * cos(angle) + other * sin(angle))
		var arc := TAU * maxf(start, end) / sides
		_quad([from + outs[0] * start, from + outs[1] * start, to + outs[1] * end, to + outs[0] * end],
				[outs[0], outs[1], outs[1], outs[0]], [Vector2(i * arc, 0), Vector2((i + 1) * arc, 0),
				Vector2((i + 1) * arc, length), Vector2(i * arc, length)], shade)
		for cap: Array in [[from, start, -along], [to, end, along]]:
			var flat: Array[Vector3] = [cap[0], cap[0] + outs[0] * cap[1], cap[0] + outs[1] * cap[1]]
			var uv: Array[Vector2] = [Vector2.ZERO, Vector2(outs[0].dot(right), outs[0].dot(other)) * cap[1],
					Vector2(outs[1].dot(right), outs[1].dot(other)) * cap[1]]
			_triangle(flat, [cap[2], cap[2], cap[2]], uv, shade)
	return self


func commit(texture: String, tint: Color) -> ArrayMesh:
	_surface.index()
	_surface.generate_tangents()
	_surface.set_material(_material(texture, tint))
	return _surface.commit()


func _quad(points: Array[Vector3], normals: Array[Vector3], uvs: Array[Vector2], shade: float) -> void:
	for corners: Array in [[0, 1, 2], [0, 2, 3]]:
		var p: Array[Vector3] = []
		var n: Array[Vector3] = []
		var u: Array[Vector2] = []
		for i: int in corners:
			p.append(points[i])
			n.append(normals[i])
			u.append(uvs[i])
		_triangle(p, n, u, shade)


## Puts the corners in the order that makes the outside visible.
func _triangle(p: Array[Vector3], n: Array[Vector3], u: Array[Vector2], shade: float) -> void:
	var is_front := (p[2] - p[0]).cross(p[1] - p[0]).dot(n[0] + n[1] + n[2]) > 0.0
	for i: int in ([0, 1, 2] if is_front else [0, 2, 1]):
		_surface.set_color(Color(shade, shade, shade))
		_surface.set_normal(n[i])
		_surface.set_uv(u[i] / _tile)
		_surface.add_vertex(p[i])


static func _material(texture: String, tint: Color) -> StandardMaterial3D:
	var key := texture + str(tint)
	if key not in _materials:
		var material := StandardMaterial3D.new()
		material.albedo_texture = load("res://textures/%s/color.jpg" % texture)
		material.normal_enabled = true
		material.normal_texture = load("res://textures/%s/normal.jpg" % texture)
		material.vertex_color_use_as_albedo = true
		material.albedo_color = tint
		material.roughness = 1.0
		material.metallic_specular = 0.2
		_materials[key] = material
	return _materials[key]
