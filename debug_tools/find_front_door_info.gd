extends Node

func _ready():
	var house_scene = load("res://scenes/environment/house.tscn").instantiate()
	add_child(house_scene)
	await get_tree().process_frame
	await get_tree().process_frame
	
	var doors = get_tree().get_nodes_in_group("front_door")
	print("Front door group count: ", doors.size())
	for d in doors:
		print("Group Front door: ", d.name, " path: ", d.get_path(), " global_pos: ", d.global_position, " rot: ", d.global_rotation_degrees)
		
	var sqd = house_scene.get_node_or_null("StoryQuestDirector")
	if sqd:
		print("SQD front_door: ", sqd.front_door.get_path() if sqd.front_door else "null")
		if sqd.uncle_actor:
			print("SQD Uncle pos: ", sqd.uncle_actor.global_position, " rot: ", sqd.uncle_actor.global_rotation_degrees)
	
	var player = house_scene.get_node_or_null("Player")
	if player:
		print("Player spawn pos: ", player.global_position, " rot: ", player.global_rotation_degrees)
		
	get_tree().quit()
