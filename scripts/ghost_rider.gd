class_name GhostRider
extends PathFollow3D
## A gray, see-through rider that repeats the best lap, a little to the left of the real one.
## Purely visual: neither gets in the way of the other.

const SIDE := 0.0            # m to the right of the centre line; the rider is at 1
const NEAR := Vector2(1.3, 3.0)      # m from the camera: gone, fully there
const FAR := Vector2(200.0, 260.0)   # m from the camera: fully there, gone
const APPEARS := 1.0         # s at the start of a lap
const GOES_ON := 2.0         # s after the finish, while it fades
const LABEL_HEIGHT := 1.98   # m
const LABEL_NEAR := 7.0      # m: from here on the label keeps its size on the screen
const LABEL_FAR := 90.0      # m: no label beyond this
## Frames in which it is drawn without being seen, so the graphics card prepares it behind the loading text.
const FRAMES_TO_PREPARE := 10
const AFTER_OTHERS := 5      # drawn after all other see-through things

var lap: GhostLap = null
var strength := 0.0          # 0 (not visible) to 1

var _length := 0.0
var _model := BikeModel.new()
var _label: Label3D = null
var _look := ShaderMaterial.new()
var _age := 0.0              # s since this lap began
var _prepare := FRAMES_TO_PREPARE


func _init(track: TrackData, with_watts: bool) -> void:
	_length = track.length
	loop = track.is_loop
	rotation_mode = PathFollow3D.ROTATION_XYZ
	_model.position.x = SIDE
	add_child(_model)
	if with_watts:
		_label = Label3D.new()
		_label.position = Vector3(SIDE, LABEL_HEIGHT, 0)
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.font = HudCell.FONT
		_label.font_size = 64
		_label.outline_size = 14
		_label.pixel_size = 0.0036
		_label.modulate = HexTheme.LIGHT_GRAY
		_label.outline_modulate = Color(HexTheme.DARK_GRAY, 0.7)
		_label.render_priority = AFTER_OTHERS + 3
		_label.outline_render_priority = AFTER_OTHERS + 2
		add_child(_label)


func _ready() -> void:
	# First only the depth, then the color where it is nearest. So no legs show through the body.
	var depth := ShaderMaterial.new()
	depth.shader = preload("res://shaders/ghost_depth.gdshader")
	depth.render_priority = AFTER_OTHERS
	_look.shader = preload("res://shaders/ghost.gdshader")
	_look.render_priority = AFTER_OTHERS + 1
	depth.next_pass = _look
	_model.make_ghost(depth)
	visible = false


## Starts at the line again, with another lap or null for none.
func start(p_lap: GhostLap) -> void:
	lap = p_lap
	_age = 0.0


## time: s since the start of the lap. rider: where the real one is on the rail, 0 to 1.
func follow(time: float, rider: float, eye: Vector3, delta: float) -> void:
	_age += delta
	if _prepare > 0:
		_prepare -= 1
		progress_ratio = fposmod(rider + 6.0 / _length, 1.0)
		_show(0.004, 5.0)
		return
	if lap == null or time > lap.seconds + GOES_ON:
		strength = 0.0
		visible = false
		return
	var distance := lap.distance_at(time)
	progress_ratio = fposmod(distance, _length) / _length if loop else minf(distance / _length, 1.0)
	var away := eye.distance_to(global_transform * Vector3(SIDE, 1.0, 0))
	_show(smoothstep(0.0, APPEARS, _age) * (1.0 - clampf((time - lap.seconds) / GOES_ON, 0.0, 1.0))
			* smoothstep(NEAR.x, NEAR.y, away) * (1.0 - smoothstep(FAR.x, FAR.y, away)), away)
	if visible:
		var cadence := lap.cadence_at(time)
		var power := lap.power_at(time)
		_model.animate(lap.speed_at(time), power, delta, cadence)
		if _label != null:
			_label.text = "%.0f W" % power


func _show(p_strength: float, away: float) -> void:
	strength = p_strength
	visible = strength > 0.0
	_look.set_shader_parameter("strength", strength)
	if _label != null:
		_label.visible = away < LABEL_FAR
		_label.scale = Vector3.ONE * maxf(1.0, away / LABEL_NEAR)
		_label.position.y = LABEL_HEIGHT + 0.1 * _label.scale.y
		_label.modulate.a = strength
		_label.outline_modulate.a = 0.7 * strength
