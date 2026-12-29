extends SceneTree
## Writes the licenses of everything in the game into one text file, for the released packages.
## godot --headless --path <project> --script res://tools/make_licenses.gd -- <file>

const SOURCES: Array[String] = ["models", "sounds", "textures"]


func _initialize() -> void:
	var text := "SpokeRealms contains the following work of others.\n"
	text += _title("GDBLE (Bluetooth)") + FileAccess.get_file_as_string("res://addons/gdble/LICENSE")
	text += _title("DejaVu Sans Bold (font)") + FileAccess.get_file_as_string("res://fonts/DejaVu-LICENSE.txt")
	text += _title("Models, sounds, music and textures")
	for folder in SOURCES:
		text += _sources("res://" + folder)
	text += _title("Godot Engine") + Engine.get_license_text()
	text += _title("Parts of Godot Engine")
	for part in Engine.get_copyright_info():
		text += "%s\n" % part["name"]
		for piece: Dictionary in part["parts"]:
			text += "  (c) %s\n  License: %s\n" % ["\n  (c) ".join(PackedStringArray(piece["copyright"])), piece["license"]]
	var licenses := Engine.get_license_info()
	for license: String in licenses:
		text += _title("License: " + license) + licenses[license] + "\n"
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	if file == null:
		push_error("Cannot write the file")
		quit(1)
		return
	file.store_string(text)
	file.close()
	quit()


func _title(name: String) -> String:
	return "\n\n%s\n%s\n%s\n" % ["=".repeat(80), name, "=".repeat(80)]


func _sources(folder: String) -> String:
	var text := ""
	if FileAccess.file_exists(folder + "/SOURCE.txt"):
		text += "%s:\n%s\n" % [folder.trim_prefix("res://"), FileAccess.get_file_as_string(folder + "/SOURCE.txt")]
	for name in DirAccess.get_directories_at(folder):
		text += _sources(folder.path_join(name))
	return text
