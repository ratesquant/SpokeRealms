class_name Bridge
extends MeshInstance3D
## Old stone bridge over the road. Its origin is on the road's centre line, x points to the
## side and -z along the road. TrackView raises the ground on both sides up to the deck.

const HALF_DEPTH := 3.0      # m along the road
const HALF_LENGTH := 24.0    # m to each side; the ends are inside the slopes
const OPENING := 5.1         # m from the centre line to the walls
const SPRING := 2.0          # m, where the arch begins to curve
const TOP := 5.9             # m, highest point of the arch
const DECK := 7.0            # m
const PARAPET := 7.95        # m
const WALL := 0.4            # m, thickness of the parapet
const BOTTOM := -1.5
const TILE := 2.5            # m covered by one copy of the texture
const STEPS := 20            # pieces of the arch

const STONE := Color(1.0, 0.97, 0.92)
const RING := Color(0.8, 0.77, 0.73)

var _st := SurfaceTool.new()


func build() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arch := PackedVector2Array([Vector2(-OPENING, BOTTOM)])
	for i in STEPS + 1:
		arch.append(_arch_point(float(i) / STEPS, 0.0))
	arch.append(Vector2(OPENING, BOTTOM))
	for front: float in [-1.0, 1.0]:
		_add_face(arch, front * HALF_DEPTH, front)
		_add_ring(front * (HALF_DEPTH + 0.07), front)
		_add_parapet(front)
	# Inside of the arch.
	var along := 0.0
	for i in arch.size() - 1:
		var a := arch[i]
		var b := arch[i + 1]
		var next := along + a.distance_to(b)
		_add_quad(Vector3(a.x, a.y, HALF_DEPTH), Vector3(a.x, a.y, -HALF_DEPTH),
				Vector3(b.x, b.y, -HALF_DEPTH), Vector3(b.x, b.y, HALF_DEPTH),
				Vector2(0, along), Vector2(2.0 * HALF_DEPTH, along),
				Vector2(2.0 * HALF_DEPTH, next), Vector2(0, next), RING)
		along = next
	_add_flat(Rect2(-HALF_LENGTH, -HALF_DEPTH + WALL, 2 * HALF_LENGTH, 2 * (HALF_DEPTH - WALL)),
			DECK, RING)
	_st.generate_normals()
	_st.generate_tangents()
	mesh = _st.commit()
	var material := StandardMaterial3D.new()
	material.albedo_texture = preload("res://textures/stone/color.jpg")
	material.normal_enabled = true
	material.normal_texture = preload("res://textures/stone/normal.jpg")
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(2.2, 2.05, 2.1)
	material.roughness = 1.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material_override = material


## Free height above the road, x m from the centre line.
static func clearance(x: float) -> float:
	return SPRING + (TOP - SPRING) * sqrt(maxf(0.0, 1.0 - (x / OPENING) ** 2))


func _arch_point(share: float, outside: float) -> Vector2:
	var angle := PI * (1.0 - share)
	return Vector2(cos(angle) * (OPENING + outside), SPRING + sin(angle) * (TOP - SPRING + outside))


func _add_face(arch: PackedVector2Array, z: float, front: float) -> void:
	_add_wall(Vector2(-HALF_LENGTH, BOTTOM), Vector2(-OPENING, BOTTOM), z, front)
	_add_wall(Vector2(OPENING, BOTTOM), Vector2(HALF_LENGTH, BOTTOM), z, front)
	for i in range(1, arch.size() - 2):
		_add_wall(arch[i], arch[i + 1], z, front)


## Wall from a line at the bottom up to the top of the parapet.
func _add_wall(a: Vector2, b: Vector2, z: float, front: float) -> void:
	var points: Array[Vector2] = [a, b, Vector2(b.x, PARAPET), Vector2(a.x, PARAPET)]
	if front < 0.0:
		points.reverse()
	_add_quad(Vector3(points[0].x, points[0].y, z), Vector3(points[1].x, points[1].y, z),
			Vector3(points[2].x, points[2].y, z), Vector3(points[3].x, points[3].y, z),
			points[0], points[1], points[2], points[3], STONE)


## Row of darker stones around the opening, standing out a little.
func _add_ring(z: float, front: float) -> void:
	var length := 0.0
	for i in STEPS:
		var a := _arch_point(float(i) / STEPS, 0.0)
		var b := _arch_point(float(i + 1) / STEPS, 0.0)
		var c := _arch_point(float(i + 1) / STEPS, 0.55)
		var d := _arch_point(float(i) / STEPS, 0.55)
		var next := length + a.distance_to(b)
		var points: Array[Vector2] = [a, b, c, d]
		var uvs: Array[Vector2] = [Vector2(0, length), Vector2(0, next), Vector2(0.55, next),
				Vector2(0.55, length)]
		if front > 0.0:
			points.reverse()
			uvs.reverse()
		points.reverse()
		uvs.reverse()
		_add_quad(Vector3(points[0].x, points[0].y, z), Vector3(points[1].x, points[1].y, z),
				Vector3(points[2].x, points[2].y, z), Vector3(points[3].x, points[3].y, z),
				uvs[0], uvs[1], uvs[2], uvs[3], RING)
		length = next


func _add_parapet(front: float) -> void:
	var inner := front * (HALF_DEPTH - WALL)
	_add_flat(Rect2(-HALF_LENGTH, minf(inner, front * HALF_DEPTH), 2 * HALF_LENGTH, WALL),
			PARAPET, RING)
	var a := Vector2(-HALF_LENGTH, DECK)
	_add_wall(a, Vector2(HALF_LENGTH, DECK), inner, -front)


func _add_flat(area: Rect2, y: float, color: Color) -> void:
	var a := area.position
	var b := area.end
	_add_quad(Vector3(a.x, y, b.y), Vector3(b.x, y, b.y), Vector3(b.x, y, a.y), Vector3(a.x, y, a.y),
			Vector2(a.x, b.y), b, Vector2(b.x, a.y), a, color)


## Corners anticlockwise, seen from outside. UVs in metres.
func _add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2,
		uc: Vector2, ud: Vector2, color: Color) -> void:
	var points: Array[Vector3] = [a, b, c, d]
	var uvs: Array[Vector2] = [ua, ub, uc, ud]
	_st.set_color(color)
	for i: int in [0, 2, 1, 0, 3, 2]:  # Godot's front side is clockwise
		_st.set_uv(Vector2(uvs[i].x, -uvs[i].y) / TILE)
		_st.add_vertex(points[i])
