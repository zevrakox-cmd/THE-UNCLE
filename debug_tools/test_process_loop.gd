extends SceneTree

var frame_count := 0
var skeleton: Skeleton3D = null
var anim_player: AnimationPlayer = null
var head_bone := -1

func _init() -> void:
	var uncle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = uncle_scene.instantiate()
	root.add_child(uncle)

	for s in uncle.find_children("*", "Skeleton3D", true, false):
		skeleton = s
		break

	for ap in uncle.find_children("*", "AnimationPlayer", true, false):
		anim_player = ap
		break

	var fbx_scene: PackedScene = load("res://assets/raw_animations/Breathing_Idle.fbx")
	var fbx_inst: Node = fbx_scene.instantiate()
	var fbx_anim: Animation = null
	for ap in fbx_inst.find_children("*", "AnimationPlayer", true, false):
		if ap.has_animation("mixamo_com"):
			fbx_anim = ap.get_animation("mixamo_com").duplicate()
			break
	fbx_inst.free()

	var skel_path := str(anim_player.get_node(anim_player.root_node).get_path_to(skeleton))
	for i in range(fbx_anim.get_track_count()):
		var track_path := str(fbx_anim.track_get_path(i))
		var colon_idx := track_path.find(":")
		if colon_idx != -1:
			var subpath := track_path.substr(colon_idx)
			fbx_anim.track_set_path(i, NodePath(skel_path + subpath))

	var lib: AnimationLibrary = anim_player.get_animation_library("")
	lib.add_animation("breathing_idle", fbx_anim)
	anim_player.play("breathing_idle")

	head_bone = skeleton.find_bone("mixamorig_Head")

	# Connect process frame
	process_frame.connect(_on_frame)

func _on_frame() -> void:
	frame_count += 1
	var turn := Quaternion(Vector3.UP, deg_to_rad(-45.0))
	var rest := skeleton.get_bone_rest(head_bone).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(head_bone, rest * turn)
	if frame_count == 10:
		print("Frame 10 head rot: ", skeleton.get_bone_pose_rotation(head_bone))
		quit()
