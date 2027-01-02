class_name HouseMesh
extends RefCounted
## The houses, other buildings and tents. Three shapes are built here, the others are models
## made by tools/convert_buildings.gd. The front faces -Z, the origin is the middle of the
## ground floor, and the stone base continues below it for sloping ground.

enum {COTTAGE, FARMHOUSE, BARN}
const SHAPES := 3            # the first ones are used in places chosen at random
const KINDS: Array[String] = ["cottage", "farmhouse", "barn", "english_cottage", "rose_cottage",
		"timbered_house", "manor", "italian_farmhouse", "yellow_house", "brick_farmhouse", "church",
		"windmill", "red_barn", "tent_teal", "tent_orange", "tent_white", "well"]
const FIRST_TENT := 13
const WELL := 16
## Width along the road and depth in m; without the overhanging roof for the first three.
const SIZES: Array[Vector2] = [Vector2(9.0, 6.4), Vector2(12.4, 7.0), Vector2(7.0, 10.0),
		Vector2(8.2, 6.3), Vector2(7.2, 6.5), Vector2(6.4, 6.4), Vector2(13.4, 7.1), Vector2(10.2, 7.4),
		Vector2(9.0, 9.3), Vector2(10.1, 5.5), Vector2(9.6, 17.0), Vector2(11.8, 7.4), Vector2(9.7, 11.0),
		EventProps.TENT_SIZE, EventProps.TENT_SIZE, EventProps.TENT_SIZE, Vector2(2.9, 2.9)]
## Width and depth of the stone base below the models, for sloping ground.
const BASES: Dictionary[int, Vector2] = {3: Vector2(7.2, 5.2), 4: Vector2(6.0, 5.2), 5: Vector2(5.1, 5.1),
		6: Vector2(12.0, 5.6), 7: Vector2(8.6, 5.4), 8: Vector2(8.2, 8.2), 9: Vector2(7.0, 4.4),
		10: Vector2(6.0, 15.0), 11: Vector2(4.2, 4.2), 12: Vector2(8.8, 9.8)}
const WINDMILL := 11
const SAILS_AT := Vector3(0, 8.25, -3.03)
## Windows on the front of the models: left, bottom, right and top in m. They are lit in the
## evening. Those of DARK_PANES are darker than their frame.
const WINDOWS: Dictionary[String, Array] = {
	"english_cottage": [Vector4(1.56, 3.28, 2.52, 4.08), Vector4(-2.56, 3.28, -1.56, 4.08),
			Vector4(1.56, 1.24, 2.52, 2.12), Vector4(-2.56, 1.24, -1.56, 2.12)],
	"rose_cottage": [Vector4(1.36, 3.32, 2.00, 4.16), Vector4(-1.96, 3.32, -1.32, 4.20),
			Vector4(1.20, 1.04, 2.08, 2.16), Vector4(-2.04, 1.04, -1.08, 2.16)],
	"timbered_house": [Vector4(-0.52, 8.32, 0.60, 9.16), Vector4(0.84, 6.00, 1.52, 6.92),
			Vector4(-1.52, 6.00, -0.84, 6.92), Vector4(0.84, 3.68, 1.52, 4.60),
			Vector4(-1.52, 3.68, -0.84, 4.60), Vector4(0.64, 1.12, 1.40, 2.04),
			Vector4(-1.40, 1.12, -0.64, 2.04)],
	"manor": [Vector4(3.72, 4.04, 4.52, 5.80), Vector4(-0.44, 4.04, 0.40, 5.80),
			Vector4(-4.48, 4.04, -3.68, 5.80), Vector4(3.72, 0.96, 4.52, 2.80),
			Vector4(-4.48, 0.96, -3.68, 2.80), Vector4(3.68, 7.12, 4.40, 8.12),
			Vector4(-0.36, 7.12, 0.36, 8.12), Vector4(-4.40, 7.12, -3.68, 8.12)],
	"italian_farmhouse": [Vector4(2.88, 7.48, 3.60, 8.36), Vector4(2.40, 4.12, 3.28, 5.12),
			Vector4(-0.92, 4.12, -0.28, 5.12), Vector4(-3.36, 3.76, -2.48, 5.12)],
	"yellow_house": [Vector4(1.96, 4.68, 2.84, 5.80), Vector4(-2.84, 4.68, -1.92, 5.80),
			Vector4(-0.40, 3.92, 0.44, 5.80), Vector4(1.96, 1.76, 2.84, 3.00),
			Vector4(-2.84, 1.76, -1.92, 3.00)],
	"brick_farmhouse": [Vector4(0.36, 3.28, 0.88, 4.44), Vector4(-1.64, 3.28, -1.12, 4.44),
			Vector4(-3.60, 3.28, -3.04, 4.44), Vector4(0.36, 1.12, 0.88, 2.20),
			Vector4(-3.60, 1.12, -3.04, 2.20)],
	"church": [Vector4(-0.28, 9.00, 0.28, 10.52)],
}
const DARK_PANES: Array[String] = ["manor", "church", "brick_farmhouse"]
const MODEL_TINT := Color(0.80, 0.79, 0.77)  # or white walls are too bright in the sun
const WOOD_TINT := Color(1.5, 1.4, 1.3)      # the wood of the windmill is very dark

const BASE_DEPTH := 2.6      # m below the ground floor
const BASE_TOP := 0.45
const OVERHANG := 0.45
const ROOF_THICKNESS := 0.14

enum {PLASTER, STONE, CLAY, MOSSY, DETAILS}
const TEXTURES: Array[String] = ["res://textures/house/plaster", "res://textures/stone/",
		"res://textures/house/roof_clay", "res://textures/house/roof_mossy"]
const TILE_SIZES: Array[float] = [2.5, 2.5, 2.5, 3.5, 1.0]  # m
const BRIGHTNESS: Array[float] = [1.6, 2.0, 0.9, 1.0]

const FRAME := Color(0.72, 0.70, 0.64)
const GLASS := Color(0.035, 0.045, 0.055, 0.0)
const WOOD := Color(0.13, 0.075, 0.04)
const WHITE := Color(1, 1, 1)

static var _meshes: Dictionary[int, ArrayMesh] = {}
static var _materials: Dictionary[int, Material] = {}
static var _sails: ArrayMesh
static var _window_light := 0.0
static var _with_windows: Array[ShaderMaterial] = []  # of the models

var _tools: Dictionary[int, SurfaceTool] = {}
var _at := Transform3D.IDENTITY  # where the next parts go


static func create(shape: int) -> ArrayMesh:
	if shape not in _meshes:
		var house := HouseMesh.new()
		match shape:
			COTTAGE:
				house._build_cottage()
			FARMHOUSE:
				house._build_farmhouse()
			BARN:
				house._build_barn()
			WELL:
				# Round, like the paving around it.
				for i in 4:
					house._at = Transform3D(Basis(Vector3.UP, PI * i / 8.0), Vector3.ZERO)
					house._box(STONE, Vector3(2.55, BASE_DEPTH, 1.06), Vector3(0, 0.04 - BASE_DEPTH / 2.0, 0), Color(0.8, 0.8, 0.8))
				_meshes[shape] = house._commit(model(KINDS[shape], KINDS[shape]))
				return _meshes[shape]
			_:
				if shape >= FIRST_TENT:
					_meshes[shape] = EventProps.tent(shape - FIRST_TENT)
					return _meshes[shape]
				var base := BASES[shape]
				house._box(STONE, Vector3(base.x, BASE_DEPTH + 0.1, base.y), Vector3(0, 0.05 - BASE_DEPTH / 2.0, 0), Color(0.8, 0.8, 0.8))
				_meshes[shape] = house._commit(model(KINDS[shape], KINDS[shape]))
				return _meshes[shape]
		_meshes[shape] = house._commit()
	return _meshes[shape]


static func windmill_sails() -> ArrayMesh:
	if _sails == null:
		_sails = model("windmill_sails", "windmill")
	return _sails


## Only once for each name: a new material for a mesh on the screen cannot be set by another processor core.
static func model(name: String, picture: String) -> ArrayMesh:
	var mesh: ArrayMesh = load("res://models/buildings/%s.res" % name)
	if name in WINDOWS:
		var lit := ShaderMaterial.new()
		lit.shader = preload("res://shaders/building.gdshader")
		lit.set_shader_parameter("color_map", load("res://textures/buildings/%s_color.jpg" % picture))
		lit.set_shader_parameter("normal_map", load("res://textures/buildings/%s_normal.jpg" % picture))
		lit.set_shader_parameter("tint", MODEL_TINT)
		lit.set_shader_parameter("windows", WINDOWS[name])
		lit.set_shader_parameter("window_count", WINDOWS[name].size())
		lit.set_shader_parameter("dark_panes", name in DARK_PANES)
		lit.set_shader_parameter("window_light", _window_light)
		_with_windows.append(lit)
		mesh.surface_set_material(0, lit)
		return mesh
	var material := StandardMaterial3D.new()
	material.albedo_texture = load("res://textures/buildings/%s_color.jpg" % picture)
	material.albedo_color = MODEL_TINT if picture != KINDS[WINDMILL] else WOOD_TINT
	material.normal_enabled = true
	material.normal_texture = load("res://textures/buildings/%s_normal.jpg" % picture)
	material.roughness = 0.9
	material.metallic_specular = 0.25
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mesh.surface_set_material(0, material)
	return mesh


## Tents and wells, which need less space than a building.
static func is_small(shape: int) -> bool:
	return shape >= FIRST_TENT


func _build_cottage() -> void:
	var green := Color(0.07, 0.14, 0.10)
	_add_body(Vector2(9.0, 6.4), 3.0, 3.0, PLASTER, CLAY)
	_front(6.4)
	_add_door(0.0, green)
	for x: float in [-2.9, 2.9]:
		_add_window(Vector2(x, 1.75), Vector2(1.1, 1.25), green)
	_side(1, 9.0)
	_add_window(Vector2(0, 1.75), Vector2(1.0, 1.2), green)
	_add_window(Vector2(0, 4.2), Vector2(0.8, 0.95), green)
	_side(-1, 9.0)
	_add_window(Vector2(0, 4.2), Vector2(0.8, 0.95), green)
	_at = Transform3D.IDENTITY
	_add_chimney(Vector3(2.9, 6.6, 0.5))
	# Small roof over the door.
	_slab(CLAY, Vector3(0, 2.75, -3.75), Vector3(0, 0.5, 0.86).normalized(), 2.0, 1.25)


func _build_farmhouse() -> void:
	var blue := Color(0.10, 0.17, 0.24)
	_at.origin.x = -2.0
	_add_body(Vector2(8.4, 7.0), 5.5, 2.5, PLASTER, CLAY)
	_front(7.0, -2.0)
	_add_door(0.0, blue)
	for x: float in [-2.7, 2.7]:
		_add_window(Vector2(x, 1.7), Vector2(1.1, 1.35), blue)
	for x: float in [-2.7, 0.0, 2.7]:
		_add_window(Vector2(x, 4.25), Vector2(1.0, 1.2), blue)
	_side(-1, 8.4, -2.0)
	for x: float in [-1.7, 1.7]:
		_add_window(Vector2(x, 1.7), Vector2(1.0, 1.2), blue)
		_add_window(Vector2(x, 4.25), Vector2(1.0, 1.2), blue)
	_at = Transform3D(Basis.IDENTITY, Vector3(4.2, 0, 0.5))
	_add_body(Vector2(4.0, 5.4), 2.7, 1.9, STONE, CLAY)
	_front(5.4 - 1.0, 4.2)
	_add_window(Vector2(0, 1.6), Vector2(1.1, 1.1), Color(0, 0, 0, 0))
	_at = Transform3D.IDENTITY
	_add_chimney(Vector3(-4.8, 8.0, 0.4))


func _build_barn() -> void:
	# The gable faces the road.
	_at = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO)
	_add_body(Vector2(10.0, 7.0), 3.9, 3.2, STONE, MOSSY)
	_front(10.0)
	_panel(DETAILS, Vector3(0, 1.55, -0.03), Vector3.FORWARD, Vector3.UP, 3.0, 3.1, WOOD)
	for x: float in [-1.35, 0.0, 1.35]:
		_box(DETAILS, Vector3(0.14, 3.1, 0.06), Vector3(x, 1.55, -0.05), WOOD * 1.5)
	for y: float in [0.35, 1.6, 2.85]:
		_box(DETAILS, Vector3(2.9, 0.16, 0.07), Vector3(0, y, -0.05), WOOD * 1.5)
	_box(DETAILS, Vector3(3.7, 0.32, 0.2), Vector3(0, 3.28, -0.04), WOOD * 1.9)
	_add_window(Vector2(0, 5.1), Vector2(0.9, 1.1), WOOD * 1.4)
	for side: int in [-1, 1]:
		_side(side, 7.0)
		for x: float in [-2.6, 2.6]:
			_add_window(Vector2(x, 2.3), Vector2(0.7, 0.8), Color(0, 0, 0, 0))


# Large parts

## Walls with gables left and right, a stone base and a roof with its ridge along x.
func _add_body(size: Vector2, height: float, rise: float, wall: int, roof: int) -> void:
	var x := size.x / 2.0
	var z := size.y / 2.0
	for front: float in [-1.0, 1.0]:
		_wall(Vector3(0, 0, front * z), Vector3(0, 0, front), size.x, height, wall)
		_wall(Vector3(front * x, 0, 0), Vector3(front, 0, 0), size.y, height, wall)
		# Gable
		var a := Vector3(front * x, height, front * z)
		var b := Vector3(front * x, height, -front * z)
		_corners(wall, [a, b, Vector3(front * x, height + rise, 0)], Vector3(front, 0, 0), WHITE)
		# Roof
		var slope := Vector3(0, rise, -front * z).normalized()
		var length := Vector2(z, rise).length() + OVERHANG
		var middle := Vector3(0, height + rise, 0) - slope * length / 2.0
		_slab(roof, middle, slope, size.x + 2.0 * OVERHANG, length)


func _wall(foot: Vector3, out: Vector3, width: float, height: float, wall: int) -> void:
	_panel(STONE, foot + out * 0.06 + Vector3.UP * (BASE_TOP - BASE_DEPTH) / 2.0, out, Vector3.UP,
			width + 0.12, BASE_TOP + BASE_DEPTH, Color(0.8, 0.8, 0.8))
	_panel(DETAILS, foot + out * 0.03 + Vector3.UP * BASE_TOP, Vector3.UP, out, width + 0.12, 0.06,
			Color(0.25, 0.24, 0.22))
	# Lower part a little dirtier.
	_panel(wall, foot + Vector3.UP * (BASE_TOP + 0.4), out, Vector3.UP, width, 0.8,
			Color(0.82, 0.80, 0.76))
	_panel(wall, foot + Vector3.UP * (BASE_TOP + 0.8 + height) / 2.0, out, Vector3.UP, width,
			height - BASE_TOP - 0.8, WHITE)


## Piece of roof with a wooden underside and edges. `up` points up the slope.
func _slab(roof: int, middle: Vector3, up: Vector3, width: float, length: float) -> void:
	var side := Vector3.RIGHT
	var out := side.cross(up)
	if out.y < 0.0:
		out = -out
	_panel(roof, middle + out * ROOF_THICKNESS, out, up, width, length, WHITE)
	_panel(DETAILS, middle, -out, up, width, length, WOOD)
	var center := middle + out * ROOF_THICKNESS / 2.0
	_panel(DETAILS, center - up * length / 2.0, -up, out, width, ROOF_THICKNESS, WOOD * 1.6)
	for end: float in [-1.0, 1.0]:
		_panel(DETAILS, center + side * end * width / 2.0, side * end, out, length, ROOF_THICKNESS,
				WOOD * 1.6)


func _add_chimney(top: Vector3) -> void:
	_box(STONE, Vector3(0.75, 2.4, 0.75), top - Vector3.UP * 1.2, Color(0.9, 0.88, 0.85))
	_box(DETAILS, Vector3(0.9, 0.12, 0.9), top, Color(0.2, 0.19, 0.18))


# Parts on a wall. _front and _side choose the wall: x runs along it, -z points outward.

func _front(depth: float, x := 0.0) -> void:
	_at = Transform3D(Basis.IDENTITY, Vector3(x, 0, -depth / 2.0))


func _side(side: int, width: float, x := 0.0) -> void:
	_at = Transform3D(Basis(Vector3.UP, -side * PI / 2.0), Vector3(x + side * width / 2.0, 0, 0))


func _add_door(x: float, color: Color) -> void:
	_box(DETAILS, Vector3(1.4, 2.35, 0.14), Vector3(x, 1.17, -0.03), FRAME)
	_box(DETAILS, Vector3(1.1, 2.15, 0.1), Vector3(x, 1.08, -0.07), color)
	_panel(DETAILS, Vector3(x, 1.72, -0.125), Vector3.FORWARD, Vector3.UP, 0.6, 0.55, GLASS)
	_box(STONE, Vector3(1.9, 1.2, 0.9), Vector3(x, -0.6, -0.5), WHITE)


## Shutters are left out if their color is clear.
func _add_window(center: Vector2, size: Vector2, shutters: Color) -> void:
	var at := Vector3(center.x, center.y, 0)
	_box(DETAILS, Vector3(size.x + 0.18, size.y + 0.18, 0.1), at, FRAME)
	for x: float in [-0.25, 0.25]:
		for y: float in [-0.25, 0.25]:
			_panel(DETAILS, at + Vector3(x * size.x, y * size.y, -0.055), Vector3.FORWARD,
					Vector3.UP, size.x / 2.0 - 0.06, size.y / 2.0 - 0.06, GLASS)
	_box(DETAILS, Vector3(size.x + 0.4, 0.09, 0.26), at - Vector3(0, size.y / 2.0 + 0.12, 0.05), FRAME)
	if shutters.a > 0.0:
		for side: float in [-1.0, 1.0]:
			_box(DETAILS, Vector3(size.x / 2.0, size.y + 0.1, 0.07),
					at + Vector3(side * (0.75 * size.x + 0.14), 0, -0.04), shutters)


# Building blocks

func _box(material: int, size: Vector3, center: Vector3, color: Color) -> void:
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = side
			var up := Vector3.UP if axis != 1 else Vector3.FORWARD
			var width := size.z if axis == 0 else size.x
			var height := size.y if axis != 1 else size.z
			_panel(material, center + out * size[axis] / 2.0, out, up, width, height, color)


func _panel(material: int, center: Vector3, out: Vector3, up: Vector3, width: float,
		height: float, color: Color) -> void:
	var right := up.cross(out) * width / 2.0
	var top := up * height / 2.0
	_corners(material, [center - right - top, center + right - top, center + right + top,
			center - right + top], out, color)


## Flat piece with three or four corners, anticlockwise seen from outside.
func _corners(material: int, points: Array[Vector3], out: Vector3, color: Color) -> void:
	if material not in _tools:
		_tools[material] = SurfaceTool.new()
		_tools[material].begin(Mesh.PRIMITIVE_TRIANGLES)
	var st := _tools[material]
	# Texture coordinates in metres, with v along the steepest direction.
	var up := Vector3.UP - out * out.y
	up = up.normalized() if up.length() > 0.1 else Vector3.FORWARD
	var right := up.cross(out)
	st.set_normal((_at.basis * out).normalized())
	st.set_color(color)
	for i: int in ([0, 2, 1, 0, 3, 2] if points.size() == 4 else [0, 2, 1]):
		st.set_uv(Vector2(points[i].dot(right), -points[i].dot(up)) / TILE_SIZES[material])
		st.add_vertex(_at * points[i])


func _commit(mesh := ArrayMesh.new()) -> ArrayMesh:
	for material in _tools:
		_tools[material].index()
		if material != DETAILS:
			_tools[material].generate_tangents()
		_tools[material].set_material(_material(material))
		_tools[material].commit(mesh)
	return mesh


## Warm light behind some of the windows.
static func light_windows(lit: bool) -> void:
	_window_light = 1.0 if lit else 0.0
	(_material(DETAILS) as ShaderMaterial).set_shader_parameter("window_light", _window_light)
	for material in _with_windows:
		material.set_shader_parameter("window_light", _window_light)


static func _material(kind: int) -> Material:
	if kind not in _materials:
		if kind == DETAILS:
			var details := ShaderMaterial.new()
			details.shader = preload("res://shaders/house_details.gdshader")
			_materials[kind] = details
		else:
			var material := StandardMaterial3D.new()
			var separator := "" if TEXTURES[kind].ends_with("/") else "_"
			material.albedo_texture = load(TEXTURES[kind] + separator + "color.jpg")
			material.normal_enabled = true
			material.normal_texture = load(TEXTURES[kind] + separator + "normal.jpg")
			material.vertex_color_use_as_albedo = true
			material.albedo_color = Color.WHITE * BRIGHTNESS[kind]
			material.roughness = 1.0
			material.metallic_specular = 0.2
			material.texture_filter = \
					BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			_materials[kind] = material
	return _materials[kind]
