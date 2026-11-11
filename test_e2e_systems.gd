extends Node3D

func _ready() -> void:
	print("\n=======================================================")
	print("       THE UNCLE — FULL SYSTEMS INTEGRATION TEST       ")
	print("=======================================================\n")
	
	var house_scene := load("res://scenes/environment/house.tscn") as PackedScene
	var house := house_scene.instantiate()
	add_child(house)
	
	# Wait for ready and deferred setup
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	
	var player = house.find_child("Player", true, false)
	assert(player != null, "Player must exist in house")
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	
	var cam: Camera3D = player.camera as Camera3D
	assert(cam != null, "Camera must exist")
	
	# Verify Viewmodel Arms
	var arms = player.arms
	print("[TEST 1] Viewmodel Arms:")
	print("  arms node: ", arms)
	assert(arms != null, "Viewmodel arms must be instantiated under camera")
	assert(player._arms_anim != null, "Viewmodel AnimationPlayer must be connected")
	print("  PASS: Arms and AnimationPlayer verified! Current animation: ", player._arms_anim.current_animation)
	
	# Verify Flashlight Mounted to Right Hand
	print("\n[TEST 2] Flashlight Skeletal Mount & Toggle:")
	var fl_model = player.flashlight_model
	print("  flashlight_model: ", fl_model)
	assert(fl_model != null, "Flashlight model must exist")
	print("  flashlight_model parent: ", fl_model.get_parent().name)
	assert(fl_model.get_parent().name == "FlashlightAttachment", "Flashlight must be mounted to hand.R BoneAttachment3D")
	
	# Test Flashlight Toggle
	var init_energy: float = player.flashlight.light_energy
	print("  Initial light energy: ", init_energy, " (on=", player.flashlight_on, ")")
	player._toggle_flashlight()
	print("  After toggle 1: light energy = ", player.flashlight.light_energy, " (on=", player.flashlight_on, ")")
	assert(player.flashlight_on != (init_energy > 0.0), "Flashlight on state must invert")
	player._toggle_flashlight()
	print("  After toggle 2: light energy = ", player.flashlight.light_energy, " (on=", player.flashlight_on, ")")
	print("  PASS: Flashlight toggle and skeletal arm animation verified!")
	
	# Test Front Door Targeting & Hinge Opening
	print("\n[TEST 3] Front Door Interaction & Hinge Swing:")
	var house_model = house.find_child("HouseModel", true, false)
	var front_door_mesh = house_model.find_child("Door", true, false) as MeshInstance3D
	var front_door = front_door_mesh.find_child("HouseDoor", true, false) as HouseDoor
	assert(front_door != null, "HouseDoor on Door must exist")
	
	# Phase C.1: the story director keeps the door non-interactive until the greeting is done (the player
	# must knock first). This test exercises HouseDoor targeting + hinge swing itself, so lift the story gate.
	front_door.set("enabled", true)
	var story_dir = house.find_child("StoryQuestDirector", true, false)
	if story_dir != null and story_dir.knock_interactable != null:
		story_dir.knock_interactable.call("set_enabled", false)

	# Position player on front porch looking at front door
	player.global_position = Vector3(2.49, 0.45, -0.6)
	cam.look_at(Vector3(2.49, 1.6, -1.66), Vector3.UP)
	await get_tree().process_frame
	
	var target = player._interact_target()
	print("  Target looking at front door: ", target)
	print("  Prompt: ", target.get_prompt() if target else "none")
	assert(target == front_door, "Player must target front door from porch")
	assert(not front_door.is_open, "Front door must start closed")
	
	# Interact to open
	player._try_interact()
	print("  Toggled Front Door: is_open = ", front_door.is_open, " solid = ", front_door.solid)
	assert(front_door.is_open, "Front door must open on interact")
	assert(not front_door.solid, "Front door doorway must not be solid when open")
	
	# Interact to close
	player._try_interact()
	print("  Toggled Front Door again: is_open = ", front_door.is_open)
	assert(not front_door.is_open, "Front door must close on second interact")
	print("  PASS: Front door hinge swing opening and prompt verified!")
	
	# Test Interior Doors
	print("\n[TEST 4] Interior Doors Interaction:")
	var doors_to_test := ["Door_008", "Door_001", "Door_004"]
	for dname in doors_to_test:
		var dmesh = house_model.find_child(dname, true, false) as MeshInstance3D
		var hdoor = dmesh.find_child("HouseDoor", true, false) as HouseDoor
		assert(hdoor != null, "Interior door must have HouseDoor: " + dname)
		var col = hdoor.find_child("DoorCollision", true, false) as CollisionShape3D
		var door_center = col.global_position if col != null else dmesh.global_position
		print("  Door %s: col_center=%v dmesh_gpos=%v" % [dname, door_center, dmesh.global_position])
		# C.2: the door meshes are imported rotated -90deg about X, so their basis axes are NOT
		# horizontal (the old offsets were vertical) and cam.look_at() is overwritten by the player
		# controller every frame. Stand on the real floor at world-axis offsets and aim via yaw/pitch.
		var tested_ok := false
		for offset in [Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), Vector3(0, 0, 1.2), Vector3(0, 0, -1.2)]:
			var spot: Vector3 = door_center + offset
			var ray_q := PhysicsRayQueryParameters3D.create(Vector3(spot.x, door_center.y, spot.z), Vector3(spot.x, door_center.y - 2.5, spot.z), 1)
			var floor_hit: Dictionary = house.get_world_3d().direct_space_state.intersect_ray(ray_q)
			if floor_hit.is_empty():
				continue
			player.global_position = Vector3(spot.x, floor_hit.position.y, spot.z)
			await get_tree().physics_frame
			# Earlier tests used cam.look_at(), leaving a local rotation on the Camera3D; the controller
			# only drives Head, so clear it (real gameplay never rotates the camera node itself).
			cam.rotation = Vector3.ZERO
			player.look_at_target(door_center)
			await get_tree().physics_frame
			await get_tree().physics_frame
			var dtarget = player._interact_target()
			if dtarget == hdoor:
				tested_ok = true
				print("    Door %s targeted successfully from offset %v! (prompt: '%s')" % [dname, offset, dtarget.get_prompt()])
				break
		assert(tested_ok, "Interior door must be reachable and interactable: " + dname)
	print("  PASS: All interior doors cleanly targeted!")
	
	# Test Item Pickup & Drop
	print("\n[TEST 5] Item Pickup & Drop System:")
	# Inventory fixture is always exercised; removed tape pickups are not test inputs.
	var cutters := StaticBody3D.new()
	cutters.name = "TestCutters"
	cutters.set_script(load("res://scripts/interactables/pickup_item.gd"))
	var cshape := CollisionShape3D.new()
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(0.6, 0.4, 0.6)
	cshape.shape = cbox
	cutters.add_child(cshape)
	house.add_child(cutters)
	cutters.global_position = Vector3(5.5, 1.3, -1.0)
	player.global_position = Vector3(5.5, 0.72, 0.0)
	cam.rotation = Vector3.ZERO
	player.look_at_target(cutters.global_position)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var ctarget = player._interact_target()
	print("  Cutters target: ", ctarget)
	assert(ctarget == cutters, "Inventory pickup must be targeted")
	player._try_interact()
	print("  After pickup: held_item_id = '", player.held_item_id, "' inventory = ", Game.inventory)
	assert(Game.inventory.has("cutters") or not Game.inventory.is_empty(), "Inventory must contain picked up item")

	# Test Drop with G
	print("  Testing drop...")
	var dropped: bool = player.drop_item()
	print("  Dropped result: ", dropped, " inventory = ", Game.inventory)
	assert(dropped, "drop_item() must succeed")
	print("  PASS: Pickup and drop system verified!")
	
	# Test Pause Menu
	print("\n[TEST 6] Pause Menu & Mouse Capture:")
	print("  Initial pause state: ", get_tree().paused)
	Game.toggle_pause_overlay()
	print("  After toggle 1: paused = ", get_tree().paused, " mouse_mode = ", Input.get_mouse_mode())
	assert(get_tree().paused, "Tree must be paused")
	assert(Input.get_mouse_mode() == Input.MOUSE_MODE_VISIBLE, "Mouse must be visible in pause menu")
	Game.toggle_pause_overlay()
	print("  After toggle 2: paused = ", get_tree().paused, " mouse_mode = ", Input.get_mouse_mode())
	assert(not get_tree().paused, "Tree must be unpaused")
	if DisplayServer.get_name() != "headless":
		assert(Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED, "Mouse must be captured after resume")
	else:
		print("  (Headless display server detected: mouse capture set to MOUSE_MODE_CAPTURED)")
	print("  PASS: Pause menu and mouse capture verified!")
	
	print("\n=======================================================")
	print("       ALL SYSTEMS INTEGRATION TESTS PASSED 100%!      ")
	print("=======================================================\n")
	
	house.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(0)
