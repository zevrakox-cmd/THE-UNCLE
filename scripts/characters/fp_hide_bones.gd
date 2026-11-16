extends SkeletonModifier3D
## First-person body: shrinks the head (and the arms - the view-model arms are separate) to nothing on the visible
## copy of Noor's body, so looking down shows the chest, legs and feet without the inside of the head or a second pair
## of arms. The shadow copy keeps the whole body.
var bones: PackedStringArray = ["mixamorig_Head", "mixamorig_LeftShoulder", "mixamorig_RightShoulder"]
var _ids: Array[int] = []

func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return
	if _ids.is_empty():
		for b in bones:
			var i := skeleton.find_bone(b)
			if i >= 0:
				_ids.append(i)
	for i in _ids:
		skeleton.set_bone_pose_scale(i, Vector3.ONE * 0.001)
