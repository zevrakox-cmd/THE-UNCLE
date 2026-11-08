extends Node3D

func _ready() -> void:
	print("=== TESTING PLAYER INTERACTION WITH ALL DOORS ===")
	var house_scene := load("res://scenes/environment/house.tscn") as PackedScene
	var house := house_scene.instantiate()
	add_child(house)
	
	await get_tree().process_frame
	await get_tree().process_frame
	
	var player := house.find_child("Player", true, false)
	print("Player node:", player)
	print("Player position:", player.global_position)
	
	var house_model := house.find_child("HouseModel", true, false)
	var doors := ["Door", "Door_008", "Door_001", "Door_002", "Door_003", "Door_004", "Door_005", "Door_006"]
	
	for dname in doors:
		var dmesh := house_model.find_child(dname, true, false) as MeshInstance3D
		if dmesh == null:
			print("Could not find door mesh:", dname)
			continue
		var hdoor := dmesh.find_child("HouseDoor", true, false) as HouseDoor
		if hdoor == null:
			print("Could not find HouseDoor on:", dname)
			continue
			
		print("\nTesting door:", dname, "(", hdoor.door_name, ") pos:", dmesh.global_position)
		# Move player right in front of door
		var fwd := -dmesh.global_transform.basis.z.normalized()
		player.global_position = dmesh.global_position + fwd * 1.2
		player.global_position.y = dmesh.global_position.y - 0.2
		
		# Aim camera at door center
		var cam := player.camera as Camera3D
		cam.look_at(dmesh.global_position, Vector3.UP)
		
		await get_tree().process_frame
		
		var target = player._interact_target()
		print("  Ray/Probe target:", target)
		if target == hdoor:
			print("  SUCCESS: Player is targeting the door!")
			var was_open = hdoor.is_open
			player._try_interact()
			print("  Interacted! Door open state changed from", was_open, "to", hdoor.is_open)
		else:
			print("  FAIL: Door NOT targeted! Hit was:", target)
			if player.interact_ray.is_colliding():
				print("    interact_ray hit:", player.interact_ray.get_collider(), " at dist:", player.interact_ray.global_position.distance_to(player.interact_ray.get_collision_point()))
			if player.interact_probe.is_colliding():
				for i in range(player.interact_probe.get_collision_count()):
					print("    interact_probe hit[", i, "]:", player.interact_probe.get_collider(i))
					
	house.queue_free()
	get_tree().quit(0)
