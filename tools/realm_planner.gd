class_name RealmPlanner
extends RefCounted
## Lays out the stretches, buildings, wells, hollies, boulders and the rainbow of Meadowvale along a track, so that a track
## from a GPS file is as varied as the ones made by hand. Used by convert_gpx.gd and
## plan_realm.gd. Always the same for a track. Stretches the track already has stay as they
## are, and only the road between them is filled. Everything can be changed afterwards
## in the .tres file. The amounts suit the slowest PC we support, see fps_profile.gd.

const LENGTH := Vector2(105.0, 160.0)  # m, of a stretch
const GAP := Vector2(35.0, 95.0)       # m of ordinary road after it
const FROM_START := 45.0     # m, left free for the confetti and the tents
const LEAST := 70.0          # m, a shorter stretch is not worth it
const HOLLY_EVERY := 210.0   # m
const RAINBOW_AWAY := Vector2(380.0, 1000.0)  # m
const WELL_EVERY := 1100.0   # m of road, about; always beside a house
const NO_WELL_AT: Array[String] = ["windmill", "red_barn", "manor"]
const BOULDERS_EVERY := 32.0 # m of road
const TRIES := 14            # places tried for each building

## In this order, again and again, so neighbours are always different. Amounts of flowers,
## shrubs and pumpkins are per 100 m. "buildings": kinds and metres from the road to the front.
const STRETCHES: Dictionary[String, Array] = {
	"summer": [
		{"title": "Magnolias", "trees": 1.4, "tree_kind": "magnolia", "tree_colors": ["natural", "natural", "light_pink", "white"],
				"flowers": ["buttercup", "daisy"], "flower_count": 1100, "shrubs": ["green", "white"], "shrub_count": 40,
				"buildings": {"english_cottage": 8.0}},
		{"title": "Poppies", "trees": 0.8, "flowers": ["poppy"], "flower_count": 1300, "flower_reach": 14.0},
		{"title": "Crape myrtles", "trees": 1.3, "tree_kind": "crape_myrtle", "tree_colors": ["red", "white", "pink"],
				"flowers": ["cosmos", "daisy"], "flower_count": 700, "shrubs": ["hydrangea_blue", "hydrangea_pink"], "shrub_count": 60,
				"buildings": {"rose_cottage": 7.5, "timbered_house": 7.5}},
		{"title": "Lavender", "trees": 0.4, "flowers": ["lavender"], "flower_count": 4800, "flower_reach": 22.0, "flower_rows": true,
				"buildings": {"manor": 12.0}},
		{"title": "Ginkgos", "trees": 1.6, "tree_kind": "ginkgo", "tree_colors": ["natural"],
				"flowers": ["cornflower", "poppy"], "flower_count": 1500, "flower_reach": 14.0, "shrubs": ["green", "white"],
				"shrub_count": 40, "buildings": {"windmill": 14.0}},
		{"title": "Pink hedges", "trees": 0.5, "shrubs": ["rhododendron_purple", "rhododendron_pink"], "shrub_count": 125,
				"flowers": ["cosmos"], "flower_count": 700, "buildings": {"yellow_house": 8.5}},
		{"title": "Lilac crape myrtles", "trees": 1.2, "tree_kind": "crape_myrtle", "tree_colors": ["purple", "white", "red"],
				"shrubs": ["purple", "hydrangea_blue"], "shrub_count": 105, "flowers": ["cornflower"], "flower_count": 500},
		{"title": "Sunflowers", "trees": 0.5, "flowers": ["sunflower"], "flower_count": 1900, "flower_reach": 22.0, "flower_rows": true,
				"buildings": {"red_barn": 12.0}},
		{"title": "White magnolias", "trees": 1.35, "tree_kind": "magnolia", "tree_colors": ["white", "light_pink", "natural"],
				"flowers": ["daisy", "cornflower"], "flower_count": 900, "shrubs": ["green", "camellia_red"], "shrub_count": 45},
		{"title": "Church", "trees": 1.0, "tree_kind": "crape_myrtle", "tree_colors": ["white", "red"],
				"shrubs": ["camellia_white", "camellia_red"], "shrub_count": 80, "flowers": ["daisy"], "flower_count": 700,
				"buildings": {"church": 11.0, "brick_farmhouse": 8.0, "timbered_house": 7.5}},
		{"title": "Golden avenue", "trees": 1.8, "tree_kind": "ginkgo", "tree_colors": ["natural"], "falling_leaves": 0.5,
				"flowers": ["cosmos", "daisy"], "flower_count": 700, "shrubs": ["green", "pink"], "shrub_count": 35},
		{"title": "Meadow", "trees": 0.5, "flowers": ["daisy", "cornflower", "buttercup"], "flower_count": 1500, "flower_reach": 14.0,
				"shrubs": ["purple", "green"], "shrub_count": 40, "buildings": {"italian_farmhouse": 9.0}},
	],
	"autumn": [
		{"title": "Ginkgos", "trees": 1.6, "tree_kind": "ginkgo", "tree_colors": ["natural"],
				"shrubs": ["golden", "rust"], "shrub_count": 105, "flowers": ["daisy"], "flower_count": 500,
				"buildings": {"english_cottage": 8.0}},
		{"title": "Asters", "trees": 0.8, "flowers": ["cosmos", "cornflower"], "flower_count": 1700, "flower_reach": 14.0},
		{"title": "Pumpkins", "trees": 0.4, "pumpkin_count": 130, "buildings": {"red_barn": 12.0}},
		{"title": "Red crape myrtles", "trees": 1.3, "tree_kind": "crape_myrtle", "tree_colors": ["red", "white"],
				"shrubs": ["rust", "camellia_white"], "shrub_count": 80, "flowers": ["cosmos", "daisy"], "flower_count": 600,
				"buildings": {"timbered_house": 7.5, "rose_cottage": 7.5}},
		{"title": "Vineyard", "trees": 0.15, "shrubs": ["golden", "rust", "green"], "shrub_rows": true, "shrub_count": 700,
				"buildings": {"italian_farmhouse": 9.0}},
		{"title": "Golden avenue", "trees": 1.8, "tree_kind": "ginkgo", "tree_colors": ["natural"], "falling_leaves": 1.0,
				"shrubs": ["rust", "green"], "shrub_count": 45, "flowers": ["buttercup"], "flower_count": 500},
		{"title": "Heather", "trees": 0.2, "flowers": ["lavender", "cosmos"], "flower_count": 1700, "flower_reach": 14.0,
				"shrubs": ["rust"], "shrub_count": 35, "buildings": {"windmill": 14.0}},
		{"title": "Late magnolias", "trees": 1.2, "tree_kind": "magnolia", "tree_colors": ["natural", "white"],
				"shrubs": ["golden", "camellia_red"], "shrub_count": 65, "flowers": ["cosmos"], "flower_count": 600},
		{"title": "Church", "trees": 0.7, "shrubs": ["camellia_white", "golden", "camellia_red"], "shrub_count": 80,
				"flowers": ["cosmos", "daisy"], "flower_count": 700,
				"buildings": {"church": 11.0, "brick_farmhouse": 8.0, "yellow_house": 8.5}},
		{"title": "Leaf storm", "trees": 1.1, "falling_leaves": 1.0, "shrubs": ["golden", "rust"], "shrub_count": 65},
	],
	"evening": [
		{"title": "White magnolias", "trees": 1.35, "tree_kind": "magnolia", "tree_colors": ["white", "light_pink", "natural"],
				"flowers": ["daisy"], "flower_count": 800, "shrubs": ["camellia_white", "green"], "shrub_count": 50,
				"buildings": {"english_cottage": 8.0, "rose_cottage": 7.5}},
		{"title": "Fireflies in the meadow", "trees": 0.7, "fireflies": 1.0, "flowers": ["buttercup", "daisy"],
				"flower_count": 1300, "flower_reach": 14.0},
		{"title": "Lilac crape myrtles", "trees": 1.2, "tree_kind": "crape_myrtle", "tree_colors": ["purple", "white", "pink"],
				"shrubs": ["hydrangea_blue", "white"], "shrub_count": 80, "flowers": ["cornflower"], "flower_count": 700,
				"buildings": {"church": 11.0, "timbered_house": 7.5}},
		{"title": "Lavender at dusk", "trees": 0.4, "fireflies": 1.0, "flowers": ["lavender"], "flower_count": 4400,
				"flower_reach": 22.0, "flower_rows": true, "buildings": {"manor": 12.0}},
		{"title": "Ginkgos", "trees": 1.6, "tree_kind": "ginkgo", "tree_colors": ["natural"], "falling_leaves": 0.6,
				"shrubs": ["green", "white"], "shrub_count": 40, "flowers": ["daisy", "buttercup"], "flower_count": 700},
		{"title": "Alpine roses", "trees": 0.6, "fireflies": 0.5, "shrubs": ["rhododendron_purple", "rhododendron_pink"], "shrub_count": 130,
				"flowers": ["daisy"], "flower_count": 400, "buildings": {"windmill": 14.0}},
	],
}

## What was done, for the user.
var report := ""


func plan(track: TrackData, mood: String) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(track.id + " realm")
	var view := TrackView.new()
	view.build(track, Daylight.DAY_FOG, true)
	var wanted := _add_stretches(track, view, STRETCHES[mood], random)
	_add_buildings(track, view, wanted)
	add_wells(track, view)
	track.boulder_count = roundi(track.length / BOULDERS_EVERY)
	_add_hollies(track, view, random)
	if track.rainbow_at < 0.0:
		track.rainbow_at = snappedf(Rainbow.find_place(view, Daylight.to_sun(track)), 0.0001)
		track.rainbow_distance = roundf(random.randf_range(RAINBOW_AWAY.x, RAINBOW_AWAY.y))
		track.rainbow_radius = roundf(0.45 * track.rainbow_distance)
	view.free()
	report = "%d stretches, %d buildings, %d hollies, a rainbow at %.0f m" % [track.zones.size(), track.places.size(),
			track.hollies.size(), track.rainbow_at * track.length]


## Returns the wanted buildings: kind, m along the lap, m to the front.
func _add_stretches(track: TrackData, view: TrackView, choices: Array, random: RandomNumberGenerator) -> Array[Array]:
	var wanted: Array[Array] = []
	var zones := track.zones.duplicate()
	var next := 0
	var s := FROM_START
	while s < track.length - FROM_START:
		var free := _free_length(track, view, s)
		if free < LEAST:
			s += maxf(free, 5.0)
			continue
		var length := minf(random.randf_range(LENGTH.x, LENGTH.y), free)
		var choice: Dictionary = choices[next % choices.size()]
		next += 1
		var zone := TrackZone.new()
		zone.from = snappedf(s / track.length, 0.0001)
		zone.to = snappedf((s + length) / track.length, 0.0001)
		for key: String in choice:
			var value: Variant = choice[key]
			if key == "buildings":
				var kinds: Array = value.keys()
				var side := 1.0 if random.randf() < 0.5 else -1.0
				for i in kinds.size():
					wanted.append([kinds[i], s + length * (i + 1.0) / (kinds.size() + 1.0), side * value[kinds[i]]])
					side = -side
			elif key in ["flower_count", "shrub_count", "pumpkin_count"]:
				zone.set(key, roundi(value * length / 100.0))
			else:
				zone.set(key, PackedStringArray(value) if value is Array else value)
		zones.append(zone)
		s += length + random.randf_range(GAP.x, GAP.y)
	zones.sort_custom(func(a: TrackZone, b: TrackZone) -> bool: return a.from < b.from)
	track.zones.assign(zones)
	return wanted


## Metres from s to the next stretch, road that was ridden before, or finish.
func _free_length(track: TrackData, view: TrackView, s: float) -> float:
	var limit := minf(track.length - FROM_START - s, LENGTH.y)
	for zone in track.zones:
		if zone.to * track.length > s:
			limit = minf(limit, zone.from * track.length - s)
	var length := 0.0
	while length < limit:
		if view.road.is_repeated((s + length) / track.length * view.samples):
			break
		length += 5.0
	return clampf(length, 0.0, maxf(limit, 0.0))


## Asks the same question as the game will, in the same order, so every building has room.
func _add_buildings(track: TrackData, view: TrackView, wanted: Array[Array]) -> void:
	var places: Array[TrackPlace] = track.places.duplicate()
	for section in view.sections():
		var scenery := Scenery.new()
		scenery._part = section
		scenery._place_chosen(track, view)
		for item in wanted:
			if item[1] < section.from_s or item[1] >= section.to_s:
				continue
			for i in TRIES:
				# Further and further along the road, on both sides.
				var place := TrackPlace.new()
				place.kind = item[0]
				place.at = snappedf((item[1] + 3.5 * ceilf(i / 4.0) * (1.0 if i % 4 < 2 else -1.0)) / track.length, 0.00001)
				place.front = item[2] * (1.0 if i % 2 == 0 else -1.0)
				var at := place.at * track.length
				if at >= section.from_s and at < section.to_s \
						and scenery._try_house(track, view, at, place.front, HouseMesh.KINDS.find(place.kind), 2.4):
					places.append(place)
					break
		scenery.free()
	track.places = places


## An old well beside a house now and then, if the track has none.
func add_wells(track: TrackData, view: TrackView) -> void:
	if track.places.any(func(place: TrackPlace) -> bool: return place.kind == "well"):
		return
	var well := HouseMesh.WELL
	var homes := track.places.filter(func(place: TrackPlace) -> bool:
		var shape := HouseMesh.KINDS.find(place.kind)
		return shape < HouseMesh.FIRST_TENT and place.kind not in NO_WELL_AT)
	var amount := maxi(1, roundi(track.length / WELL_EVERY))
	var places: Array[TrackPlace] = track.places.duplicate()
	for i in amount:
		var middle := (i + 0.5) / amount
		homes.sort_custom(func(a: TrackPlace, b: TrackPlace) -> bool: return absf(a.at - middle) < absf(b.at - middle))
		for home: TrackPlace in homes:
			if absf(home.at - middle) > 0.6 / amount:
				break
			var place := _well_at(track, view, home, well)
			if place != null:
				places.append(place)
				homes.erase(home)
				break
	track.places = places


## Beside this house, on the side the rider sees first if there is room.
func _well_at(track: TrackData, view: TrackView, home: TrackPlace, well: int) -> TrackPlace:
	var half := HouseMesh.SIZES[HouseMesh.KINDS.find(home.kind)].x / 2.0
	for section in view.sections():
		if home.at * track.length < section.from_s or home.at * track.length >= section.to_s:
			continue
		var scenery := Scenery.new()
		scenery._part = section
		scenery._place_chosen(track, view)
		scenery._place_roadside_houses(track, view)
		for attempt in 20:
			var place := TrackPlace.new()
			place.kind = "well"
			var away := (half + 3.6 + 0.8 * floorf(attempt / 4.0)) * (-1.0 if attempt % 4 < 2 else 1.0)
			place.at = snappedf(home.at + away / track.length, 0.00001)
			place.front = signf(home.front) * (5.7 if attempt % 2 == 0 else 7.0)
			if scenery._try_house(track, view, place.at * track.length, place.front, well, 0.5):
				scenery.free()
				return place
		scenery.free()
	return null


## One that finds no room is left out. That can change the size of the next one, so look again.
func _add_hollies(track: TrackData, view: TrackView, random: RandomNumberGenerator) -> void:
	if not track.hollies.is_empty():
		return
	var side := 1.0
	var s := FROM_START + random.randf() * HOLLY_EVERY
	var hollies := PackedFloat32Array()
	while s < track.length - FROM_START:
		var zone := track.zone_at(s / track.length)
		if zone == null or not zone.is_field(6.0):
			hollies.append(side * snappedf(s / track.length, 0.0001))
			side = -side
		s += HOLLY_EVERY * random.randf_range(0.7, 1.3)
	track.hollies = hollies
	for section in view.sections():
		while _drop_a_holly(track, view, section):
			pass


## Builds the scenery of a section as the game will. True if a holly found no room and was left out.
func _drop_a_holly(track: TrackData, view: TrackView, section: TrackSection) -> bool:
	var scenery := Scenery.new()
	scenery.build(track, view, section)
	var found: Array[Vector2] = []
	for i in scenery.trees.placed.size():
		if scenery.trees.species[i] == "holly":
			found.append(view.along_road(scenery.trees.placed[i].origin))
	scenery.free()
	for i in track.hollies.size():
		var share := track.hollies[i]
		var s := absf(share) * track.length
		if s < section.from_s or s >= section.to_s:
			continue
		var is_here := func(at: Vector2) -> bool:
			return signf(at.y) == signf(share) and absf(at.x * view.sample_length() - s) < 4.0
		if not found.any(is_here):
			var kept := track.hollies.duplicate()
			kept.remove_at(i)
			track.hollies = kept
			return true
	return false
