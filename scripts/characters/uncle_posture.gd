extends SkeletonModifier3D
## Restore an adult shoulder span after retargeting. Keep the original mesh,
## skin weights, UVs and animated collarbone rotations; never reset to bind pose.
var _left_arm: int = -1
var _right_arm: int = -1

static func install(skeleton: Skeleton3D) -> void:
	if skeleton == null or skeleton.has_node("UnclePosture"):
		return
	var correction: SkeletonModifier3D = (load("res://scripts/characters/uncle_posture.gd") as GDScript).new()
	correction.name = "UnclePosture"
	skeleton.add_child(correction)
	skeleton.move_child(correction, 0)

func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return
	if _left_arm < 0:
		_left_arm = skeleton.find_bone("mixamorig_LeftArm")
		_right_arm = skeleton.find_bone("mixamorig_RightArm")
	if _left_arm < 0 or _right_arm < 0:
		return
	var left_point: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(_left_arm).origin)
	var right_point: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(_right_arm).origin)
	var shoulder_line: Vector3 = right_point - left_point
	if shoulder_line.length_squared() < 0.0001:
		return
	# Retargeted span measured 0.33m; extend clavicles by 18%, about 3cm/side.
	# Modifier poses are restored by Skeleton3D each frame, so this cannot drift.
	var extension: Vector3 = shoulder_line * 0.09
	for bone_index: int in [_left_arm, _right_arm]:
		var bone_parent: int = skeleton.get_bone_parent(bone_index)
		var parent_transform: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(bone_parent)
		var offset: Vector3 = extension * (-1.0 if bone_index == _left_arm else 1.0)
		skeleton.set_bone_pose_position(bone_index, skeleton.get_bone_pose_position(bone_index) + parent_transform.basis.inverse() * offset)
