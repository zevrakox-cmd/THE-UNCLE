extends Interactable

## Bedroom window. Looking out shows the yard — a procedural sprite/quad
## floating just outside the wall. We don't actually re-render the existing
## window backdrop; we add a brief overlay message describing the view and
## pulse a flash to suggest a sudden cold light.

func _ready() -> void:
	super._ready()
	add_to_group("window_view")
	prompt = "Look Outside"

func interact() -> void:
	Game.show_message("The yard. Still. No one there. No lights in any of the windows.", 3.0)
	# A soft pale flash — like looking out at the moon for a moment.
	Game.flash_screen(Color(0.85, 0.88, 0.95), 0.18, 0.25)