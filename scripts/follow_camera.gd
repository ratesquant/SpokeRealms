extends Camera3D
## Sits behind and above the target. Stays level, so hills are easy to see.

const BEHIND := 6.0          # m
const ABOVE := 2.4           # m
const LOOK_HEIGHT := 1.1     # m


func follow(target: Transform3D) -> void:
	var forward := -target.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var eye := target.origin - forward * BEHIND + Vector3.UP * ABOVE
	look_at_from_position(eye, target.origin + Vector3.UP * LOOK_HEIGHT)
