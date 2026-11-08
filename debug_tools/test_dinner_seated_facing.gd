extends SceneTree

func _initialize() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	root.add_child(house)
	
	# Wait 3 physics frames
	for i in range(5):
		await process_frame
	
	var sqd = house.get_node("StoryQuestDirector")
	sqd._spawn_uncle_ravi()
	sqd._dress_dining_table()
	sqd._sit_uncle_at_table()
	
	# Verify Uncle transform
	var uncle = sqd.uncle_actor
	print("Uncle pos: ", uncle.position, " rot: ", uncle.rotation_degrees)
	
	# Player seated
	var player_packed: PackedScene = load("res://scenes/player/Player.tscn")
	var player = player_packed.instantiate() as CharacterBody3D
	root.add_child(player)
	sqd.player = player
	sqd._seat_player_camera()
	
	print("Player pos: ", player.global_position, " rot: ", player.rotation_degrees)
	var cam: Camera3D = player.get_node("Head/Camera3D")
	var fwd = -cam.global_transform.basis.z
	print("Camera look forward vector: ", fwd)
	
	var to_uncle = (uncle.global_position - cam.global_position).normalized()
	print("Vector from camera to uncle: ", to_uncle)
	var dot = fwd.dot(to_uncle)
	print("Dot product (1.0 = perfect eye contact): ", dot)
	
	quit(0)
