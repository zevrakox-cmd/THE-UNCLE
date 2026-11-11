extends Node3D
func _ready() -> void:
	var G := preload("res://scripts/fx/gore_fx.gd")
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.1, 0.1, 0.12)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(1, 1, 1); e.ambient_light_energy = 0.7
	env.environment = e; add_child(env)
	var floor_mesh := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(12, 12); floor_mesh.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.32, 0.27, 0.22); floor_mesh.material_override = fm; add_child(floor_mesh)
	var wall := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(12, 4, 0.2); wall.mesh = bm
	var wm := StandardMaterial3D.new(); wm.albedo_color = Color(0.45, 0.42, 0.38); wall.material_override = wm; add_child(wall); wall.position = Vector3(0, 2, -3)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); add_child(sun)
	G.drag_trail(self, Vector3(-4, 0, 2), Vector3(2, 0, 0), 0.0)
	G.floor_splat(self, Vector3(3, 0, 1), 1.6, 3)
	G.floor_splat(self, Vector3(-1, 0, -1.5), 1.2, 6)
	G.wall_splat(self, Vector3(-2, 1.4, -2.89), Vector3(0, 0, 1), 1.3, 2)
	G.handprint(self, Vector3(1.2, 1.3, -2.89), Vector3(0, 0, 1))
	G.wall_splat(self, Vector3(3.5, 2.0, -2.89), Vector3(0, 0, 1), 1.0, 9)
	var cam := Camera3D.new(); add_child(cam); cam.current = true
	cam.position = Vector3(0, 2.4, 5.0); cam.look_at(Vector3(0, 0.6, -1.0))
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://evidence/blood_view.png"))
	get_tree().quit()
