extends SceneTree

func _init():
	var house_scene = load("res://scenes/environment/house.tscn").instantiate()
	root.add_child(house_scene)
	
	var sqd = house_scene.get_node_or_null("StoryQuestDirector")
	var player = house_scene.get_node_or_null("Player")
	
	if player:
		print("Player pos: ", player.global_position)
		if player.get("head"):
			print("Head rot: ", player.head.rotation_degrees)
	
	var doors = house_scene.find_children("*Door*", "", true, false)
	for d in doors:
		if d is Node3D:
			print("Door node: ", d.name, " path: ", d.get_path(), " pos: ", d.global_position, " rot: ", d.rotation_degrees)
			
	if sqd and sqd.uncle_actor:
		print("Uncle pos: ", sqd.uncle_actor.global_position)
	
	quit()
