class_name FollowCamera
extends Camera3D
## Three views of the rider. The horizon stays level on normal grades, so hills
## look like hills. On steep grades the camera follows part of the slope.

enum View { CHASE, CLOSE, FIRST_PERSON }

## Distances in m from the rider's position on the road; look_down in degrees.
const VIEWS: Dictionary[View, Dictionary] = {
	View.CHASE: {"behind": 4.5, "above": 2.6, "look_down": 8.5},
	View.CLOSE: {"behind": 3.4, "above": 2.2, "look_down": 7.3},
	View.FIRST_PERSON: {"behind": -0.3, "above": 1.6, "look_down": 4.0},
}

const LEVEL_UP_TO := 0.06    # grade (sin of slope) where the camera is fully level
const STEEP_FOLLOW := 0.5    # share of the slope beyond that which it follows

var view := View.CHASE


## `rider` stands on the road, facing -Z, pitched with the slope.
func follow(rider: Transform3D) -> void:
	var forward := -rider.basis.z
	var tilt := tilt_for_slope(forward.y)
	var level := Vector3(forward.x, 0.0, forward.z)
	# Rotating the whole rig about the rider keeps the rider in the same place on screen.
	var rig := Basis.looking_at(level).rotated(level.cross(Vector3.UP).normalized(), tilt)
	var settings := VIEWS[view]
	var eye: Vector3 = rig * Vector3(0.0, settings["above"], settings["behind"])
	var look := rig * Basis(Vector3.RIGHT, -deg_to_rad(settings["look_down"]))
	global_transform = Transform3D(look, rider.origin + eye)


## Camera tilt in radians, positive when looking up a climb.
static func tilt_for_slope(sin_slope: float) -> float:
	var excess := maxf(0.0, asin(absf(sin_slope)) - asin(LEVEL_UP_TO))
	return signf(sin_slope) * STEEP_FOLLOW * excess
