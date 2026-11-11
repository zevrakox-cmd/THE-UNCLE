extends SceneTree

func _init():
	var scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = scene.instantiate()
	root.add_child(house)
	
	# Wait for ready
	for i in range(5):
		await process_frame
		
	var sqd: StoryQuestDirector = house.find_child("StoryQuestDirector", true, false)
	var player = house.find_child("Player", true, false)
	var uncle = house.find_child("UncleNadeemActor", true, false)
	
	print("--- DIAGNOSTIC: UNCLE DINING INSPECTION ---")
	print("Uncle node: ", uncle != null)
	print("Uncle pos: ", uncle.global_position if uncle else Vector3.ZERO)
	print("Uncle rot: ", uncle.rotation_degrees if uncle else Vector3.ZERO)
	
	# Find skeleton
	var sk: Skeleton3D = null
	if uncle:
		for c in uncle.find_children("*", "Skeleton3D", true, false):
			sk = c
			break
	print("Uncle skeleton found: ", sk != null)
	
	var ap: AnimationPlayer = uncle.find_child("AnimationPlayer", true, false) if uncle else null
	print("AnimationPlayer found: ", ap != null)
	if ap:
		print("Current animation: ", ap.current_animation)
		print("Is playing: ", ap.is_playing())
		
	# Now let's trigger _sit_uncle_at_table() directly
	if sqd:
		print("Triggering sqd._sit_uncle_at_table()...")
		sqd._sit_uncle_at_table()
		
	await process_frame
	await process_frame
	
	print("After _sit_uncle_at_table:")
	print("Uncle pos: ", uncle.global_position if uncle else Vector3.ZERO)
	print("Uncle rot: ", uncle.rotation_degrees if uncle else Vector3.ZERO)
	if ap:
		print("Animation is playing: ", ap.is_playing())
	if sk:
		var b_hips = sk.find_bone("mixamorig_Hips")
		var b_l_leg = sk.find_bone("mixamorig_LeftLeg")
		print("Hips pose pos: ", sk.get_bone_pose_position(b_hips))
		print("LeftLeg pose rot: ", sk.get_bone_pose_rotation(b_l_leg))
		
	# Capture a screenshot from Aarav's seated camera
	var cam = Camera3D.new()
	cam.position = Vector3(8.70, 0.6114 + 0.65, -6.89)
	cam.look_at(Vector3(6.386, 0.6114 + 0.55, -6.888), Vector3.UP)
	cam.current = true
	root.add_child(cam)
	
	for i in range(10):
		await process_frame
		
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("C:/Users/error/.gemini/antigravity/brain/537b50c8-09f6-4a30-86d0-a7d347aea60f/test_diagnose_dining.png")
	print("Saved test_diagnose_dining.png")
	quit()
