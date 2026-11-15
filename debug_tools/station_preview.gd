extends Node3D
## Dev only: the petrol-station pack - node list (big pieces) and overview renders. evidence/shots/gs_*.png
func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.2, 0.22, 0.25)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.7, 0.7)
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	var total := AABB()
	var first := true
	for f in ["Gas_station", "Gas_station_Props"]:
		var r := (load("res://assets/environment/gas_station/Models/%s.fbx" % f) as PackedScene).instantiate() as Node3D
		add_child(r)
		await get_tree().process_frame
		for n in r.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var bb := mi.global_transform * mi.mesh.get_aabb()
			var m := mi.get_active_material(0) as StandardMaterial3D
			var notex := m != null and m.albedo_texture == null
			if bb.size.length() > 1.0 and notex and absf(bb.get_center().x - 3) < 18 and absf(bb.get_center().z + 5) < 28:
				print("[GSN] %s/%s c=%s size=%s col=%s mat=%s" % [f, mi.name, str(bb.get_center().snapped(Vector3.ONE * 0.1)), str(bb.size.snapped(Vector3.ONE * 0.1)), str(m.albedo_color), m.resource_name])
			total = bb if first else total.merge(bb)
			first = false
	print("[GS] total ", total)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	var c := total.get_center()
	var rr := total.size.length()
	get_tree().quit()
	for v in []:
		var d: Vector3 = (v[0] as Vector3).normalized()
		cam.global_position = c + d * rr * 0.6
		cam.look_at(c, Vector3.UP if absf(d.y) < 0.95 else Vector3.FORWARD)
		for i in 3:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://evidence/shots/gs_%s.png" % v[1]))
	get_tree().quit()
