extends Interactable

const RecordedSFX := preload("res://scripts/audio/recorded_sfx.gd")

## Bathroom faucet. Drips, but won't fully open. Interact triggers a "drip"
## sound (procedural short noise) and updates the message.

var _drip_count: int = 0

## Registers the faucet group and sets the default interact prompt.
func _ready() -> void:
	super._ready()
	add_to_group("faucet")
	prompt = "Turn Faucet"

## Increments the drip counter, plays a short drip SFX, and updates the on-screen message.
func interact() -> void:
	_drip_count += 1
	if _drip_count >= 5:
		Game.show_message("The faucet drips. It will not turn. The handle sticks.", 2.0)
	else:
		Game.show_message("Drip.", 1.0)
	RecordedSFX.play_at(self, "drip", -17.0)
