extends Interactable

const RecordedSFX := preload("res://scripts/audio/recorded_sfx.gd")

## Toilet — "Flush" prompt. Loud, sudden flush burst. Implemented as a
## longer procedural noise burst on the SFX bus. Triggers a small noise
## pulse so the Guest may notice.

var _flushed: int = 0

func _ready() -> void:
	super._ready()
	add_to_group("toilet")
	prompt = "Flush"

func interact() -> void:
	_flushed += 1
	_play_flush()
	# Flushing is loud — the Guest is more likely to hear.
	Game.emit_noise(global_position, 0.6)
	if _flushed >= 2:
		Game.show_message("It doesn't refill. The bowl is already full of last night's water.", 2.5)
	else:
		Game.show_message("*FLUSH*", 1.5)

func _play_flush() -> void:
	RecordedSFX.play_at(self, "flush", -12.0)


