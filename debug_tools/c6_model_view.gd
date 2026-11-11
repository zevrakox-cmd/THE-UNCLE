extends Node3D
func _ready() -> void:
	var m: Node3D = (load("res://assets/environment/abandoned/Abandoned_House.glb") as PackedScene).instantiate()
	add_child(m)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.05, 0.06, 0.1)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 0.8
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	add_child(sun)
	await get_tree().process_frame
	var aabb := AABB()
	var first := true
	var groups := {}
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var n := mi as MeshInstance3D
		if n.mesh == null: continue
		var wb: AABB = n.global_transform * n.mesh.get_aabb()
		aabb = wb if first else aabb.merge(wb)
		first = false
		var key := String(n.name).to_lower().rstrip("0123456789_.")
		groups[key] = int(groups.get(key, 0)) + 1
	print("AABB pos=", aabb.position, " size=", aabb.size, " center=", aabb.get_center())
	var keys := groups.keys()
	keys.sort()
	print("GROUPS ", ", ".join(keys.map(func(k): return "%s x%d" % [k, groups[k]])))
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	var c := aabb.get_center()
	var r := maxf(aabb.size.x, aabb.size.z)
	# top-down ortho
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = r * 1.1
	cam.global_position = c + Vector3(0, aabb.size.y + 20, 0)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	await _shot("top")
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 60
	for i in 4:
		var a := deg_to_rad(45 + i * 90)
		cam.global_position = c + Vector3(cos(a), 0.0, sin(a)) * r * 0.95 + Vector3(0, aabb.size.y * 1.1, 0)
		cam.look_at(c, Vector3.UP)
		await _shot("persp%d" % i)
	get_tree().quit()
func _shot(n: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://evidence/model_%s.png" % n))
