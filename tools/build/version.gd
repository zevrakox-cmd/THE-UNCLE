@tool
extends SceneTree
## Version automation script for THE UNCLE.
##
## Reads version.txt (major.minor.patch), increments it according to a bump
## level passed on the command line (default: patch), then writes the new
## version into project.godot (config/version) and export_presets.cfg
## (version/code and version/name).
##
## Usage:
##   godot --headless --script tools/build/version.gd           # patch bump
##   godot --headless --script tools/build/version.gd -- feature
##   godot --headless --script tools/build/version.gd -- breaking
##   godot --headless --script tools/build/version.gd -- get
##
## After running, version.txt is updated to the new value.

const VERSION_FILE := "res://version.txt"
const PROJECT_FILE := "res://project.godot"
const PRESETS_FILE := "res://export_presets.cfg"

const ARG_BUMP := "--bump"
const ARG_GET := "--get"
const ARG_SET := "--set"

enum Bump { PATCH, FEATURE, BREAKING }

func _initialize() -> void:
	var argv := OS.get_cmdline_user_args()
	var mode := "bump"
	var bump := Bump.PATCH
	var set_value := ""

	var i := 0
	while i < argv.size():
		var a := argv[i]
		match a:
			ARG_BUMP:
				if i + 1 < argv.size():
					var lvl := argv[i + 1].to_lower()
					match lvl:
						"patch": bump = Bump.PATCH
						"feature", "minor": bump = Bump.FEATURE
						"breaking", "major": bump = Bump.BREAKING
						_: push_warning("Unknown bump level '%s', defaulting to patch." % lvl)
					i += 1
			ARG_GET:
				mode = "get"
			ARG_SET:
				mode = "set"
				if i + 1 < argv.size():
					set_value = argv[i + 1]
					i += 1
			_: pass
		i += 1

	match mode:
		"get":
			var v := _read_version()
			print(v["major"], ".", v["minor"], ".", v["patch"])
			quit(0)
			return
		"set":
			var parts := set_value.split(".")
			if parts.size() != 3:
				printerr("Invalid --set value. Expected major.minor.patch")
				quit(1)
				return
			var major := parts[0].to_int()
			var minor := parts[1].to_int()
			var patch := parts[2].to_int()
			_write_version({"major": major, "minor": minor, "patch": patch})
			_apply_to_project_and_presets(major, minor, patch)
			print("Set version to %d.%d.%d" % [major, minor, patch])
			quit(0)
			return
		_:
			var v := _read_version()
			match bump:
				Bump.BREAKING:
					v["major"] += 1
					v["minor"] = 0
					v["patch"] = 0
				Bump.FEATURE:
					v["minor"] += 1
					v["patch"] = 0
				Bump.PATCH:
					v["patch"] += 1
			_write_version(v)
			_apply_to_project_and_presets(v["major"], v["minor"], v["patch"])
			print("Bumped version to %d.%d.%d" % [v["major"], v["minor"], v["patch"]])
			quit(0)


func _read_version() -> Dictionary:
	if not FileAccess.file_exists(VERSION_FILE):
		return {"major": 1, "minor": 0, "patch": 0}
	var f := FileAccess.open(VERSION_FILE, FileAccess.READ)
	var raw := f.get_as_text().strip_edges()
	f.close()
	var parts := raw.split(".")
	if parts.size() != 3:
		push_warning("version.txt malformed ('%s'); defaulting to 1.0.0" % raw)
		return {"major": 1, "minor": 0, "patch": 0}
	return {
		"major": parts[0].to_int(),
		"minor": parts[1].to_int(),
		"patch": parts[2].to_int(),
	}


func _write_version(v: Dictionary) -> void:
	var f := FileAccess.open(VERSION_FILE, FileAccess.WRITE)
	f.store_string("%d.%d.%d\n" % [v["major"], v["minor"], v["patch"]])
	f.close()


func _apply_to_project_and_presets(major: int, minor: int, patch: int) -> void:
	var version_str := "%d.%d.%d" % [major, minor, patch]
	var display_name := "%d.%d" % [major, minor]
	var code := _compute_version_code(major, minor, patch)

	# project.godot: config/version
	if not FileAccess.file_exists(PROJECT_FILE):
		push_warning("project.godot not found at %s" % PROJECT_FILE)
	else:
		var pf := FileAccess.open(PROJECT_FILE, FileAccess.READ)
		var project_text := pf.get_as_text()
		pf.close()
		var new_text := _set_project_version(project_text, version_str)
		var wf := FileAccess.open(PROJECT_FILE, FileAccess.WRITE)
		wf.store_string(new_text)
		wf.close()

	# export_presets.cfg: version/code, version/name
	if FileAccess.file_exists(PRESETS_FILE):
		var ef := FileAccess.open(PRESETS_FILE, FileAccess.READ)
		var presets_text := ef.get_as_text()
		ef.close()
		var new_presets := _set_preset_version(presets_text, code, display_name)
		var ew := FileAccess.open(PRESETS_FILE, FileAccess.WRITE)
		ew.store_string(new_presets)
		ew.close()


# version_code is monotonic for Play Store: MAJOR*10000 + MINOR*100 + PATCH,
# with MAJOR capped so it always fits in a positive int.
func _compute_version_code(major: int, minor: int, patch: int) -> int:
	return major * 10000 + minor * 100 + patch


func _set_project_version(text: String, version_str: String) -> String:
	var lines := text.split("\n")
	for i in range(lines.size()):
		var line := lines[i]
		if line.begins_with("config/version="):
			lines[i] = "config/version=\"%s\"" % version_str
			return "\n".join(lines)
	# Not found: append after config/icon
	for i in range(lines.size()):
		if lines[i].begins_with("config/icon="):
			lines.insert(i + 1, "config/version=\"%s\"" % version_str)
			return "\n".join(lines)
	return text


func _set_preset_version(text: String, code: int, display_name: String) -> String:
	var lines := text.split("\n")
	var in_options := false
	for i in range(lines.size()):
		var line := lines[i]
		if line.begins_with("[preset.") and line.ends_with(".options]"):
			in_options = true
			continue
		if line.begins_with("[") and line.ends_with("]"):
			in_options = false
			continue
		if in_options:
			if line.begins_with("version/code="):
				lines[i] = "version/code=%d" % code
			elif line.begins_with("version/name="):
				lines[i] = "version/name=\"%s\"" % display_name
	return "\n".join(lines)