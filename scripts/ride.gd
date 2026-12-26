extends Node3D
## Ride screen: connects power input, physics, the 3D view and the HUD.

signal ride_ended

const BRAKE_FORCE := 200.0   # N

@export var track: TrackData

var physics: BikePhysics

var _previous_s := 0.0

@onready var _track_view: TrackView = $Track
@onready var _bike: PathFollow3D = $Track/Bike
@onready var _camera := $Camera
@onready var _power: PowerSource = $Power
@onready var _hud := $Hud


func _ready() -> void:
	physics = BikePhysics.new(track)
	_track_view.build(track)
	_hud.end_ride_pressed.connect(end_ride)


func _physics_process(delta: float) -> void:
	_previous_s = physics.s
	var brake := BRAKE_FORCE if Input.is_key_pressed(KEY_SPACE) else 0.0
	physics.step(_power.get_power(), brake, delta)


func _process(_delta: float) -> void:
	# Draw between the last two physics ticks for smooth motion.
	var s := lerpf(_previous_s, physics.s, Engine.get_physics_interpolation_fraction())
	_bike.progress_ratio = fmod(s, track.length) / track.length
	_camera.follow(_bike.global_transform)
	_hud.show_ride(_power.get_power(), physics.v, track.sin_slope(s), s,
			int(s / track.length) + 1)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and (event as InputEventKey).keycode == KEY_ESCAPE:
		end_ride()


func end_ride() -> void:
	ride_ended.emit()
	# No details screen to return to yet (step 4), so close the game.
	get_tree().quit()
