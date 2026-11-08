extends Interactable

## A second mirror in grandma's room. A smaller, quieter variation: the
## reflection is always yours. There is no scare. Pressing E once shows a
## brief text stinger, then nothing happens on subsequent presses.

var _used: bool = false

## Registers the grandma_mirror group and sets the default interact prompt.
func _ready() -> void:
	super._ready()
	add_to_group("grandma_mirror")
	prompt = "Look in Mirror"

## Shows a one-time text stinger on first interact; subsequent presses just dismiss.
func interact() -> void:
	if not _used:
		_used = true
		Game.show_message("Your reflection is yours. For now.", 3.0)
		prompt = "Mirror"
		return
	Game.show_message("You look away.", 1.5)