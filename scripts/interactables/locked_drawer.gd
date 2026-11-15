extends Interactable
const RecordedSFX := preload("res://scripts/audio/recorded_sfx.gd")

## A kitchen drawer that won't open. The player can press E as many times as
## they like; the drawer remains locked. Always shows the same refusal.

func _ready() -> void:
	super._ready()
	add_to_group("locked_drawer")
	prompt = "Open Drawer"

func interact() -> void:
	RecordedSFX.play_at(self, "drawer_open", -8.0)   # a tug: it slides a few mm and jams
	Game.show_message("The drawer is stuck. It will not budge.", 2.0)
	Game.emit_noise(global_position, 0.2)