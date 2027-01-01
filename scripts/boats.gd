class_name Boats
extends Node3D
## Sailing boats on the sea of an undersea track, with sails in the colors of the hot air balloons.
## They sail around their courses in the shader (boat.gdshader), so they cost no processor time.

const WIND := Vector2(0.7071, 0.7071)  # where it blows to (x and z), also in boat.gdshader
const DRAUGHT := 2.2         # m, of a boat of size 1
const MAST := 14.5           # m above the water, with the movement of the waves
const WAKE := 30.0           # m
const ORANGE := Color(0.95, 0.36, 0.05)
const SEEN_UNDER_WATER := 130.0  # m
const PATTERNS := 5

var fleets: Array[SeaFleet] = []
var _groups: Array[Node3D] = []


func build(track: TrackData) -> void:
	var first := hash(track.id) % Balloons.PALETTES.size()
	for fleet in track.sea_fleets:
		fleets.append(fleet)
		var group := Node3D.new()
		group.transform = place_of(fleet)
		add_child(group)
		_groups.append(group)
		var boats := MultiMesh.new()
		boats.transform_format = MultiMesh.TRANSFORM_3D
		boats.use_colors = true
		boats.use_custom_data = true
		boats.mesh = preload("res://models/sea/yacht.res")
		boats.instance_count = fleet.count
		for i in fleet.count:
			var palette := Balloons.PALETTES[(first + i) % Balloons.PALETTES.size()]
			boats.set_instance_transform(i, Transform3D.IDENTITY)
			boats.set_instance_color(i, Color(palette[0], ((first + i * 2) % PATTERNS) / float(PATTERNS)))
			boats.set_instance_custom_data(i, Color(palette[1], start_of(fleet, i)))
		first += fleet.count
		_add(group, fleet, boats, SeaLook.model("yacht", SeaLook.BOAT, {"wind": WIND}), MAST)
		var wakes := MultiMesh.new()
		wakes.transform_format = MultiMesh.TRANSFORM_3D
		wakes.use_custom_data = true
		wakes.mesh = _wake_mesh()
		wakes.instance_count = fleet.count
		for i in fleet.count:
			wakes.set_instance_transform(i, Transform3D.IDENTITY)
			wakes.set_instance_custom_data(i, Color(0, 0, 0, start_of(fleet, i)))
		_add(group, fleet, wakes, SeaLook.shared("wake", SeaLook.WAKE, {"noise_map": Clouds.NOISE}), 1.0)
		if fleet.buoys:
			for side: float in [-1.0, 1.0]:
				var buoy := MeshInstance3D.new()
				buoy.mesh = _buoy_mesh()
				buoy.material_override = SeaLook.shared("built", SeaLook.OBJECT, {"is_far": true})
				buoy.position.x = side * fleet.leg / 2.0
				buoy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				group.add_child(buoy)


## Call every frame. Under water only boats nearby can be seen.
func follow(camera: Vector3) -> void:
	for i in fleets.size():
		var away := fleets[i].middle.distance_to(Vector2(camera.x, camera.z))
		_groups[i].visible = camera.y > 0.0 or away < fleets[i].leg / 2.0 + fleets[i].bend + SEEN_UNDER_WATER


static func place_of(fleet: SeaFleet) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(fleet.turn)), Vector3(fleet.middle.x, 0, fleet.middle.y))


## Share of the course where a boat is when the clock is 0. Not evenly spread, like in a race.
static func start_of(fleet: SeaFleet, number: int) -> float:
	return fposmod((number + 0.2 * sin(number * 2.4 + fleet.middle.x)) / fleet.count, 1.0)


static func length_of(fleet: SeaFleet) -> float:
	return 2.0 * fleet.leg + TAU * fleet.bend


## Seen from above, in the place of the fleet. The same as way() in boat_way.gdshaderinc.
static func way(fleet: SeaFleet, share: float) -> Vector2:
	var half_lap := length_of(fleet) / 2.0
	var gone := fposmod(share, 1.0) * 2.0 * half_lap
	var is_back := gone >= half_lap
	if is_back:
		gone -= half_lap
	var turned := maxf(gone - fleet.leg, 0.0) / fleet.bend
	var place := Vector2(minf(gone, fleet.leg) - fleet.leg / 2.0 + fleet.bend * sin(turned), -fleet.bend * cos(turned))
	return -place if is_back else place


func _add(group: Node3D, fleet: SeaFleet, many: MultiMesh, material: Material, high: float) -> void:
	var boats := MultiMeshInstance3D.new()
	boats.multimesh = many
	boats.material_override = material
	boats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boats.set_instance_shader_parameter("course", Vector2(fleet.leg / 2.0, fleet.bend))
	boats.set_instance_shader_parameter("laps", maxf(1.0, roundf(fleet.speed * 3600.0 / length_of(fleet))))
	boats.set_instance_shader_parameter("size", fleet.size)
	var room := Vector3(fleet.leg / 2.0 + fleet.bend + 10.0, 0, fleet.bend + 10.0)
	boats.custom_aabb = AABB(Vector3(-room.x, -3.0, -room.z), Vector3(2.0 * room.x, 3.0 + high * fleet.size, 2.0 * room.z))
	group.add_child(boats)


## A strip that gets wider behind the bow.
static func _wake_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 10
	for row in rows:
		for side in 2:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var along := float(row + corner.y) / rows
				var across := float(side + corner.x) - 1.0
				st.set_uv(Vector2(across, along))
				st.add_vertex(Vector3(across * (0.6 + 5.4 * sqrt(along)), 0.09, along * WAKE))
	return st.commit()


## An orange can with a cone on it. The colors are in the corners, see SeaProps.
static func _buoy_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array[Vector2] = [Vector2(0.9, -0.6), Vector2(1.0, 0.2), Vector2(0.95, 1.5), Vector2(0.28, 2.6), Vector2(0.0, 2.7)]
	for row in rows.size() - 1:
		for i in 12:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
				var angle := TAU * (i + corner.x) / 12.0
				var at := rows[row + corner.y]
				var color := Color.WHITE if row == 1 and corner.y == 1 else ORANGE
				st.set_normal(Vector3(cos(angle), 0.35, sin(angle)).normalized())
				st.set_uv(Vector2(color.r, color.g))
				st.set_uv2(Vector2(color.b, 0.0))
				st.add_vertex(Vector3(cos(angle) * at.x, at.y, sin(angle) * at.x))
	st.index()
	return st.commit()
