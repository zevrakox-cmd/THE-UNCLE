extends Interactable

## An empty coffee cup on the dining table. Picking it up shows a brief
## description: the cup belonged to Aarav, and the coffee is cold.

func _ready() -> void:
	super._ready()
	add_to_group("coffee_cup")
	prompt = "Pick Up Cup"

func interact() -> void:
	Game.open_note("COFFEE CUP", "Aarav's. Cold.")