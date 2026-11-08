extends Interactable

## Hidden lore item: a photo negative tucked behind a picture frame.
## The note is presented inverted (true negatives are dark where prints are
## light). The Game.open_note overlay is reused with an inverted-palette
## flavour text — visually the body of the note reads as the negative.

@export_multiline var note_text: String = ""

func _ready() -> void:
	super._ready()
	prompt = "Examine"

func interact() -> void:
	# Open with the NEGATIVE label so the player reads it as a developed
	# negative — and the overlay text already describes the inverted reveal.
	Game.open_note("NEGATIVE", note_text)