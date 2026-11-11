extends Node3D
var failures := 0

func _ready() -> void:
	var player := (load("res://scenes/player/Player.tscn") as PackedScene).instantiate() as CharacterBody3D
	add_child(player)
	player.set_physics_process(false)
	player.call("equip_flashlight",true)
	await get_tree().create_timer(.9).timeout
	player.set_process(false)
	var torch := player.get("flashlight_model") as Node3D
	var camera := player.get("camera") as Camera3D
	var light := player.get("flashlight") as SpotLight3D
	var lens: Vector3 = player.get("_torch_lens_local")
	check(bool(player.get("_torch_lens_ready")),"real torch geometry provides lens anchor")
	player.call("_update_flashlight_origin")
	var desired := torch.to_global(lens)
	check(light.global_position.distance_to(desired) < .002,"clear beam originates at actual animated lens")
	check(light.shadow_enabled,"flashlight casts real occlusion shadows")
	var start := camera.global_position
	var direction := (desired-start).normalized()
	var wall := StaticBody3D.new()
	wall.collision_layer = 16
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2,2,.025)
	shape.shape = box
	wall.add_child(shape)
	add_child(wall)
	wall.look_at_from_position(start.lerp(desired,.6),desired)
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.call("_update_flashlight_origin")
	check((light.global_position-wall.global_position).dot(direction) < -.03,"closed leaf keeps emitter on camera side of wall")
	wall.collision_layer = 1
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.call("_update_flashlight_origin")
	check((light.global_position-wall.global_position).dot(direction) < -.03,"world wall also prevents light leaking from clipped lens")
	wall.collision_layer = 0
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.position.x += 1
	player.call("_update_flashlight_origin")
	check(light.global_position.distance_to(torch.to_global(lens)) < .002,"emitter follows player and animated hand after movement")
	var energy: float = player.get("_flashlight_base_energy")
	player.call("equip_flashlight",false)
	check(light.light_energy == 0 and not bool(player.call("is_flashlight_on")),"switch off disables light")
	player.call("equip_flashlight",true)
	check(is_equal_approx(light.light_energy,energy) and energy > .1,"switch on restores authored beam strength")
	player.queue_free()
	wall.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("[FLASHLIGHT] FINISHED failures=",failures)
	get_tree().quit(0 if failures == 0 else 1)

func check(ok: bool, label: String) -> void:
	print("[FLASHLIGHT] ","PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
