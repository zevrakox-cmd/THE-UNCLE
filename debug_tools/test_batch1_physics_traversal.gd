extends Node

## Comprehensive physics traversal test for Recovery Batch 1:
## 1. Porch steps -> Front porch
## 2. Front doorway entry
## 3. Interior stairs -> 2nd floor landing
## 4. Kitchen island both sides
## 5. Garage front and rear thresholds
## 6. Colony road / driveway

var house_scene: Node = null
var player: CharacterBody3D = null

func _ready() -> void:
	print("=== RUNNING BATCH 1 PHYSICS TRAVERSAL TEST ===")
	var packed: PackedScene = load("res://scenes/environment/house.tscn")
	if packed == null:
		print("FAIL: Cannot load house.tscn")
		get_tree().quit(1)
		return
	house_scene = packed.instantiate()
	add_child(house_scene)
	
	# Instantiate player controller
	var player_packed: PackedScene = load("res://scenes/player/Player.tscn")
	if player_packed == null:
		print("FAIL: Cannot load Player.tscn")
		get_tree().quit(1)
		return
	player = player_packed.instantiate() as CharacterBody3D
	add_child(player)
	
	# Run tests in physics steps
	call_deferred("_run_traversal_suite")

func _run_traversal_suite() -> void:
	# Wait 3 physics frames for collision builder and door rig to construct
	for i in range(5):
		await get_tree().physics_frame
	
	var all_passed := true
	
	# TEST 1: Porch steps ascent (walk forward from driveway onto porch)
	print("\n--- Test 1: Porch Steps Traversal ---")
	player.global_position = Vector3(2.2, 0.45, 2.5) # on driveway in front of steps
	player.velocity = Vector3.ZERO
	var success1 := await _simulate_walk_towards(Vector3(2.2, 1.10, 0.2), 3.0, 0.4)
	if success1:
		print("PASS: Successfully walked up porch steps! Final pos: ", player.global_position)
	else:
		print("FAIL: Trapped on porch steps. Final pos: ", player.global_position)
		all_passed = false

	# TEST 2: Front Door doorway traversal
	print("\n--- Test 2: Front Door Entry Traversal ---")
	# Open front door
	var front_doors = get_tree().get_nodes_in_group("front_door")
	for d in front_doors:
		if d is HouseDoor:
			(d as HouseDoor).is_open = true
			(d as HouseDoor).set_block_solid(false)
			(d as HouseDoor).solid = false
	player.global_position = Vector3(2.05, 1.10, -1.0)
	player.velocity = Vector3.ZERO
	var success2 := await _simulate_walk_towards(Vector3(2.05, 1.10, -2.4), 2.5, 0.4)
	if success2:
		print("PASS: Successfully walked through front doorway into foyer! Final pos: ", player.global_position)
	else:
		print("FAIL: Blocked at front doorway. Final pos: ", player.global_position)
		all_passed = false

	# TEST 3: Interior Staircase Climbing (Flight 1, Landing, Flight 2)
	print("\n--- Test 3: Interior Staircase Climbing ---")
	player.global_position = Vector3(4.55, 0.60, -6.65) # bottom of flight 1
	player.velocity = Vector3.ZERO
	# Step 3a: climb flight 1 to landing
	var s3a := await _simulate_walk_towards(Vector3(1.40, 2.30, -6.65), 3.5, 0.5)
	if s3a:
		print("PASS: Climbed Flight 1 to landing! Pos: ", player.global_position)
	else:
		print("FAIL: Stuck on Flight 1. Pos: ", player.global_position)
		all_passed = false
	
	# Step 3b: turn across landing to flight 2 base
	await _simulate_walk_towards(Vector3(1.40, 2.30, -5.42), 1.5, 0.4)
	var s3b := await _simulate_walk_towards(Vector3(2.70, 2.30, -5.42), 2.0, 0.4)
	
	# Step 3c: climb flight 2 to 2nd floor
	var s3c := await _simulate_walk_towards(Vector3(4.80, 4.05, -5.42), 3.5, 0.5)
	if s3c:
		print("PASS: Climbed Flight 2 to second floor! Final pos: ", player.global_position)
	else:
		print("FAIL: Stuck on Flight 2. Final pos: ", player.global_position)
		all_passed = false

	# TEST 4: Kitchen Island traversal on both sides
	print("\n--- Test 4: Kitchen Island Traversal (Both Sides) ---")
	# Side A: Right walkway between Island (X=6.75) and Counter (X=7.91) at X=7.45
	player.global_position = Vector3(7.45, 0.60, -9.0)
	player.velocity = Vector3.ZERO
	var s4a := await _simulate_walk_towards(Vector3(7.45, 0.60, -12.5), 3.0, 0.4)
	if s4a:
		print("PASS: Walked right walkway of kitchen island! Pos: ", player.global_position)
	else:
		print("FAIL: Blocked in kitchen right walkway. Pos: ", player.global_position)
		all_passed = false

	# Side B: Left walkway at X=5.6
	player.global_position = Vector3(5.60, 0.60, -12.5)
	player.velocity = Vector3.ZERO
	var s4b := await _simulate_walk_towards(Vector3(5.60, 0.60, -9.0), 3.0, 0.4)
	if s4b:
		print("PASS: Walked left walkway of kitchen island! Pos: ", player.global_position)
	else:
		print("FAIL: Blocked in kitchen left walkway. Pos: ", player.global_position)
		all_passed = false

	# TEST 5: Garage thresholds traversal
	print("\n--- Test 5: Garage Front & Rear Thresholds ---")
	player.global_position = Vector3(-1.6, 0.30, -0.8)
	player.velocity = Vector3.ZERO
	var s5a := await _simulate_walk_towards(Vector3(-1.6, 0.30, -3.0), 2.5, 0.4)
	if s5a:
		print("PASS: Walked through garage front entrance! Pos: ", player.global_position)
	else:
		print("FAIL: Blocked at garage front entrance. Pos: ", player.global_position)
		all_passed = false

	player.global_position = Vector3(-2.1, 0.30, -12.5)
	player.velocity = Vector3.ZERO
	var s5b := await _simulate_walk_towards(Vector3(-2.1, 0.30, -14.5), 2.5, 0.4)
	if s5b:
		print("PASS: Walked through garage rear exit! Pos: ", player.global_position)
	else:
		print("FAIL: Blocked at garage rear exit. Pos: ", player.global_position)
		all_passed = false

	# TEST 6: Colony Road / Driveway (checking CarEscape boundary)
	print("\n--- Test 6: Colony Road / Driveway Traversal ---")
	player.global_position = Vector3(18.0, 0.30, 25.0)
	player.velocity = Vector3.ZERO
	var s6 := await _simulate_walk_towards(Vector3(18.0, 0.30, 10.0), 4.0, 0.8)
	if s6:
		print("PASS: Colony road completely free to traverse! Pos: ", player.global_position)
	else:
		print("FAIL: Colony road blocked. Pos: ", player.global_position)
		all_passed = false

	print("\n==========================================")
	if all_passed:
		print("ALL RECOVERY BATCH 1 PHYSICS TESTS PASSED!")
		print("==========================================")
		get_tree().quit(0)
	else:
		print("SOME TESTS FAILED - SEE LOG ABOVE")
		print("==========================================")
		get_tree().quit(1)

func _simulate_walk_towards(target: Vector3, max_seconds: float, arrive_dist: float) -> bool:
	var elapsed := 0.0
	while elapsed < max_seconds:
		var delta := get_physics_process_delta_time()
		elapsed += delta
		var diff := target - player.global_position
		# Ignore Y difference for horizontal wish dir
		var horiz_diff := Vector3(diff.x, 0.0, diff.z)
		if horiz_diff.length() <= arrive_dist:
			# Arrived at destination
			return true
		
		var wish_dir := horiz_diff.normalized()
		player.velocity.x = wish_dir.x * player.walk_speed
		player.velocity.z = wish_dir.z * player.walk_speed
		if not player.is_on_floor():
			player.velocity.y -= player.gravity * delta
		else:
			player.velocity.y = -0.5 # keep grounded
		
		player.move_and_slide()
		player._apply_step_up(delta, wish_dir)
		await get_tree().physics_frame
	
	var final_diff := target - player.global_position
	return Vector3(final_diff.x, 0.0, final_diff.z).length() <= arrive_dist
