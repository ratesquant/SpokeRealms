class_name LoadingTips
extends RefCounted
## Short instructions for the loading screen, from a text file with one per line.

const FILE := "res://tips.txt"


static func read(path := FILE) -> PackedStringArray:
	var tips := PackedStringArray()
	for line in FileAccess.get_file_as_string(path).split("\n"):
		line = line.strip_edges()
		if line != "" and not line.begins_with("#"):
			tips.append(line)
	return tips


## The tip after the one of the last time, also after a restart. Empty if there are none.
static func next(settings: GameSettings, path := FILE) -> String:
	var tips := read(path)
	if tips.is_empty():
		return ""
	var number := settings.next_tip % tips.size()
	settings.next_tip = (number + 1) % tips.size()
	settings.save()
	return tips[number]
