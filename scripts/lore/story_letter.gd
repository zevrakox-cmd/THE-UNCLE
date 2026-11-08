extends Interactable

## Story-content item: an unopened envelope. First interact: "tear" cue
## (prompt flips, the note opens with a brief description of the sound);
## second interact: full letter text.

@export_multiline var note_text: String = ""

var _opened: bool = false

func _ready() -> void:
	super._ready()
	prompt = "Tear Open"

func interact() -> void:
	if not _opened:
		_opened = true
		prompt = "Read"
		Game.open_note("ENVELOPE", "*tear*\n\n(You open the envelope.)")
		return
	Game.open_note("LETTER", note_text)
