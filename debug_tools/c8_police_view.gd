extends Node3D
## Police model + retargeted Mixamo clips preview: `-- <clip> [out.png]`
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var clip := args[0] if args.size() > 0 else "guest_walk"
	var out := args[1] if args.size() > 1 else "police_view"
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.12, 0.12, 0.14)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1, 1, 1); e.ambient_light_energy = 0.8
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); add_child(sun)
	var police: Node3D = (load("res://assets/characters/police/Character_17_Police.fbx") as PackedScene).instantiate()
	add_child(police)
	var ap: AnimationPlayer = police.find_children("*", "AnimationPlayer", true, false)[0]
	var lib := ap.get_animation_library("")
	var src: Node = (load("res://assets/animations/%s.glb" % ("guest_idle" if clip == "none" else clip)) as PackedScene).instantiate()
	var sap: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
	var a: Animation = sap.get_animation(sap.get_animation_list()[0]).duplicate()
	for t in a.get_track_count():
		var p := String(a.track_get_path(t))
		a.track_set_path(t, NodePath(p.replace("Armature/Skeleton3D", "Skeleton3D")))
	var C := Basis(Vector3.RIGHT, PI * 0.5)
	for t in a.get_track_count():
		if String(a.track_get_path(t)).ends_with("mixamorig_Hips"):
			for k in a.track_get_key_count(t):
				var v = a.track_get_key_value(t, k)
				if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
					a.track_set_key_value(t, k, (C * Basis(v as Quaternion)).get_rotation_quaternion())
				elif a.track_get_type(t) == Animation.TYPE_POSITION_3D:
					a.track_set_key_value(t, k, C * (v as Vector3))
	a.loop_mode = Animation.LOOP_LINEAR
	lib.add_animation("test", a)
	if clip != "none":
		ap.play("test")
	else:
		ap.stop()
	var cam := Camera3D.new(); add_child(cam); cam.current = true
	cam.position = Vector3(0, 1.1, 3.2); cam.look_at(Vector3(0, 0.95, 0))
	await get_tree().create_timer(1.2).timeout
	var sk0: Skeleton3D = police.find_children("*", "Skeleton3D", true, false)[0]
	print("POLICE hips=", sk0.global_transform * sk0.get_bone_global_pose(sk0.find_bone("mixamorig_Hips")).origin, " head=", sk0.global_transform * sk0.get_bone_global_pose(sk0.find_bone("mixamorig_Head")).origin, " foot=", sk0.global_transform * sk0.get_bone_global_pose(sk0.find_bone("mixamorig_LeftFoot")).origin, " scale=", police.scale, sk0.scale)
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://evidence/%s.png" % out))
	get_tree().quit()
