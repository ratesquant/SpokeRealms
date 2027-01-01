class_name Sea
extends Node3D
## The water of an undersea track: its surface beside the road, the end of the view under water, and
## how much light is left at the depth of the camera. The surface further away belongs to the tiles
## of the Terrain, which know how deep the water is.

const STRIP_FROM := 12.0     # m from the centre line; the tiles have no water nearer than this
const STRIP_TO := 18.5
const PIECE := 100.0         # m of the strip in one mesh
const VIEW_ENDS := 260.0     # m
const WALL_DEPTH := 90.0

const SHALLOW := Color(0.075, 0.42, 0.49)  # as in sea.gdshaderinc
const DEEP := Color(0.008, 0.095, 0.21)
const THICKNESS := 0.011     # 1/m, fog for things that do not have a material of the sea

var sky: Array[Node3D] = []  # not to be seen from the deep
var boats: Boats

var _wall := MeshInstance3D.new()


func _init() -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = VIEW_ENDS
	cylinder.bottom_radius = VIEW_ENDS
	cylinder.height = WALL_DEPTH
	cylinder.cap_top = false
	cylinder.cap_bottom = false
	cylinder.radial_segments = 48
	_wall.mesh = cylinder
	_wall.material_override = SeaLook.shared("wall", SeaLook.WALL)
	_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wall.custom_aabb = AABB(Vector3.ONE * -VIEW_ENDS, Vector3.ONE * 2.0 * VIEW_ENDS)
	add_child(_wall)


## Call every frame, after the camera has moved.
func follow(camera: Vector3) -> void:
	for in_sky: Node3D in sky:
		if camera.y < -SeaTube.TOP:
			in_sky.visible = false
		elif in_sky is Balloons or in_sky is Volcano:
			in_sky.visible = true
	if boats != null:
		boats.follow(camera)
	_wall.visible = camera.y < 0.0
	_wall.position = Vector3(camera.x, -WALL_DEPTH / 2.0 + 0.02, camera.z)


## 0 above the water, up to 1 in the deep.
static func darkness(height: float) -> float:
	return smoothstep(0.0, 34.0, -height)


static func water_color(height: float) -> Color:
	return SHALLOW.lerp(DEEP, darkness(height))


## The surface along the road, from the panes of the tube outward. The tiles leave it out there,
## because the tube goes through the surface.
static func add_surface(section: TrackSection, view: TrackView, material: Material) -> void:
	var road := view.road
	var piece := maxi(1, roundi(PIECE / road.spacing))
	for from in range(section.from_sample, section.to_sample, piece):
		var to := mini(from + piece, section.to_sample)
		var points := PackedVector3Array()
		var depths := PackedVector2Array()
		var indices := PackedInt32Array()
		for i in range(from, to + 1):
			for side: float in [-1.0, 1.0]:
				var inner := maxf(SeaTube.half_width_at(maxf(-road.height_at(i), 0.0)) - 0.02, 0.0)
				for offset: float in [inner, 8.0, STRIP_FROM, STRIP_TO]:
					var at := road.plan_at(i, side * offset)
					points.append(Vector3(at.x, 0.0, at.y))
					depths.append(Vector2(view.ground_at(i, side * maxf(offset, 5.0)).y, 0.0))
		for i in to - from:
			for side in 2:
				for k in 3:
					var a := i * 8 + side * 4 + k
					# Nothing where it would lie hidden below an island: that costs 2 ms.
					if minf(minf(depths[a].x, depths[a + 1].x), minf(depths[a + 8].x, depths[a + 9].x)) > 0.1:
						continue
					indices.append_array([a, a + 8, a + 9, a, a + 9, a + 1])
		if indices.is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_TEX_UV] = depths
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.material_override = material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		section.add_child(instance)
