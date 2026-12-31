class_name Fireworks
extends Node3D
## The one firework show of a track: classic round ones in many colors, in the distance ahead of the
## rider. It begins when the rider passes `fireworks_at`, once in each lap. fireworks.gdshader
## calculates every spark from the time since the launch, so it costs nothing while none flies.
## Before it begins, dusk falls slowly, because colors look pale in front of a bright sky.

const SOUND := "res://sounds/finish/firework.wav"
const LOOK_FROM := 80.0      # m of road after the start, from where it is straight ahead
const SPARKS := 420          # per shell
const PARTS := 5             # of the trail of a spark
const RISE := 1.9            # s from the launch to the burst
const LASTS := 4.0           # s from the burst until the last spark is gone
const SOUND_SPEED := 340.0   # m/s: the bang comes later than the light
const VOICES := 6            # bangs at the same time
const WATCHED := Vector2(0.0, 140.0)  # m after the start, the road where the show is watched
const DUSK_BEFORE := 60.0      # m of road before the start where it begins to get dark
const DUSK_FALLS := 12.0     # s
const DUSK_LIFTS := 24.0     # s, after the show
const APART := 0.55          # rad, at least, between the show and a balloon
## Frames in which it is drawn while it is too small to see, so the graphics card prepares it
## behind the loading text.
const FRAMES_TO_PREPARE := 10

## s from the start to the launch, m to the right, m above the road, m from the middle to the outermost spark.
## Later ones are more to the left, because the road bends that way while the rider gets faster.
const SHELLS: Array[Vector4] = [
	Vector4(0.0, 0.0, 135.0, 150.0),
	Vector4(2.4, -150.0, 115.0, 110.0), Vector4(2.9, 135.0, 130.0, 118.0),
	Vector4(5.0, 0.0, 140.0, 145.0),
	Vector4(6.8, -185.0, 115.0, 108.0), Vector4(7.2, -15.0, 95.0, 100.0), Vector4(7.6, 150.0, 105.0, 112.0),
	Vector4(9.6, -120.0, 110.0, 135.0), Vector4(10.1, 60.0, 85.0, 110.0),
	Vector4(11.6, -260.0, 75.0, 108.0), Vector4(11.9, 60.0, 80.0, 112.0), Vector4(12.2, -100.0, 65.0, 104.0),
	Vector4(12.6, -200.0, 90.0, 122.0), Vector4(12.9, -20.0, 88.0, 118.0), Vector4(13.4, -120.0, 85.0, 150.0),
]
## Outer sparks, inner sparks, and what the outer ones turn into.
const COLORS: Array[Array] = [
	[Color("ff2a3c"), Color("ffd23a"), Color("ff2a3c")], [Color("2f7bff"), Color("ffffff"), Color("38e0ff")],
	[Color("2fe05a"), Color("ff3fb0"), Color("d8ff4a")], [Color("ffb52e"), Color("3a6cff"), Color("ff5a1e")],
	[Color("b04bff"), Color("4dff9a"), Color("ff5ad0")], [Color("ff4fa0"), Color("7fe8ff"), Color("ffffff")],
	[Color("ff7a1e"), Color("a24bff"), Color("ffd23a")], [Color("25d8e8"), Color("ff4a3a"), Color("4a7dff")],
]

## "launch" or "bang", for the tests.
signal played(kind: String)

var start_s := -1.0          # m along the lap, negative without a show
var dusk := 0.0              # 0 to 1, how dark it is
var middle := Vector3.ZERO   # on the ground below the show

var _length := 0.0
var _last := 0.0             # m, total distance in the last frame
var _since := INF            # s since the start of the show
var _dome := MeshInstance3D.new()
var _prepare := FRAMES_TO_PREPARE
var _shells: Array[MultiMeshInstance3D] = []
var _voices: Array[AudioStreamPlayer3D] = []
var _next_voice := 0
var _heard: Array[bool] = []  # per shell, its bang in this show


func build(track: TrackData, view: TrackView) -> void:
	if track.fireworks_at < 0.0:
		return
	_length = track.length
	start_s = track.fireworks_at * track.length
	var watched_from := (start_s + LOOK_FROM) / view.sample_length()
	var from := view.road.plan_at(watched_from, 0.0)
	var yaw := view.road.yaw_at(watched_from)
	var ahead := Vector2(0, -1).rotated(-yaw)
	var at := from + ahead * track.fireworks_distance
	middle = Vector3(at.x, view.terrain.height(at), at.y)
	var road_y := view.road.height_at(start_s / view.sample_length())
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _ribbon()
	multimesh.instance_count = SPARKS + 2  # and the light of the burst, and the rocket
	for i in multimesh.instance_count:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
	var right := Vector3(-ahead.y, 0, ahead.x)
	for i in SHELLS.size():
		var plan := SHELLS[i]
		var shell := MultiMeshInstance3D.new()
		shell.multimesh = multimesh
		shell.position = Vector3(at.x, road_y + plan.z, at.y) + right * plan.y
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var reach := 2.5 * plan.w
		shell.custom_aabb = AABB(Vector3(-reach, middle.y - shell.position.y, -reach), Vector3(2.0 * reach, reach + shell.position.y - middle.y, 2.0 * reach))
		# s of the rise, radius, height above the launch, and a number that makes it different from the others.
		shell.set_instance_shader_parameter("shell", Vector4(RISE, plan.w, shell.position.y - middle.y, i + 1.0))
		var colors := COLORS[i % COLORS.size()]
		for k in 3:
			var color: Color = colors[k].srgb_to_linear()
			shell.set_instance_shader_parameter(["outer", "inner", "later"][k], Vector3(color.r, color.g, color.b))
		shell.visible = false
		add_child(shell)
		_shells.append(shell)
		_heard.append(true)
	_add_dome()
	for i in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.stream = load(SOUND)
		voice.unit_size = 260.0
		voice.max_distance = 1600.0
		voice.max_db = 0.0
		voice.bus = GameSound.EFFECTS
		add_child(voice)
		_voices.append(voice)
	_show()


## Call every frame with the total distance of the rider in m.
func follow(s: float, eye: Vector3, delta: float) -> void:
	if start_s < 0.0:
		return
	var before := _since
	if floorf((s - start_s) / _length) > floorf((_last - start_s) / _length):
		before = -1.0
		_since = 0.0
		_heard.fill(false)
	else:
		_since += delta
	_last = s
	for i in SHELLS.size():
		var launch := SHELLS[i].x
		if before < launch and _since >= launch:
			played.emit("launch")
		# Remembered, because the moment of a bang changes while the rider comes nearer.
		var bang := launch + RISE + eye.distance_to(_shells[i].global_position) / SOUND_SPEED
		if _since >= bang and not _heard[i]:
			_heard[i] = true
			var voice := _voices[_next_voice]
			_next_voice = (_next_voice + 1) % VOICES
			voice.position = _shells[i].position
			voice.pitch_scale = clampf(95.0 / SHELLS[i].w, 0.75, 1.3)  # small ones sound higher
			voice.play()
			played.emit("bang")
	var is_near_start := fposmod(s - start_s + DUSK_BEFORE, _length) < DUSK_BEFORE
	if is_near_start or is_flying():
		dusk = move_toward(dusk, 1.0, delta / DUSK_FALLS)
	else:
		dusk = move_toward(dusk, 0.0, delta / DUSK_LIFTS)
	_dome.position = eye
	_prepare = maxi(_prepare - 1, 0)
	_show()


func is_flying() -> bool:
	return _since < SHELLS[-1].x + RISE + LASTS


func _show() -> void:
	_dome.visible = dusk > 0.0 or _prepare > 0
	(_dome.material_override as ShaderMaterial).set_shader_parameter("dusk", smoothstep(0.0, 1.0, dusk))
	for i in _shells.size():
		var age := _since - SHELLS[i].x
		var is_seen := age >= 0.0 and age < RISE + LASTS
		_shells[i].visible = is_seen or (_prepare > 0 and i == 0)
		# Drawn also behind the rider: at the start line the show is out of view.
		_shells[i].extra_cull_margin = 16384.0 if _prepare > 0 else 0.0
		if _shells[i].visible:
			_shells[i].set_instance_shader_parameter("age", age if is_seen else -1.0)


## True if a place in the sky is close to the show, seen from the road where it is watched.
func is_near(at: Vector2, view: TrackView) -> bool:
	if start_s < 0.0:
		return false
	for s: float in [WATCHED.x, (WATCHED.x + WATCHED.y) / 2.0, WATCHED.y]:
		var here := view.road.plan_at((start_s + s) / view.sample_length(), 0.0)
		if absf((at - here).angle_to(Vector2(middle.x, middle.z) - here)) < APART:
			return true
	return false


func _add_dome() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0  # the shader makes it large
	sphere.height = 2.0
	sphere.radial_segments = 24
	sphere.rings = 12
	_dome.mesh = sphere
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/dusk.gdshader")
	material.render_priority = -1  # in front of the clouds, behind the show
	_dome.material_override = material
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.extra_cull_margin = 16384.0
	add_child(_dome)


## A strip along Y from 0, the front of a spark, to 1, the end of its trail.
static func _ribbon() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in PARTS:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.add_vertex(Vector3(corner.x - 0.5, (i + corner.y) / PARTS, 0))
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/fireworks.gdshader")
	material.set_shader_parameter("sparks", SPARKS)
	st.set_material(material)
	return st.commit()
