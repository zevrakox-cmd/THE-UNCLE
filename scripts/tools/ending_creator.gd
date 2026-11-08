@tool
extends EditorScript
## THE UNCLE — Ending Creator (EditorScript)
##
## Generates an Ending<letter>.tres resource describing one custom ending.
## The mod loader picks it up from <mod_dir>/endings/Ending<letter>.tres
## and exposes it via Game.queue_ending(letter, title).
##
## Usage:
##   1. Open this file in the Godot editor.
##   2. File → Run (Ctrl+Shift+X).
##   3. Edit the constants in _run() to describe your ending.
##   4. Re-run; the tool writes a .tres and refreshes the project.

const EndingRes := preload("res://scripts/tools/ending_resource.gd")

## Edit these to drive the tool. The letter is single uppercase (A-Z) so
## the file name stays alphabetical and human-readable.
func _run() -> void:
	var ending_letter := "E"
	var trigger_condition := "completed_act_4_within_15_minutes"
	var title := "Ending E — The Vigil"
	var body := """You stayed up all night.

The Guest never came. Or maybe it did, and you never noticed.

Sunrise is a small mercy. The house keeps its secrets for another night."""
	var target_mod := "mods/demo"
	# -- end of editable section --
	create_ending(ending_letter, trigger_condition, title, body, target_mod)

## Public entry point.
static func create_ending(
		ending_letter: String,
		trigger_condition: String,
		title: String,
		body: String,
		target_mod_dir: String = "mods/demo"
	) -> String:
	if ending_letter.strip_edges() == "":
		push_error("[EndingCreator] ending_letter is empty")
		return ""
	var letter := ending_letter.to_upper()
	# Resource lives at <mod>/endings/Ending<letter>.tres.
	var dir_path := "res://%s/endings" % target_mod_dir
	DirAccess.make_dir_recursive_absolute(dir_path)
	var tres_path := "%s/Ending%s.tres" % [dir_path, letter]
	var res := EndingRes.new()
	res.ending_letter = letter
	res.trigger_condition = trigger_condition
	res.title = title
	res.body = body
	var save_err := ResourceSaver.save(res, tres_path)
	if save_err != OK:
		push_error("[EndingCreator] failed to save %s (err %d)" % [tres_path, save_err])
		return ""
	print("[EndingCreator] wrote %s" % tres_path)
	return tres_path