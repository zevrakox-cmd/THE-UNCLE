@tool
extends SceneTree

func _init() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = scene.instantiate()
	uncle.position = Vector3(0.55, 0.0, 0.1)
	uncle.rotation_degrees = Vector3(0.0, -92.0, 0.0)
	vp.add_child(uncle)

	var sk: Skeleton3D = uncle.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = uncle.find_children("*", "AnimationPlayer", true, false)[0]

	# Load Breathing_Idle.fbx
	var fbx_scene: PackedScene = load("res://assets/raw_animations/Breathing_Idle.fbx")
	var fbx_inst: Node = fbx_scene.instantiate()
	var fbx_ap: AnimationPlayer = fbx_inst.find_children("*", "AnimationPlayer", true, false)[0]
	var raw_anim: Animation = fbx_ap.get_animation("mixamo_com").duplicate()
	raw_anim.loop_mode = Animation.LOOP_LINEAR

	# Retarget tracks to uncle's Skeleton3D
	var root_node := ap.get_node(ap.root_node)
	var skel_path := str(root_node.get_path_to(sk))
	for i in range(raw_anim.get_track_count()):
		var track_path := str(raw_anim.track_get_path(i))
		var colon_idx := track_path.find(":")
		if colon_idx != -1:
			var subpath := track_path.substr(colon_idx)
			raw_anim.track_set_path(i, NodePath(skel_path + subpath))
		# Disable position tracks so hips stay grounded
		if raw_anim.track_get_type(i) == Animation.TYPE_POSITION_3D:
			raw_anim.track_set_enabled(i, false)

	fbx_inst.free()

	# Add to uncle's AnimationPlayer
	var anim_lib := ap.get_animation_library("")
	if anim_lib == null:
		anim_lib = AnimationLibrary.new()
		ap.add_animation_library("", anim_lib)
	anim_lib.add_animation("breathing_idle", raw_anim)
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

	for i in range(20):
		await process_frame

	var img := vp.get_texture().get_image()
	img.save_png("res://evidence/baseline/test_breathing_idle_rendered.png")
	print("Saved test_breathing_idle_rendered.png!")
	quit(0)
