extends Node

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	await get_tree().process_frame
	await get_tree().process_frame

	var player = house.get_node_or_null("Player") as CharacterBody3D
	if player:
		# Place player right on the porch in front of the real front door
		player.global_position = Vector3(2.49, 0.45, 0.8)
		var cam = player.find_children("*", "Camera3D", true, false)[0] as Camera3D
		if cam:
			cam.rotation_degrees = Vector3(0, 0, 0)

	for f in range(25):
		await get_tree().process_frame

	var vp := get_viewport()
	if vp:
		var img := vp.get_texture().get_image()
		if img:
			img.save_png("res://evidence/baseline/porch_real_front_door.png")
			print("Saved porch_real_front_door.png!")

	get_tree().quit(0)
