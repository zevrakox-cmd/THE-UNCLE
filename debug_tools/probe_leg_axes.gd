extends SceneTree

func _init():
	var scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle = scene.instantiate()
	var sk: Skeleton3D = null
	for c in uncle.find_children("*", "Skeleton3D", true, false):
		sk = c
		break
		
	var b_upleg = sk.find_bone("mixamorig_LeftUpLeg")
	var b_leg = sk.find_bone("mixamorig_LeftLeg")
	var rest = sk.get_bone_rest(b_upleg)
	
	print("LeftUpLeg Rest Basis:")
	print("  X: ", rest.basis.x)
	print("  Y: ", rest.basis.y)
	print("  Z: ", rest.basis.z)
	
	print("LeftLeg Rest Pos (in UpLeg space): ", sk.get_bone_rest(b_leg).origin)
	
	# In Character_01, model faces +Z in world space.
	# Forward is (0, 0, 1) in model/world space.
	# We want the knee to move along +Z (model forward).
	# Which local axis rotation of UpLeg rotates the bone towards +Z?
	var local_x = rest.basis.x
	var local_y = rest.basis.y
	var local_z = rest.basis.z
	
	# If we rotate around local X by 90 deg:
	var qx = Quaternion(Vector3(1, 0, 0), deg_to_rad(90.0))
	var qy = Quaternion(Vector3(0, 1, 0), deg_to_rad(90.0))
	var qz = Quaternion(Vector3(0, 0, 1), deg_to_rad(90.0))
	
	var leg_pos = sk.get_bone_rest(b_leg).origin
	print("Rot around local X moves knee to: ", (rest.basis * Basis(qx)) * leg_pos)
	print("Rot around local Y moves knee to: ", (rest.basis * Basis(qy)) * leg_pos)
	print("Rot around local Z moves knee to: ", (rest.basis * Basis(qz)) * leg_pos)
	
	quit(0)
