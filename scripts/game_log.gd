class_name GameLog
extends Logger
## Log file for finding problems. Every line has the time since the start and an area, and is
## on disk at once, so nothing is lost when the game freezes or is force quit. Errors from
## Godot and the plugins are included. Does nothing until start() is called, so tests stay
## quiet and never touch real log files.

const KEEP := 10                 # files
const PREFIX := "game_"

static var _current: GameLog

var _file: FileAccess
var _lock := Mutex.new()         # messages come from several processor cores


static func start(folder: String) -> void:
	if _current != null:
		return
	DirAccess.make_dir_recursive_absolute(folder)
	_remove_old(folder)
	var now := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var made := GameLog.new()
	made._file = FileAccess.open(folder.path_join(PREFIX + now + ".log"), FileAccess.WRITE)
	if made._file == null:
		push_warning("Could not make a log file: %s" % error_string(FileAccess.get_open_error()))
		return
	_current = made
	OS.add_logger(made)


static func stop() -> void:
	if _current != null:
		OS.remove_logger(_current)
		_current = null


static func is_on() -> bool:
	return _current != null


## Also shown in the terminal.
static func write(area: String, text: String) -> void:
	if _current != null:
		# Names of Bluetooth devices come from outside, so keep everything on one line.
		print("%s: %s" % [area, text.replace("\n", " ").replace("\r", " ")])


static func _remove_old(folder: String) -> void:
	var names := Array(DirAccess.get_files_at(folder)).filter(func(file: String) -> bool:
		return file.begins_with(PREFIX) and file.ends_with(".log"))
	names.sort()  # by date, because of the names
	for i in names.size() - KEEP + 1:
		DirAccess.remove_absolute(folder.path_join(names[i]))


func _log_message(message: String, _is_error: bool) -> void:
	_add(message.strip_edges())


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	var kind := "WARNING" if error_type == ERROR_TYPE_WARNING else "ERROR"
	var text := "%s: %s (%s:%d, %s)" % [kind, rationale if rationale != "" else code, file, line, function]
	for trace in script_backtraces:
		if trace.get_frame_count() > 0:
			text += "\n" + trace.format(4)
	_add(text)


func _add(text: String) -> void:
	_lock.lock()
	_file.store_line("%9.3f  %s" % [Time.get_ticks_msec() / 1000.0, text])
	_file.flush()
	_lock.unlock()
