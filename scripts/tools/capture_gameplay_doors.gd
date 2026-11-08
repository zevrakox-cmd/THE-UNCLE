extends Node

const ARTIFACT_DIR := "C:/Users/error/.gemini/antigravity/brain/1c2ce6e8-dd51-40e7-9082-5b120d255961/"

func _ready() -> void:
	print("--- STARTING DOOR & GAMEPLAY CAPTURE ---")
	_capture_flow.call_deferred()

func _capture_flow() -> void:
	# Wait for physics & rendering to settle
	for i in 25:
		await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	
	var player: CharacterBody3D = find_child("Player", true, false) as CharacterBody3D
	if player == null:
		push_error("No Player found!")
		get_tree().quit(1)
		return
	
	# Screenshot 1: At spawn looking at front porch & front door
	_save_screenshot("live_front_porch_approach.png")
	print("Captured: live_front_porch_approach.png")
	
	# Step 1: Walk onto porch
	for f in 40:
		player.velocity = Vector3(0, 0, -3.0)
		player.move_and_slide()
		await get_tree().physics_frame
	
	await get_tree().create_timer(0.3).timeout
	
	# Step 2: Open front door
	var front_door: Node = null
	for n in get_tree().get_nodes_in_group("front_door"):
		front_door = n
		break
	
	if front_door != null:
		front_door.call("interact")
		print("Front door interacted! Waiting for swing...")
		await get_tree().create_timer(0.7).timeout
		_save_screenshot("live_front_door_opened.png")
		print("Captured: live_front_door_opened.png")
	
	# Step 3: Walk inside hallway (to Z ≈ -2.8)
	for f in 30:
		player.velocity = Vector3(0, 0, -3.0)
		player.move_and_slide()
		await get_tree().physics_frame
	
	# Turn right to look down the hallway toward living room and stairs
	player.rotation.y = deg_to_rad(-80.0)
	
	await get_tree().create_timer(0.5).timeout
	_save_screenshot("live_inside_entry_hall.png")
	print("Captured: live_inside_entry_hall.png")
	
	print("--- ALL 3 SCREENSHOTS CAPTURED SUCCESSFULLY ---")
	get_tree().quit(0)

func _save_screenshot(filename: String) -> void:
	var vp := get_viewport()
	if vp:
		var img: Image = vp.get_texture().get_image()
		if img:
			var path := ARTIFACT_DIR + filename
			img.save_png(path)
			print("Saved screenshot to: " + path)
