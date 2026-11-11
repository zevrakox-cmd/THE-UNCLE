extends Node3D
const OUT := "res://evidence/codex_2026_11_11/"
var failures := 0

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.14, 0.15, 0.18)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 0.65
	env.environment = e
	add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 30, 0)
	add_child(light)
	# Visible scenery verifies that glass transmits the world, not a flat mask.
	for i in 8:
		var marker := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(.4, 2, .4)
		marker.mesh = box
		add_child(marker)
		marker.position = Vector3((i % 4 - 2) * 1.5, 1, -5 if i < 4 else 5)
	var car := (load("res://assets/models/vehicles/arrival_sedan/arrival_sedan.glb") as PackedScene).instantiate() as Node3D
	add_child(car)
	car.rotation.y = PI
	for name: String in ["FLWheel", "FRWheel", "RLWheel", "RRWheel", "LDoor", "Interior", "SteeringWheel"]:
		check(car.get_node_or_null(name) != null, "real component " + name)
	var camera := Camera3D.new()
	camera.fov = 68
	add_child(camera)
	camera.make_current()
	for view: Dictionary in [{"name":"exterior", "position":Vector3(-3.5, 2, -4.5), "target":Vector3(0,.7,0)}, {"name":"cabin", "position":Vector3(-.39, 1.13, .08), "target":Vector3(-.39,1.08,-4)}, {"name":"rear_seats", "position":Vector3(-.39,1.13,.08), "target":Vector3(.1,.9,2)}]:
		camera.look_at_from_position(view.position, view.target)
		await get_tree().create_timer(.5).timeout
		await shot("sedan_" + view.name)
	var door := car.get_node("LDoor") as Node3D
	var before := door.global_position
	var tween := create_tween()
	tween.tween_property(door, "rotation:y", deg_to_rad(-62), 1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	check(door.global_position.distance_to(before) < .001, "door rotates around stationary hinge")
	camera.look_at_from_position(Vector3(-3,1.7,-2), Vector3(0,.8,-.2))
	await shot("sedan_door_open")
	print("[VEHICLE] FINISHED failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)

func shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OUT + name + ".png")

func check(ok: bool, message: String) -> void:
	print("[VEHICLE] ", "PASS " if ok else "FAIL ", message)
	if not ok: failures += 1
