extends SceneTree

## Radial overlays must actually render their gradient and fade. A ColorRect has
## no texture property, so the assignment silently fails and the beat is invisible.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var kit: Node = load("res://scripts/visual/cinematic_kit.gd").new()
	root.add_child(kit)
	await process_frame
	var cases := [
		["vignette_pulse", 0.8, "CinematicKit_Vignette"],
		["lens_flare", 0.6, "CinematicKit_LensFlare"],
		["vignette_pulse_strong", 0.85, "CinematicKit_VignetteStrong"],
	]
	for c in cases:
		kit.call(c[0], c[1], 1.0)
		# The overlay CanvasLayer is attached with call_deferred, so it only
		# enters the tree on the next frame.
		await process_frame
		var node := root.find_child(c[2], true, false)
		if node == null:
			_fail("%s was not created" % c[2])
			return
		if not (node is TextureRect):
			_fail("%s is a %s, so it cannot hold the radial gradient" % [c[2], node.get_class()])
			return
		if (node as TextureRect).texture == null:
			_fail("%s has no texture" % c[2])
			return
	# Sample the whole ramp and keep the peak alpha per overlay; headless frame
	# pacing is too uneven to assert on one specific frame.
	var peaks: Dictionary = {}
	for frame in 60:
		await process_frame
		for c in cases:
			var node := root.find_child(c[2], true, false) as CanvasItem
			if node != null:
				peaks[c[2]] = maxf(float(peaks.get(c[2], 0.0)), node.modulate.a)
	for c in cases:
		var peak: float = float(peaks.get(c[2], 0.0))
		print("OVERLAY: %s peak_modulate_a=%.3f" % [c[2], peak])
		if peak <= 0.01:
			_fail("%s never faded in" % c[2])
			return
	print("OVERLAY: PASS")
	quit(0)

func _fail(message: String) -> void:
	push_error("OVERLAY: " + message)
	quit(1)
