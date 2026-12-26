class_name JsonFile
extends RefCounted
## Reads and writes a JSON object without losing data if something goes wrong.


## Returns {} if the file is missing. A damaged file is kept as "<name>.bad".
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary:
		return json.data
	push_warning("Could not read %s, keeping it as .bad" % path)
	DirAccess.rename_absolute(path, path + ".bad")
	return {}


## Writes to a temporary file first, so a crash cannot leave a half-written file.
static func write(path: String, data: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var stored := file.store_string(JSON.stringify(data, "\t", false, true))
	file.close()
	if not stored:
		return ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(temporary, path)
