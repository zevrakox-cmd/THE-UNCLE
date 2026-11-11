extends SceneTree

func _init() -> void:
	var house_packed := load("res://scenes/environment/house.tscn") as PackedScene
	var house := house_packed.instantiate()
	root.add_child(house)
	
	print("--- CHECKING FRONT DOORS ---")
	var doors: Array = get_nodes_in_group("front_door")
	print("Found front doors count: ", doors.size())
	for d in doors:
		print("Door node: ", d.name, " path: ", d.get_path(), " pos: ", d.global_position, " rot: ", d.global_rotation_degrees)
	var sqd = house.get_node_or_null("StoryQuestDirector")
	if sqd:
		print("SQD found, front_door: ", sqd.front_door.get_path() if sqd.front_door else "null")
		if sqd.uncle_actor:
			print("Uncle pos: ", sqd.uncle_actor.global_position, " rot: ", sqd.uncle_actor.global_rotation_degrees)
	var player = house.get_node_or_null("Player")
	if player:
		print("Player pos: ", player.global_position, " rot: ", player.global_rotation_degrees)
	quit(0)
