extends SceneTree

func _initialize() -> void:
	var f = FileAccess.open("debug_tools/assign_test.txt", FileAccess.WRITE)
	var house_scene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	root.add_child(house)
	var hm = house.get_node_or_null("HouseModel")
	var fl = hm.get_node_or_null("Flower_Table")
	f.store_line("Before assign: " + str(fl.position.z))
	fl.position.z = -7.75
	f.store_line("After assign: " + str(fl.position.z))
	f.close()
	quit(0)
