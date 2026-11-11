extends SceneTree

func _init() -> void:
	var house_packed := load("res://scenes/environment/house.tscn") as PackedScene
	var house := house_packed.instantiate()
	root.add_child(house)
	var sqd = house.get_node_or_null("StoryQuestDirector") as StoryQuestDirector
	
	if sqd and sqd.uncle_actor:
		print("Uncle actor: ", sqd.uncle_actor.name)
		print("Uncle position: ", sqd.uncle_actor.position)
		print("Uncle global_position: ", sqd.uncle_actor.global_position)
		print("Uncle scale: ", sqd.uncle_actor.scale)
		print("Uncle rotation: ", sqd.uncle_actor.rotation_degrees)
		for c in sqd.uncle_actor.find_children("*", "VisualInstance3D", true, false):
			print("Uncle visual: ", c.name, " aabb: ", c.get_aabb(), " gpos: ", c.global_position)

	quit(0)
