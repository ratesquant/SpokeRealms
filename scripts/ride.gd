extends Node3D
## Ride screen: connects power input, physics, statistics, the 3D view and the HUD.

signal ride_ended
signal clock_started

const BRAKE_FORCE := 200.0   # N
const FADE_BEFORE := 0.35    # s, on a track that is not a loop
const FADE_AFTER := 0.6      # s
const VIEW_KEYS: Dictionary[Key, FollowCamera.View] = {
	KEY_1: FollowCamera.View.CHASE, KEY_KP_1: FollowCamera.View.CHASE,
	KEY_2: FollowCamera.View.CLOSE, KEY_KP_2: FollowCamera.View.CLOSE,
	KEY_3: FollowCamera.View.FIRST_PERSON, KEY_KP_3: FollowCamera.View.FIRST_PERSON,
}

# Set these before adding the ride to the scene tree.
@export var track: TrackData

var physics: BikePhysics
var stats: RideStats
var power_history: ValueHistory
var heart_history: ValueHistory  # null without a paired heart rate strap
var storage := RideStorage.new()
var settings := GameSettings.new()
var sensors: BleSensors          # may be null
var keyboard_power := false      # only for testing, and only without a paired power meter
var show_fps := false            # only for testing
var chalk_message := ""          # name of the message on the road, empty for none
## Behind the "Loading" text. The ride is drawn, but the bike and the clock do not start.
var is_covered := false
## Filled in when the ride is saved.
var saved_ride := {}
var power_curve: Dictionary[int, float] = {}
var earlier_best: Dictionary[int, float] = {}

var _is_prepared := false
var _previous_s := 0.0
var _best_lap := INF           # s, from earlier rides
var _saved := false
var _recorder: RideRecorder
var _daylight: Daylight
var _fade: ColorRect           # null on a loop
var _message: ChalkMessage     # null without one, and after the rider has passed it
var _drawings: ChalkDrawings
var _finish: FinishShow
var _ghost: GhostRider         # null if the settings leave it out
var _best_ghost: GhostLap      # from lap 2 onward the best lap ever, null without one

@onready var _track_view: TrackView = prepare()
@onready var _bike: PathFollow3D = $Track/Bike
@onready var _rider: Node3D = $Track/Bike/Rider
@onready var _rider_model: BikeModel = $Track/Bike/Rider/Model
@onready var _camera: FollowCamera = $Camera
@onready var _power: PowerSource = $Power  # the keyboard, replaced if it may not be used
@onready var _hud := $Hud
@onready var _sound: BikeSound = $Sound
@onready var _nature: NatureSound = $Nature


## Builds the track, the slow part. May be called before the ride is in the scene tree, also by
## another processor core, if nothing else uses the ride meanwhile.
func prepare(progress: BuildProgress = null) -> TrackView:
	var view: TrackView = $Track
	if not _is_prepared:
		_is_prepared = true
		view.progress = progress
		view.build(track, Daylight.fog_of(track))
		view.progress = null
	return view


func _ready() -> void:
	physics = BikePhysics.new(track)
	stats = RideStats.new(track.length)
	power_history = ValueHistory.new(settings.power_history_s)
	_recorder = storage.new_recorder(track.id)
	if sensors != null and BleSensors.HEART in sensors.paired:
		heart_history = ValueHistory.new(settings.power_history_s)
	if sensors != null and BleSensors.POWER in sensors.paired:
		_use_power_from(SensorPowerSource.new(sensors))
	elif not keyboard_power:
		_use_power_from(PowerSource.new())  # always 0 W
	GameLog.write("ride", "power from the power meter" if _power is SensorPowerSource
			else "power from the keyboard" if keyboard_power else "no power meter is paired, so there is no power")
	_best_lap = RideStorage.best_lap(storage.load_rides(track.id))
	_daylight = Daylight.new(track, $Environment, $Sun)
	Detail.apply_to(get_viewport(), $Sun)
	if chalk_message != "" and _track_view.message_at >= 0.0:
		_message = ChalkMessage.new()
		_track_view.add_child(_message)
		_message.build(track, _track_view, chalk_message)
	_drawings = ChalkDrawings.new()
	_track_view.add_child(_drawings)
	_drawings.build(track, _track_view, settings.next_drawing)
	_finish = FinishShow.new()
	_track_view.add_child(_finish)
	_finish.build(track, _track_view)
	if settings.ghost != GameSettings.GHOST_OFF:
		_add_ghost()
	_nature.setup(_track_view, track.evening)
	$Clouds.setup(track.cloud_amount, $Sun.global_basis.z, track.sky)
	if track.evening:
		$Clouds.set_evening()
	if not track.is_loop:
		_add_fade()
	_hud.setup(settings, track, power_history, heart_history, show_fps)
	$LeaveDialog.leave_confirmed.connect(end_ride)


func _physics_process(delta: float) -> void:
	if is_covered:
		return
	_previous_s = physics.s
	var power := _power.get_power()
	var brake := BRAKE_FORCE if Input.is_key_pressed(KEY_SPACE) else 0.0
	physics.step(power, brake, delta)
	var was_started := stats.started
	var laps := stats.lap_times.size()
	var heart_rate := _heart_rate()
	stats.add_tick(_previous_s, physics.s, power, delta, heart_rate)
	if stats.started and not was_started:
		clock_started.emit()
	if stats.started:
		power_history.add_tick(power, delta)
		_recorder.add_tick(power, delta, _values_now)
		if heart_history != null:
			heart_history.add_tick(heart_rate if heart_rate > 0 else NAN, delta)
	if _ghost != null and stats.lap_times.size() > laps:
		_start_ghost_lap()  # after the recorder, which may just have written the last second of the lap


func _process(delta: float) -> void:
	# Draw between the last two physics ticks for smooth motion.
	var s := lerpf(_previous_s, physics.s, Engine.get_physics_interpolation_fraction())
	_bike.progress_ratio = fmod(s, track.length) / track.length
	_rider_model.animate(physics.v, _power.get_power(), delta)
	_sound.speed = physics.v
	_sound.coasting = _power.get_power() < RideStats.ZERO_POWER_THRESHOLD
	_camera.follow(_rider.global_transform)
	_track_view.animate(_bike.progress_ratio, _rider.global_position, delta)
	if _message != null and _message.is_passed(s, _track_view):
		_message.queue_free()
		_message = null
	_drawings.follow(s)
	_finish.follow(s, delta)
	_nature.follow(_rider.global_transform, _bike.progress_ratio * _track_view.samples, physics.v, delta)
	var fog := _track_view.fog.thickness(fmod(s, track.length))
	_daylight.set_fog(fog)
	$Clouds.set_visibility(1.0 - 0.7 * fog)
	_track_view.rainbow.follow(_bike.progress_ratio * _track_view.samples, _camera.global_position, fog, _track_view.fireworks.dusk)
	if _track_view.fireworks.start_s >= 0.0:
		_track_view.fireworks.follow(s, _camera.global_position, delta)
		_daylight.set_dusk(_track_view.fireworks.dusk)
	if _track_view.sea != null:
		_track_view.sea.follow(_camera.global_position)
		_daylight.set_sea(_camera.global_position.y)
	if _ghost != null:
		_follow_ghost(s, delta)
	if _fade != null:
		_fade.color.a = fade_at(s, physics.v, track.length)
	_hud.show_motion(_power.get_power(), physics.v, track.sin_slope(s), s)
	_hud.show_power_signal(_power is KeyboardPowerSource or _power.is_connected_to_sensor())
	_hud.show_cadence(_cadence())
	_hud.show_heart_rate(_heart_rate())
	_hud.show_stats(stats, minf(_best_lap, RideStats.best_lap(stats.lap_times)))


func _add_ghost() -> void:
	var rides := storage.load_rides(track.id)
	_best_ghost = GhostLap.best_of(rides, storage, false, track.length)
	var first := GhostLap.best_of(rides, storage, true, track.length)
	_ghost = GhostRider.new(track, settings.ghost == GameSettings.GHOST_WITH_WATTS)
	_track_view.add_child(_ghost)
	_ghost.start(first)
	GameLog.write("ride", "ghost: first lap %s, best lap %s" % [Units.lap_time(first.seconds if first != null else INF),
			Units.lap_time(_best_ghost.seconds if _best_ghost != null else INF)])


## The rider has just begun another lap. A lap that was better than the ghost becomes the ghost.
func _start_ghost_lap() -> void:
	var last := stats.lap_times.size() - 1
	if _best_ghost == null or stats.last_lap() < _best_ghost.seconds:
		var ridden := GhostLap.make(_recorder.recorded(), stats.lap_start(), stats.last_lap(), last, track.length)
		if ridden != null:
			_best_ghost = ridden
	_ghost.start(_best_ghost)


## s: the drawn place of the rider, a little behind the last physics tick.
func _follow_ghost(s: float, delta: float) -> void:
	var late := (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
	var time := maxf(stats.current_lap_time() - late, 0.0)
	_ghost.follow(time, _bike.progress_ratio, _camera.global_position, delta)
	var in_lap := maxf(s - stats.lap_times.size() * track.length, 0.0)
	_hud.show_gap(time - _ghost.lap.time_at(in_lap) if _ghost.lap != null else NAN)
	_hud.show_ghost_position(minf(_ghost.lap.distance_at(time) / track.length, 1.0) if _ghost.lap != null else NAN)


## For the whole ride, also while a meter is not connected: a ride never mixes measured
## power with power from the keyboard.
func _use_power_from(source: PowerSource) -> void:
	_power.free()
	_power = source
	_power.name = "Power"
	add_child(_power)


## For the recorder; NAN if unknown.
func _values_now() -> Dictionary:
	var has_meter := _power is SensorPowerSource
	var heart_rate := _heart_rate()
	return {
		"distance_m": stats.distance,
		"speed_mps": physics.v,
		"has_power": not has_meter or _power.is_connected_to_sensor(),
		"heart_rate_bpm": float(heart_rate) if heart_rate > 0 else NAN,
		"cadence_rpm": _cadence(),
		"grade_percent": TrackData.grade_from_sin(track.sin_slope(physics.s)) * 100.0,
		"fps": Engine.get_frames_per_second(),
	}


## rpm, NAN if unknown: only the power meter measures it.
func _cadence() -> float:
	var is_measured := _power is SensorPowerSource and _power.is_connected_to_sensor()
	return sensors.get_cadence() if is_measured else NAN


## bpm, 0 if unknown.
func _heart_rate() -> int:
	return sensors.get_heart_rate() if sensors != null else 0


## The rider goes back to the start of an open track at the same speed. A short fade to
## black hides the jump. Returns 0 (clear) to 1 (black).
static func fade_at(s: float, v: float, length: float) -> float:
	var in_lap := fmod(s, length)
	var speed := maxf(v, 1.0)
	var fade := 1.0 - (length - in_lap) / speed / FADE_BEFORE
	if s >= length:
		fade = maxf(fade, 1.0 - in_lap / speed / FADE_AFTER)
	return clampf(fade, 0.0, 1.0)


func _add_fade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0  # below the HUD
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)


func _unhandled_key_input(event: InputEvent) -> void:
	# Physical keys, so the number row works on every keyboard layout.
	var key := (event as InputEventKey).physical_keycode
	if event.is_pressed() and key in VIEW_KEYS:
		_set_view(VIEW_KEYS[key])


func _set_view(view: FollowCamera.View) -> void:
	GameLog.write("ride", "camera view %d" % (view + 1))
	_camera.view = view
	# In first person the camera is inside the rider, so only show the shadow.
	_rider_model.set_shadow_only(view == FollowCamera.View.FIRST_PERSON)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:  # window closed with the X button
		_save_ride()


func ask_to_leave() -> void:
	$LeaveDialog.set_open(true)


func end_ride() -> void:
	_save_ride()
	ride_ended.emit()


func _save_ride() -> void:
	if _saved or stats.distance <= 0.0:
		return
	_saved = true
	settings.next_drawing = _drawings.next()
	settings.save()
	_recorder.finish()
	power_curve = PowerCurve.from_powers(_recorder.powers)
	var source := PowerCurve.METER if _power is SensorPowerSource else PowerCurve.KEYBOARD
	earlier_best = PowerCurve.best_of(storage.load_all_rides(), source)
	saved_ride = stats.to_dictionary()
	saved_ride["power_source"] = source
	saved_ride["power_curve_w"] = PowerCurve.to_saved(power_curve)
	if not _recorder.powers.is_empty():
		saved_ride["seconds_file"] = _recorder.path.get_file()
	var error := storage.add_ride(track.id, saved_ride)
	GameLog.write("ride", "saved: %.0f m in %.0f s, %.0f W on average, %d laps" % [stats.distance,
			stats.duration, stats.average_power(false), stats.lap_times.size()])
	if error != OK:
		push_error("Could not save the ride: %s" % error_string(error))
