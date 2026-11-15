extends RefCounted
## Keep palms down, fingers toward the plate, after the seated arm pose.
static func hands(skeleton: Skeleton3D, actor: Node3D) -> void:
	for side: String in ["Left", "Right"]:
		var wrist: int = skeleton.find_bone("mixamorig_" + side + "Hand")
		var index: int = skeleton.find_bone("mixamorig_" + side + "HandIndex1")
		if wrist < 0 or index < 0:
			continue
		# This supplied PSX mesh has one mitten/index chain, not five separate
		# fingers. Use its real joints rather than assuming a full Mixamo hand.
		for joint: int in range(1, 5):
			var finger_index: int = skeleton.find_bone("mixamorig_" + side + "HandIndex" + str(joint))
			if finger_index >= 0:
				skeleton.set_bone_pose_rotation(finger_index, skeleton.get_bone_rest(finger_index).basis.get_rotation_quaternion())
		var actor_to_skeleton: Basis = skeleton.global_basis.orthonormalized().inverse() * actor.global_basis.orthonormalized()
		var along: Vector3 = (skeleton.get_bone_global_pose(index).origin - skeleton.get_bone_global_pose(wrist).origin).normalized()
		var palm_side: Vector3 = actor_to_skeleton * (Vector3.FORWARD if side == "Right" else Vector3.BACK)
		var normal: Vector3 = (palm_side - along * palm_side.dot(along)).normalized()
		if normal.length_squared() < 0.9:
			continue
		var current_frame: Basis = Basis(along, normal.cross(along).normalized(), normal)
		var forward: Vector3 = actor_to_skeleton * Vector3.RIGHT
		var up: Vector3 = actor_to_skeleton * Vector3.UP
		var desired_frame: Basis = Basis(forward, up.cross(forward).normalized(), up)
		var desired_wrist: Basis = desired_frame * current_frame.inverse() * skeleton.get_bone_global_pose(wrist).basis.orthonormalized()
		var bone_parent: int = skeleton.get_bone_parent(wrist)
		var parent_frame: Basis = skeleton.get_bone_global_pose(bone_parent).basis.orthonormalized()
		skeleton.set_bone_pose_rotation(wrist, (parent_frame.inverse() * desired_wrist).get_rotation_quaternion())
