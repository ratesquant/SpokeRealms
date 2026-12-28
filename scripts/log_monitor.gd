class_name LogMonitor
extends Node
## Writes the computer and graphics details, the speed of the game during a ride and the
## state of the sensors to the log. Another thread notices when the game stops responding.
##
## Must be the first node added to the main screen: nodes leave the tree in reverse order,
## so this one still watches while the ride is being removed.

const REPORT_EVERY := 10.0       # s
const SLOW_FRAME := 50.0         # ms, reported one by one
const SLOW_FRAMES_SHOWN := 5     # per report
const FROZEN_AFTER := 5000       # ms

var ride: Node                   # may be freed at any time
var sensors: BleSensors

var _frames: Array[float] = []   # ms
var _slow := 0
var _gpu := 0.0                  # ms, sum
var _cpu := 0.0
var _last_frame := 0
var _since_report := 0.0
var _was_riding := false
var _thread := Thread.new()
var _heartbeat := 0              # ms; written here, read by the thread
var _is_done := false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_write_details()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	get_viewport().size_changed.connect(_write_window)
	_heartbeat = Time.get_ticks_msec()
	_thread.start(_watch)


func _exit_tree() -> void:
	_is_done = true
	_thread.wait_to_finish()
	GameLog.write("game", "closed normally")
	GameLog.stop()


func _write_details() -> void:
	var memory := OS.get_memory_info()
	GameLog.write("game", "version %s, %s, Godot %s, %s build" % [TrackSelectionScreen.game_version(),
			Time.get_datetime_string_from_system(false, true),
			Engine.get_version_info()["string"], "debug" if OS.is_debug_build() else "release"])
	GameLog.write("computer", "%s %s, %s, %s, %d cores, %.1f GB memory" % [OS.get_distribution_name(),
			OS.get_version(), OS.get_model_name(), OS.get_processor_name(), OS.get_processor_count(),
			memory["physical"] / 1e9])
	GameLog.write("graphics", "%s (%s), renderer %s, driver %s %s" % [RenderingServer.get_video_adapter_name(),
			RenderingServer.get_video_adapter_vendor(), RenderingServer.get_current_rendering_method(),
			RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_api_version()])
	_write_window()
	GameLog.write("sound", "%s, %s, %.0f Hz, delay %.0f ms" % [AudioServer.get_driver_name(),
			AudioServer.output_device, AudioServer.get_mix_rate(), AudioServer.get_output_latency() * 1000.0])


func _write_window() -> void:
	var viewport := get_viewport()
	GameLog.write("graphics", "window %s, mode %d, screen %s at %.0f Hz, scale %.1f, vsync %d, limit %d fps, msaa %d, 3D scale %.2f" % [
			viewport.get_window().size, DisplayServer.window_get_mode(), DisplayServer.screen_get_size(),
			DisplayServer.screen_get_refresh_rate(), DisplayServer.screen_get_scale(),
			DisplayServer.window_get_vsync_mode(), Engine.max_fps, viewport.msaa_3d, viewport.scaling_3d_scale])


func _watch() -> void:
	# Can take seconds on some computers, so not on the main thread.
	var driver := OS.get_video_adapter_driver_info()
	if not driver.is_empty():
		GameLog.write("graphics", "driver version " + " ".join(driver))
	var frozen_since := 0
	while not _is_done:
		var beat := _heartbeat
		if frozen_since == 0 and Time.get_ticks_msec() - beat > FROZEN_AFTER:
			frozen_since = beat
			GameLog.write("game", "NOT RESPONDING for %d s; the lines above show what it was doing" % (FROZEN_AFTER / 1000))
		elif frozen_since != 0 and beat != frozen_since:
			GameLog.write("game", "responding again after %.1f s" % ((beat - frozen_since) / 1000.0))
			frozen_since = 0
		OS.delay_msec(100)


func _process(delta: float) -> void:
	_heartbeat = Time.get_ticks_msec()
	var now := Time.get_ticks_usec()
	var frame := (now - _last_frame) / 1000.0
	_last_frame = now
	var is_riding := is_instance_valid(ride) and ride.is_inside_tree()
	if not is_riding or not _was_riding:  # the first frame includes loading
		_was_riding = is_riding
		_clear()
		return
	_frames.append(frame)
	var viewport := get_viewport().get_viewport_rid()
	_gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
	_cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
	if frame > SLOW_FRAME:
		_slow += 1
		if _slow <= SLOW_FRAMES_SHOWN:
			GameLog.write("speed", "slow frame, %.0f ms, at %.0f m" % [frame, ride.physics.s])
	_since_report += delta
	if _since_report >= REPORT_EVERY:
		_report()
		_clear()


func _clear() -> void:
	_frames.clear()
	_slow = 0
	_gpu = 0.0
	_cpu = 0.0
	_since_report = 0.0


func _report() -> void:
	var count := _frames.size()
	var total := 0.0
	for frame in _frames:
		total += frame
	_frames.sort()
	GameLog.write("speed", "%.1f fps, middle %.1f, 99%% %.1f, worst %.1f ms, %d over %.0f ms; graphics card %.1f ms, drawing %.1f ms; %d draw calls, %d k triangles, %.0f MB video memory, %.0f MB memory" % [
			1000.0 * count / total, _frames[count / 2], _frames[int(count * 0.99)], _frames[-1], _slow, SLOW_FRAME,
			_gpu / count, _cpu / count,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6])
	GameLog.write("ride", "%.0f m, %.1f m/s, slope %.1f%%, %.0f W used, lap %d%s" % [ride.physics.s, ride.physics.v,
			TrackData.grade_from_sin(ride.track.sin_slope(ride.physics.s)) * 100.0, ride._power.get_power(),
			ride.stats.lap_times.size() + 1, ", paused" if get_tree().paused else ""])
	if sensors != null and not sensors.paired.is_empty():
		GameLog.write("bluetooth", sensors.describe())
