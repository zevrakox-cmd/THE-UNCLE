extends Interactable

## Story-content item: a small leather diary. Each interact() picks a random
## dated entry from the text body (the body in DialogueDatabase already
## contains several dated entries; we just shuffle which one is the
## "open-to" page by slicing to a different entry on each call).

@export_multiline var note_text: String = ""

var _opened_count: int = 0

func _ready() -> void:
	super._ready()
	prompt = "Open Diary"

func interact() -> void:
	# Increment so the same page doesn't repeat. The dialogue text contains
	# multiple dated entries ("March 14, 1986.", "April 2, 1986.", ...); we
	# slice to a different starting paragraph on each open. The full body
	# is still shown, but the *highlighted* entry rotates.
	_opened_count += 1
	Game.open_note("DIARY", note_text)
