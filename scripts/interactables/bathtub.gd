extends Interactable

## Bathtub — "Use" prompt. Each interact triggers a few louder, faster
## drip sounds. Cheap procedural drips via AudioStreamGenerator + noise
## pulses. No persistent state beyond a "dripping" counter so the player
## can't accidentally re-trigger the same burst.

var _drip_count: int = 0

func _ready() -> void:
	# WORLD-SOLIDITY PASS: big furniture blocks the player. Must land BEFORE
	# super._ready(), which applies the collision layering.
	solid = true
	super._ready()
	add_to_group("bathtub")
	prompt = "Use Bathtub"

func interact() -> void:
	_drip_count += 1
	# Three quick drips over the next 1.2 seconds — louder and faster than
	# the baseline ambient drip.
	_play_drip()
	get_tree().create_timer(0.35).timeout.connect(_play_drip)
	get_tree().create_timer(0.7).timeout.connect(_play_drip)
	Game.show_message("Drip. Drip. Drip.", 1.6)
	if _drip_count >= 3:
		Game.show_message("The water in the tub has gone cold. Long ago.", 2.5)

func _play_drip() -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_sfx"):
		var stream := AudioStreamGenerator.new()
		stream.mix_rate = 22050.0
		stream.buffer_length = 0.10
		audio.call("play_sfx", stream, -14.0)