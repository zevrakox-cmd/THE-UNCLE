extends SceneTree

func _initialize() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	root.add_child(house)
	for c in house.get_children():
		print(" - ", c.name, " (", c.get_class(), ")")
	var sqd = house.get_node_or_null("StoryQuestDirector")
	print("sqd: ", sqd)
	quit(0)
