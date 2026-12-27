class_name BikeModel
extends Node3D
## Bike and rider facing -Z, standing on y = 0. Purely visual.
## The legs follow the pedals; the rider coasts when there is no power.

const WHEEL_RADIUS := 0.34   # m
const REAR_AXLE := Vector3(0, 0.34, 0.5)
const FRONT_AXLE := Vector3(0, 0.34, -0.5)
const CRANK := Vector3(0, 0.28, 0.06)
const CRANK_LENGTH := 0.17   # m
const HIP := Vector3(0, 0.93, 0.2)
const FOOT_SIDE := 0.1       # m from the middle to each foot
const THIGH := 0.41          # m
const SHIN := 0.385          # m, knee to ankle
const ANKLE := Vector3(0, 0.08, 0.095)  # from the pedal, with a level foot
const MAX_CADENCE := 1.4     # turns per second (84 rpm)
const LOW_GEAR := 3.0        # m travelled per pedal turn at low speed

# Alpha is the roughness: low is shiny.
const FRAME := Color(HexTheme.TEAL, 0.25)
const METAL := Color(0.72, 0.74, 0.76, 0.3)
const BLACK := Color(0.09, 0.095, 0.1, 0.45)
const TIRE := Color(0.10, 0.10, 0.105, 0.9)
const JERSEY := Color(HexTheme.ORANGE, 0.85)
const JERSEY_SIDE := Color(0.70, 0.33, 0.10, 0.85)
const STRIPE := Color(0.93, 0.93, 0.92, 0.85)
const HELMET := Color(HexTheme.YELLOW, 0.3)
const SHORTS := Color(0.13, 0.14, 0.16, 0.75)
const SKIN := Color(0.76, 0.54, 0.42, 0.6)
const SHOE := Color(0.9, 0.9, 0.9, 0.4)

static var _meshes: Dictionary[String, ArrayMesh] = {}

var _wheels: Array[MeshInstance3D] = []
var _cranks: MeshInstance3D
var _thighs: Array[MeshInstance3D] = []
var _shins: Array[MeshInstance3D] = []
var _shoes: Array[MeshInstance3D] = []
var _wheel_angle := 0.0
var _pedal_angle := 0.0


func _ready() -> void:
	_add_part("rider", _rider_mesh)
	_add_part("frame", _frame_mesh)
	for axle: Vector3 in [REAR_AXLE, FRONT_AXLE]:
		var wheel := _add_part("wheel", _wheel_mesh)
		wheel.position = axle
		_wheels.append(wheel)
	_cranks = _add_part("crank", _crank_mesh)
	_cranks.position = CRANK
	for side in 2:
		_thighs.append(_add_part("thigh", _thigh_mesh))
		_shins.append(_add_part("shin", _shin_mesh))
		_shoes.append(_add_part("shoe", _shoe_mesh))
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


## The heel is highest while the pedal comes up at the back.
func shoe_turn(side: int) -> Basis:
	var angle := _pedal_angle + PI * side
	return Basis(Vector3.RIGHT, -0.22 + 0.14 * sin(angle))


func ankle_position(side: int) -> Vector3:
	return pedal_position(side) + shoe_turn(side) * ANKLE


## Two-link leg: the knee is where thigh and shin meet, on the front side.
func knee_position(side: int) -> Vector3:
	var foot := ankle_position(side)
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
		var ankle := ankle_position(side)
		var knee := knee_position(side)
		# Limb meshes run along +Y, away from the hip, with +Z to the front.
		_thighs[side].transform = LowPoly.between(Vector3(ankle.x, HIP.y, HIP.z), knee)
		_shins[side].transform = LowPoly.between(knee, ankle)
		_shoes[side].transform = Transform3D(shoe_turn(side), pedal_position(side))


## Every mesh is built only once, because that takes a moment.
func _add_part(part_name: String, build: Callable) -> MeshInstance3D:
	if part_name not in _meshes:
		_meshes[part_name] = build.call()
	var part := MeshInstance3D.new()
	part.mesh = _meshes[part_name]
	part.layers = 1 | StreetLamps.RIDER_LAYER  # lit by the street lamps
	add_child(part)
	return part


# The rider

func _rider_mesh() -> ArrayMesh:
	var rider := SmoothMesh.new()
	# Back, from the saddle to the neck.
	rider.tube([Vector3(0, 0.965, 0.25), Vector3(0, 1.03, 0.17), Vector3(0, 1.14, 0.06),
			Vector3(0, 1.25, -0.06), Vector3(0, 1.315, -0.155), Vector3(0, 1.36, -0.215)],
			[Vector2(0.145, 0.085), Vector2(0.142, 0.098), Vector2(0.148, 0.105),
			Vector2(0.172, 0.108), Vector2(0.158, 0.082), Vector2(0.058, 0.055)],
			_jersey_color, 24, 5, [0.17, 0.62, 0.65, 0.70, 0.73, 0.97])
	for side: float in [-1.0, 1.0]:
		rider.ball(Vector3(side * 0.07, 0.95, 0.235), Vector3(0.088, 0.088, 0.1), SHORTS)
		# Arm: sleeve, bare forearm, glove
		rider.tube([Vector3(side * 0.10, 1.295, -0.13), Vector3(side * 0.178, 1.275, -0.165),
				Vector3(side * 0.225, 1.17, -0.185), Vector3(side * 0.238, 1.065, -0.215),
				Vector3(side * 0.22, 1.0, -0.31), Vector3(side * 0.2, 0.952, -0.405),
				Vector3(side * 0.198, 0.94, -0.45)],
				[Vector2(0.06, 0.06), Vector2(0.06, 0.062), Vector2(0.046, 0.05),
				Vector2(0.038, 0.042), Vector2(0.037, 0.037), Vector2(0.026, 0.026),
				Vector2(0.032, 0.03)],
				_arm_color, 14, 4, [0.40, 0.42, 0.80])
	# Neck and head, looking ahead
	rider.tube([Vector3(0, 1.33, -0.185), Vector3(0, 1.415, -0.255)],
			[Vector2(0.055, 0.058), Vector2(0.05, 0.055)], SKIN, 14, 2)
	rider.ball(Vector3(0, 1.425, -0.285), Vector3(0.072, 0.098, 0.088), SKIN)
	rider.ball(Vector3(0, 1.43, -0.345), Vector3(0.066, 0.021, 0.034), Color(0.05, 0.05, 0.06, 0.1))
	# Helmet: rounded front, pointed back, dark vents
	rider.ball(Vector3(0, 1.448, -0.265), Vector3(0.094, 0.098, 0.142), _helmet_color,
			Basis(Vector3.RIGHT, 0.10), 48, 12, -0.12)
	rider.ball(Vector3(0, 1.442, -0.265), Vector3(0.09, 0.03, 0.138), BLACK, Basis(Vector3.RIGHT, 0.10))
	return rider.commit()


func _jersey_color(place: float, angle: float) -> Color:
	if place < 0.17:
		return SHORTS
	if place > 0.97:
		return SKIN
	if (place > 0.62 and place < 0.65) or (place > 0.70 and place < 0.73):
		return STRIPE
	if place > 0.65 and place < 0.70:
		return Color(HexTheme.TEAL, 0.85)
	return JERSEY_SIDE if absf(cos(angle)) > 0.9 else JERSEY


func _arm_color(place: float, _angle: float) -> Color:
	if place < 0.40:
		return JERSEY
	if place < 0.42:
		return STRIPE
	return SKIN if place < 0.80 else BLACK


func _helmet_color(place: float, angle: float) -> Color:
	# Vents run from front to back over the top.
	var across := absf(cos(angle))
	var is_vent := place > 0.3 and place < 0.8 and absf(sin(angle)) > 0.35 \
			and ((across > 0.22 and across < 0.42) or (across > 0.62 and across < 0.8))
	return BLACK if is_vent else HELMET


func _thigh_mesh() -> ArrayMesh:
	var half := THIGH / 2.0
	return SmoothMesh.new().tube([Vector3(0, -half, 0), Vector3(0, -0.5 * half, 0.012),
			Vector3(0, 0.15 * half, 0.014), Vector3(0, 0.75 * half, 0.005), Vector3(0, half, 0)],
			[Vector2(0.082, 0.09), Vector2(0.079, 0.088), Vector2(0.067, 0.073),
			Vector2(0.052, 0.055), Vector2(0.047, 0.05)],
			func(place: float, _angle: float) -> Color:
				return SHORTS if place < 0.62 else SKIN, 16, 4, [0.62]).commit()


func _shin_mesh() -> ArrayMesh:
	var half := SHIN / 2.0
	return SmoothMesh.new().tube([Vector3(0, -half, 0), Vector3(0, -0.45 * half, -0.014),
			Vector3(0, 0.1 * half, -0.012), Vector3(0, 0.65 * half, -0.002), Vector3(0, half, 0)],
			[Vector2(0.046, 0.05), Vector2(0.05, 0.056), Vector2(0.042, 0.047),
			Vector2(0.029, 0.032), Vector2(0.031, 0.034)],
			func(place: float, _angle: float) -> Color:
				return SKIN if place < 0.70 else STRIPE, 16, 4, [0.70]).commit()


## Origin at the pedal, under the ball of the foot.
func _shoe_mesh() -> ArrayMesh:
	return SmoothMesh.new() \
			.tube([Vector3(0, 0.05, 0.135), Vector3(0, 0.055, 0.08), Vector3(0, 0.042, 0.0),
			Vector3(0, 0.03, -0.075)],
			[Vector2(0.032, 0.038), Vector2(0.036, 0.045), Vector2(0.044, 0.032),
			Vector2(0.03, 0.018)], SHOE, 14, 4) \
			.tube([Vector3(0, 0.014, 0.14), Vector3(0, 0.012, 0.0), Vector3(0, 0.014, -0.08)],
			[Vector2(0.03, 0.008), Vector2(0.044, 0.008), Vector2(0.03, 0.007)], BLACK, 10, 3) \
			.commit()


# The bike

func _frame_mesh() -> ArrayMesh:
	var bike := SmoothMesh.new()
	var seat_top := Vector3(0, 0.77, 0.215)
	var head_top := Vector3(0, 0.83, -0.315)
	var head_bottom := Vector3(0, 0.70, -0.36)
	for tube: Array in [[CRANK, seat_top, 0.018], [CRANK, head_bottom, 0.023],
			[seat_top - Vector3(0, 0.015, 0), head_top - Vector3(0, 0.025, 0.008), 0.017],
			[head_bottom, head_top, 0.022]]:
		bike.bar(tube[0], tube[1], tube[2], FRAME, 12)
	for x: float in [-1.0, 1.0]:
		var rear := REAR_AXLE + Vector3(x * 0.06, 0, 0)
		var front := FRONT_AXLE + Vector3(x * 0.05, 0, 0)
		bike.tube([seat_top - Vector3(-x * 0.012, 0.02, 0), rear + Vector3(-x * 0.012, 0.2, -0.125), rear],
				_same(0.009, 3), FRAME, 8, 4)
		bike.tube([CRANK + Vector3(x * 0.02, 0, 0), rear + Vector3(-x * 0.012, -0.02, -0.2), rear],
				_same(0.01, 3), FRAME, 8, 4)
		bike.tube([head_bottom + Vector3(x * 0.012, 0, 0), head_bottom + Vector3(x * 0.042, -0.05, -0.012),
				front], _same(0.012, 3), FRAME, 8, 4)
		# Handlebar with drops, and brake hoods
		bike.tube([Vector3(0, 0.905, -0.36), Vector3(x * 0.17, 0.905, -0.36), Vector3(x * 0.2, 0.905, -0.40),
				Vector3(x * 0.2, 0.885, -0.462), Vector3(x * 0.2, 0.82, -0.465),
				Vector3(x * 0.2, 0.785, -0.42), Vector3(x * 0.2, 0.785, -0.35)],
				_same(0.0135, 7), BLACK, 8, 4)
		bike.tube([Vector3(x * 0.2, 0.912, -0.43), Vector3(x * 0.2, 0.935, -0.495)],
				[Vector2(0.015, 0.018), Vector2(0.012, 0.016)], BLACK, 8, 2)
		bike.bar(Vector3(x * 0.2, 0.915, -0.492), Vector3(x * 0.2, 0.825, -0.51), 0.005, METAL, 6)
	bike.bar(head_top, Vector3(0, 0.89, -0.295), 0.016, BLACK)
	bike.bar(Vector3(0, 0.885, -0.297), Vector3(0, 0.905, -0.36), 0.016, BLACK)
	bike.bar(seat_top, Vector3(0, 0.86, 0.245), 0.0135, BLACK)
	bike.tube([Vector3(0, 0.872, 0.345), Vector3(0, 0.868, 0.27), Vector3(0, 0.864, 0.17),
			Vector3(0, 0.862, 0.085)],
			[Vector2(0.066, 0.016), Vector2(0.06, 0.018), Vector2(0.024, 0.015), Vector2(0.018, 0.012)],
			BLACK, 14, 4)
	# Red rear light on the seat post, bottle, derailleur and chain
	bike.ball(Vector3(0, 0.815, 0.252), Vector3(0.014, 0.022, 0.01), Color(0.8, 0.05, 0.04, 0.2))
	bike.tube([Vector3(0, 0.44, -0.1), Vector3(0, 0.575, -0.225)],
			[Vector2(0.034, 0.034), Vector2(0.034, 0.034)], STRIPE, 12, 2)
	bike.bar(Vector3(0.05, 0.31, 0.5), Vector3(0.05, 0.22, 0.475), 0.01, BLACK)
	bike.bar(Vector3(0.045, CRANK.y + 0.088, CRANK.z), Vector3(0.045, 0.375, 0.5), 0.0045, BLACK, 5)
	bike.bar(Vector3(0.045, CRANK.y - 0.088, CRANK.z), Vector3(0.05, 0.215, 0.475), 0.0045, BLACK, 5)
	return bike.commit()


func _same(radius: float, count: int) -> Array[Vector2]:
	var radii: Array[Vector2] = []
	for i in count:
		radii.append(Vector2.ONE * radius)
	return radii


func _wheel_mesh() -> ArrayMesh:
	var wheel := SmoothMesh.new()
	wheel.hoop(Vector3.ZERO, WHEEL_RADIUS - 0.014, 0.0135, 0.014, TIRE, 48, 8)
	wheel.hoop(Vector3.ZERO, WHEEL_RADIUS - 0.042, 0.011, 0.018, BLACK, 48, 6)
	wheel.bar(Vector3(-0.05, 0, 0), Vector3(0.05, 0, 0), 0.016, METAL, 10)
	for i in 20:
		var out := Vector3.UP.rotated(Vector3.RIGHT, TAU * i / 20.0)
		wheel.bar(Vector3(0.03 if i % 2 == 0 else -0.03, 0, 0), out * (WHEEL_RADIUS - 0.05), 0.0018,
				METAL, 3)
	return wheel.commit()


func _crank_mesh() -> ArrayMesh:
	var cranks := SmoothMesh.new()
	cranks.hoop(Vector3(0.045, 0, 0), 0.084, 0.003, 0.008, METAL, 36, 4)
	for i in 5:
		cranks.bar(Vector3(0.047, 0, 0), Vector3(0.045, 0, 0)
				+ Vector3.UP.rotated(Vector3.RIGHT, TAU * i / 5.0) * 0.08, 0.007, BLACK, 6)
	cranks.bar(Vector3(-0.05, 0, 0), Vector3(0.05, 0, 0), 0.02, BLACK, 10)
	for side: float in [1.0, -1.0]:
		var pedal := Vector3(side * FOOT_SIDE, side * CRANK_LENGTH, 0)
		cranks.bar(Vector3(side * 0.058, 0, 0), Vector3(side * 0.058, pedal.y, 0), 0.011, BLACK)
		cranks.bar(Vector3(side * 0.05, pedal.y, 0), pedal + Vector3(side * 0.03, 0, 0), 0.01, METAL)
	return cranks.commit()
