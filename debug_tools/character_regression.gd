extends Node3D
const OUT := "res://evidence/codex_2026_11_11/"
var failures: Array[String] = []

func check(ok: bool, what: String) -> void:
	print("[CHAR] ", "PASS " if ok else "FAIL ", what)
	if not ok:
		failures.append(what)

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.08, 0.08, 0.09)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 0.75
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 40, 0)
	add_child(sun)
	var officer: Node3D = (load("res://scripts/characters/officer_actor.gd") as GDScript).new()
	add_child(officer)
	officer.rotation.y = PI * 0.5
	if "psx" in OS.get_cmdline_user_args():
		var animation_player: AnimationPlayer = officer.get("anim")
		var library := animation_player.get_animation_library("")
		for clip in ["idle", "walk", "talk", "sit_down", "sit", "stand_up"]:
			if library.has_animation(clip):
				library.remove_animation(clip)
			library.add_animation(clip, load("res://assets/animations/retargeted/officer_%s.tres" % clip))
		officer.set("current_clip", "")
		officer.call("play", "idle", 0.0)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 32
	for frame in 12:
		await get_tree().process_frame
	var sk: Skeleton3D = officer.get("skeleton")
	var face: Node = officer.get("face")
	check(int(face.get("jaw_vertex_count")) > 3, "Officer morphs existing lower-face vertices")
	check(face.find_children("*", "MeshInstance3D", true, false).size() == 2, "Only eyelids are added; no mouth geometry")
	var hp := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_Head")).origin
	cam.look_at_from_position(hp + Vector3(0, 0.07, -0.8), hp + Vector3(0, 0.07, 0))
	for amount in [0.0, 1.0]:
		face.set("debug_open", amount)
		await get_tree().create_timer(0.4).timeout
		await shot("jaw_%d" % int(amount))
	face.set("debug_open", -1.0)
	# Real recording playback must drive the existing chin even with Voice muted.
	var voice := AudioStreamPlayer.new()
	voice.bus = "Voice"
	add_child(voice)
	var voice_bus := AudioServer.get_bus_index("Voice")
	var previous_db := AudioServer.get_bus_volume_db(voice_bus)
	AudioServer.set_bus_volume_db(voice_bus, -80)
	for language: String in ["en", "ur"]:
		var path := "res://assets/audio/voice_final/%s/police_farhan_greet.ogg" % language
		voice.stream = load(path) as AudioStream
		check(voice.stream != null, language+" real dialogue exists")
		if voice.stream == null: continue
		officer.call("set_speaking", true)
		face.call("begin_speech", voice, path)
		check(not (face.get("_speech_envelope") as Array).is_empty(), language+" has per-recording speech envelope")
		voice.play()
		var opened := 0.0
		var elapsed := 0.0
		while voice.playing and elapsed < 20:
			await get_tree().process_frame
			elapsed += get_process_delta_time()
			opened = maxf(opened,float(face.get("_open")))
		check(opened > .15, language+" jaw moves during muted playback")
		officer.call("set_speaking", false)
		await get_tree().create_timer(.7).timeout
		check(float(face.get("_open")) < .02, language+" jaw closes after speech")
	AudioServer.set_bus_volume_db(voice_bus, previous_db)
	voice.queue_free()
	var ap: AnimationPlayer = officer.get("anim")
	for clip in ["idle", "walk"]:
		officer.call("play", clip, 0.0)
		var max_tilt := 0.0
		var min_height := 10.0
		for frame in 60:
			await get_tree().process_frame
			var left := sk.get_bone_global_pose(sk.find_bone("mixamorig_LeftArm")).origin
			var right := sk.get_bone_global_pose(sk.find_bone("mixamorig_RightArm")).origin
			max_tilt = maxf(max_tilt, absf(left.y - right.y))
			var head_y := sk.get_bone_global_pose(sk.find_bone("mixamorig_Head")).origin.y
			min_height = minf(min_height, head_y)
		print("[CHAR] clip=", clip, " shoulder height difference=", max_tilt, " headY=", min_height)
		check(max_tilt < 0.16, clip + " shoulders stay level")
		check(min_height > 1.3, clip + " head stays upright")
		cam.look_at_from_position(Vector3(0, 1.0, -3.2), Vector3(0, 0.9, 0))
		await shot("officer_" + clip)
	var player := (load("res://scenes/player/Player.tscn") as PackedScene).instantiate() as CharacterBody3D
	add_child(player)
	player.position.x = 2.0
	player.set_physics_process(false)
	for frame in 12:
		await get_tree().process_frame
	var body := player.get_node("BodyShadow")
	check(body.get("skeleton") is Skeleton3D, "Player shadow uses supplied skinned humanoid")
	var bm: Node3D = body.get("model")
	for mi in bm.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	cam.make_current()
	cam.look_at_from_position(Vector3(2, 1.0, -3), Vector3(2, 0.95, 0))
	await shot("aarav_standing")
	player.set("is_crouching", true)
	await get_tree().create_timer(1.0).timeout
	await shot("aarav_crouching")
	FileAccess.open(OUT + "character_result.json", FileAccess.WRITE).store_string(JSON.stringify({"failures": failures}, "  "))
	print("[CHAR] FINISHED failures=", failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)

func shot(stem: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + stem + ".png"))
