extends Node3D
## Ride screen: connects power input, physics, statistics, the 3D view and the HUD.

signal ride_ended

const BRAKE_FORCE := 200.0   # N
const VIEW_KEYS: Dictionary[Key, FollowCamera.View] = {
	KEY_1: FollowCamera.View.CHASE, KEY_KP_1: FollowCamera.View.CHASE,
	KEY_2: FollowCamera.View.CLOSE, KEY_KP_2: FollowCamera.View.CLOSE,
	KEY_3: FollowCamera.View.FIRST_PERSON, KEY_KP_3: FollowCamera.View.FIRST_PERSON,
}

# Set these before adding the ride to the scene tree.
@export var track: TrackData

var physics: BikePhysics
var stats: RideStats
var storage := RideStorage.new()
var settings := GameSettings.new()

var _previous_s := 0.0
var _best_lap := INF           # s, from earlier rides
var _best_standing_lap := INF  # s, from earlier rides
var _saved := false

@onready var _track_view: TrackView = $Track
@onready var _bike: PathFollow3D = $Track/Bike
@onready var _rider: Node3D = $Track/Bike/Rider
@onready var _rider_model: GeometryInstance3D = $Track/Bike/Rider/Box
@onready var _camera: FollowCamera = $Camera
@onready var _power: PowerSource = $Power
@onready var _hud := $Hud


func _ready() -> void:
	physics = BikePhysics.new(track)
	stats = RideStats.new(track.length)
	var history := storage.load_rides(track.id)
	_best_lap = RideStorage.best_lap(history)
	_best_standing_lap = RideStorage.best_standing_lap(history)
	_track_view.build(track)
	_hud.setup(settings)
	$LeaveDialog.leave_confirmed.connect(end_ride)


func _physics_process(delta: float) -> void:
	_previous_s = physics.s
	var power := _power.get_power()
	var brake := BRAKE_FORCE if Input.is_key_pressed(KEY_SPACE) else 0.0
	physics.step(power, brake, delta)
	stats.add_tick(_previous_s, physics.s, power, delta)


func _process(_delta: float) -> void:
	# Draw between the last two physics ticks for smooth motion.
	var s := lerpf(_previous_s, physics.s, Engine.get_physics_interpolation_fraction())
	_bike.progress_ratio = fmod(s, track.length) / track.length
	_camera.follow(_rider.global_transform)
	_hud.show_motion(_power.get_power(), physics.v, track.sin_slope(s), s)
	_hud.show_stats(stats,
			minf(_best_lap, RideStats.best_lap(stats.lap_times)),
			minf(_best_standing_lap, RideStats.best_standing_lap(stats.lap_times)))


func _unhandled_key_input(event: InputEvent) -> void:
	# Physical keys, so the number row works on every keyboard layout.
	var key := (event as InputEventKey).physical_keycode
	if event.is_pressed() and key in VIEW_KEYS:
		_set_view(VIEW_KEYS[key])


func _set_view(view: FollowCamera.View) -> void:
	_camera.view = view
	# In first person the camera is inside the rider, so only show the shadow.
	_rider_model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY \
			if view == FollowCamera.View.FIRST_PERSON \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:  # window closed with the X button
		_save_ride()


func end_ride() -> void:
	_save_ride()
	ride_ended.emit()


func _save_ride() -> void:
	if _saved or stats.distance <= 0.0:
		return
	_saved = true
	var error := storage.add_ride(track.id, stats)
	if error != OK:
		push_error("Could not save the ride: %s" % error_string(error))
