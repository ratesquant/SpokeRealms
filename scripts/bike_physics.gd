class_name BikePhysics
extends RefCounted
## Point mass on a rail, integrated with fixed-step RK4.
## No scene dependencies. GDScript floats are 64-bit; do not use Vector2/3 here.

const TrackDataScript := preload("res://scripts/track_data.gd")

const MASS := 80.0           # kg, rider and bike; the same for everyone, so rides compare
const C_ROLL := 0.0025
const CDA := 0.3             # m^2, drag area
const RHO := 1.225           # kg/m^3
const G := 9.81              # m/s^2
const MAX_DRIVE := 300.0     # N, limits power / v near standstill
const MIN_SPEED := 1e-6      # m/s, avoids division by zero

var track: TrackDataScript
var s := 0.0                 # total distance, m (not wrapped per lap)
var v := 0.0                 # speed, m/s, never negative


func _init(p_track: TrackDataScript) -> void:
	track = p_track


## Advances by dt seconds. power in W, brake in N (both >= 0).
func step(power: float, brake: float, dt: float) -> void:
	var half := 0.5 * dt
	var v1 := v
	var a1 := _accel(s, v1, power, brake)
	var v2 := maxf(0.0, v + half * a1)
	var a2 := _accel(s + half * v1, v2, power, brake)
	var v3 := maxf(0.0, v + half * a2)
	var a3 := _accel(s + half * v2, v3, power, brake)
	var v4 := maxf(0.0, v + dt * a3)
	var a4 := _accel(s + dt * v3, v4, power, brake)
	s += dt / 6.0 * (v1 + 2.0 * v2 + 2.0 * v3 + v4)
	v = maxf(0.0, v + dt / 6.0 * (a1 + 2.0 * a2 + 2.0 * a3 + a4))


func _accel(at_s: float, at_v: float, power: float, brake: float) -> float:
	var sin_a := track.sin_slope(at_s)
	var cos_a := sqrt(1.0 - sin_a * sin_a)
	var drive := minf(MAX_DRIVE, power / maxf(at_v, MIN_SPEED))
	var drag := 0.5 * RHO * CDA * at_v * at_v
	return (drive - drag - brake) / MASS - G * (sin_a + C_ROLL * cos_a)
