class_name Terrain
extends Node3D
## The land around the road, for a road of any shape. Close to the road the ground has the
## height of the road. Further away it is a mix of the heights of all road nearby, which
## blends into level land, plus the hills. It is drawn as square tiles, with smaller
## triangles near the road, and a strip along the road that joins the asphalt exactly.
## Tiles smaller than a block are made only for blocks near a section of the road that
## exists. On long tracks, a coarse tile takes the place of a block until then.

const DROP := 0.06           # m, ground sits just below the road
const LEVEL_BESIDE := 9.0    # m from the centre line where the ground has the road's height
const VERGE: Array[float] = [3.6, 5.8, 8.0, 10.0]  # m, rows of points of the strip
const VERGE_END := 0.7       # m, the last row dips under the tiles
const TILE := 64.0           # m, smallest
const PARTS := 16            # squares along the side of a tile
const BLOCK := 512           # m
const FAR_AT_START := 3000.0 # m; on long tracks land further away is made while riding
const REACH := 6000.0        # m of land around the track
## A tile of this size is split when the road is nearer than this many metres.
const SPLIT: Dictionary[int, float] = {128: 60.0, 256: 110.0, 512: 250.0, 1024: 600.0,
		2048: 1400.0, 4096: 3000.0}
const ROOT := 4096.0
const MIX := 0.35            # how quickly road further away joins the mix
const BLEND_END := 450.0     # m from the road where the land is level
const NEAR_ONLY := 14.0      # m from the road where only the nearest road counts
const MIXED_FROM := 24.0     # m, where the mix begins to count fully
const BLOCKS_FROM := 40.0    # m, where road is mixed in blocks
## Size in m of the blocks of road that are mixed as one, and the distance up to which.
const BLOCKS: Dictionary[float, float] = {32.0: 170.0, 128.0: 700.0, 512.0: 3000.0, 2048.0: INF}

var _track: TrackData
var _road: RoadLine
var _hills: Hills
var _level := 0.0
var _blend_end := BLEND_END
var _blocks: Dictionary[float, Dictionary] = {}
var _tiles: Dictionary[Vector3i, PackedFloat32Array] = {}  # x, z and size
var _material: Material
var _water: Material         # null without a sea
var _in_blocks := false
var _coarse: Dictionary[Vector3i, MeshInstance3D] = {}  # tiles shown while a block is not there
var _pieces: Dictionary[Vector3i, Array] = {}  # drawn objects of every block
var _fine: Dictionary[Vector3i, Array] = {}    # tiles of every block
var _far_left: Array[Vector3i] = []            # tiles still to make, nearest last
var _bridge := -1.0          # sample, -1 without a bridge


func build(track: TrackData, road: RoadLine, bridge: float, material: Material,
		in_blocks: bool, water: Material = null) -> void:
	_track = track
	_road = road
	_water = water
	_hills = Hills.new(track)
	_level = track.level()
	_bridge = bridge
	var low := INF
	var high := -INF
	for value in road.heights:
		low = minf(low, value)
		high = maxf(high, value)
	_blend_end = maxf(BLEND_END, 7.0 * (high - low))
	_fill_blocks()
	_material = material
	_in_blocks = in_blocks
	_add_far_tiles()


## Height of the ground at a place, found from the road. Slow far away from it.
func height(at: Vector2) -> float:
	return Local.new(self, at, 1.0).height(at)


## Height of the ground as it is drawn.
func drawn_height(at: Vector2) -> float:
	var nearest := _road.nearest(at)
	if absf(nearest.y) < NEAR_ONLY:
		return _finish(at, absf(nearest.y), _height_beside(at, nearest))
	var size := int(TILE)
	while size <= int(ROOT):
		var corner := (at / size).floor()
		var key := Vector3i(int(corner.x), int(corner.y), size)
		if key in _tiles:
			var cell := size / float(PARTS)
			var inside := (at - corner * size) / cell
			var x := mini(int(inside.x), PARTS - 1)
			var y := mini(int(inside.y), PARTS - 1)
			var part := inside - Vector2(x, y)
			var values := _tiles[key]
			var a := _value(values, x, y)
			var b := _value(values, x + 1, y)
			var c := _value(values, x, y + 1)
			var d := _value(values, x + 1, y + 1)
			# The two triangles of the square, see _tile_mesh.
			if part.x + part.y < 1.0:
				return a + (b - a) * part.x + (c - a) * part.y
			return d + (c - d) * (1.0 - part.x) + (b - d) * (1.0 - part.y)
		size *= 2
	return height(at)


## Height of the road beside a place less than NEAR_ONLY m away.
func _height_beside(at: Vector2, nearest: Vector2) -> float:
	var away := absf(nearest.y)
	if not _road.junctions.is_empty() and away <= LEVEL_BESIDE:
		var joined := _road.junction_height(at)
		if not is_nan(joined):
			return joined
	if away > LEVEL_BESIDE and _road.is_near_other(nearest.x):
		return _mix_samples(at, away)
	return _road.height_at(nearest.x)


## Adds everything that does not depend on the road nearby.
func _finish(at: Vector2, away: float, ground: float) -> float:
	if away > LEVEL_BESIDE:
		ground = lerpf(ground, _level, smoothstep(LEVEL_BESIDE, _blend_end, away))
		ground += _hills.height(at, away)
		ground = _track.land(at, away, ground)
	if _bridge >= 0.0:
		ground = _raise_to_bridge(at, away, ground)
	return ground - DROP


## Slopes up to the deck on both sides of the bridge.
func _raise_to_bridge(at: Vector2, away: float, ground: float) -> float:
	var from := at - _road.plan_at(_bridge, 0.0)
	if from.length_squared() > 110.0 ** 2:
		return ground
	var right := _road.right(_bridge)
	var across := absf(from.dot(right))
	var along := absf(from.dot(Vector2(-right.y, right.x)))
	var share := smoothstep(Hills.FROM_ROAD, 18.0, minf(across, away)) \
			* (1.0 - smoothstep(35.0, 100.0, across)) * (1.0 - smoothstep(4.0, 26.0, along))
	var deck := _road.height_at(_bridge) + Bridge.DECK - 0.1
	return lerpf(ground, maxf(ground, deck), share)


## Mean of the heights of the road, in which nearer road counts more. There is no jump
## where two parts of the road are equally near, such as inside a bend.
func _mix_samples(at: Vector2, away: float) -> float:
	var width := MIX * (away - LEVEL_BESIDE) + 0.05
	var reach := away + 4.0 * width
	var points := _road.points()
	var sum := 0.0
	var total := 0.0
	var step := clampi(int(width / _road.spacing), 1, 4)
	var from := Vector2i(((at - Vector2.ONE * reach) / RoadLine.CELL).floor())
	var to := Vector2i(((at + Vector2.ONE * reach) / RoadLine.CELL).floor())
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			var inside: Variant = _road._cells.get(Vector2i(x, y))
			if inside == null:
				continue
			for i: int in inside:
				if i % step != 0:
					continue
				var distance := at.distance_to(points[i])
				if distance > reach:
					continue
				var weight := exp((away - distance) / width)
				sum += weight * _road.heights[i]
				total += weight
	return sum / total if total > 0.0 else _road.height_at(_road.nearest(at).x)


## Middle (x, y), mean height (z) and amount (w) of the road in every block.
func _fill_blocks() -> void:
	var points := _road.points()
	for size: float in BLOCKS:
		var blocks: Dictionary[Vector2i, Vector4] = {}
		for i in points.size():
			var key := Vector2i((points[i] / size).floor())
			blocks[key] = blocks.get(key, Vector4.ZERO) \
					+ Vector4(points[i].x, points[i].y, _road.heights[i], 1.0)
		for key in blocks:
			var block := blocks[key]
			blocks[key] = Vector4(block.x / block.w, block.y / block.w, block.z / block.w, block.w)
		_blocks[size] = blocks


func _add_far_tiles() -> void:
	var box := _road.bounds().grow(REACH)
	var from := Vector2i((box.position / ROOT).floor())
	var to := Vector2i((box.end / ROOT).floor())
	var keys: Array[Vector3i] = []
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			_split(Vector3i(x, y, int(ROOT)), keys, BLOCK)
	var far: Array[Vector3i] = []
	for key in keys:
		if key.z == BLOCK and _is_split(key):
			_fine[key] = []
			if not _in_blocks:
				continue
		far.append(key)
	if _in_blocks:
		var start := _road.plan_at(0, 0.0)
		var away: Dictionary[Vector3i, float] = {}
		for key in far:
			var corner := Vector2(key.x, key.y) * key.z
			away[key] = start.distance_to(start.clamp(corner, corner + Vector2.ONE * key.z))
		far.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return away[a] > away[b])
		var count := 0
		while count < far.size() and away[far[count]] > FAR_AT_START:
			count += 1
		_far_left = far.slice(0, count)
		far = far.slice(count)
	add_far(far, _make_tiles(far, true))


## Takes the next tiles that are still to make. Empty if all of them exist.
func next_far(count: int) -> Array[Vector3i]:
	var keys := _far_left.slice(-count)
	_far_left.resize(_far_left.size() - keys.size())
	return keys


func make_far(keys: Array[Vector3i]) -> Array[MeshInstance3D]:
	return _make_tiles(keys, false)


func add_far(keys: Array[Vector3i], tiles: Array[MeshInstance3D]) -> void:
	for i in keys.size():
		add_child(tiles[i])
		if keys[i] in _fine:
			_coarse[keys[i]] = tiles[i]
			tiles[i].visible = keys[i] not in _pieces


## Makes the blocks around these places that do not exist yet. Returns all blocks there.
## done: called with a share of the work after each block.
func build_blocks_near(places: PackedVector2Array, use_all_cores: bool, done: Callable) -> Array[Vector3i]:
	var found: Array[Vector3i] = []
	for place in places:
		var from := Vector2i(((place - Vector2.ONE * SPLIT[BLOCK]) / BLOCK).floor())
		var to := Vector2i(((place + Vector2.ONE * SPLIT[BLOCK]) / BLOCK).floor())
		for x in range(from.x, to.x + 1):
			for y in range(from.y, to.y + 1):
				var key := Vector3i(x, y, BLOCK)
				if key in _fine and key not in found:
					found.append(key)
	for block in found:
		if not _fine[block].is_empty():
			done.call(1.0 / found.size())
			continue
		var keys: Array[Vector3i] = []
		_split(block, keys, int(TILE))
		_fine[block] = keys
		var pieces: Array[Node3D] = []
		for tile in _make_tiles(keys, use_all_cores):
			if pieces.is_empty() or pieces[-1].get_child_count() >= TrackSection.PIECE:
				pieces.append(Node3D.new())
				pieces[-1].set_meta("terrain", true)
			pieces[-1].add_child(tile)
		_pieces[block] = pieces
		done.call(1.0 / found.size())
	return found


## Pieces of a block that are not in the scene yet.
func new_pieces(block: Vector3i) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for piece: Node3D in _pieces[block]:
		if piece.get_parent() == null:
			found.append(piece)
	return found


## Call when the block is complete.
func show_block(block: Vector3i) -> void:
	for piece in new_pieces(block):
		add_child(piece)
	if block in _coarse:
		_coarse[block].visible = false


## Returns the pieces, which the caller has to free.
func remove_block(block: Vector3i) -> Array:
	var pieces := _pieces[block]
	for piece: Node3D in pieces:
		remove_child(piece)
	for key: Vector3i in _fine[block]:
		_tiles.erase(key)
	_fine[block] = []
	_pieces.erase(block)
	if block in _coarse:
		_coarse[block].visible = true
	return pieces


func _make_tiles(keys: Array[Vector3i], use_all_cores: bool) -> Array[MeshInstance3D]:
	var results: Array = []
	results.resize(keys.size())
	if use_all_cores:
		# The heights only read shared data, so all processor cores can work on them.
		var task := WorkerThreadPool.add_group_task(func(i: int) -> void:
			results[i] = _tile_values(keys[i]), keys.size(), -1, true)
		WorkerThreadPool.wait_for_group_task_completion(task)
	else:
		for i in keys.size():
			results[i] = _tile_values(keys[i])
	var tiles: Array[MeshInstance3D] = []
	for i in keys.size():
		_tiles[keys[i]] = results[i][0]
		var tile := MeshInstance3D.new()
		tile.mesh = _tile_mesh(keys[i], results[i][0], results[i][1])
		tile.position = Vector3(keys[i].x, 0, keys[i].y) * keys[i].z
		tile.material_override = _material
		tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _water != null:
			_add_water(tile, keys[i], results[i][0], results[i][2])
		tiles.append(tile)
	return tiles


func _is_split(key: Vector3i) -> bool:
	var middle := (Vector2(key.x, key.y) + Vector2(0.5, 0.5)) * key.z
	return _road.distance(middle) - 0.71 * key.z < SPLIT[key.z]


## Adds the tiles that cover a square, none smaller than `least`.
func _split(key: Vector3i, keys: Array[Vector3i], least: int) -> void:
	if key.z <= least or not _is_split(key):
		keys.append(key)
		return
	@warning_ignore("integer_division")
	var half := key.z / 2
	for x in 2:
		for y in 2:
			_split(Vector3i(2 * key.x + x, 2 * key.y + y, half), keys, least)


## Heights of the corners of all squares, with one more row around for the normals, how far
## each is lowered to stay below the strip along the road, and how far away the road is.
func _tile_values(key: Vector3i) -> Array:
	var cell := key.z / float(PARTS)
	var corner := Vector2(key.x, key.y) * key.z
	var values := PackedFloat32Array()
	var lowered := PackedFloat32Array()
	var away := PackedFloat32Array()
	var local := Local.new(self, corner + Vector2.ONE * key.z / 2.0, 0.71 * (key.z + 2.0 * cell))
	for y in range(-1, PARTS + 2):
		for x in range(-1, PARTS + 2):
			var at := corner + Vector2(x, y) * cell
			values.append(local.height(at))
			lowered.append(VERGE_END * (1.0 - smoothstep(5.0, 8.0, local.away)))
			away.append(local.away)
	return [values, lowered, away]


## The surface of the sea over a tile, only where the ground is lower and not beside the road (see
## Sea.add_surface). The UV is the height of the ground.
func _add_water(tile: MeshInstance3D, key: Vector3i, values: PackedFloat32Array, away: PackedFloat32Array) -> void:
	var cell := key.z / float(PARTS)
	var points := PackedVector3Array()
	var depths := PackedVector2Array()
	var indices := PackedInt32Array()
	for y in PARTS + 1:
		for x in PARTS + 1:
			points.append(Vector3(x * cell, 0.0, y * cell))
			depths.append(Vector2(_value(values, x, y), 0.0))
	for y in PARTS:
		for x in PARTS:
			var lowest := INF
			var nearest := INF
			for corner: Vector2i in [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x, y + 1), Vector2i(x + 1, y + 1)]:
				lowest = minf(lowest, _value(values, corner.x, corner.y))
				nearest = minf(nearest, _value(away, corner.x, corner.y))
			if lowest > 0.0 or (nearest < Sea.STRIP_FROM and cell <= TILE / PARTS):
				continue
			var a := y * (PARTS + 1) + x
			indices.append_array([a, a + 1, a + PARTS + 1, a + 1, a + PARTS + 2, a + PARTS + 1])
	if indices.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = depths
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var surface := MeshInstance3D.new()
	surface.mesh = mesh
	surface.material_override = _water
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tile.add_child(surface)


func _value(values: PackedFloat32Array, x: int, y: int) -> float:
	return values[(y + 1) * (PARTS + 3) + x + 1]


func _tile_mesh(key: Vector3i, values: PackedFloat32Array, lowered: PackedFloat32Array) -> ArrayMesh:
	var cell := key.z / float(PARTS)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	# The first and last rows hang down, which hides gaps between tiles of different sizes.
	for row in range(-1, PARTS + 2):
		for column in range(-1, PARTS + 2):
			var x := clampi(column, 0, PARTS)
			var y := clampi(row, 0, PARTS)
			var hang := 0.5 * cell if x != column or y != row else 0.0
			points.append(Vector3(x * cell, _value(values, x, y) - _value(lowered, x, y) - hang, y * cell))
			normals.append(Vector3(_value(values, x - 1, y) - _value(values, x + 1, y), 2.0 * cell,
					_value(values, x, y - 1) - _value(values, x, y + 1)).normalized())
	var width := PARTS + 3
	for row in width - 1:
		for column in width - 1:
			var a := row * width + column
			indices.append_array([a, a + 1, a + width, a + 1, a + width + 1, a + width])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The road that matters for one square of land, picked out once. This makes finding the
## heights of many places in it fast.
class Local:
	const STRIDE := 4            # samples

	## Distance to the road of the last place.
	var away := 0.0

	var _terrain: Terrain
	var _road: RoadLine
	var _points: PackedVector2Array
	var _near := PackedInt32Array()      # index of road points
	var _near_places := PackedVector2Array()
	var _near_heights := PackedFloat64Array()
	var _fine_places := PackedVector2Array()  # 2 * STRIDE + 1 for each of them
	var _stride := STRIDE
	var _blocks: Dictionary[float, PackedVector4Array] = {}
	var _sizes: Array[float] = []

	func _init(terrain: Terrain, middle: Vector2, radius: float) -> void:
		_terrain = terrain
		_road = terrain._road
		_points = _road.points()
		var distance := _road.distance(middle)
		# Far away, fewer points are precise enough to find the nearest.
		_stride = clampi(int((distance - radius) / 8.0 / _road.spacing), STRIDE, 64)
		var reach := distance + 2.0 * radius + _stride * _road.spacing
		if reach < 7.0 * RoadLine.CELL:
			var from := Vector2i(((middle - Vector2.ONE * reach) / RoadLine.CELL).floor())
			var to := Vector2i(((middle + Vector2.ONE * reach) / RoadLine.CELL).floor())
			for x in range(from.x, to.x + 1):
				for y in range(from.y, to.y + 1):
					for i: int in _road.cell_points(Vector2i(x, y)):
						if i % _stride == 0:
							_near.append(i)
							_near_places.append(_points[i])
		else:
			for i in range(0, _points.size(), _stride):
				if _points[i].distance_to(middle) < reach:
					_near.append(i)
					_near_places.append(_points[i])
		# Copies, because arrays shared with the other processor cores are slow.
		var last := _points.size() - 1
		for i in _near:
			_near_heights.append(_road.heights[i])
			if _stride == STRIDE:
				for k in range(i - STRIDE, i + STRIDE + 1):
					var at := k
					if k < 0 or k > last:
						at = posmod(k, last) if _road.is_loop else clampi(k, 0, last)
					_fine_places.append(_points[at])
		var furthest := distance + radius
		var least := 0.0
		for size: float in Terrain.BLOCKS:
			_sizes.append(size)
			if distance - radius < 1.3 * Terrain.BLOCKS[size] and furthest > least:
				var chosen := PackedVector4Array()
				var most := furthest + 4.0 * Terrain.MIX * furthest + size + radius
				for block: Vector4 in terrain._blocks[size].values():
					if middle.distance_to(Vector2(block.x, block.y)) < most:
						chosen.append(block)
				_blocks[size] = chosen
			least = Terrain.BLOCKS[size]

	func height(at: Vector2) -> float:
		var best := INF
		var found := 0
		for k in _near_places.size():
			var apart := at.distance_squared_to(_near_places[k])
			if apart < best:
				best = apart
				found = k
		# The nearest point itself is less than a stride further on.
		var point := _near[found]
		if _stride == STRIDE:
			var first := found * (2 * STRIDE + 1)
			for k in 2 * STRIDE + 1:
				var apart := at.distance_squared_to(_fine_places[first + k])
				if apart < best:
					best = apart
					point = _near[found] + k - STRIDE
			if point < 0 or point >= _points.size():
				point = posmod(point, _points.size() - 1)
		away = sqrt(best)
		if away < 26.0:
			var nearest := _road.between_points(at, point)
			away = absf(nearest.y)
			if away < Terrain.NEAR_ONLY:
				return _terrain._finish(at, away, _terrain._height_beside(at, nearest))
			if away < Terrain.MIXED_FROM:
				if _road.is_near_other(nearest.x):
					return _terrain._finish(at, away, _terrain._mix_samples(at, away))
				return _terrain._finish(at, away, lerpf(_road.height_at(nearest.x), _mix_near(at),
						(away - Terrain.NEAR_ONLY) / (Terrain.MIXED_FROM - Terrain.NEAR_ONLY)))
		return _terrain._finish(at, away, _mix(at))

	func _mix(at: Vector2) -> float:
		if away < Terrain.BLOCKS_FROM:
			return _mix_near(at)
		var from := Terrain.BLOCKS_FROM
		for k in _sizes.size():
			if away < Terrain.BLOCKS[_sizes[k]]:
				var mix := _mix_blocks(at, _sizes[k])
				if away < 1.3 * from:
					var finer := _mix_near(at) if k == 0 else _mix_blocks(at, _sizes[k - 1])
					mix = lerpf(finer, mix, (away / from - 1.0) / 0.3)
				return mix
			from = Terrain.BLOCKS[_sizes[k]]
		return _terrain._level

	func _mix_near(at: Vector2) -> float:
		var width := Terrain.MIX * (away - Terrain.LEVEL_BESIDE) + 0.05
		var reach := away + 4.0 * width
		var sum := 0.0
		var total := 0.0
		for k in _near_places.size():
			var distance := at.distance_to(_near_places[k])
			if distance < reach:
				var weight := exp((away - distance) / width)
				sum += weight * _near_heights[k]
				total += weight
		return sum / total if total > 0.0 else _terrain._level

	func _mix_blocks(at: Vector2, size: float) -> float:
		var width := Terrain.MIX * (away - Terrain.LEVEL_BESIDE)
		var sum := 0.0
		var total := 0.0
		for block: Vector4 in _blocks.get(size, PackedVector4Array()):
			var weight := block.w * exp((away - at.distance_to(Vector2(block.x, block.y))) / width)
			sum += weight * block.z
			total += weight
		return sum / total if total > 0.0 else _terrain._level
