class_name LoadingCover
extends CanvasLayer
## The loading screen: how far the loading is, as a rider on the profile of the track, and a tip.
## Another processor core builds the track meanwhile, so the picture moves. After that it stays over
## the new ride until that is drawn smoothly, because the graphics card compiles its shaders while the
## first frames are drawn. That stands still for up to some seconds, mostly on the first ride after
## an installation.

signal lifted

const SMOOTH_FRAME := 40.0   # ms, a longer frame is not smooth
const SMOOTH_FRAMES := 8     # in a row
const TIME_LIMIT := 5000     # ms after the first drawn frame, for a computer that is always slow
const LEAST_TIME := 2000     # ms on the screen, to read the tip
const BUILT := 0.9           # share of the loading when the track is built
const AHEAD := 0.04          # the picture goes on by this much at most while a part takes long
const CATCH_UP := 6.0        # per second, how quickly the picture follows
const FINISH := 250.0        # ms at least, for the last part of the way
const COMPILED: Array[RenderingServer.RenderingInfo] = [
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION,
]

var tip: String
var progress: BuildProgress
## Esc while the track is built. The question to leave comes when it is there.
var wants_to_leave := false

var _picture: LoadingPicture
var _status := HexTheme.make_label("", 24)
var _is_built := false
var _real := 0.0             # share that is done
var _ahead := 0.0            # see AHEAD
var _shown := 0              # ms
var _frames := 0
var _smooth_after := 0       # frames, 0 = not smooth yet
var _smooth := 0             # frames in a row
var _slow: Array[String] = []  # ms of each frame that was not smooth
var _last := 0               # us, 0 before the first frame
var _first_drawn := 0        # us
var _compiled_before := 0


func _init(track: TrackData, p_tip: String) -> void:
	tip = p_tip
	progress = BuildProgress.new(track)
	process_mode = PROCESS_MODE_ALWAYS  # also while the question to leave pauses the ride
	layer = 2  # above the HUD, below the question to leave
	_shown = Time.get_ticks_msec()
	var background := ColorRect.new()
	background.color = HexTheme.TEAL
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_picture = LoadingPicture.new(track)
	_place(_picture, 0.16, 0.24, 0.62)
	_add_text(HexTheme.make_label(track.display_name, 40), 0.08, 0.2)
	_add_text(_status, 0.66, 0.74)
	_add_text(HexTheme.make_label(tip, 30, HexTheme.YELLOW), 0.78, 1.0)
	_show_share(0.0)


func _add_text(label: Label, top: float, bottom: float) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(label, 0.04, top, bottom)


## Shares of the screen; `side` is free at the left and at the right.
func _place(control: Control, side: float, top: float, bottom: float) -> void:
	control.anchor_left = side
	control.anchor_right = 1.0 - side
	control.anchor_top = top
	control.anchor_bottom = bottom
	add_child(control)


func _show_share(share: float) -> void:
	_picture.share = share
	_status.text = "%s %d%%" % ["Preparing graphics" if _is_built else "Loading", roundi(100.0 * share)]


func _unhandled_key_input(event: InputEvent) -> void:
	if not _is_built and event.is_action_pressed("ui_cancel"):
		wants_to_leave = not wants_to_leave
		get_viewport().set_input_as_handled()


## Call when the track is built, and let this be drawn before the ride joins the scene tree: after that
## nothing moves for a moment.
func show_built() -> void:
	_is_built = true
	_show_share(BUILT)


## Call when the ride is in the scene tree. Measures the time between frames and never waits
## for a drawn one: a window that is covered, and a headless test, may not draw at all.
func lift_when_smooth() -> void:
	_compiled_before = _compiled()
	_last = Time.get_ticks_usec()


func _process(delta: float) -> void:
	_picture.time += delta
	if not _is_built:
		_follow_progress(delta)
	elif _last > 0:
		_wait_until_smooth(delta)


## The picture is never more than AHEAD in front of what is really done, and never goes back.
func _follow_progress(delta: float) -> void:
	var real := BUILT * progress.share
	_ahead = minf(_ahead + 0.5 * AHEAD * delta, AHEAD) if real == _real else 0.0
	_real = real
	var goal := minf(real + _ahead, BUILT)
	_show_share(maxf(_picture.share, lerpf(_picture.share, goal, 1.0 - exp(-CATCH_UP * delta))))


func _wait_until_smooth(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var frame := (now - _last) / 1000.0
	_last = now
	_frames += 1
	if _frames == 1:
		return  # nothing of the ride is drawn yet
	if _frames == 2:
		_first_drawn = now
	if frame <= SMOOTH_FRAME:
		_smooth += 1
	else:
		_smooth = 0
		_slow.append("%.0f" % frame)
	if _smooth >= SMOOTH_FRAMES and _smooth_after == 0:
		_smooth_after = _frames - 1
	var is_smooth := _smooth_after > 0
	if not is_smooth and now - _first_drawn < TIME_LIMIT * 1000:
		return
	# The rest of the way takes the time that is left to read the tip.
	var left := maxf(LEAST_TIME - (Time.get_ticks_msec() - _shown), 0.0)
	_show_share(minf(_picture.share + (1.0 - BUILT) * 1000.0 * delta / maxf(left, FINISH), 1.0))
	if _picture.share < 1.0 or left > 0.0:
		return
	GameLog.write("screen", "%s after %d frames; slow ones: %s ms; %d shader pipelines compiled" % [
			"ride is smooth" if is_smooth else "ride is NOT smooth", _smooth_after if is_smooth else _frames - 1,
			", ".join(_slow) if not _slow.is_empty() else "0", _compiled() - _compiled_before])
	lifted.emit()
	queue_free()


## Shader pipelines since the start of the game.
static func _compiled() -> int:
	var sum := 0
	for info in COMPILED:
		sum += RenderingServer.get_rendering_info(info)
	return sum
