extends Node3D
## Dev only: the retro car's node tree + preview renders (exterior 3/4, driver's seat). evidence/shots/car_*.png

const OUT := "res://evidence/shots/"


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.25, 0.27, 0.3)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.6, 0.65)
	e.ambient_light_energy = 0.35
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	add_child(sun)
	var car: Node3D = (load("res://scenes/vehicles/wagon_model.tscn") as PackedScene).instantiate() as Node3D
	var raw := (load("res://assets/models/vehicles/retro_car/retro_car.fbx") as PackedScene).instantiate() as Node3D
	if car != null:
		add_child(car)
		raw.free()
	else:
		add_child(raw)
		car = raw
	await get_tree().process_frame
	car.call("set_speed_kmh", 72.0)
	var sw := car.get_node_or_null("SteeringWheel") as Node3D
	if sw != null:
		sw.rotation.z = 0.0
	var dr := car.get_node_or_null("LDoor") as Node3D
	if dr != null and car.has_meta("door_open_sign"):
		dr.rotation_degrees.y = 55.0 * float(car.get_meta("door_open_sign"))
	for nn in ["FLWheel", "FRWheel", "RLWheel", "RRWheel", "SteeringWheel", "LDoor", "DriverEye", "Speedometer"]:
		var x := car.get_node_or_null(nn) as Node3D
		if x != null:
			print("[CARP] %s local=%s" % [nn, str(x.position.snapped(Vector3.ONE * 0.01))])
	var total := AABB()
	var first := true
	for n in car.find_children("*", "Node3D", true, false):
		var d := 0
		var p := n.get_parent()
		while p != null and p != car:
			d += 1
			p = p.get_parent()
		var line := "  ".repeat(d) + "%s [%s] pos=%s rot=%s" % [n.name, n.get_class(), str((n as Node3D).global_position.snapped(Vector3.ONE * 0.01)), str((n as Node3D).global_rotation_degrees.snapped(Vector3.ONE))]
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var mi := n as MeshInstance3D
			var bb := mi.global_transform * mi.mesh.get_aabb()
			line += " aabb=%s size=%s surf=%d" % [str(bb.position.snapped(Vector3.ONE * 0.01)), str(bb.size.snapped(Vector3.ONE * 0.01)), mi.mesh.get_surface_count()]
			total = bb if first else total.merge(bb)
			first = false
		print("[CAR] " + line)
	print("[CAR] total aabb=%s size=%s" % [str(total.position), str(total.size)])
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 60
	var c := total.get_center()
	var r := total.size.length()
	for v in [[Vector3(1, 0.5, 1), "ext_a"], [Vector3(-1, 0.4, -1), "ext_b"], [Vector3(0, 1.4, 0.05), "top"]]:
		var dir: Vector3 = (v[0] as Vector3).normalized()
		cam.global_position = c + dir * r * 0.9
		cam.look_at(c, Vector3.UP if absf(dir.y) < 0.95 else Vector3.FORWARD)
		await _save(String(v[1]))
	var eye := car.get_node_or_null("DriverEye") as Node3D
	cam.fov = 70
	for look in [[Vector3(0, -0.05, 1), "seat_fwd"], [Vector3(0, -0.5, 1), "seat_dash"], [Vector3(1, -0.1, 0.3), "seat_side"], [Vector3(0, 0, -1), "seat_back"]]:
		cam.global_position = eye.global_position if eye != null else c
		var lv: Vector3 = look[0]
		var fwd: Vector3 = car.global_basis * lv
		cam.look_at(cam.global_position + fwd, Vector3.UP)
		await _save(String(look[1]))
	get_tree().quit()


func _save(name: String) -> void:
	for i in 3:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT + "car_" + name + ".png"))
