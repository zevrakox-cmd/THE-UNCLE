extends SceneTree

func _init() -> void:
	var house_packed := load("res://scenes/environment/house.tscn") as PackedScene
	var house := house_packed.instantiate()
	root.add_child(house)
	
	var hm = house.get_node_or_null("HouseModel")
	if hm:
		print("HouseModel children count: ", hm.get_child_count())
		for child in hm.get_children():
			if "door" in child.name.to_lower():
				print("Child: ", child.name, " pos: ", child.position, " gpos: ", child.global_position)
	quit(0)
