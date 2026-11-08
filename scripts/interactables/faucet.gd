extends Interactable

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
	# Procedural drip sound — a tiny 80ms noise burst.
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_sfx"):
		var stream := AudioStreamGenerator.new()
		stream.mix_rate = 22050.0
		stream.buffer_length = 0.08
		audio.call("play_sfx", stream, -16.0)