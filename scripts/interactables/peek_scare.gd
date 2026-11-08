extends Interactable

## Peek-scares: wardrobe, under bed, freezer, behind the kitchen curtain.
## The act of pressing E triggers a hard jumpscare (face on screen, stinger,
## inventory loss: you drop whatever you were carrying).
## Has a 30% chance of triggering per interact, max once per run.

@export var scare_text: String = """You open the door.

There is no wardrobe.

There is no room.

There is a face, three inches from yours, and you don't have time to register whose.

A hand reaches through the dark and takes something from you.

The door slams shut."""

var _used: bool = false

func _ready() -> void:
	super._ready()
	# Set a unique prompt in the inspector if you want — default is "Open"
	prompt = "Open"

func interact() -> void:
	if _used:
		Game.show_message("It's empty now.", 2.0)
		return
	if randf() > 0.30:
		# Nothing happens — pure dread
		Game.show_message("Nothing.", 2.0)
		return
	_used = true
	# Lose a random inventory item
	if Game.inventory.size() > 0:
		var i: int = randi() % Game.inventory.size()
		var lost: String = Game.inventory[i]
		Game.inventory.remove_at(i)
		Game.show_message("The " + lost + " is gone from your hands.", 3.0)
	# Hard scare
	Game.flash_screen(Color(0.85, 0.05, 0.05), 0.9, 0.15)
	Game.open_note(".", scare_text)
