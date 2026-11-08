@tool
extends SceneTree

func _init() -> void:
	var root_node = Node3D.new()
	root.add_child(root_node)
	
	var cam = Camera3D.new()
	root_node.add_child(cam)
	
	var arms_scene = load("res://assets/player/arms/arms_rig.glb") as PackedScene
	var arms = arms_scene.instantiate()
	cam.add_child(arms)
	
	var skel: Skeleton3D = arms.find_child("Skeleton3D", true, false)
	var ap: AnimationPlayer = arms.find_child("AnimationPlayer", true, false)
	ap.play("grab_R")
	ap.seek(0.5, true)
	
	var r_hand = skel.find_bone("hand.R")
	var r_sh = skel.find_bone("shoulder.R")
	
	await process_frame
	await process_frame
	
	arms.scale = Vector3(0.75, 0.75, 0.75)
	arms.position = Vector3(0, -1.3, -0.2)
	arms.rotation_degrees = Vector3(0, 0, 0)
	await process_frame
	var r_hand_cam = cam.to_local(skel.global_transform * skel.get_bone_global_pose(r_hand).origin)
	var r_sh_cam = cam.to_local(skel.global_transform * skel.get_bone_global_pose(r_sh).origin)
	print("--- TEST ROTATION (0, 0, 0) ---")
	print("Shoulder.R in cam space: ", r_sh_cam)
	print("Hand.R in cam space:     ", r_hand_cam)
	print("Vector from shoulder to hand: ", (r_hand_cam - r_sh_cam))
	
	arms.position = Vector3(0.02, -1.3, -0.12)
	arms.rotation_degrees = Vector3(15, 180, 0)
	await process_frame
	r_hand_cam = cam.to_local(skel.global_transform * skel.get_bone_global_pose(r_hand).origin)
	r_sh_cam = cam.to_local(skel.global_transform * skel.get_bone_global_pose(r_sh).origin)
	print("\n--- TEST ROTATION (15, 180, 0) ---")
	print("Shoulder.R in cam space: ", r_sh_cam)
	print("Hand.R in cam space:     ", r_hand_cam)
	print("Vector from shoulder to hand: ", (r_hand_cam - r_sh_cam))
	
	quit(0)
