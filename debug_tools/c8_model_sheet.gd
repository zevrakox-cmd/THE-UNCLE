extends Node3D
## Contact sheet of rigged male characters from TheUncle_Assets: `-- 02,03,04 ...` (ids from Character_<id>.fbx in Models/Rig/Male)
func _ready() -> void:
	var ids := OS.get_cmdline_user_args()
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.15, 0.15, 0.17)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1, 1, 1); e.ambient_light_energy = 0.9
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, -25, 0); add_child(sun)
	var i := 0
	for id in ids:
		var path := "res://assets/characters/candidates/Character_%s.fbx" % id
		if not ResourceLoader.exists(path):
			continue
		var m: Node3D = (load(path) as PackedScene).instantiate()
		add_child(m)
		m.position = Vector3(i * 1.1, 0, 0)
		m.rotation_degrees.y = 90   # face the camera (rig faces +X)
		i += 1
	var cam := Camera3D.new(); add_child(cam); cam.current = true
	var cx := (i - 1) * 0.55
	cam.position = Vector3(cx, 1.0, 1.0 + i * 0.75); cam.look_at(Vector3(cx, 0.9, 0))
	await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://evidence/model_sheet.png"))
	get_tree().quit()
