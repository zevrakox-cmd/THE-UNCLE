extends Node3D
## Car model inspection: `-- <exterior_glb> <interior_glb|none>`
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.1, 0.1, 0.12)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1, 1, 1); e.ambient_light_energy = 0.8
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); add_child(sun)
	var ext: Node3D = (load(args[0]) as PackedScene).instantiate(); add_child(ext)
	var box := AABB()
	var first := true
	for mi in ext.find_children("*", "MeshInstance3D", true, false):
		var ab: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		box = ab if first else box.merge(ab); first = false
	print("EXT aabb pos=", box.position, " size=", box.size)
	if args.size() > 1 and args[1] != "none":
		var inn: Node3D = (load(args[1]) as PackedScene).instantiate(); add_child(inn)
		var b2 := AABB(); var f2 := true
		for mi in inn.find_children("*", "MeshInstance3D", true, false):
			var ab2: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			b2 = ab2 if f2 else b2.merge(ab2); f2 = false
		print("INT aabb pos=", b2.position, " size=", b2.size)
	var c := box.get_center()
	var cam := Camera3D.new(); add_child(cam); cam.current = true
	var shots := [["side", c + Vector3(0, 0.6, box.size.z * 0.5 + 6.0)], ["front34", c + Vector3(4.5, 1.8, 4.5)], ["rear34", c + Vector3(-4.5, 1.8, -4.5)]]
	var i := 0
	for sh in shots:
		cam.position = sh[1]
		cam.look_at(c)
		await get_tree().create_timer(0.5).timeout
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://evidence/codex_2026_11_11/car_%s.png" % sh[0]))
	# inside: driver's eye, looking forward
	var dm := box.size
	cam.position = c + Vector3(0.0, 0.3, 0.0)
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()
