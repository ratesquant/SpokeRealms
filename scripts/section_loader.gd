class_name SectionLoader
extends RefCounted
## Builds the sections of a long track shortly before the rider gets there and removes them
## when they are far away. The work is done by another processor core. Only one section is
## built at a time, and nothing else uses the terrain data while that runs.

const AT_START := 260.0      # m, sections this near are built before the ride starts
const LOAD_WITHIN := 900.0   # m
const KEEP_WITHIN := 1200.0  # m
const CHECK_EVERY := 0.3     # s
const FAR_AT_ONCE := 6       # tiles
const PLACE_EVERY := 40.0    # m between the places used to measure distances

## Sections that exist, by number.
var loaded: Dictionary[int, TrackSection] = {}

var _track: TrackData
var _view: TrackView
var _count := 0
var _places: Array[PackedVector2Array] = []  # along each section
var _building: TrackSection
var _task := -1
var _far_keys: Array[Vector3i] = []  # land far away, made when no section is needed
var _far_tiles: Array[MeshInstance3D] = []
var _to_add: Array[Node3D] = []
var _to_free: Array[Node] = []
var _wait := 0.0
var _started := 0                    # ms, when the task began


func _init(track: TrackData, view: TrackView, everywhere: bool) -> void:
	_track = track
	_view = view
	var sections := TrackSection.divide(track)
	_count = sections.size()
	var start := view.road.plan_at(0, 0.0)
	var at_start: Array[TrackSection] = []
	for section in sections:
		var places := PackedVector2Array()
		var step := maxi(1, int(PLACE_EVERY / view.road.spacing))
		for i in range(section.from_sample, section.to_sample + 1, step):
			places.append(view.road.plan_at(i, 0.0))
		_places.append(places)
		if everywhere or _count == 1 or section.number == 0 or _distance(section.number, start) < AT_START:
			at_start.append(section)
		else:
			section.free()
	if view.progress != null:
		view.progress.sections = at_start.size()
	for section in at_start:
		_build(section, true)
		loaded[section.number] = section
		_view.add_child(section)
		for block in section.blocks:
			_view.terrain.show_block(block)


## Call every frame.
func follow(rider: Vector3, delta: float) -> void:
	if _count == 1:
		return
	if not _to_free.is_empty():
		_to_free.pop_back().free()
	if _task >= 0:
		if WorkerThreadPool.is_task_completed(_task):
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
			if _building != null:
				_collect()
			else:
				_add_far()
		return
	if not _to_add.is_empty():
		# Every piece is a child of the terrain or of the section.
		var piece: Node3D = _to_add.pop_back()
		(_view.terrain if piece.has_meta("terrain") else _building).add_child(piece)
		if _to_add.is_empty():
			for block in _building.blocks:
				_view.terrain.show_block(block)
			loaded[_building.number] = _building
			_building = null
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = CHECK_EVERY
	var at := Vector2(rider.x, rider.z)
	_remove_far(at)
	_start_nearest(at)
	if _task < 0:
		_start_far()


## The section with a sample of the road, or null if it is not there yet.
func section_at(sample: float) -> TrackSection:
	for section: TrackSection in loaded.values():
		if sample >= section.from_sample and sample <= section.to_sample:
			return section
	return null


## Waits for the other processor core. Call before the track is removed.
func finish() -> void:
	if _task >= 0:
		GameLog.write("track", "waiting for %s" % _task_name())
		# The other core hands its meshes to the RenderingServer, which can need this thread
		# to accept them. Only waiting would freeze the game, so keep accepting them.
		while not WorkerThreadPool.is_task_completed(_task):
			RenderingServer.force_sync()
			OS.delay_msec(1)
		GameLog.write("track", "done waiting")
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _building != null:
			_collect()
		else:
			_add_far()
	for node: Node in _to_add + _to_free:
		if node.get_parent() == null:
			node.free()
	_to_add.clear()
	_to_free.clear()
	_building = null


func _build(section: TrackSection, use_all_cores: bool) -> void:
	section.blocks = _view.terrain.build_blocks_near(_places[section.number], use_all_cores,
			func(share: float) -> void: _view.done("blocks", share))
	_view.build_road(section)
	_view.done("road")
	section.build(_track, _view)


func _start_far() -> void:
	_far_keys = _view.terrain.next_far(FAR_AT_ONCE)
	if not _far_keys.is_empty():
		_wait = 0.0
		_task = WorkerThreadPool.add_task(func() -> void:
			_far_tiles = _view.terrain.make_far(_far_keys))


func _add_far() -> void:
	_view.terrain.add_far(_far_keys, _far_tiles)
	_far_tiles = []


func _task_name() -> String:
	return "section %d of %d" % [_building.number + 1, _count] if _building != null else "land far away"


func _collect() -> void:
	GameLog.write("track", "%s built in %d ms" % [_task_name(), Time.get_ticks_msec() - _started])
	_view.add_child(_building)
	_to_add = _building.pieces.duplicate()
	for block in _building.blocks:
		_to_add.append_array(_view.terrain.new_pieces(block))


func _start_nearest(at: Vector2) -> void:
	var best := LOAD_WITHIN
	var found := -1
	for i in _count:
		if i not in loaded:
			var distance := _distance(i, at)
			if distance < best:
				best = distance
				found = i
	if found < 0:
		return
	_building = TrackSection.create(_track, found, _count)
	_started = Time.get_ticks_msec()
	_task = WorkerThreadPool.add_task(func() -> void:
		_build(_building, false)
		_building.cut_into_pieces())


func _remove_far(at: Vector2) -> void:
	for i: int in loaded.keys():
		if _distance(i, at) < KEEP_WITHIN or _is_at_start(i):
			continue
		var section := loaded[i]
		loaded.erase(i)
		for block in section.blocks:
			var is_used := loaded.values().any(func(other: TrackSection) -> bool:
				return block in other.blocks)
			if not is_used:
				_to_free.append_array(_view.terrain.remove_block(block))
		_view.remove_child(section)
		_to_free.append(section)
		return


## On a track that is not a loop, the rider jumps back to the start.
func _is_at_start(i: int) -> bool:
	return not _track.is_loop and _distance(i, _places[0][0]) < AT_START


func _distance(i: int, at: Vector2) -> float:
	var nearest := INF
	for place in _places[i]:
		nearest = minf(nearest, place.distance_squared_to(at))
	return sqrt(nearest)
