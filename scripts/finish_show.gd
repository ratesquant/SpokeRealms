class_name FinishShow
extends Node3D
## What makes the end of a lap a small party: a bell 100 m before the line, and at the line a
## fanfare and confetti cannons under strings of pennants. The cannons stand a little past the line and fire when the
## rider crosses it, so the confetti opens in front of the rider, who then rides through it.

const FOLDER := "res://sounds/finish/"
const BELL_BEFORE := 100.0   # m
## Pairs of cannons: m past the line, and s after crossing it. Made for about 9 m/s (20 mph):
## the rider gets to each pair 1.5 to 2 s after its shot, when the air is full of paper.
const PAIRS: Array[Vector2] = [Vector2(15.0, 0.0), Vector2(27.0, 1.0), Vector2(39.0, 2.0)]
const OFFSET := 4.0          # m from the centre line
const GARLAND_HEIGHT := 5.0  # m, of the pennants above each pair
const CONFETTI := 620        # pieces per cannon
const STREAMERS := 22        # per cannon
const STREAMER_PARTS := 20
const LASTS := 14.0          # s, then everything has disappeared
const TUBE := 0.95           # m
const COLORS: Array[Color] = [HexTheme.ORANGE, EventProps.WHITE, HexTheme.TEAL]
## Frames in which the paper is drawn while it is too small to see. So the graphics card
## prepares it behind the loading text, and not at the first finish.
const FRAMES_TO_PREPARE := 10

## "bell" or "finish", for the tests.
signal played(kind: String)

var cannons: Array[Node3D] = []

var _length := 0.0
var _last := 0.0             # m, total distance in the last frame
var _since := INF            # s since the line was crossed
var _prepare := FRAMES_TO_PREPARE
var _delays: Array[float] = []
var _papers: Array[MultiMeshInstance3D] = []  # two for each cannon
var _bangs: Array[AudioStreamPlayer3D] = []   # one for each pair
var _fired: Array[bool] = []
var _bell: AudioStreamPlayer3D
var _fanfare: AudioStreamPlayer


func build(track: TrackData, view: TrackView) -> void:
	_length = track.length
	var confetti := _confetti_mesh()
	var streamer := _streamer_mesh()
	var garlands: Array[Transform3D] = []
	for pair in PAIRS:
		var sample := pair.x / view.sample_length()
		var place := view.surface_at(sample, 0.0)
		for side: float in [-1.0, 1.0]:
			if view.is_free(sample, side * OFFSET):
				_add_cannon(view, sample, side, pair.y, confetti, streamer)
		if view.is_free(sample, OFFSET) and view.is_free(sample, -OFFSET):
			garlands.append(Transform3D(view.facing(sample), place).translated_local(Vector3(0, 0, -0.7)))
		_bangs.append(_add_place("cannon", place + Vector3(0, 1.5, 0), 14.0, 150.0))
		_fired.append(true)
	TrackView.add_group(self, EventProps.garland(2.0 * OFFSET + 0.5, GARLAND_HEIGHT), garlands, 0.0, true)
	# It hangs at the line, so it gets louder on the way there.
	_bell = _add_place("bell", view.surface_at(0.0, 3.5) + Vector3(0, 2.0, 0), 45.0, 400.0)
	_fanfare = AudioStreamPlayer.new()
	_fanfare.stream = load(FOLDER + "fanfare.wav")
	_fanfare.volume_db = -3.0
	_fanfare.bus = GameSound.EFFECTS
	add_child(_fanfare)
	_show_paper()


## Call every frame with the total distance of the rider in m.
func follow(s: float, delta: float) -> void:
	if floorf((s + BELL_BEFORE) / _length) > floorf((_last + BELL_BEFORE) / _length):
		_bell.play()
		played.emit("bell")
	if floorf(s / _length) > floorf(_last / _length):
		_since = 0.0
		_fired.fill(false)
		_fanfare.play()
		played.emit("finish")
	else:
		_since += delta
	_last = s
	for i in PAIRS.size():
		if not _fired[i] and _since >= PAIRS[i].y:
			_fired[i] = true
			_bangs[i].play()
	_prepare = maxi(_prepare - 1, 0)
	_show_paper()


func is_paper_visible() -> bool:
	return _papers.any(func(paper: MultiMeshInstance3D) -> bool: return paper.visible)


func _show_paper() -> void:
	for i in _papers.size():
		var age := _since - _delays[i]
		var is_flying := age >= 0.0 and age < LASTS
		_papers[i].visible = is_flying or _prepare > 0
		if _papers[i].visible:
			_papers[i].set_instance_shader_parameter("age", age if is_flying else LASTS)


func _add_cannon(view: TrackView, sample: float, side: float, delay: float, confetti: Mesh, streamer: Mesh) -> void:
	var cannon := Node3D.new()
	cannon.transform = Transform3D(view.facing(sample), view.surface_at(sample, side * OFFSET))
	add_child(cannon)
	cannons.append(cannon)
	# Towards the road, and a little towards the rider.
	var aim := Vector3(-side * 0.6, 1.0, 0.15).normalized()
	var base := Vector3(0, 0.22, 0)
	var model := MeshInstance3D.new()
	model.mesh = _cannon_mesh(base, aim)
	cannon.add_child(model)
	var muzzle := base + aim * TUBE
	var ahead := view.surface_at(sample + 4.0, side * OFFSET) - cannon.position
	var slope := ahead.y / Vector2(ahead.x, ahead.z).length()
	for paper: Array in [[confetti, CONFETTI], [streamer, STREAMERS]]:
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = paper[0]
		multimesh.instance_count = paper[1]
		for i in multimesh.instance_count:
			multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.position = muzzle
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.custom_aabb = AABB(Vector3(-12, -4, -10), Vector3(24, 14, 20))
		instance.set_instance_shader_parameter("aim", aim)
		instance.set_instance_shader_parameter("ground", Vector2(-muzzle.y, slope))
		instance.set_instance_shader_parameter("number", float(cannons.size()))
		cannon.add_child(instance)
		_papers.append(instance)
		_delays.append(delay)


func _add_place(sound: String, at: Vector3, full_at: float, silent_at: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = load(FOLDER + sound + ".wav")
	player.position = at
	player.unit_size = full_at
	player.max_distance = silent_at
	player.max_db = 0.0
	player.bus = GameSound.EFFECTS
	add_child(player)
	return player


## A striped tube on a small stand.
static func _cannon_mesh(base: Vector3, aim: Vector3) -> ArrayMesh:
	var shape := LowPoly.new()
	shape.add_box(Vector3(0.5, 0.3, 0.5), Vector3(0, -0.07, 0), HexTheme.DARK_GRAY)
	const RINGS := 6
	for i in RINGS:
		var ring := LowPoly.cylinder(0.13, 0.13, TUBE / RINGS, 14)
		var from := base + aim * TUBE * i / RINGS
		shape.add(ring, LowPoly.between(from, from + aim * TUBE / RINGS), COLORS[i % COLORS.size()])
	shape.add(LowPoly.cylinder(0.15, 0.15, 0.05, 14),
			LowPoly.between(base + aim * (TUBE - 0.05), base + aim * TUBE), HexTheme.YELLOW)
	shape.add(LowPoly.cylinder(0.11, 0.11, 0.01, 14),
			LowPoly.between(base + aim * TUBE, base + aim * (TUBE + 0.01)), HexTheme.DARK_GRAY)
	return shape.commit()


static func _confetti_mesh() -> ArrayMesh:
	return _strip(1, false)


## A long ribbon: the shader gives it its shape.
static func _streamer_mesh() -> ArrayMesh:
	return _strip(STREAMER_PARTS, true)


## Pieces from 0 to 1 along Y, one after another. Vertex color red: 1 for streamers.
static func _strip(parts: int, is_streamer: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in parts:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_color(Color(1.0 if is_streamer else 0.0, 0, 0))
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3(corner.x - 0.5, (i + corner.y) / parts, 0))
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/confetti.gdshader")
	st.set_material(material)
	return st.commit()
