@tool
extends SceneTree

func _init() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	# Instantiate Uncle_Ravi.fbx
	var uncle_scene: PackedScene = load("res://assets/characters/Uncle_Ravi.fbx")
	var uncle: Node3D = uncle_scene.instantiate()
	uncle.position = Vector3(0.55, 0.0, 0.1)
	uncle.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	vp.add_child(uncle)

	var sk: Skeleton3D = uncle.find_children("*", "Skeleton3D", true, false)[0]
	var ap := AnimationPlayer.new()
	uncle.add_child(ap)

	# Load Breathing_Idle.fbx
	var fbx_scene: PackedScene = load("res://assets/raw_animations/Breathing_Idle.fbx")
	var fbx_inst: Node = fbx_scene.instantiate()
	var fbx_ap: AnimationPlayer = fbx_inst.find_children("*", "AnimationPlayer", true, false)[0]
	var anim: Animation = fbx_ap.get_animation("mixamo_com").duplicate()
	anim.loop_mode = Animation.LOOP_LINEAR

	# Retarget tracks to uncle's Skeleton3D
	var root_node := ap.get_node(ap.root_node)
	var skel_path := str(root_node.get_path_to(sk))
	for i in range(anim.get_track_count()):
		var track_path := str(anim.track_get_path(i))
		var colon_idx := track_path.find(":")
		if colon_idx != -1:
			var subpath := track_path.substr(colon_idx)
			anim.track_set_path(i, NodePath(skel_path + subpath))

	fbx_inst.free()

	var anim_lib := AnimationLibrary.new()
	anim_lib.add_animation("breathing_idle", anim)
	ap.add_animation_library("", anim_lib)
	ap.play("breathing_idle")

	# Camera
	var cam := Camera3D.new()
	cam.fov = 43.0
	cam.position = Vector3(0.0, 1.15, 2.65)
	cam.current = true
	vp.add_child(cam)

	var light := DirectionalLight3D.new()
	light.position = Vector3(1, 2, 2)
	vp.add_child(light)

	for i in range(15):
		await process_frame

	var img := vp.get_texture().get_image()
	img.save_png("res://evidence/baseline/test_fbx_match.png")
	print("Saved test_fbx_match.png!")
	quit(0)
