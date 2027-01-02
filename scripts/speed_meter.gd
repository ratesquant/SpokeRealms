class_name SpeedMeter
extends Node
## Measures during a ride how many seconds were drawn more slowly than the screen shows frames. Not while
## paused, and not while another program is in front, because a system may then draw less often.

const START_LATE := 5.0      # s, the first ones are slower
const ENOUGH := 0.95         # of the wanted frames

var seconds := 0
var slow_seconds := 0

var _gpu := PackedFloat32Array()  # ms, average of each second
var _wanted := 60.0          # frames per second
var _wait := START_LATE
var _last := 0               # us, 0 = begin again
var _time := 0.0
var _frames := 0
var _gpu_sum := 0.0


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	if Engine.max_fps > 0:
		_wanted = Engine.max_fps
	var screen := DisplayServer.screen_get_refresh_rate()
	if screen > 0.0:
		_wanted = minf(_wanted, screen)


func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED:
		_last = 0


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var frame := (now - _last) / 1e6
	var is_first := _last == 0
	_last = now if get_window().has_focus() else 0
	if is_first or _last == 0:
		_clear()
		return
	add_frame(frame, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))


## frame: s. gpu: ms.
func add_frame(frame: float, gpu: float) -> void:
	_wait -= frame
	if _wait > 0.0:
		return
	_time += frame
	_frames += 1
	_gpu_sum += gpu
	if _time >= 1.0:
		seconds += 1
		slow_seconds += int(_frames / _time < ENOUGH * _wanted)
		_gpu.append(_gpu_sum / _frames)
		_clear()


func slow_share() -> float:
	return slow_seconds / maxf(seconds, 1.0)


## Share of the time for one frame that the graphics card needs in the busiest twentieth of the ride.
## 0 on Apple's chips: they run slower while there is little to do, so their time is always long.
func gpu_share() -> float:
	if _gpu.is_empty() or RenderingServer.get_video_adapter_name().begins_with("Apple"):
		return 0.0
	var sorted := _gpu.duplicate()
	sorted.sort()
	return sorted[int(sorted.size() * 0.95)] / 1000.0 * _wanted


func _clear() -> void:
	_time = 0.0
	_frames = 0
	_gpu_sum = 0.0
