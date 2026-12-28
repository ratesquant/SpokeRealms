class_name Fireflies
extends MultiMeshInstance3D
## Small lights that drift and blink around the camera, in the shade or in the evening.
## They keep their places in the world while riding past, like FallingLeaves.

const COUNT := 260

var _lights := ShaderMaterial.new()


func build() -> void:
	_lights.shader = preload("res://shaders/fireflies.gdshader")
	_lights.set_shader_parameter("amount", 0.0)
	var quad := QuadMesh.new()
	quad.material = _lights
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = quad
	multimesh.instance_count = COUNT
	for i in COUNT:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
	# The shader moves them to the camera, so never hide them for being off screen.
	custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## amount: 0 to 1. slope: metres the road rises per metre to the east (x) and south (y).
func follow(amount: float, slope: Vector2, delta: float) -> void:
	_lights.set_shader_parameter("slope", slope)
	var now: float = _lights.get_shader_parameter("amount")
	now = move_toward(now, amount, 0.5 * delta)
	_lights.set_shader_parameter("amount", now)
	visible = now > 0.0
