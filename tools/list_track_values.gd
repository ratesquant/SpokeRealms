extends SceneTree
## Prints every value of every track, one per line. release/build.sh compares the project with
## the exported game, because Godot can lose values in an export without any message.
## godot --headless --path <project> --script res://tools/list_track_values.gd

const FOLDER := "res://tracks"


func _initialize() -> void:
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".tres"):
			_show(file, load(FOLDER.path_join(file)))
	quit()


func _show(place: String, resource: Resource) -> void:
	for property in resource.get_property_list():
		if not property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			continue
		var name := "%s %s" % [place, property["name"]]
		var value: Variant = resource.get(property["name"])
		if value is Array and value.any(func(item: Variant) -> bool: return item is Resource):
			print("VALUE %s: %d" % [name, value.size()])
			for i: int in value.size():
				_show("%s %d" % [name, i], value[i])
		elif value is Resource:
			print("VALUE %s: %s" % [name, value.resource_path])
		else:
			print("VALUE %s: %s %d" % [name, str(value).left(80), hash(value)])
