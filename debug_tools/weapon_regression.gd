extends Node3D
const OUT := "res://evidence/codex_2026_11_11/"
var failures := 0

class StaggerTarget extends StaticBody3D:
	var hits := 0
	func stagger(_seconds: float, _from: Vector3) -> void: hits += 1

func _ready() -> void:
	A11y.reduce_gore = true
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(.18,.19,.21)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .8
	world.environment = env
	add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30,20,0)
	light.shadow_enabled = true
	add_child(light)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(10,10)
	ground.mesh = plane
	ground.position.y = -.015
	add_child(ground)
	var player := (load("res://scenes/player/Player.tscn") as PackedScene).instantiate() as CharacterBody3D
	add_child(player)
	player.set_physics_process(false)
	player.call("equip_flashlight",true)
	await get_tree().create_timer(.8).timeout
	var gun: Node = (load("res://scripts/player/gun_system.gd") as GDScript).new()
	add_child(gun)
	gun.call("setup",player)
	gun.call("_set_raised",true)
	await get_tree().create_timer(.12).timeout
	await shot("weapon_raise_mid")
	await get_tree().create_timer(.8).timeout
	check((player.get("arms") as Node3D).visible,"real arms remain visible while gun raised")
	check(not (player.get("flashlight_model") as Node3D).visible,"flashlight is stowed during two-hand grip")
	var grip := player.get("_weapon_grip") as Node
	var errors: Dictionary = grip.get("errors")
	print("[WEAPON] wrist errors in skeleton metres=",errors)
	check(errors.size() == 2,"both supplied arm chains are solved")
	for error: float in errors.values(): check(error < .06,"wrist reaches its real gun anchor")
	var body := player.get_node("BodyShadow")
	var shadow_grip := body.get("_posture") as SkeletonModifier3D
	check(shadow_grip.active and (shadow_grip.get("errors") as Dictionary).size() == 2,"full-body shadow follows two-handed weapon pose")
	await shot("weapon_grip")
	var barrel_points: Array[Vector3] = []
	var barrel_center := Vector3.ZERO
	for mesh in (gun.get("_model") as Node).find_children("*","MeshInstance3D",true,false):
		var mi := mesh as MeshInstance3D
		if String(mi.name).to_lower().contains("barrel"):
			for point in mi.mesh.get_faces():
				barrel_points.append((player.get("camera") as Node3D).to_local(mi.to_global(point)))
	for point in barrel_points: barrel_center += point
	if not barrel_points.is_empty():
		barrel_center /= barrel_points.size()
		var covariance := Basis(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO)
		for point in barrel_points:
			var q := point-barrel_center
			covariance.x += q*q.x
			covariance.y += q*q.y
			covariance.z += q*q.z
		var axis := Vector3.ONE.normalized()
		for iteration in 12: axis = (covariance*axis).normalized()
		print("[WEAPON] barrel principal axis camera-local=",axis)
		check(absf(axis.dot(Vector3.FORWARD)) > .94,"actual barrel geometry points along the view")
	var observer := Camera3D.new()
	add_child(observer)
	observer.look_at_from_position(Vector3(0,4,3),Vector3(0,0,-1))
	observer.make_current()
	await shot("weapon_full_body_shadow")
	(player.get("camera") as Camera3D).make_current()
	observer.queue_free()
	var target := StaggerTarget.new()
	target.collision_layer = 4
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .4
	capsule.height = 1.8
	shape.shape = capsule
	target.add_child(shape)
	add_child(target)
	target.position = Vector3(0,1,-3)
	await get_tree().physics_frame
	await get_tree().physics_frame
	gun.call("_fire")
	check(int(gun.get("ammo")) == 1 and target.hits == 1,"shot consumes one shell and staggers visible target")
	gun.call("_fire")
	check(int(gun.get("ammo")) == 1,"cooldown prevents duplicate shot")
	await shot("weapon_recoil")
	await get_tree().create_timer(.65).timeout
	var door := StaticBody3D.new()
	door.collision_layer = Interactable.SOLID_BLOCK_LAYER
	var door_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4,4,.2)
	door_shape.shape = box
	door.add_child(door_shape)
	add_child(door)
	door.position = Vector3(0,1.5,-1.5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	gun.call("_fire")
	check(int(gun.get("ammo")) == 0 and target.hits == 1,"closed solid door blocks the second shot")
	gun.queue_free()
	await get_tree().create_timer(.7).timeout
	check(not (player.get("camera") as Node).has_node("ShotgunViewmodel"),"gun cleanup removes camera-mounted model")
	check(not bool(player.get("weapon_raised")) and (player.get("flashlight_model") as Node3D).visible,"gun cleanup restores flashlight hands")
	await shot("weapon_lowered")
	player.queue_free()
	target.queue_free()
	door.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("[WEAPON] FINISHED failures=",failures)
	get_tree().quit(0 if failures == 0 else 1)

func shot(stem: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OUT+stem+".png")

func check(ok: bool, message: String) -> void:
	print("[WEAPON] ","PASS " if ok else "FAIL ",message)
	if not ok: failures += 1
