extends SceneTree

func _initialize() -> void:
	var t_neg = Transform3D.IDENTITY.rotated(Vector3(0, 0, 1), deg_to_rad(-28.2))
	var p_left = Vector3(-1, 0, 0) # X decreases
	var p_right = Vector3(1, 0, 0) # X increases
	print("Point at -X (left): ", t_neg * p_left)
	print("Point at +X (right): ", t_neg * p_right)
	quit(0)
