extends Node3D
const OUT := "res://evidence/codex_2026_11_11/"
func _ready() -> void:
	var env := WorldEnvironment.new()
	var background := Environment.new()
	background.background_mode = Environment.BG_COLOR
	background.background_color = Color(0.17, 0.18, 0.2)
	background.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	background.ambient_light_color = Color.WHITE
	background.ambient_light_energy = 0.8
	env.environment = background
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	add_child(sun)
	var player := (load("res://scenes/player/Player.tscn") as PackedScene).instantiate() as CharacterBody3D
	player.set("flashlight_on", true)
	add_child(player)
	player.set_physics_process(false)
	await get_tree().create_timer(2.5).timeout
	await shot("hands_flashlight")
	var anim := player.get("_arms_anim") as AnimationPlayer
	for clip in ["rest", "relax", "guard_idle", "grab_R"]:
		player.call("_play_arms_clip", clip, 0.2)
		await get_tree().create_timer(1.2).timeout
		await shot("hands_" + clip)
	var arms := player.get("arms") as Node3D
	arms.visible = false
	var lamp := player.get("flashlight_model") as Node3D
	lamp.visible = false
	var fresh := (load("res://assets/player/hands_v2/Fp hands.fbx") as PackedScene).instantiate() as Node3D
	var cam := player.get("camera") as Camera3D
	cam.add_child(fresh)
	fresh.position = Vector3(0.0, -0.25, -0.4)
	fresh.rotation.y = PI
	var ap := fresh.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for clip in ap.get_animation_list():
		print("[VIEWMODEL] supplied hand clip ", clip, " length=", ap.get_animation(clip).length)
		if String(clip).to_lower().contains("idle"):
			ap.play(clip)
			await get_tree().create_timer(1.0).timeout
			await shot("hands_v2_" + String(clip).validate_filename())
	print("[VIEWMODEL] FINISHED")
	get_tree().quit()

func shot(stem: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + stem + ".png"))
