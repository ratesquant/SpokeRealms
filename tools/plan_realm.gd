extends SceneTree
## Adds the stretches, buildings and hollies of the realm to a track that has none or few:
## godot --headless --path <project> --script res://tools/plan_realm.gd -- <track id> <summer|autumn|evening>
## Measure the speed afterwards, and thin out the trees where a frame takes too long.


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	var path := "res://tracks/%s.tres" % arguments[0]
	var track: TrackData = load(path)
	var planner := RealmPlanner.new()
	planner.plan(track, arguments[1])
	print("%s: %s" % [track.display_name, planner.report])
	quit(ResourceSaver.save(track, path))
