extends Interactable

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
	var audio := get_node_or_null("/root/Audio")
	if audio == null or not audio.has_method("play_sfx"):
		return
	# A 1.2s white-noise burst with a quick fade-tail — reads as "long flush".
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = 22050.0
	stream.buffer_length = 1.2
	audio.call("play_sfx", stream, -6.0)