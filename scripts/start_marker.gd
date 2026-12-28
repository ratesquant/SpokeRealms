class_name StartMarker
extends MeshInstance3D
## The start or finish line: a clear hexagon that stands on one corner on the road and turns
## around that point. Spokes and hub are those of the game's icon. The rider goes through it.

const RADIUS := 2.6          # m, from the middle to a corner
const RIM := 0.22            # m
const DEPTH := 0.2           # m, so it can also be seen from the side


func _init() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var from := _corner(i)
		var to := _corner(i + 1)
		var inside := (RADIUS - RIM) / RADIUS
		for front: float in [-1.0, 1.0]:
			var z := Vector3(0, 0, front * DEPTH / 2.0)
			_quad(st, from + z, to + z, to * inside + z, from * inside + z, true)
		var half := Vector3(0, 0, DEPTH / 2.0)
		_quad(st, from - half, to - half, to + half, from + half, true)
		_quad(st, (from - half) * inside, (to - half) * inside, (to + half) * inside, (from + half) * inside, true)
		for corner: Vector3 in [Vector3.ZERO, from * inside, to * inside]:
			_vertex(st, corner, false)
	mesh = st.commit()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/start_marker.gdshader")
	material.set_shader_parameter("radius", RADIUS)
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-RADIUS, 0, -RADIUS), Vector3(2, 2, 2) * RADIUS)


## Around the middle of the hexagon; corners 0 and 3 are the top and the bottom.
static func _corner(i: int) -> Vector3:
	var angle := PI / 2.0 + TAU * i / 6.0
	return Vector3(cos(angle), sin(angle), 0) * RADIUS


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, is_rim: bool) -> void:
	for corner: Vector3 in [a, b, c, a, c, d]:
		_vertex(st, corner, is_rim)


static func _vertex(st: SurfaceTool, corner: Vector3, is_rim: bool) -> void:
	st.set_color(Color(1.0 if is_rim else 0.0, 0, 0))
	st.set_uv(Vector2(corner.x, corner.y))
	st.add_vertex(corner + Vector3(0, RADIUS, 0))
