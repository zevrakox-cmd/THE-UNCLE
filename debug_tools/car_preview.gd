extends Node3D
## Wagon preview: body + 4 wheels from the supplied-by-download GGBot pack. `-- x y z` optional wheel offsets
func _ready() -> void:
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.1, 0.1, 0.12)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1, 1, 1); e.ambient_light_energy = 0.8
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); add_child(sun)
	var tex := load("res://assets/models/vehicles/ggbot_wagon/car_red.png") as Texture2D
	var m := StandardMaterial3D.new(); m.albedo_texture = tex; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var body := MeshInstance3D.new(); body.mesh = load("res://assets/models/vehicles/ggbot_wagon/wagon.obj"); body.material_override = m; add_child(body)
	print("BODY aabb ", body.get_aabb())
	var cam := Camera3D.new(); add_child(cam); cam.current = true
	var c := body.get_aabb().get_center()
	var shots := [["side", Vector3(9, 1.5, 0)], ["front34", Vector3(6, 3, 6)], ["rear34", Vector3(-6, 3, -6)], ["top", Vector3(0.1, 11, 0.1)]]
	for sh in shots:
		cam.position = c + sh[1]
		cam.look_at(c)
		await get_tree().create_timer(0.5).timeout
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://evidence/codex_2026_11_11/wagon_%s.png" % sh[0]))
	get_tree().quit()
