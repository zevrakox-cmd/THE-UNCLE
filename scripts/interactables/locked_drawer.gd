extends Interactable

## A kitchen drawer that won't open. The player can press E as many times as
## they like; the drawer remains locked. Always shows the same refusal.

func _ready() -> void:
	super._ready()
	add_to_group("locked_drawer")
	prompt = "Open Drawer"

func interact() -> void:
	Game.show_message("The drawer is stuck. It will not budge.", 2.0)
	Game.emit_noise(global_position, 0.2)