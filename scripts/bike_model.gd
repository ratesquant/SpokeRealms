class_name BikeModel
extends Node3D
## Low-poly bike and rider facing -Z, standing on y = 0. Purely visual.
## The legs follow the pedals; the rider coasts when there is no power.

const WHEEL_RADIUS := 0.34   # m
const REAR_AXLE := Vector3(0, 0.34, 0.5)
const FRONT_AXLE := Vector3(0, 0.34, -0.5)
const CRANK := Vector3(0, 0.28, 0.06)
const CRANK_LENGTH := 0.17   # m
const HIP := Vector3(0, 0.93, 0.2)
const FOOT_SIDE := 0.1       # m from the middle to each foot
const THIGH := 0.43          # m
const SHIN := 0.43           # m
const MAX_CADENCE := 1.4     # turns per second (84 rpm)
const LOW_GEAR := 3.0        # m travelled per pedal turn at low speed

const FRAME := HexTheme.LIGHT_GRAY
const TIRE := Color("1d2023")
const JERSEY := HexTheme.ORANGE
const HELMET := HexTheme.YELLOW
const SHORTS := HexTheme.DARK_GRAY
const SKIN := Color("c98f6b")

var _wheels: Array[MeshInstance3D] = []
var _cranks: MeshInstance3D
var _thighs: Array[MeshInstance3D] = []
var _shins: Array[MeshInstance3D] = []
var _wheel_angle := 0.0
var _pedal_angle := 0.0


func _ready() -> void:
	_add_part(_body_mesh())
	for axle: Vector3 in [REAR_AXLE, FRONT_AXLE]:
		var wheel := _add_part(_wheel_mesh())
		wheel.position = axle
		_wheels.append(wheel)
	_cranks = _add_part(_crank_mesh())
	_cranks.position = CRANK
	for side in 2:
		_thighs.append(_add_part(_limb_mesh(0.075, 0.055, THIGH, SHORTS)))
		_shins.append(_add_part(_limb_mesh(0.055, 0.035, SHIN, SKIN)))
	_pose_legs()


## Turns the wheels and pedals. speed in m/s, power in W.
func animate(speed: float, power: float, delta: float) -> void:
	_wheel_angle = fmod(_wheel_angle + speed / WHEEL_RADIUS * delta, TAU)
	for wheel in _wheels:
		wheel.rotation.x = -_wheel_angle
	if power > 0.0:
		var cadence := minf(MAX_CADENCE, speed / LOW_GEAR)
		_pedal_angle = fmod(_pedal_angle + TAU * cadence * delta, TAU)
		_pose_legs()


## For first person: hides the model but keeps its shadow on the road.
func set_shadow_only(shadow_only: bool) -> void:
	for part: MeshInstance3D in get_children():
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY \
				if shadow_only else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func pedal_position(side: int) -> Vector3:
	var angle := _pedal_angle + PI * side
	var x := FOOT_SIDE if side == 0 else -FOOT_SIDE
	return CRANK + Vector3(x, CRANK_LENGTH * cos(angle), -CRANK_LENGTH * sin(angle))


## Two-link leg: the knee is where thigh and shin meet, on the front side.
func knee_position(side: int) -> Vector3:
	var foot := pedal_position(side)
	var hip := Vector3(foot.x, HIP.y, HIP.z)
	var reach := hip.distance_to(foot)
	var along := (THIGH * THIGH - SHIN * SHIN + reach * reach) / (2.0 * reach)
	var direction := (foot - hip) / reach
	var forward := direction.cross(Vector3.RIGHT)
	if forward.z > 0.0:
		forward = -forward
	return hip + direction * along + forward * sqrt(maxf(0.0, THIGH * THIGH - along * along))


func _pose_legs() -> void:
	_cranks.rotation.x = -_pedal_angle
	for side in 2:
		var foot := pedal_position(side)
		var knee := knee_position(side)
		# Limb meshes are thick at the bottom (-Y), so draw them from the hip down.
		_thighs[side].transform = LowPoly.between(Vector3(foot.x, HIP.y, HIP.z), knee)
		_shins[side].transform = LowPoly.between(knee, foot)


func _add_part(mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	add_child(part)
	return part


func _limb_mesh(start: float, end: float, length: float, color: Color) -> ArrayMesh:
	return LowPoly.new().add(
			LowPoly.cylinder(start, end, length, 6), Transform3D.IDENTITY, color).commit()


func _body_mesh() -> ArrayMesh:
	var seat := Vector3(0, 0.86, 0.24)
	var head_tube := Vector3(0, 0.82, -0.32)
	var shoulders := Vector3(0, 1.3, -0.17)
	var body := LowPoly.new()
	# Frame
	for tube: Array in [[CRANK, seat], [CRANK, head_tube], [Vector3(0, 0.78, 0.22), head_tube],
			[head_tube, FRONT_AXLE], [REAR_AXLE, CRANK], [REAR_AXLE, Vector3(0, 0.76, 0.21)]]:
		body.add_bar(tube[0], tube[1], 0.022, FRAME)
	body.add_box(Vector3(0.13, 0.05, 0.26), seat, TIRE)
	body.add_bar(head_tube, Vector3(0, 0.9, -0.36), 0.02, FRAME)
	body.add_bar(Vector3(-0.2, 0.9, -0.38), Vector3(0.2, 0.9, -0.38), 0.018, TIRE)
	# Rider
	body.add_ball(0.14, HIP + Vector3(0, 0.02, 0), SHORTS)
	var torso := LowPoly.between(HIP + Vector3(0, 0.04, 0), shoulders)
	torso.basis = torso.basis * Basis.from_scale(Vector3(1.35, 1.0, 0.85))
	body.add(LowPoly.cylinder(0.12, 0.15, 0.52, 7), torso, JERSEY)
	for x: float in [-0.18, 0.18]:
		var elbow := Vector3(x * 1.1, 1.08, -0.24)
		body.add_bar(Vector3(x, 1.28, -0.17), elbow, 0.045, JERSEY)
		body.add_bar(elbow, Vector3(x, 0.92, -0.38), 0.034, SKIN)
	body.add_bar(shoulders - Vector3(0, 0.04, 0), Vector3(0, 1.42, -0.26), 0.05, SKIN)
	body.add_ball(0.095, Vector3(0, 1.42, -0.27), SKIN)
	body.add_ball(0.115, Vector3(0, 1.46, -0.26), HELMET, 0.75)
	return body.commit()


func _wheel_mesh() -> ArrayMesh:
	var tire := TorusMesh.new()
	tire.inner_radius = WHEEL_RADIUS - 0.045
	tire.outer_radius = WHEEL_RADIUS
	tire.rings = 18
	tire.ring_segments = 4
	var wheel := LowPoly.new()
	wheel.add(tire, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3.ZERO), TIRE)
	for i in 3:  # three bars across make six spokes
		var spoke := Vector3(0, WHEEL_RADIUS - 0.03, 0).rotated(Vector3.RIGHT, i * PI / 3.0)
		wheel.add_bar(-spoke, spoke, 0.008, FRAME)
	return wheel.commit()


func _crank_mesh() -> ArrayMesh:
	var cranks := LowPoly.new()
	for side: float in [1.0, -1.0]:
		var pedal := Vector3(side * FOOT_SIDE, side * CRANK_LENGTH, 0)
		cranks.add_bar(Vector3(side * 0.05, 0, 0), Vector3(side * 0.05, pedal.y, 0), 0.014, TIRE)
		cranks.add_bar(Vector3(side * 0.05, pedal.y, 0), pedal, 0.02, TIRE)
	return cranks.commit()
