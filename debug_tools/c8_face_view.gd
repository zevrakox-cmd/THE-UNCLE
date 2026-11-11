extends Node3D
## Close-up of the officer's face with the FaceRig: `-- <mouth_x> <mouth_y> [expr] [open]`  (calibration)
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.12, 0.12, 0.14)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1, 1, 1); e.ambient_light_energy = 0.9
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-30, 40, 0); add_child(sun)
	var o: Node3D = (load("res://scripts/characters/officer_actor.gd") as GDScript).new()
	add_child(o)
	o.rotation_degrees.y = 90   # face -Z
	await get_tree().create_timer(0.3).timeout
	var f: Node = o.get("face")
	if args.size() > 1:
		f.set("mouth_offset", Vector3(float(args[0]), float(args[1]), 0.0))
	if args.size() > 2:
		f.set("expression", args[2])
	var dbg := StandardMaterial3D.new(); dbg.albedo_color = Color(1, 0, 1); dbg.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; dbg.cull_mode = BaseMaterial3D.CULL_DISABLED
	if "--dbg" in OS.get_cmdline_user_args(): (f.get("_mouth") as MeshInstance3D).material_override = dbg
	var cam := Camera3D.new(); add_child(cam); cam.current = true; cam.fov = 28
	var sk: Skeleton3D = o.get("skeleton")
	var hp: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_Head")).origin
	cam.position = hp + Vector3(0.0, 0.1, -0.9)
	cam.look_at(hp + Vector3(0, 0.08, 0))
	cam.rotation.y = PI if cam.rotation.y == 0 else cam.rotation.y
	cam.look_at_from_position(hp + Vector3(0.0, 0.09, -0.9), hp + Vector3(0, 0.08, 0))
	if "--body" in args:
		cam.fov = 40
		cam.look_at_from_position(Vector3(0, 1.0, -3.4), Vector3(0, 0.95, 0))
		(o.get("acting") as Node).set("speaking", true)
		var skq: Skeleton3D = o.get("skeleton")
		var rai := skq.find_bone("mixamorig_RightArm")
		for q in 5:
			await get_tree().create_timer(0.4).timeout
			print("ROT ", q, " ", skq.get_bone_pose_rotation(rai), " rest ", skq.get_bone_rest(rai).basis.get_rotation_quaternion())
		var skk: Skeleton3D = o.get("skeleton")
		for bn in ["RightArm", "RightForeArm", "RightHand", "LeftArm", "LeftHand", "Hips"]:
			var bi := skk.find_bone("mixamorig_" + bn)
			print("BONE ", bn, " ", skk.global_transform * skk.get_bone_global_pose(bi).origin)
		print("ANIM ", (o.get("anim") as AnimationPlayer).current_animation, " playing=", (o.get("anim") as AnimationPlayer).is_playing(), " acting.anim=", (o.get("acting") as Node).get("anim"))
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://evidence/body_view.png"))
		get_tree().quit()
		return
	await get_tree().create_timer(1.0).timeout
	print("FACE ready=", f.get("_ready_pose"), " mouth=", (f.get("_mouth") as Node3D).global_position, " head=", hp, " vis=", (f.get("_mouth") as Node3D).is_visible_in_tree(), " frames=", f.get("_frames"), " skin=", f.get("_skin"))
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://evidence/face_closed.png"))
	if args.size() > 3:
		f.set("debug_open", float(args[3]))
	await get_tree().create_timer(0.4).timeout
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://evidence/face_open.png"))
	get_tree().quit()
