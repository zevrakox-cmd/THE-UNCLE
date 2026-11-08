extends Interactable

## Story-content item: a postcard from Ravi to grandma. The "WISH YOU WERE
## HERE" caption is visible on the front face; interact() opens the full
## text written on the back.

@export_multiline var note_text: String = ""

func _ready() -> void:
	super._ready()
	prompt = "Read Postcard"

func interact() -> void:
	Game.open_note("POSTCARD — WISH YOU WERE HERE", note_text)
