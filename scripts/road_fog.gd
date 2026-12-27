class_name RoadFog
extends Node3D
## Banks of light fog on short stretches of the road.

const HALF_LENGTH := Vector2(55.0, 85.0)  # m, shortest and longest
const APART := 260.0         # m between banks
const START_CLEARANCE := 130.0
const SHEET_STEP := 13.0     # m
const SHEET_SIZE := Vector2(26.0, 4.6)

## Middle and half length of each bank, in m along the lap.
var banks: Array[Vector2] = []

var _length := 0.0


func build(track: TrackData, view: TrackView, color: Color) -> void:
	_length = track.length
	var random := RandomNumberGenerator.new()
	random.seed = hash(track.id + " fog")
	for attempt in 100:
		if banks.size() >= track.fog_banks:
			break
		var middle := random.randf_range(START_CLEARANCE, track.length - START_CLEARANCE)
		if banks.all(func(bank: Vector2) -> bool: return absf(bank.x - middle) > APART):
			banks.append(Vector2(middle, random.randf_range(HALF_LENGTH.x, HALF_LENGTH.y)))
	var places: Array[Transform3D] = []
	for bank in banks:
		var s := bank.x - 0.75 * bank.y
		while s < bank.x + 0.75 * bank.y:
			var sample := s / track.length * TrackView.SAMPLES
			places.append(Transform3D(view.facing(sample),
					view.surface_at(sample, random.randf_range(-5.0, 5.0)) - Vector3(0, 0.9, 0)))
			s += SHEET_STEP
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/mist.gdshader")
	material.set_shader_parameter("noise_map", Clouds.NOISE)
	material.set_shader_parameter("color", color)
	var sheet := QuadMesh.new()
	sheet.size = SHEET_SIZE
	sheet.center_offset = Vector3(0, SHEET_SIZE.y / 2.0, 0)
	sheet.material = material
	TrackView.add_group(self, sheet, places, 0.0, false)


## 0 outside the banks, 1 in the middle of one.
func thickness(s: float) -> float:
	var most := 0.0
	for bank in banks:
		var away := absf(fposmod(s - bank.x + _length / 2.0, _length) - _length / 2.0)
		most = maxf(most, 1.0 - smoothstep(0.25, 1.0, away / bank.y))
	return most
