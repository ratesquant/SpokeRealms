class_name LoadingPicture
extends Control
## The profile of a track, from its start to the finish flag, with a rider who is as far along it
## as the loading is. On a sea track a crab walks there sideways, down into the water and out again.

const SAMPLES := 160
const HILL := 0.55           # of the height, for a track with the steepest grade allowed
const ABOVE := 110.0          # px above the highest point, for the rider
const BELOW := 26.0          # px of ground below the lowest point
const AHEAD := HexTheme.DARK_TEAL
const GRASS := Color("6fae5c")
const FLOWERS: Array[Color] = [Color("f7d6e6"), HexTheme.YELLOW, Color.WHITE, Color("f2545b"), Color("b79ae8")]
const FLOWER_EVERY := 23.0   # px
const SAND := Color("e3cfa0")
const SAND_BEHIND := Color("c9a765")
const WATER := Color(0.45, 0.85, 0.95, 0.35)

const BIKE := 58.0           # px per metre
const WHEEL := 0.34          # m, radius
const AXLE := 0.5            # m from the middle
const CRANK := 0.17          # m
const THIGH := 0.46
const SHIN := 0.48
const HIP := Vector2(-0.2, -1.02)
const PEDALS := Vector2(-0.06, -0.3)
const GEAR := 0.4            # turns of the pedals per turn of a wheel

const CRAB := Color("e5533f")
const CRAB_DARK := Color("b7352b")
const STEP := 22.0           # px per step of the crab

## 0 to 1.
var share := 0.0:
	set(value):
		share = value
		queue_redraw()
## s, moves the claws.
var time := 0.0

var _is_sea: bool
var _heights := PackedFloat32Array()  # 0 to 1, from the lowest to the highest point
var _hill: float             # share of HILL
var _sea_level := 0.0        # like _heights


## Takes all it needs from the track now, because another processor core uses it while loading.
func _init(track: TrackData) -> void:
	_is_sea = track.is_sea
	mouse_filter = MOUSE_FILTER_IGNORE
	var low := INF
	var high := -INF
	for i in SAMPLES + 1:
		_heights.append(track.height(track.length * i / SAMPLES))
		low = minf(low, _heights[i])
		high = maxf(high, _heights[i])
	var spread := maxf(high - low, 0.01)
	for i in SAMPLES + 1:
		_heights[i] = (_heights[i] - low) / spread if high - low > 0.5 else 0.0
	_sea_level = -low / spread
	_hill = 1.0 if _is_sea else GraphCell.height_share(track.max_grade(), TrackData.MAX_GRADE)


func _draw() -> void:
	var line := PackedVector2Array()
	for i in SAMPLES + 1:
		line.append(_road(float(i) / SAMPLES))
	_draw_ground(line, 0.0, 1.0, SAND if _is_sea else AHEAD)
	var x := share * size.x
	if _is_sea:
		var level := _road(0.0).y + _hill * HILL * size.y * (_heights[0] - _sea_level)
		_draw_water(line, level)
		_draw_footprints(x)
		_draw_flag(line[-1])
		_draw_crab(x)
	else:
		_draw_ground(line, 0.0, share, GRASS)
		_draw_flowers(x)
		draw_polyline(line, HexTheme.LIGHT_GRAY, 3.0, true)
		_draw_flag(line[-1])
		_draw_bike(x)


func _road(at: float) -> Vector2:
	var place := clampf(at, 0.0, 1.0) * SAMPLES
	var i := mini(int(place), SAMPLES - 1)
	var height := lerpf(_heights[i], _heights[i + 1], place - i)
	var hill := _hill * HILL * size.y
	# A flat road is in the middle of the space that is left, not at its bottom.
	var bottom := lerpf((size.y + ABOVE) / 2.0, size.y - BELOW, _hill)
	return Vector2(at * size.x, bottom - hill * height)


func _draw_ground(line: PackedVector2Array, from: float, to: float, color: Color) -> void:
	if to - from < 0.001:
		return
	var shape := PackedVector2Array([_road(from)])
	for i in SAMPLES + 1:
		if i > from * SAMPLES + 0.01 and i < to * SAMPLES - 0.01:
			shape.append(line[i])
	shape.append(_road(to))
	var bottom := 0.0
	for point in line:
		bottom = maxf(bottom, point.y + BELOW)
	shape.append(Vector2(to * size.x, bottom))
	shape.append(Vector2(from * size.x, bottom))
	draw_colored_polygon(shape, color)


## Piece by piece, wherever the ground is below the level.
func _draw_water(line: PackedVector2Array, level: float) -> void:
	for i in SAMPLES:
		var left := maxf(line[i].y, level)
		var right := maxf(line[i + 1].y, level)
		if left + right - 2.0 * level > 0.2:
			draw_primitive(PackedVector2Array([Vector2(line[i].x, level), Vector2(line[i + 1].x, level),
					Vector2(line[i + 1].x, right), Vector2(line[i].x, left)]),
					PackedColorArray([WATER, WATER, WATER, WATER]), PackedVector2Array())


## They come up behind the rider.
func _draw_flowers(x: float) -> void:
	var i := 0
	while (i + 1) * FLOWER_EVERY < minf(x, size.x):
		i += 1
		var at := i * FLOWER_EVERY
		var grown := smoothstep(0.0, 70.0, x - at - 30.0)
		if grown <= 0.0:
			return
		var root := _road(at / size.x)
		var top := root - Vector2(0, grown * (11.0 + 7.0 * fmod(i * 0.618, 1.0)))
		draw_line(root, top, GRASS, 2.0, true)
		for petal in 5:
			draw_circle(top + Vector2.from_angle(petal * TAU / 5.0) * 3.0 * grown, 2.6 * grown, FLOWERS[i * 3 % FLOWERS.size()], true, -1.0, true)
		draw_circle(top, 2.0 * grown, HexTheme.ORANGE, true, -1.0, true)


func _draw_footprints(x: float) -> void:
	var i := 0
	while (i + 1) * STEP < x - 34.0:
		i += 1
		draw_circle(_road(i * STEP / size.x) + Vector2(0, 7.0 if i % 2 == 0 else 13.0), 2.4, SAND_BEHIND, true, -1.0, true)


func _draw_flag(at: Vector2) -> void:
	draw_line(at, at - Vector2(0, 62), HexTheme.LIGHT_GRAY, 3.0, true)
	for column in 4:
		for row in 3:
			var color := HexTheme.DARK_GRAY if (column + row) % 2 == 0 else Color.WHITE
			draw_rect(Rect2(at + Vector2(-34 + column * 8, -62 + row * 8), Vector2(8, 8)), color)


## Both wheels stand on the road.
func _draw_bike(x: float) -> void:
	var half := AXLE * BIKE
	var back := _road((x - half) / size.x)
	var front := _road((x + half) / size.x)
	back.x = x - half  # also before the start and behind the finish
	front.x = x + half
	var turn := (front - back).angle()
	draw_set_transform((back + front) / 2.0, turn)
	var wheel := x / (WHEEL * BIKE)
	for side: float in [-1.0, 1.0]:
		var hub := Vector2(side * AXLE, -WHEEL)
		for spoke in 3:
			var along := Vector2.from_angle(wheel + spoke * PI / 3.0) * WHEEL
			draw_line((hub - along) * BIKE, (hub + along) * BIKE, Color(HexTheme.LIGHT_GRAY, 0.6), 1.0, true)
		draw_arc(hub * BIKE, (WHEEL - 0.025) * BIKE, 0.0, TAU, 48, HexTheme.DARK_GRAY, 0.05 * BIKE, true)
	var pedal := wheel * GEAR
	_draw_leg(pedal + PI, HexTheme.DARK_GRAY)
	var rear := Vector2(-AXLE, -WHEEL)
	var seat := Vector2(-0.2, -0.9)
	var head := Vector2(0.36, -0.88)
	for tube: Array in [[rear, PEDALS], [rear, seat], [seat, PEDALS], [seat, head], [PEDALS, head], [head, Vector2(AXLE, -WHEEL)]]:
		_part(tube[0], tube[1], 0.055, HexTheme.ORANGE)
	_part(head, Vector2(0.38, -0.98), 0.05, HexTheme.DARK_GRAY)
	_part(Vector2(0.38, -0.98), Vector2(0.5, -0.96), 0.05, HexTheme.DARK_GRAY)
	_part(Vector2(-0.3, -0.95), Vector2(-0.1, -0.94), 0.06, HexTheme.DARK_GRAY)
	draw_arc(PEDALS * BIKE, 0.1 * BIKE, 0.0, TAU, 24, HexTheme.DARK_GRAY, 0.04 * BIKE, true)
	_draw_leg(pedal, HexTheme.LIGHT_GRAY)
	var shoulder := Vector2(0.2, -1.44)
	_part(HIP + Vector2(0, -0.04), shoulder, 0.24, HexTheme.YELLOW)
	_part(shoulder, Vector2(0.3, -1.16), 0.1, HexTheme.YELLOW)
	_part(Vector2(0.3, -1.16), Vector2(0.49, -1.0), 0.08, Color("e8b48c"))
	draw_circle(Vector2(0.37, -1.6) * BIKE, 0.12 * BIKE, Color("e8b48c"), true, -1.0, true)
	# Helmet: the upper part of a circle that is a little larger.
	var helmet := PackedVector2Array()
	for i in 17:
		helmet.append((Vector2(0.36, -1.63) + Vector2.from_angle(PI + 0.1 + i * PI / 16.0) * Vector2(0.18, 0.15)) * BIKE)
	draw_colored_polygon(helmet, Color.WHITE)


func _draw_leg(pedal: float, color: Color) -> void:
	var foot := PEDALS + Vector2.from_angle(pedal) * CRANK
	_part(PEDALS, foot, 0.035, HexTheme.DARK_GRAY)
	var ankle := foot + Vector2(-0.05, -0.07)
	var away := clampf(HIP.distance_to(ankle), 0.1, THIGH + SHIN - 0.01)
	var bend := acos((THIGH * THIGH + away * away - SHIN * SHIN) / (2.0 * THIGH * away))
	var knee := HIP + (ankle - HIP).normalized().rotated(-bend) * THIGH
	_part(HIP, knee, 0.15, HexTheme.DARK_GRAY)
	_part(knee, ankle, 0.1, color)
	_part(foot + Vector2(-0.08, -0.03), foot + Vector2(0.1, 0.0), 0.075, Color.WHITE)


## Places and width in metres.
func _part(from: Vector2, to: Vector2, width: float, color: Color) -> void:
	_limb(from * BIKE, to * BIKE, width * BIKE, color)


## A line with round ends.
func _limb(from: Vector2, to: Vector2, width: float, color: Color) -> void:
	draw_line(from, to, color, width, true)
	for end: Vector2 in [from, to]:
		draw_circle(end, width / 2.0, color, true, -1.0, true)


func _draw_crab(x: float) -> void:
	var step := x / STEP * PI
	var slope := (_road((x + 12.0) / size.x) - _road((x - 12.0) / size.x)).angle()
	var hop := 3.0 * absf(sin(step))
	var place := Transform2D(0.6 * slope, _road(x / size.x) + Vector2(0, 6.0 - hop))
	draw_set_transform_matrix(place)
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var swing := 4.0 * sin(step + i * 2.1 + side)
			var knee := Vector2(side * (34.0 + 7.0 * i), -19.0 + 4.0 * i)
			_limb(Vector2(side * (16.0 + 5.0 * i), -10.0), knee, 4.5, CRAB_DARK)
			_limb(knee, Vector2(side * (36.0 + 8.0 * i) + swing, hop), 4.0, CRAB_DARK)
		_limb(Vector2(side * 9.0, -30.0), Vector2(side * 10.0, -44.0), 4.0, CRAB_DARK)
	# The claws wave, one after the other.
	for side: float in [-1.0, 1.0]:
		var elbow := Vector2(side * 40.0, -32.0)
		draw_set_transform_matrix(place)
		_limb(Vector2(side * 25.0, -20.0), elbow, 6.0, CRAB_DARK)
		draw_set_transform_matrix(place * Transform2D(side * (0.15 + 0.3 * sin(5.0 * time + side)), elbow))
		var claw := PackedVector2Array()
		for i in 19:  # a circle with a piece cut out at the top
			claw.append(Vector2(0, -12) + Vector2.from_angle(-PI / 2.0 + 0.45 + i * (TAU - 0.9) / 18.0) * Vector2(11.0, 14.0))
		claw.append(Vector2(0, -12))
		draw_colored_polygon(claw, CRAB)
	draw_set_transform_matrix(place * Transform2D(0.0, Vector2(1.0, 0.62), 0.0, Vector2(0, -19)))
	draw_circle(Vector2.ZERO, 31.0, CRAB, true, -1.0, true)
	draw_set_transform_matrix(place)
	var is_blinking := fmod(time, 2.3) > 2.15
	for side: float in [-1.0, 1.0]:
		var eye := Vector2(side * 10.0, -48.0)
		draw_circle(eye, 8.0, CRAB if is_blinking else Color.WHITE, true, -1.0, true)
		if not is_blinking:
			draw_circle(eye + Vector2(2.5, 0.5), 4.2, HexTheme.DARK_GRAY, true, -1.0, true)
			draw_circle(eye + Vector2(4.0, -1.2), 1.4, Color.WHITE, true, -1.0, true)
		draw_circle(Vector2(side * 18.0, -16.0), 4.0, Color("f58a72"), true, -1.0, true)
	draw_arc(Vector2(0, -20), 9.0, 0.35, PI - 0.35, 16, HexTheme.DARK_GRAY, 2.6, true)
