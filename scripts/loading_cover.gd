class_name LoadingCover
extends CanvasLayer
## "Loading" over the whole screen. It stays over a new ride until that is drawn smoothly,
## because the graphics card compiles its shaders while the first frames are drawn. That
## stands still for up to some seconds, mostly on the first ride after an installation.

signal lifted

const SMOOTH_FRAME := 40.0   # ms, a longer frame is not smooth
const SMOOTH_FRAMES := 8     # in a row
const TIME_LIMIT := 5000     # ms after the first drawn frame, for a computer that is always slow
const COMPILED: Array[RenderingServer.RenderingInfo] = [
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION,
]

var _frames := 0
var _smooth := 0             # frames in a row
var _slow: Array[String] = []  # ms of each frame that was not smooth
var _last := 0               # us, 0 before the first frame
var _first_drawn := 0        # us
var _compiled_before := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS  # also while the question to leave pauses the ride
	layer = 2  # above the HUD, below the question to leave
	set_process(false)
	var background := ColorRect.new()
	background.color = HexTheme.TEAL
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var label := HexTheme.make_label("Loading", 40)
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
	var is_smooth := _smooth >= SMOOTH_FRAMES
	if not is_smooth and now - _first_drawn < TIME_LIMIT * 1000:
		return
	GameLog.write("screen", "%s after %d frames; slow ones: %s ms; %d shader pipelines compiled" % [
			"ride is smooth" if is_smooth else "ride is NOT smooth", _frames,
			", ".join(_slow) if not _slow.is_empty() else "0", _compiled() - _compiled_before])
	lifted.emit()
	queue_free()


## Shader pipelines since the start of the game.
static func _compiled() -> int:
	var sum := 0
	for info in COMPILED:
		sum += RenderingServer.get_rendering_info(info)
	return sum
