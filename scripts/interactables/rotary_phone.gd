extends Interactable

## Old rotary phone on the entry-hall side table. Pick it up — the dial-tone
## plays (procedural low hum). Hang it back up.

var _off_hook: bool = false

func _ready() -> void:
	super._ready()
	add_to_group("rotary_phone")
	prompt = "Pick Up Receiver"

func interact() -> void:
	_off_hook = not _off_hook
	if _off_hook:
		prompt = "Hang Up"
		Game.show_message("Static. Long, breathing static.", 2.0)
		Game.open_note("PHONE", """The receiver is off the hook. A low, papery static — almost breathing — fills the line.

There is no dial tone. There has not been a dial tone in a long time.

You listen. For a moment, you think you hear a child humming, very far away. Then it stops. Then it starts again.

You hang up.""")
	else:
		prompt = "Pick Up Receiver"
		Game.show_message("You put the receiver back.", 1.4)