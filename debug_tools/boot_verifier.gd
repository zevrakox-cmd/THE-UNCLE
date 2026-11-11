extends SceneTree

func _initialize() -> void:
	call_deferred("_boot")

func _boot() -> void:
	# Consolidated driver covers the former intro/domestic probes and the
	# remaining route, with bounded waits and failure reporting.
	var verifier: Node = (load("res://debug_tools/c1_harness.gd") as GDScript).new()
	verifier.set_meta("test_mode", "full")
	root.add_child(verifier)
