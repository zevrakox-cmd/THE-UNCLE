extends Node
## Fixed-camera A/B cost experiment. Does not write player preferences.
const OUT := "res://evidence/codex_2026_11_11/"
var rows: Array[Dictionary] = []

func _ready() -> void:
	var house := (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(house)
	await get_tree().create_timer(5.0).timeout
	var player := house.find_child("Player", true, false) as CharacterBody3D
	player.set_physics_process(false)
	player.position = Vector3(7.5, 0.62, -4.2)
	var camera := player.get_node("Head/Camera3D") as Camera3D
	camera.look_at(Vector3(4, 1.6, -8.5))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp := get_viewport()
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	var lights := house.find_children("*", "Light3D", true, false)
	var original := {}
	var light_rows: Array[Dictionary] = []
	for light: Light3D in lights:
		original[light] = [light.visible, light.shadow_enabled]
		light_rows.append({"path":String(light.get_path()),"type":light.get_class(),"energy":light.light_energy,"shadows":light.shadow_enabled,"position":str(light.global_position)})
	FileAccess.open(OUT+"light_census.json",FileAccess.WRITE).store_string(JSON.stringify(light_rows,"  "))
	lights.sort_custom(func(a: Light3D,b: Light3D) -> bool: return a.global_position.distance_squared_to(camera.global_position) < b.global_position.distance_squared_to(camera.global_position))
	var scale := vp.scaling_3d_scale
	var aa := vp.msaa_3d
	var modes: Array = ["baseline", "no_shadows", "no_omni_shadows", "no_directional_shadows", "four_near_shadows", "no_post", "half_scale", "no_msaa", "baseline_warm"]
	if "filter" in OS.get_cmdline_user_args(): modes = ["baseline", "soft_low", "hard", "baseline_warm"]
	for mode: String in modes:
		var quality := RenderingServer.SHADOW_QUALITY_SOFT_LOW if mode == "soft_low" else (RenderingServer.SHADOW_QUALITY_HARD if mode == "hard" else RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
		RenderingServer.directional_soft_shadow_filter_set_quality(quality)
		RenderingServer.positional_soft_shadow_filter_set_quality(quality)
		for light: Light3D in lights:
			light.visible = original[light][0] and mode != "no_lights"
			light.shadow_enabled = original[light][1] and mode != "no_shadows"
			if mode == "no_omni_shadows" and light is OmniLight3D: light.shadow_enabled = false
			if mode == "no_directional_shadows" and light is DirectionalLight3D: light.shadow_enabled = false
			if mode == "four_near_shadows" and not light is DirectionalLight3D and lights.find(light) >= 4: light.shadow_enabled = false
		vp.scaling_3d_scale = scale * (0.5 if mode == "half_scale" else 1.0)
		vp.msaa_3d = Viewport.MSAA_DISABLED if mode == "no_msaa" else aa
		for post: Node in house.find_children("*", "CanvasLayer", true, false):
			if post.has_method("set_dread_level"): post.visible = mode != "no_post" and bool(post.get("enabled"))
		for frame in 90: await get_tree().process_frame
		var sum := {"frame_ms": 0.0, "process_ms": 0.0, "physics_ms": 0.0, "render_cpu_ms": 0.0, "render_gpu_ms": 0.0, "setup_ms": 0.0, "draws": 0.0}
		var started := Time.get_ticks_usec()
		for frame in 50:
			await get_tree().process_frame
			sum.frame_ms += get_process_delta_time() * 1000
			sum.process_ms += Performance.get_monitor(Performance.TIME_PROCESS) * 1000
			sum.physics_ms += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000
			sum.render_cpu_ms += RenderingServer.viewport_get_measured_render_time_cpu(vp.get_viewport_rid())
			sum.render_gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
			sum.setup_ms += RenderingServer.get_frame_setup_time_cpu()
			sum.draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		for key: String in sum: sum[key] /= 50.0
		sum["wall_frame_ms"] = float(Time.get_ticks_usec() - started) / 50000.0
		sum["mode"] = mode
		rows.append(sum)
		print("[PROFILE] ", JSON.stringify(sum))
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(OUT+"lighting_"+mode+".png")
	FileAccess.open(OUT + "render_profile.json", FileAccess.WRITE).store_string(JSON.stringify(rows, "  "))
	house.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()
