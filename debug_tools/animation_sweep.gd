extends Node3D
const OUT := "res://evidence/codex_2026_11_11/"
const CLIPS := ["idle","walk","run","talk","sit_down","sit","stand_up","open_door","pick_up","hit","crouch_idle","crouch_walk_forward"]
var failures: Array[String] = []
var rows: Array[Dictionary] = []

func _ready() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(.12,.13,.15)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .65
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30,30,0)
	add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 42
	add_child(camera)
	for kind: String in ["officer","player","uncle","monster"]:
		if "monster-only" in OS.get_cmdline_user_args() and kind != "monster": continue
		var actor: Node3D
		var model: Node3D
		var ap: AnimationPlayer
		var clips: Array = CLIPS.duplicate()
		if kind == "officer":
			actor = preload("res://scripts/characters/officer_actor.gd").new()
			add_child(actor)
			actor.rotation.y = PI*.5
			ap = actor.get("anim")
			model = ap.get_node(ap.root_node) as Node3D
		elif kind == "player":
			actor = (load("res://scenes/player/Player.tscn") as PackedScene).instantiate()
			add_child(actor)
			model = actor.get_node("BodyShadow").get("model")
			ap = actor.get_node("BodyShadow").get("anim")
			for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		elif kind == "uncle":
			actor = (load("res://assets/animations/guest_idle.glb") as PackedScene).instantiate()
			add_child(actor)
			actor.rotation.y = PI*.5
			model = actor
			preload("res://scripts/characters/character_appearance.gd").apply(model,"res://assets/characters/Uncle_Nadeem_baked.png")
			ap = model.find_children("*","AnimationPlayer",true,false)[0]
		else:
			actor = (load("res://scenes/enemy/Guest.tscn") as PackedScene).instantiate()
			add_child(actor)
			ap = actor.get("_anim_player")
			model = actor.get_node("Visual/Model")
			clips = ["idle","walk","chase","grab","attack","lurk"]
		for frame in 8: await get_tree().process_frame
		for node: Node in [actor]+actor.find_children("*","Node",true,false):
			if node.get_script() != null:
				node.set_process(false)
				node.set_physics_process(false)
		var sk := model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
		if kind != "monster":
			var library := ap.get_animation_library("")
			for clip: String in CLIPS:
				if library.has_animation(clip): library.remove_animation(clip)
				library.add_animation(clip,load("res://assets/animations/retargeted/%s_%s.tres" % [kind,clip]))
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		camera.make_current()
		if kind == "monster":
			for variant in 9:
				actor.set("_variant",variant)
				actor.call("_apply_variant")
				if absf(model.rotation.x) > .001 or absf(model.rotation.z) > .001:
					failures.append("monster persona %d tilts rigid model" % variant)
			actor.set("_variant",0)
			actor.call("_apply_variant")
		for clip: String in clips:
			if not ap.has_animation(clip):
				failures.append(kind+" missing "+clip)
				continue
			ap.play(clip,0)
			var animation := ap.get_animation(clip)
			var foot_min := 10.0
			var head_min := 10.0
			var tilt := 0.0
			var root_travel := 0.0
			for frame in 40:
				ap.seek(animation.length*float(frame)/40.0,true)
				ap.advance(0)
				var head := sk.global_transform*sk.get_bone_global_pose(sk.find_bone("mixamorig_Head")).origin
				var hip := sk.global_transform*sk.get_bone_global_pose(sk.find_bone("mixamorig_Hips")).origin
				var left := sk.global_transform*sk.get_bone_global_pose(sk.find_bone("mixamorig_LeftFoot")).origin
				var right := sk.global_transform*sk.get_bone_global_pose(sk.find_bone("mixamorig_RightFoot")).origin
				root_travel = maxf(root_travel,Vector2(hip.x-actor.global_position.x,hip.z-actor.global_position.z).length())
				if not head.is_finite() or not hip.is_finite(): failures.append(kind+":"+clip+" non-finite pose")
				foot_min = minf(foot_min,minf(left.y,right.y)-actor.global_position.y)
				head_min = minf(head_min,head.y-actor.global_position.y)
				tilt = maxf(tilt,rad_to_deg((head-hip).angle_to(Vector3.UP)))
				if frame in [8,20,32]:
					for side: String in ["front","side"]:
						var focus := (head+left+right)/3.0
						focus.y = (head.y+minf(left.y,right.y))*.5
						camera.look_at_from_position(focus+(Vector3(0,.1,-3.2) if side=="front" else Vector3(3.2,.1,0)),focus)
						await get_tree().process_frame
						await RenderingServer.frame_post_draw
						get_viewport().get_texture().get_image().save_png(OUT+"sweep_%s_%s_%d_%s.png" % [kind,clip,frame,side])
			if foot_min < -.12: failures.append(kind+":"+clip+" penetrates floor")
			if clip in ["idle","walk","run","talk"] and head_min < 1.25: failures.append(kind+":"+clip+" head collapses")
			if clip in ["idle","walk","talk"] and tilt > 30: failures.append(kind+":"+clip+" abnormal standing spine tilt")
			var row := {"actor":kind,"clip":clip,"lowest_ankle_m":foot_min,"lowest_head_m":head_min,"max_spine_tilt_deg":tilt,"max_hip_offset_m":root_travel}
			rows.append(row)
			print("[ANIM-SWEEP] ",JSON.stringify(row))
		actor.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	var filename := "animation_sweep_monster.json" if "monster-only" in OS.get_cmdline_user_args() else "animation_sweep.json"
	FileAccess.open(OUT+filename,FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"failures":failures},"  "))
	print("[ANIM-SWEEP] FINISHED failures=",failures)
	get_tree().quit(0 if failures.is_empty() else 1)
