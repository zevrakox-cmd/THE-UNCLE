extends SceneTree

func _initialize() -> void:
	var f = FileAccess.open("debug_tools/flower_check.txt", FileAccess.WRITE)
	var house_scene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	root.add_child(house)
	var hm = house.get_node_or_null("HouseModel")
	var fl = hm.get_node_or_null("Flower_Table")
	f.store_line("Flower_Table: " + str(fl) + " pos.z=" + str(fl.position.z if fl else 0) + " scale=" + str(fl.scale if fl else 0))
	f.close()
	quit(0)
