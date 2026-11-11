extends SkeletonModifier3D
## Runs after AnimationPlayer so crouch articulation cannot be overwritten by a clip.
var amount := 0.0

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or amount < 0.001:
		return
	var hips := sk.find_bone("mixamorig_Hips")
	var hp := sk.get_bone_pose_position(hips)
	hp.y -= 0.38 * amount
	sk.set_bone_pose_position(hips, hp)
	# Rig-local bone axes differ between limbs. Bend about the character's
	# world lateral axis, converted through each bone parent, never local X.
	var model := sk.get_parent() as Node3D
	var axis := sk.global_transform.basis.orthonormalized().inverse() * (model.global_transform.basis.orthonormalized() * Vector3(0, 0, -1))
	for pair in [["LeftUpLeg", -48.0], ["RightUpLeg", -48.0], ["LeftLeg", 86.0], ["RightLeg", 86.0], ["Spine", 18.0]]:
		var bone := sk.find_bone("mixamorig_" + String(pair[0]))
		if bone >= 0:
			var parent := sk.get_bone_parent(bone)
			var parent_basis := sk.get_bone_global_pose(parent).basis.orthonormalized()
			var global_basis := sk.get_bone_global_pose(bone).basis.orthonormalized()
			var turned := Basis(axis.normalized(), deg_to_rad(float(pair[1])) * amount) * global_basis
			sk.set_bone_pose_rotation(bone, (parent_basis.inverse() * turned).get_rotation_quaternion())
