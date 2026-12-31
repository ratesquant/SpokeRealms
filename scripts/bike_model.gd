class_name BikeModel
extends Node3D
## Bike and rider facing -Z, standing on y = 0. Purely visual.
## The rider is one mesh on a skeleton, bent into the riding position here. The legs follow the
## pedals; the rider coasts when there is no power. The rider and most of the frame are made by
## tools/convert_rider.gd, the parts that turn are built here with SmoothMesh.

const WHEEL_RADIUS := 0.34   # m
const REAR_AXLE := Vector3(0, 0.34, 0.5)
const FRONT_AXLE := Vector3(0, 0.34, -0.5)
const CRANK := Vector3(0, 0.285, 0.097)
const CRANK_LENGTH := 0.17   # m
const HIP := Vector3(0, 0.988, 0.265)
const FOOT_SIDE := 0.125     # m from the middle to each foot
const THIGH := 0.4134        # m
const SHIN := 0.4038         # m, knee to ankle
const ANKLE := Vector3(0, 0.118, 0.124)  # from the pedal, with a level foot
const MAX_CADENCE := 1.4     # turns per second (84 rpm)
const LOW_GEAR := 3.0        # m travelled per pedal turn at low speed

# Alpha is the roughness: low is shiny. FRAME matches paint() in convert_rider.gd.
const FRAME := Color(HexTheme.TEAL * 0.9, 0.22)
const METAL := Color(0.62, 0.64, 0.66, 0.3)
const DARK := Color(0.06, 0.063, 0.07, 0.4)
const TIRE := Color(0.075, 0.075, 0.08, 0.9)
const RIM := Color(0.045, 0.047, 0.052, 0.28)
const BOTTLE := Color(0.93, 0.94, 0.94, 0.4)
const CAP := Color(HexTheme.ORANGE, 0.4)
const REAR_LIGHT := Color(0.85, 0.04, 0.03, 0.2)

# Joints of the standing rider in the mesh: facing +z, left side at +x.
const RIDER_SCALE := 0.97
const BACK: Array[Vector3] = [Vector3(0, 0.90, 0), Vector3(0, 1.03, -0.03), Vector3(0, 1.21, -0.04),
		Vector3(0, 1.475, -0.045), Vector3(0, 1.55, -0.02)]  # hips, spine, chest, neck, head
const REST_SHOULDER := Vector3(0.158, 1.385, -0.045)
const REST_ELBOW := Vector3(0.236, 1.12, -0.065)
const REST_WRIST := Vector3(0.281, 0.873, 0.018)
const REST_HIP := Vector3(0.098, 0.885, 0.0)
const REST_KNEE := Vector3(0.121, 0.460, -0.022)
const REST_ANKLE := Vector3(0.139, 0.0455, -0.056)

# Bones of each side, after those of the back. A half bone makes half of the turn of its
# joint, which keeps the bend round. The order is that of convert_rider.gd.
enum { HALF_SHOULDER, UPPER_ARM, HALF_ELBOW, FOREARM, HAND, HALF_HIP, UPPER_LEG, HALF_KNEE, LOWER_LEG,
		FOOT, BONES_PER_SIDE }

# Riding position
const LEAN: Array[float] = [45.0, 58.0, 69.0, 35.0, 11.0]  # degrees forward, for each of BACK
const WRIST := Vector3(0.186, 0.925, -0.40)
const TOES_OUT := 0.13  # radians, in the mesh; the shoes point straight ahead on the pedals

static var _meshes: Dictionary[String, Mesh] = {}

var _skeleton := Skeleton3D.new()
var _parts: Array[MeshInstance3D] = []
var _wheels: Array[MeshInstance3D] = []
var _cranks: MeshInstance3D
var _wheel_angle := 0.0
var _pedal_angle := 0.0


func _ready() -> void:
	add_child(_skeleton)
	_add_rider()
	_add_part("frame", func() -> Mesh: return preload("res://models/rider/frame.res")).material_override = \
			_painted(preload("res://textures/rider/frame_color.png"), null)
	_add_part("small parts", _small_parts_mesh)
	for axle: Vector3 in [REAR_AXLE, FRONT_AXLE]:
		var is_rear := axle == REAR_AXLE
		var wheel := _add_part("rear wheel" if is_rear else "front wheel", _wheel_mesh.bind(is_rear))
		wheel.position = axle
		_wheels.append(wheel)
	_cranks = _add_part("crank", _crank_mesh)
	_cranks.position = CRANK
	_pose_body()
	_pose_legs()


## Turns the wheels and pedals. speed in m/s, power in W. rpm: measured cadence, if it is known.
func animate(speed: float, power: float, delta: float, rpm := NAN) -> void:
	_wheel_angle = fmod(_wheel_angle + speed / WHEEL_RADIUS * delta, TAU)
	for wheel in _wheels:
		wheel.rotation.x = -_wheel_angle
	if power > 0.0:
		var cadence := minf(MAX_CADENCE, speed / LOW_GEAR) if is_nan(rpm) else rpm / 60.0
		_pedal_angle = fmod(_pedal_angle + TAU * cadence * delta, TAU)
		_pose_legs()


## For first person: hides the model but keeps its shadow on the road.
func set_shadow_only(shadow_only: bool) -> void:
	for part in _parts:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY \
				if shadow_only else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## All parts with this material instead of their own, and without a shadow.
func make_ghost(material: Material) -> void:
	for part in _parts:
		part.material_override = material
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.layers = 1


# Side 0 is at +x, the right side of the rider.

func pedal_position(side: int) -> Vector3:
	var angle := _pedal_angle + PI * side
	var x := FOOT_SIDE if side == 0 else -FOOT_SIDE
	return CRANK + Vector3(x, CRANK_LENGTH * cos(angle), -CRANK_LENGTH * sin(angle))


## The heel is highest while the pedal comes up at the back.
func shoe_turn(side: int) -> Basis:
	var angle := _pedal_angle + PI * side
	return Basis(Vector3.RIGHT, -0.22 + 0.14 * sin(angle))


func ankle_position(side: int) -> Vector3:
	return pedal_position(side) + shoe_turn(side) * ANKLE


func hip_position(side: int) -> Vector3:
	return HIP + Vector3((1.0 if side == 0 else -1.0) * REST_HIP.x * RIDER_SCALE, 0, 0)


func knee_position(side: int) -> Vector3:
	var out := 0.04 if side == 0 else -0.04
	return _joint(hip_position(side), ankle_position(side), THIGH, SHIN, Vector3(out, 0.3, -1.0))


## The corners of the rider's mesh in the riding position. Slow, only for tests.
func bent_points() -> PackedVector3Array:
	var rider := _parts[0]
	var arrays := rider.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var turns: Array[Transform3D] = []
	for bone in _skeleton.get_bone_count():
		turns.append(_skeleton.get_bone_pose(bone) * rider.skin.get_bind_pose(bone))
	for i in points.size():
		var at := Vector3.ZERO
		for k in range(i * 4, i * 4 + 4):
			at += turns[bones[k]] * points[i] * weights[k]
		points[i] = at
	return points


# The rider

## All bones stand on their own, so each can be put in its place directly.
func _add_rider() -> void:
	var joints := BACK.duplicate()
	for mirror: Vector3 in [Vector3(1, 1, 1), Vector3(-1, 1, 1)]:
		for joint: Vector3 in [REST_SHOULDER, REST_SHOULDER, REST_ELBOW, REST_ELBOW, REST_WRIST,
				REST_HIP, REST_HIP, REST_KNEE, REST_KNEE, REST_ANKLE]:
			joints.append(joint * mirror)
	var skin := Skin.new()
	for i in joints.size():
		_skeleton.add_bone("bone %d" % i)
		skin.add_bind(i, Transform3D(Basis(), -joints[i]))
	var rider := _add_part("rider", func() -> Mesh: return preload("res://models/rider/rider.res"),
			_skeleton)
	rider.skin = skin
	rider.skeleton = NodePath("..")
	rider.material_override = _painted(preload("res://textures/rider/rider_color.png"),
			preload("res://textures/rider/rider_normal.jpg"))


func _painted(color: Texture2D, normal: Texture2D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/painted.gdshader")
	material.set_shader_parameter("color_map", color)
	if normal != null:
		material.set_shader_parameter("normal_map", normal)
	return material


## Turn of a part of the back that leans forward. The mesh faces the other way.
func _forward(degrees: float) -> Basis:
	return Basis(Vector3.RIGHT, -deg_to_rad(degrees)) * Basis(Vector3.UP, PI)


func _put(bone: int, turn: Basis, at: Vector3) -> void:
	_skeleton.set_bone_pose(bone, Transform3D(turn.scaled_local(Vector3.ONE * RIDER_SCALE), at))


## The hip joints stay in place, and the back is stacked on top of them.
func _pose_body() -> void:
	var at := HIP + _forward(LEAN[0]) * ((BACK[0] - REST_HIP * Vector3(0, 1, 1)) * RIDER_SCALE)
	for i in BACK.size():
		if i > 0:
			at += _forward(LEAN[i - 1]) * ((BACK[i] - BACK[i - 1]) * RIDER_SCALE)
		_put(i, _forward(LEAN[i]), at)
	for side in 2:
		_pose_arm(side)


func _pose_arm(side: int) -> void:
	var mirror := _mirror(side)
	var bone := _first_bone(side)
	var chest := _forward(LEAN[2])
	var shoulder := _skeleton.get_bone_pose_position(2) \
			+ chest * ((REST_SHOULDER * mirror - BACK[2]) * RIDER_SCALE)
	var wrist := WRIST * Vector3(-mirror.x, 1, 1)
	var elbow := _joint(shoulder, wrist, REST_SHOULDER.distance_to(REST_ELBOW) * RIDER_SCALE,
			REST_ELBOW.distance_to(REST_WRIST) * RIDER_SCALE, Vector3(-mirror.x * 0.62, -0.75, 0.30))
	var hinge := (elbow - shoulder).cross(wrist - elbow).normalized()
	if hinge.x > 0.0:
		hinge = -hinge
	var upper := _turn((REST_ELBOW - REST_SHOULDER) * mirror, elbow - shoulder, hinge)
	var lower := _turn((REST_WRIST - REST_ELBOW) * mirror, wrist - elbow, hinge)
	_put(bone + HALF_SHOULDER, _half(chest, upper), shoulder)
	_put(bone + UPPER_ARM, upper, shoulder)
	_put(bone + HALF_ELBOW, _half(upper, lower), elbow)
	_put(bone + FOREARM, lower, elbow)
	_put(bone + HAND, _turn(Vector3.DOWN, Vector3(mirror.x * 0.10, -0.42, -0.9), Vector3.LEFT), wrist)


func _pose_legs() -> void:
	_cranks.rotation.x = -_pedal_angle
	for side in 2:
		var mirror := _mirror(side)
		var bone := _first_bone(side)
		var hip := hip_position(side)
		var knee := knee_position(side)
		var ankle := ankle_position(side)
		var upper := _turn((REST_KNEE - REST_HIP) * mirror, knee - hip, Vector3.LEFT)
		var lower := _turn((REST_ANKLE - REST_KNEE) * mirror, ankle - knee, Vector3.LEFT)
		_put(bone + HALF_HIP, _half(_forward(LEAN[0]), upper), hip)
		_put(bone + UPPER_LEG, upper, hip)
		_put(bone + HALF_KNEE, _half(upper, lower), knee)
		_put(bone + LOWER_LEG, lower, knee)
		_put(bone + FOOT, shoe_turn(side) * Basis(Vector3.UP, PI - mirror.x * TOES_OUT), ankle)


## The joints are written for the left side of the mesh, which is side 1 (at -x) in the game.
func _mirror(side: int) -> Vector3:
	return Vector3(-1 if side == 0 else 1, 1, 1)


func _first_bone(side: int) -> int:
	return BACK.size() + (BONES_PER_SIDE if side == 0 else 0)


## Where two parts of a limb meet, on the side of `bend`.
func _joint(from: Vector3, to: Vector3, first: float, second: float, bend: Vector3) -> Vector3:
	var reach := minf(from.distance_to(to), first + second - 0.001)
	var along := (first * first - second * second + reach * reach) / (2.0 * reach)
	var direction := (to - from).normalized()
	var out := (bend - direction * bend.dot(direction)).normalized()
	return from + direction * along + out * sqrt(maxf(0.0, first * first - along * along))


## The turn that takes a part of a limb from the standing to the riding position. `hinge` is
## the axis of its joint, which lies along x while standing.
func _turn(rest: Vector3, now: Vector3, hinge: Vector3) -> Basis:
	return _axes(now, hinge) * _axes(rest, Vector3.RIGHT).inverse()


func _axes(along: Vector3, hinge: Vector3) -> Basis:
	var y := along.normalized()
	var x := (hinge - y * hinge.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


func _half(a: Basis, b: Basis) -> Basis:
	return Basis(a.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), 0.5))


## Every mesh is built only once, because that takes a moment.
func _add_part(part_name: String, build: Callable, parent: Node = self) -> MeshInstance3D:
	if part_name not in _meshes:
		_meshes[part_name] = build.call()
	var part := MeshInstance3D.new()
	part.mesh = _meshes[part_name]
	part.layers = 1 | StreetLamps.RIDER_LAYER  # lit by the street lamps
	parent.add_child(part)
	_parts.append(part)
	return part


# The bike

## Lower part of the frame, chain, rear gear changer, bottles and rear light
func _small_parts_mesh() -> ArrayMesh:
	var parts := SmoothMesh.new()
	# Lower part of the frame: around the cranks, up both tubes, and back to the rear axle
	parts.bar(CRANK + Vector3(-0.045, 0, 0), CRANK + Vector3(0.045, 0, 0), 0.031, FRAME, 18)
	parts.tube([CRANK, Vector3(0, 0.371, 0.036), Vector3(0, 0.456, -0.052), Vector3(0, 0.53, -0.131)],
			[Vector2(0.030, 0.034), Vector2(0.028, 0.037), Vector2(0.026, 0.038),
			Vector2(0.020, 0.030)], FRAME, 18, 4)
	parts.tube([CRANK, Vector3(0, 0.44, 0.142), Vector3(0, 0.62, 0.194), Vector3(0, 0.775, 0.236)],
			[Vector2(0.026, 0.030), Vector2(0.018, 0.027), Vector2(0.018, 0.029),
			Vector2(0.017, 0.031)], FRAME, 18, 4)
	for x: float in [-1.0, 1.0]:
		parts.tube([Vector3(x * 0.024, 0.585, 0.292), Vector3(x * 0.017, 0.63, 0.252),
				Vector3(x * 0.006, 0.672, 0.212)],
				[Vector2(0.007, 0.012), Vector2(0.008, 0.014), Vector2(0.009, 0.016)], FRAME, 12, 3)
	# Rear light, two bottles
	parts.ball(Vector3(0, 0.835, 0.274), Vector3(0.011, 0.026, 0.010), REAR_LIGHT)
	for bottle: Array in [[Vector3(0, 0.475, 0.005), Vector3(0, 0.605, -0.128)],
			[Vector3(0, 0.43, 0.075), Vector3(0, 0.60, 0.125)]]:
		var low: Vector3 = bottle[0]
		var up: Vector3 = (bottle[1] - low).normalized()
		parts.bar(low, low + up * 0.125, 0.034, BOTTLE, 20)
		parts.bar(low + up * 0.13, low + up * 0.150, 0.027, CAP, 18)
		parts.bar(low + up * 0.16, low + up * 0.172, 0.010, DARK, 10)
	for x: float in [-1.0, 1.0]:
		parts.tube([CRANK + Vector3(x * 0.022, 0, 0.01), CRANK + Vector3(x * 0.034, 0.008, 0.13),
				REAR_AXLE + Vector3(x * 0.056, -0.006, -0.10), REAR_AXLE + Vector3(x * 0.058, 0, 0)],
				[Vector2(0.010, 0.019), Vector2(0.009, 0.017), Vector2(0.008, 0.013),
				Vector2(0.007, 0.015)], FRAME, 12, 4)
	parts.bar(Vector3(0.047, CRANK.y + 0.094, CRANK.z), Vector3(0.047, 0.378, 0.5), 0.0045, DARK, 6)
	parts.bar(Vector3(0.047, CRANK.y - 0.094, CRANK.z), Vector3(0.05, 0.205, 0.485), 0.0045, DARK, 6)
	parts.bar(Vector3(0.056, 0.325, 0.505), Vector3(0.056, 0.215, 0.49), 0.013, DARK, 10)
	parts.bar(Vector3(0.044, 0.212, 0.488), Vector3(0.058, 0.212, 0.488), 0.022, DARK, 14)
	parts.bar(Vector3(0.044, 0.285, 0.508), Vector3(0.058, 0.285, 0.508), 0.022, DARK, 14)
	return parts.commit()


func _wheel_mesh(rear: bool) -> ArrayMesh:
	var wheel := SmoothMesh.new()
	wheel.hoop(Vector3.ZERO, WHEEL_RADIUS - 0.0135, 0.0135, 0.0135, TIRE, 64, 10)
	wheel.hoop(Vector3.ZERO, WHEEL_RADIUS - 0.047, 0.0125, 0.026, RIM, 64, 10)
	wheel.bar(Vector3(-0.05, 0, 0), Vector3(0.05, 0, 0), 0.014, DARK, 12)
	wheel.bar(Vector3(-0.032, 0, 0), Vector3(0.032, 0, 0), 0.021, DARK, 14)
	wheel.hoop(Vector3(-0.036, 0, 0), 0.068, 0.0012, 0.011, METAL, 36, 4)  # brake disc
	for i in 5:
		var disc := Vector3(-0.036, 0, 0)
		wheel.bar(disc, disc + Vector3.UP.rotated(Vector3.RIGHT, TAU * i / 5.0) * 0.06, 0.004, DARK, 5)
	if rear:
		for i in 7:
			wheel.hoop(Vector3(0.024 + i * 0.0038, 0, 0), 0.040 - i * 0.0035, 0.0011, 0.014, METAL, 28, 4)
	for i in 24:
		var out := Vector3.UP.rotated(Vector3.RIGHT, TAU * i / 24.0)
		wheel.bar(Vector3(0.03 if i % 2 == 0 else -0.03, 0, 0), out * (WHEEL_RADIUS - 0.06), 0.0016,
				DARK, 4)
	return wheel.commit()


func _crank_mesh() -> ArrayMesh:
	var cranks := SmoothMesh.new()
	cranks.hoop(Vector3(0.047, 0, 0), 0.090, 0.0025, 0.007, METAL, 48, 4)
	cranks.hoop(Vector3(0.043, 0, 0), 0.068, 0.0025, 0.009, DARK, 40, 4)
	for i in 4:
		cranks.bar(Vector3(0.05, 0, 0), Vector3(0.047, 0, 0)
				+ Vector3.UP.rotated(Vector3.RIGHT, TAU * (i + 0.5) / 4.0) * 0.087, 0.010, DARK, 8)
	cranks.bar(Vector3(-0.062, 0, 0), Vector3(0.062, 0, 0), 0.017, DARK, 12)
	for side: float in [1.0, -1.0]:
		var end := Vector3(side * 0.068, side * CRANK_LENGTH, 0)
		cranks.tube([Vector3(side * 0.062, 0, 0), Vector3(side * 0.066, side * CRANK_LENGTH * 0.5, 0), end],
				[Vector2(0.009, 0.018), Vector2(0.008, 0.013), Vector2(0.008, 0.014)], DARK, 12, 3)
		cranks.bar(end, end + Vector3(side * 0.095, 0, 0), 0.007, METAL, 8)
		cranks.bar(end + Vector3(side * 0.035, 0, 0), end + Vector3(side * 0.085, 0, 0), 0.017, DARK, 10)
	return cranks.commit()
