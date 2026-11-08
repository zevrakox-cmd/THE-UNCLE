extends Node3D

func _ready() -> void:
	print("=== INTERIOR DOORS INTERACTION TEST ===")
	var house_scene := load("res://scenes/environment/house.tscn") as PackedScene
	var house := house_scene.instantiate()
	add_child(house)
	
	await get_tree().process_frame
	await get_tree().process_frame
	
	var player := house.find_child("Player", true, false)
	var house_model := house.find_child("HouseModel", true, false)
	
	var interior_doors := ["Door_008", "Door_001", "Door_002", "Door_003", "Door_004", "Door_005", "Door_006"]
	
	for dname in interior_doors:
		var dmesh := house_model.find_child(dname, true, false) as MeshInstance3D
		var hdoor := dmesh.find_child("HouseDoor", true, false) as HouseDoor
		print("\nTesting interior door:", dname, "pos:", dmesh.global_position)
		
		# Position player 1.2m away in hallway
		player.global_position = dmesh.global_position + Vector3(0, -1.0, 1.2)
		var cam := player.camera as Camera3D
		cam.look_at(dmesh.global_position, Vector3.UP)
		
		await get_tree().process_frame
		
		var target = player._interact_target()
		print("  Target:", target)
		if target == hdoor:
			print("  SUCCESS: Targeted interior door", dname)
			print("  Initial is_open:", hdoor.is_open)
			player._try_interact()
			print("  Toggled 1 (Opening)! is_open:", hdoor.is_open)
			assert(hdoor.is_open == true)
			player._try_interact()
			print("  Toggled 2 (Closing)! is_open:", hdoor.is_open)
			assert(hdoor.is_open == false)
		else:
			print("  FAIL: Door not targeted! Col:", player.interact_ray.get_collider() if player.interact_ray.is_colliding() else "none")
			
	print("\nALL INTERIOR DOORS TESTED!")
	house.queue_free()
	get_tree().quit(0)
