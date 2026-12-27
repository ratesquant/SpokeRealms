class_name FallingLeaves
extends MultiMeshInstance3D
## Leaves falling around the camera, most of them under trees.

const COUNT := 900
const IN_THE_OPEN := 0.12    # share of the leaves away from trees

var _falling := ShaderMaterial.new()


func build() -> void:
	_falling.shader = preload("res://shaders/falling_leaves.gdshader")
	_falling.set_shader_parameter("leaf_map", preload("res://textures/leaves/oak.png"))
	_falling.set_shader_parameter("amount", 0.0)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _leaf_mesh(_falling)
	multimesh.instance_count = COUNT
	for i in COUNT:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
	# The shader moves them to the camera, so never hide them for being off screen.
	custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## amount: of the track, under_trees: 0 in the open to 1 beside a tree.
func follow(amount: float, under_trees: float, delta: float) -> void:
	var now: float = _falling.get_shader_parameter("amount")
	_falling.set_shader_parameter("amount",
			move_toward(now, amount * lerpf(IN_THE_OPEN, 1.0, under_trees), 0.5 * delta))


static func _leaf_mesh(material: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1),
			Vector2(0, 1)]:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(corner.x, 1.0 - corner.y))
		st.add_vertex(Vector3.RIGHT * (corner.x - 0.5) + Vector3.UP * (corner.y - 0.5))
	st.set_material(material)
	return st.commit()
