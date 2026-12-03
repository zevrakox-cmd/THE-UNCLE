extends Node
## Model load gate. Loads every .fbx / .glb / .gltf / .tscn under res://assets and res://scenes with
## ResourceLoader.load, instantiates house.tscn, and fails (exit 1) when a load comes back null, the
## instantiate fails, or the engine logs an error matching the forbidden patterns while the gate runs
## ("SCRIPT ERROR", "Failed loading resource", "Cannot open file", "invalid UID", "ERROR: .*res://").
## Errors are captured through an OS logger, so the exit code reflects the log itself.
##   APPDATA=<scratch folder> godot --headless --path . res://debug_tools/tests/model_load_gate.tscn > <out> 2>&1
## Exits 0 when every file loads with no forbidden log line, 1 otherwise.

const ROOTS := ["res://assets", "res://scenes"]
const EXTS := ["fbx", "glb", "gltf", "tscn"]
const HOUSE := "res://scenes/environment/house.tscn"
const FORBIDDEN_PATTERN := "SCRIPT ERROR|Failed loading resource|Cannot open file|invalid UID|ERROR: .*res://"


## Receives every engine message while the gate runs. Matching lines are stored, never printed from
## inside the callback (printing there would re-enter the logger).
class ErrorTap extends Logger:
	var hits: Array[String] = []
	var _re := RegEx.new()

	func _init() -> void:
		_re.compile(FORBIDDEN_PATTERN)

	func _check(text: String) -> void:
		if _re.search(text) != null:
			hits.append(text)

	func _log_message(message: String, error: bool) -> void:
		if error:
			_check(message)

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			editor_notify: bool, error_type: int, script_backtraces: Array) -> void:
		var text := "ERROR: %s %s at: %s (%s:%d)" % [rationale, code, function, file, line]
		if error_type == Logger.ERROR_TYPE_SCRIPT:
			text = "SCRIPT " + text
		_check(text)


var _tap: ErrorTap
var _failures: Array[String] = []
var _checked := 0


func _ready() -> void:
	_tap = ErrorTap.new()
	OS.add_logger(_tap)
	var files: Array[String] = []
	for root in ROOTS:
		_collect(root, files)
	files.sort()
	for path in files:
		_load_one(path)
	_instantiate_house()
	OS.remove_logger(_tap)
	for hit in _tap.hits:
		_failures.append("log: " + hit)
	print("MODEL LOAD GATE: %d resources loaded, %d failure(s)" % [_checked, _failures.size()])
	for f in _failures:
		print("FAIL ", f)
	get_tree().quit(1 if _failures.size() > 0 else 0)


func _collect(dir_path: String, out: Array[String]) -> void:
	var da := DirAccess.open(dir_path)
	if da == null:
		_failures.append("cannot open directory " + dir_path)
		return
	da.list_dir_begin()
	var entry := da.get_next()
	while entry != "":
		if entry.begins_with("."):
			pass
		elif da.current_is_dir():
			_collect(dir_path.path_join(entry), out)
		else:
			var real := entry.trim_suffix(".import")
			if real.get_extension().to_lower() in EXTS:
				var p := dir_path.path_join(real)
				if not out.has(p):
					out.append(p)
		entry = da.get_next()
	da.list_dir_end()


func _load_one(path: String) -> void:
	_checked += 1
	var before := _tap.hits.size()
	var res := ResourceLoader.load(path)
	if res == null:
		_failures.append("null load: " + path)
	if _tap.hits.size() > before:
		_failures.append("logged errors while loading " + path)


func _instantiate_house() -> void:
	_checked += 1
	var before := _tap.hits.size()
	var packed := ResourceLoader.load(HOUSE) as PackedScene
	if packed == null:
		_failures.append("null load: " + HOUSE)
		return
	var inst := packed.instantiate()
	if inst == null:
		_failures.append("instantiate failed: " + HOUSE)
	else:
		inst.free()
	if _tap.hits.size() > before:
		_failures.append("logged errors while instantiating " + HOUSE)
