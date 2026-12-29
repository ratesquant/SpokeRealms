class_name LoadingCover
extends CanvasLayer
## "Loading" and a tip over the whole screen. It stays over a new ride until that is drawn smoothly,
## because the graphics card compiles its shaders while the first frames are drawn. That
## stands still for up to some seconds, mostly on the first ride after an installation.

signal lifted

const SMOOTH_FRAME := 40.0   # ms, a longer frame is not smooth
const SMOOTH_FRAMES := 8     # in a row
const TIME_LIMIT := 5000     # ms after the first drawn frame, for a computer that is always slow
const LEAST_TIME := 3000     # ms on the screen, to read the tip
const COMPILED: Array[RenderingServer.RenderingInfo] = [
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION,
]

var tip := ""                # set before adding it to the scene

var _shown := 0              # ms
var _frames := 0
var _smooth_after := 0       # frames, 0 = not smooth yet
var _smooth := 0             # frames in a row
var _slow: Array[String] = []  # ms of each frame that was not smooth
var _last := 0               # us, 0 before the first frame
var _first_drawn := 0        # us
var _compiled_before := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS  # also while the question to leave pauses the ride
	layer = 2  # above the HUD, below the question to leave
	set_process(false)
	_shown = Time.get_ticks_msec()
	var background := ColorRect.new()
	background.color = HexTheme.TEAL
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	# "Loading" ends just above the middle, the tip starts below it and may need more lines.
	var loading := HexTheme.make_label("Loading", 40)
	loading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	loading.anchor_bottom = 0.48
	var text := HexTheme.make_label(tip, 30, HexTheme.YELLOW)
	text.anchor_top = 0.52
	text.anchor_bottom = 1.0
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for label: Label in [loading, text]:
		label.anchor_left = 0.1
		label.anchor_right = 0.9
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(label)


## Call when the ride is in the scene tree. Measures the time between frames and never waits
## for a drawn one: a window that is covered, and a headless test, may not draw at all.
func lift_when_smooth() -> void:
	_compiled_before = _compiled()
	set_process(true)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _last == 0:  # nothing of the ride is drawn yet
		_last = now
		return
	var frame := (now - _last) / 1000.0
	_last = now
	if _frames == 0:
		_first_drawn = now
	_frames += 1
	if frame <= SMOOTH_FRAME:
		_smooth += 1
	else:
		_smooth = 0
		_slow.append("%.0f" % frame)
	if _smooth >= SMOOTH_FRAMES and _smooth_after == 0:
		_smooth_after = _frames
	var is_smooth := _smooth_after > 0
	if not is_smooth and now - _first_drawn < TIME_LIMIT * 1000:
		return
	if tip != "" and Time.get_ticks_msec() - _shown < LEAST_TIME:
		return
	GameLog.write("screen", "%s after %d frames; slow ones: %s ms; %d shader pipelines compiled" % [
			"ride is smooth" if is_smooth else "ride is NOT smooth", _smooth_after if is_smooth else _frames,
			", ".join(_slow) if not _slow.is_empty() else "0", _compiled() - _compiled_before])
	lifted.emit()
	queue_free()


## Shader pipelines since the start of the game.
static func _compiled() -> int:
	var sum := 0
	for info in COMPILED:
		sum += RenderingServer.get_rendering_info(info)
	return sum
