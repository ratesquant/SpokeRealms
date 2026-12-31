class_name StarTrack
extends TrackData
## A starfish seen from above, r = R * (1 + arm_length * cos(arms * a) + roundness * cos(2 * arms * a)),
## ridden anticlockwise from the tip of an arm. R follows from the length of the lap.
## The height is a sinc wave that repeats every lap (a Dirichlet kernel): one large wave in the
## middle of the lap, and smaller ones on both sides of it. Heights are above the sea.

const STEPS := 20000         # of the angle, to measure the length

@export var arms := 5
@export var arm_length := 0.5
@export var roundness := 0.08   # widens the bends between the arms
@export var main_wave := -30.0  # m, height of the large wave, negative = a dive
@export var waves := 7          # odd; the lap has this many half waves
@export var middle_height := -3.0  # m


func samples() -> int:
	return roundi(length / 2.0)


func plan() -> PackedVector2Array:
	var along := PackedFloat64Array([0.0])  # length of the curve for R = 1
	for i in STEPS:
		along.append(along[i] + _shape(TAU * i / STEPS).distance_to(_shape(TAU * (i + 1) / STEPS)))
	# Horizontal distances, so the length along the rail is exact on slopes.
	var count := samples()
	var ds := length / count
	var horizontal := PackedFloat64Array([0.0])
	for i in count:
		var sin_mid := sin_slope((i + 0.5) * ds)
		horizontal.append(horizontal[i] + ds * sqrt(1.0 - sin_mid * sin_mid))
	var scale := horizontal[-1] / along[-1]
	var points := PackedVector2Array()
	var k := 0
	for i in count:
		var wanted := horizontal[i] / scale
		while along[k + 1] < wanted:
			k += 1
		var angle := TAU * (k + (wanted - along[k]) / (along[k + 1] - along[k])) / STEPS
		points.append(_shape(angle) * scale)
	points.append(points[0])
	return points


## The tip of the first arm points north.
func _shape(angle: float) -> Vector2:
	var r := 1.0 + arm_length * cos(arms * angle) + roundness * cos(2 * arms * angle)
	return Vector2(-sin(angle), -cos(angle)) * r


func height(s: float) -> float:
	var x := _from_middle(s)
	var wave := 1.0 if absf(x) < 1e-6 else sin(waves * x) / (waves * sin(x))
	return middle_height + main_wave * wave


func sin_slope(s: float) -> float:
	var x := _from_middle(s)
	var steepness := -(waves * waves - 1) / 3.0 * x
	if absf(x) > 1e-4:
		steepness = cos(waves * x) / sin(x) - sin(waves * x) * cos(x) / (waves * sin(x) ** 2)
	return main_wave * steepness * PI / length


## Half a turn per lap, 0 in the middle.
func _from_middle(s: float) -> float:
	return PI * (fposmod(s, length) / length - 0.5)


## Far away the sea is deep.
func level() -> float:
	return -26.0
