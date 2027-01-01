class_name OctopusTrack
extends TrackData
## An octopus seen from above: a round island, and tentacles that each dive into the sea and come back.
## Along a tentacle u goes from 0 to 1, and the road has
##   the direction  theta + delta * u - bend * sin(2 * PI * u)   (the curve used for winding rivers)
##   the height     beach - depth * sin(PI * u)^2                (above the sea)
## so it is level on the beaches and at the bottom. Both ends of every tentacle lie on one circle, and
## delta is the angle between them seen from the middle of the island, which is the origin. Ridden
## anticlockwise from the southern beach.

const STEPS := 1000          # along a tentacle; even

## Length in m and steepest grade in % of each tentacle. The lengths are scaled to `length`.
@export var tentacles := PackedVector2Array()
@export_range(60.0, 105.0) var bend := 104.0  # degrees; above 90 the tips are wider than the necks
@export var beach := 2.0     # m, height of the road between two dives

var _starts := PackedFloat64Array()   # m along the rail, and the end of the lap
var _slopes := PackedFloat64Array()   # steepest sin_slope of each tentacle
var _radius := 0.0                    # m, of the circle; known after plan()
var _angles := PackedFloat64Array()   # delta of each tentacle


func samples() -> int:
	return roundi(length / 2.0)


func plan() -> PackedVector2Array:
	_prepare()
	_solve()
	var along: Array[PackedVector2Array] = []
	var theta := 0.0
	for i in tentacles.size():
		# x to the east and y to the north, from the foot of the tentacle on the circle.
		var x := _radius * sin(theta)
		var y := -_radius * cos(theta)
		var step := (_starts[i + 1] - _starts[i]) / STEPS
		var points := PackedVector2Array([Vector2(x, -y)])
		for k in STEPS:
			var u := (k + 0.5) / STEPS
			var direction := theta + _angles[i] * u - deg_to_rad(bend) * sin(TAU * u)
			var flat := step * sqrt(1.0 - (_slopes[i] * sin(TAU * u)) ** 2)
			x += flat * cos(direction)
			y += flat * sin(direction)
			points.append(Vector2(x, -y))
		along.append(points)
		theta += _angles[i]
	var result := PackedVector2Array()
	for i in samples():
		var s := i * length / samples()
		var tentacle := _tentacle(s)
		var place := _share(s, tentacle) * STEPS
		var k := mini(int(place), STEPS - 1)
		result.append(along[tentacle][k].lerp(along[tentacle][k + 1], place - k))
	result.append(result[0])
	return result


func height(s: float) -> float:
	var i := _tentacle(s)
	return beach - _slopes[i] * (_starts[i + 1] - _starts[i]) / PI * sin(PI * _share(s, i)) ** 2


func sin_slope(s: float) -> float:
	var i := _tentacle(s)
	return -_slopes[i] * sin(TAU * _share(s, i))


## Far away the sea is deep.
func level() -> float:
	return -30.0


## The island inside the circle, which rises to the foot of the volcano.
func land(at: Vector2, away: float, ground: float) -> float:
	var out := at.length()
	if out > _radius + 30.0:
		return ground
	var island := beach + 4.0 * smoothstep(_radius - 12.0, volcano_radius, out)
	return lerpf(ground, maxf(ground, island), (1.0 - smoothstep(_radius - 5.0, _radius + 30.0, out))
			* smoothstep(Terrain.LEVEL_BESIDE, 28.0, away))


## Number of the tentacle.
func _tentacle(s: float) -> int:
	_prepare()
	var in_lap := fposmod(s, length)
	var i := 0
	while i < tentacles.size() - 1 and in_lap >= _starts[i + 1]:
		i += 1
	return i


## How far along a tentacle, 0 to 1. Not in a Vector2, which has too few digits for the physics.
func _share(s: float, i: int) -> float:
	return (fposmod(s, length) - _starts[i]) / (_starts[i + 1] - _starts[i])


func _prepare() -> void:
	if not _starts.is_empty():
		return
	var total := 0.0
	for tentacle in tentacles:
		total += tentacle.x
	var starts := PackedFloat64Array([0.0])
	for tentacle in tentacles:
		_slopes.append(TrackData.sin_from_grade(tentacle.y / 100.0))
		starts.append(starts[-1] + tentacle.x * length / total)
	_starts = starts


## Finds the circle on which the angles add up to a full turn, with Newton's method.
func _solve() -> void:
	var count := tentacles.size()
	_angles.resize(count)
	_angles.fill(TAU / count)
	_radius = _chord(0).x / (2.0 * sin(PI / count))
	for turn in 20:
		var fixed := TAU
		var moving := 0.0
		var steps: Array[Vector2] = []  # of each angle: a part of its own, and one per metre of radius
		for i in count:
			var half := _angles[i] / 2.0
			var chord := _chord(i)
			var change := chord.y - _radius * cos(half)
			steps.append(Vector2((2.0 * _radius * sin(half) - chord.x) / change, 2.0 * sin(half) / change))
			fixed -= _angles[i] + steps[i].x
			moving += steps[i].y
		var wider := fixed / moving
		_radius += wider
		for i in count:
			_angles[i] += steps[i].x + steps[i].y * wider
		if absf(wider) < 1e-7:
			break


## Distance between the ends of a tentacle (x), and how it changes with the angle (y).
func _chord(i: int) -> Vector2:
	var sum := 0.0
	var change := 0.0
	@warning_ignore("integer_division")
	for k in STEPS / 2:  # both halves are the same
		var u := (k + 0.5) / STEPS
		var turned := _angles[i] * (u - 0.5) - deg_to_rad(bend) * sin(TAU * u)
		var flat := sqrt(1.0 - (_slopes[i] * sin(TAU * u)) ** 2)
		sum += flat * cos(turned)
		change -= flat * (u - 0.5) * sin(turned)
	return Vector2(sum, change) * 2.0 * (_starts[i + 1] - _starts[i]) / STEPS
