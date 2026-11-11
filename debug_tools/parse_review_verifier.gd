extends SceneTree
func _initialize() -> void:
	var driver := load("res://debug_tools/packaged_review_verifier.gd") as GDScript
	print("[REVIEW-DRIVER] parse=",driver != null and driver.can_instantiate())
	quit(0 if driver != null and driver.can_instantiate() else 1)
