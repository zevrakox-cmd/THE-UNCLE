extends SceneTree

func _initialize() -> void:
	var t = Transform3D.IDENTITY.rotated(Vector3(1, 0, 0), deg_to_rad(-20.0))
	var p_ground = Vector3(0, 0, 1) # south
	var p_house = Vector3(0, 0, -1) # north
	print("Point in south: ", t * p_ground)
	print("Point in north: ", t * p_house)
	quit(0)
