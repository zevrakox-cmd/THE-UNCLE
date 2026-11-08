extends Resource
class_name TapeRes
## THE UNCLE — Tape Resource (used by editor tools and the mod loader)
##
## A simple Resource that holds the metadata for one VHS tape. Created by
## `tape_creator.gd` from the editor and saved to `res://assets/tapes/<id>.tres`.
##
## The runtime code (ModLoader, tape pickup interactables) reads fields by
## name, so don't rename them.

@export var tape_id: String = ""
@export var title_translation_key: String = ""
@export var label_color: String = "#cc4422"
## 0.0 = pristine, 1.0 = crumbling.
@export_range(0.0, 1.0) var label_wear: float = 0.0
## One of: "rushed", "neat", "shaky". Free-form but the tape renderer
## switches handwriting font on this string.
@export var handwriting_style: String = "neat"
## Long-form body shown when the player reads the tape.
@export_multiline var body: String = ""

func _to_string() -> String:
	return "TapeRes(%s)" % tape_id