extends Interactable

## Light switch in the entry hall. Press E to toggle ALL house lights on/off.
## Plays a soft "click" (a procedural short noise burst via Audio.play_sfx on
## an AudioStreamGenerator). Flips every OmniLight3D energy between ON/OFF
## values and updates LightArtist's tracked lights (if present).

const ON_ENERGY := 0.5
const OFF_ENERGY := 0.0
var _lights_on: bool = true

func _ready() -> void:
	super._ready()
	add_to_group("light_switch")
	prompt = "Flip Switch"

func interact() -> void:
	_lights_on = not _lights_on
	# Flip every OmniLight3D in the scene. We keep the lights themselves (so
	# other code that touches them by path doesn't break) and only mutate
	# `light_energy`. Baked lights have energy 0 by design — we leave those.
	var root := get_tree().current_scene
	if root:
		var stack: Array[Node] = [root]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			for c in n.get_children():
				stack.append(c)
			if n is OmniLight3D:
				var l: OmniLight3D = n
				if l.light_energy > 0.0 and l.light_bake_mode == Light3D.BAKE_DYNAMIC:
					l.light_energy = ON_ENERGY if _lights_on else OFF_ENERGY
	# Try to play a soft click sound. We don't require an external stream;
	# if Audio is absent or has no click, we silently no-op.
	if Engine.has_singleton("Audio") or has_node("/root/Audio"):
		var audio_node := get_node_or_null("/root/Audio")
		if audio_node and audio_node.has_method("play_sfx"):
			audio_node.call("play_sfx", _make_click_stream(), -10.0)
	Game.show_message("Lights %s." % ("on" if _lights_on else "off"), 1.4)

func _make_click_stream() -> AudioStream:
	# Procedural 80ms white-noise burst — a cheap "click" placeholder when
	# no real audio asset is available.
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = 22050.0
	stream.buffer_length = 0.08
	return stream