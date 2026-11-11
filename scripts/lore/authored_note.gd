extends "res://scripts/interactables/note.gd"

const I18N := preload("res://scripts/systems/i18n.gd")
var entry: Dictionary = {}

func _ready() -> void:
	super._ready()
	set_meta("note_id", String(entry.id))
	add_to_group("authored_notes")
	set_available(false)

func get_prompt() -> String:
	return I18N.t("Read") + ": " + I18N.t(String(entry.title_en))

func set_available(value: bool) -> void:
	enabled = value
	visible = value
	collision_layer = (1 << INTERACTABLE_LAYER) if value else 0

func interact() -> void:
	if not enabled or Game.is_ui_open():
		return
	_play_paper_rustle()
	Game.open_note(I18N.t(String(entry.title_en)), I18N.t(String(entry.text_en)))
	_begin_world_pause()
