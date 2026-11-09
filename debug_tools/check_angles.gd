extends SceneTree

func _init():
	var b = Basis()
	var fwd = -b.z
	print("Base forward: ", fwd)
	var b_plus90 = Basis(Vector3.UP, deg_to_rad(90.0))
	print("Y +90 forward: ", -b_plus90.z)
	var b_minus90 = Basis(Vector3.UP, deg_to_rad(-90.0))
	print("Y -90 forward: ", -b_minus90.z)
	quit()
