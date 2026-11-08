extends Interactable

## A pillow on the bedroom bed. Pressing E shows a brief flash of a memory:
## a one-line text stinger and a quick screen flash. The flash only fires
## the first time per game (per-instance).

var _flashed: bool = false

## Registers the pillow group and sets the default interact prompt.
func _ready() -> void:
	super._ready()
	add_to_group("pillow")
	prompt = "Press Pillow"

## Shows a one-time memory flash + screen flash on first press; repeats are a no-op.
func interact() -> void:
	if not _flashed:
		_flashed = true
		Game.show_message("A face — young, laughing — for a moment. Then nothing.", 2.5)
		Game.flash_screen(Color(0.95, 0.92, 0.85), 0.3, 0.2)
	else:
		Game.show_message("Just a pillow.", 1.5)