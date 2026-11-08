extends Node

## Test: Player walks up front porch, opens front door, and enters house
func _ready() -> void:
	print("--- BEGINNING WALK-IN TEST ---")
	_run_test.call_deferred()

func _run_test() -> void:
	# Wait for physics frames to initialize collision
	for i in 15:
		await get_tree().physics_frame
	
	var player: CharacterBody3D = find_child("Player", true, false) as CharacterBody3D
	if player == null:
		print("FAIL: No Player found!")
		get_tree().quit(1)
		return
	
	print("Initial player pos: %s" % player.global_position)
	
	# 1. Walk from (2.05, 0.45, 2.8) to porch (2.05, 0.45, -1.0)
	print("Step 1: Walking onto front porch...")
	for f in 40:
		player.velocity = Vector3(0, 0, -3.0)
		player.move_and_slide()
		await get_tree().physics_frame
	print("Player pos on porch: %s" % player.global_position)
	if player.global_position.z > 0.5:
		print("FAIL: Blocked on front steps! Pos: %s" % player.global_position)
		get_tree().quit(1)
		return
	
	# 2. Find front door
	var front_door: Node = null
	for n in get_tree().get_nodes_in_group("front_door"):
		front_door = n
		break
	
	if front_door == null:
		print("FAIL: No HouseDoor in front_door group!")
		get_tree().quit(1)
		return
	
	print("Step 2: Interacting with front door...")
	print("Front door is_open: %s, locked: %s" % [front_door.is_open, front_door.locked])
	front_door.interact()
	print("After interact: is_open: %s" % front_door.is_open)
	
	# Wait for door swing tween to complete
	await get_tree().create_timer(0.8).timeout
	
	# 3. Walk through the doorway into the hallway (target Z < -2.5)
	print("Step 3: Walking through doorway into hallway...")
	for f in 50:
		player.velocity = Vector3(0, 0, -3.0)
		player.move_and_slide()
		await get_tree().physics_frame
	
	print("Final player pos inside house: %s" % player.global_position)
	if player.global_position.z < -2.2:
		print("SUCCESS: Player walked into the house smoothly! Target reached: %s" % player.global_position)
		get_tree().quit(0)
	else:
		print("FAIL: Player blocked in doorway! Pos: %s" % player.global_position)
		get_tree().quit(1)
