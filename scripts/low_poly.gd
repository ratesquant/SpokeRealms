class_name LowPoly
extends RefCounted
## Combines simple shapes into one flat-shaded, vertex-colored mesh,
## so a whole tree or house costs a single draw call.

static var _material: StandardMaterial3D

var _surface := SurfaceTool.new()


func _init() -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_smooth_group(-1)  # flat shading


func add(shape: PrimitiveMesh, at: Transform3D, color: Color) -> LowPoly:
	_surface.set_color(color)
	for vertex in shape.get_faces():
		_surface.add_vertex(at * vertex)
	return self


func add_box(size: Vector3, center: Vector3, color: Color) -> LowPoly:
	var box := BoxMesh.new()
	box.size = size
	return add(box, Transform3D(Basis.IDENTITY, center), color)


## Upright cone or cylinder standing on `base`.
func add_cone(bottom: float, top: float, height: float, base: Vector3, color: Color,
		sides := 6) -> LowPoly:
	var shape := cylinder(bottom, top, height, sides)
	return add(shape, Transform3D(Basis.IDENTITY, base + Vector3.UP * height / 2.0), color)


func add_ball(radius: float, center: Vector3, color: Color, squash := 1.0) -> LowPoly:
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = 2.0 * radius * squash
	ball.radial_segments = 7
	ball.rings = 3
	return add(ball, Transform3D(Basis.IDENTITY, center), color)


## Round bar between two points in the plane x = constant, or sideways.
func add_bar(from: Vector3, to: Vector3, radius: float, color: Color) -> LowPoly:
	return add(cylinder(radius, radius, from.distance_to(to), 6), between(from, to), color)


func commit() -> ArrayMesh:
	_surface.generate_normals()
	_surface.set_material(material())
	return _surface.commit()


static func cylinder(bottom: float, top: float, height: float, sides: int) -> CylinderMesh:
	var shape := CylinderMesh.new()
	shape.bottom_radius = bottom
	shape.top_radius = top
	shape.height = height
	shape.radial_segments = sides
	shape.rings = 0
	return shape


## Places a shape's Y axis along the line, centered between the points.
static func between(from: Vector3, to: Vector3) -> Transform3D:
	var y := (to - from).normalized()
	var side := Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK
	var z := side.cross(y).normalized()
	return Transform3D(Basis(y.cross(z), y, z), (from + to) / 2.0)


static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 1.0
	return _material
