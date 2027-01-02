class_name SeaProps
extends RefCounted
## Things in chosen places of an undersea track. On the beaches huts, furniture, and what is built in
## code (a thatched umbrella, the poles below a hut on the water, the flame of a torch). On the seabed
## large decorations as in an aquarium.

## space: m around the middle without plants. floats: m of its lower part below the surface, if it
## stands on water. tilt: degrees to its side. color: for the
## shader, if it is painted (see SeaLife.DECORATION_LOOK). The front is towards +z.
const KINDS: Dictionary[String, Dictionary] = {
	"bungalow": {"space": 6.0},
	"bamboo_hut": {"space": 5.0, "sunk": 0.12},
	"nipa_hut": {"space": 4.6},
	"water_bungalow": {"space": 7.0, "floats": 0.75},
	"umbrella": {"space": 1.7},
	"lounger": {"space": 1.2},
	"canoe": {"space": 3.2, "sunk": 0.08, "floats": 0.35},
	"torch": {"space": 0.7},
	"sign_crab": {"space": 1.6},
	"flamingo": {"space": 0.9, "sunk": 0.02},
	"flamingo_feeding": {"space": 0.9, "sunk": 0.02},
	"pearl_shell": {"space": 2.0, "sunk": 0.21, "color": Color(1.0, 0.44, 0.42)},
	"treasure": {"space": 1.5, "sunk": 0.28, "tilt": 9.0},
	"anchor": {"space": 2.0, "sunk": 0.62, "tilt": -8.0},
	"conch": {"space": 1.6, "sunk": 0.2},
	"giant_clam": {"space": 1.1, "sunk": 0.12},
	"octopus": {"space": 3.0, "sunk": 0.42},
	"giant_octopus": {"space": 3.4, "sunk": 0.45},
	"blue_octopus": {"space": 2.7, "sunk": 0.03},
}
## No corals, seagrass or rocks grow where one of these stands.
const DECORATIONS: Array[String] = ["pearl_shell", "treasure", "anchor", "conch", "giant_clam", "octopus", "giant_octopus", "blue_octopus"]
const FLAMINGOS: Array[String] = ["flamingo", "flamingo_feeding"]
const OCTOPUSES: Array[String] = ["octopus", "giant_octopus", "blue_octopus"]
## The rocks of its den: shape (see BoulderMesh), height of the shape at size 1, and its place: to the
## side and to the back as shares of the length of an arm, degrees. A slab lies across the two.
const DEN: Array[Dictionary] = [
	{"shape": 3, "height": 1.66, "aside": -0.98, "back": 1.20, "turn": 70.0},
	{"shape": 9, "height": 1.20, "aside": 1.02, "back": 1.15, "turn": 105.0},
]
const SLAB := 1              # shape, 2 m long and 0.77 m high at size 1
const HUTS: Array[String] = ["bungalow", "bamboo_hut", "nipa_hut", "water_bungalow"]
const POLES := 9.0           # m below a hut on the water
const PEARL := Vector4(0.0, 0.7, 0.03, 0.29)  # m, middle and radius, in the shell

## What the "sign_crab" holds up, in m of the crab model: height of the lower edge, depth, width and height.
const SIGN := Vector4(0.35, 0.0, 0.64, 0.41)
const SIGN_POLES := 0.178     # m from the middle, where the claws are open

const STRAW: Array[Color] = [Color(0.80, 0.66, 0.42), Color(0.72, 0.57, 0.34), Color(0.86, 0.74, 0.50), Color(0.66, 0.51, 0.30)]
const BAMBOO := Color(0.74, 0.55, 0.30)
const DARK_WOOD := Color(0.27, 0.18, 0.13)


## Three rings of palm leaves on a bamboo pole. The colors are in the corners, as in the light
## versions of the models (see tools/convert_sea_models.gd).
static func umbrella() -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_pole(st, Vector3(0, -0.4, 0), 2.95, 0.05, BAMBOO)
	for ring: Vector4 in [Vector4(1.0, 1.75, 2.02, 2.52), Vector4(0.6, 1.28, 2.28, 2.68), Vector4(0.0, 0.78, 2.52, 2.98)]:
		var strands := 30
		for i in strands:
			var color := STRAW[random.randi() % STRAW.size()] * random.randf_range(0.88, 1.08)
			var out := ring.y * random.randf_range(0.93, 1.06)
			var hem := ring.z - random.randf_range(0.0, 0.13)
			var from := TAU * (i - 0.12) / strands
			var to := TAU * (i + 1.12) / strands
			var middle := (from + to) / 2.0
			var normal := Vector3(cos(middle) * 0.45, 0.9, sin(middle) * 0.45).normalized()
			var points: Array[Vector3] = [Vector3(cos(from) * ring.x, ring.w, sin(from) * ring.x), Vector3(cos(to) * ring.x, ring.w, sin(to) * ring.x),
					Vector3(cos(to) * out, hem, sin(to) * out), Vector3(cos(from) * out, hem, sin(from) * out)]
			for k: int in [0, 1, 2, 0, 2, 3]:
				_corner(st, points[k], normal, color * (1.0 if k < 2 else 0.8))
	st.index()
	return st.commit()


## From the water down to the seabed, below the corners of the hut.
static func poles() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [-3.4, 0.0, 3.4]:
		for z: float in [-4.6, -0.6, 2.4]:
			_pole(st, Vector3(x, -POLES, z), POLES + 0.9, 0.14, DARK_WOOD)
	st.index()
	return st.commit()


static func pearl() -> SphereMesh:
	var ball := SphereMesh.new()
	ball.radius = PEARL.w
	ball.height = 2.0 * PEARL.w
	ball.radial_segments = 28
	ball.rings = 14
	return ball


## Two poles and a board. The picture has the board above, and below it bamboo (left) and wood (right).
static func crab_sign() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var share := SIGN.w / SIGN.z  # of the picture, the height of the board
	for side: float in [-1.0, 1.0]:
		_sign_box(st, Vector3(side * SIGN_POLES, 0.19, SIGN.y - 0.012), Vector3(0.009, 0.5 * (SIGN.x + 0.3 - 0.19), 0.009), Rect2(0.1, share + 0.1, 0.02, 0.02))
	_sign_box(st, Vector3(0, SIGN.x, SIGN.y + 0.006), Vector3(0.5 * SIGN.z, 0.5 * SIGN.w, 0.007), Rect2(0.8, share + 0.1, 0.02, 0.02), Rect2(0, 0, 1, share))
	st.index()
	return st.commit()


## foot: middle of its lower side. half: half its size. front: the part of the picture towards +z.
static func _sign_box(st: SurfaceTool, foot: Vector3, half: Vector3, picture: Rect2, front := Rect2()) -> void:
	for side: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
		var up := Vector3.UP if side.y == 0.0 else Vector3.BACK
		var right := up.cross(side)
		var part := front if side == Vector3.BACK and front.has_area() else picture
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_normal(side)
			st.set_uv(part.position + part.size * corner)
			st.add_vertex(foot + Vector3(0, half.y, 0) + half * (side + right * (2.0 * corner.x - 1.0) + up * (1.0 - 2.0 * corner.y)))


static func flame() -> QuadMesh:
	var card := QuadMesh.new()
	card.size = Vector2(0.42, 0.62)
	card.center_offset = Vector3(0, 0.27, 0)
	return card


static func _pole(st: SurfaceTool, foot: Vector3, height: float, radius: float, color: Color) -> void:
	for i in 6:
		var a := Vector3(cos(TAU * i / 6.0), 0, sin(TAU * i / 6.0))
		var b := Vector3(cos(TAU * (i + 1) / 6.0), 0, sin(TAU * (i + 1) / 6.0))
		var top := Vector3(0, height, 0)
		var points: Array[Vector3] = [foot + a * radius, foot + b * radius, foot + b * radius + top, foot + a * radius + top]
		for k: int in [0, 2, 1, 0, 3, 2]:
			_corner(st, points[k], a if k in [0, 3] else b, color)


static func _corner(st: SurfaceTool, at: Vector3, normal: Vector3, color: Color) -> void:
	st.set_normal(normal)
	st.set_uv(Vector2(color.r, color.g))
	st.set_uv2(Vector2(color.b, 0.0))
	st.add_vertex(at)
