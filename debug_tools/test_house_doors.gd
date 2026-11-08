extends Node

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	await get_tree().process_frame
	await get_tree().process_frame

	print("--- DISCOVERED DOORS AFTER DEFERRED RIG ---")
	for d in house.find_children("*", "HouseDoor", true, false):
		if d is HouseDoor:
			print("Door: ", d.name, " parent: ", d.get_parent().name, " gpos: ", d.global_position, " is_front=", d.is_front_door, " locked=", d.locked)

	# Let's open the front door
	for d in house.find_children("*", "HouseDoor", true, false):
		if d is HouseDoor and d.is_front_door:
			print("Calling interact on front door...")
			d.interact()
			break

	# Wait for door swing tween to complete
	for f in range(40):
		await get_tree().process_frame

	# Move player forward past the threshold
	var player = house.get_node_or_null("Player") as CharacterBody3D
	if player:
		# Front door is around X=6, Z=0. Move player into house: Z = -3.0
		player.global_position = Vector3(6.0, 0.45, -3.0)
		# Face towards the interior (look -Z)
		var cam = player.find_children("*", "Camera3D", true, false)[0] as Camera3D
		if cam:
			cam.rotation_degrees = Vector3(0, 0, 0)
			print("Set player inside at: ", player.global_position)

	for f in range(20):
		await get_tree().process_frame

	var vp := get_viewport()
	if vp:
		var img := vp.get_texture().get_image()
		if img:
			img.save_png("res://evidence/baseline/house_interior_hallway.png")
			print("Saved house_interior_hallway.png!")

	get_tree().quit(0)
