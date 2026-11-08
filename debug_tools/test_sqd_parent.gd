extends SceneTree

func _initialize() -> void:
	var f = FileAccess.open("debug_tools/sqd_parent_out.txt", FileAccess.WRITE)
	var house_scene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	root.add_child(house)
	var sqd = house.get_node_or_null("StoryQuestDirector")
	f.store_line("SQD parent: " + str(sqd.get_parent().name if sqd and sqd.get_parent() else "null"))
	var hm = sqd.get_parent().get_node_or_null("HouseModel") if (sqd and sqd.get_parent()) else null
	f.store_line("HM: " + str(hm))
	var fl = hm.get_node_or_null("Flower_Table") if hm else null
	f.store_line("FL: " + str(fl) + " pos.z=" + str(fl.position.z if fl else "null"))
	f.close()
	quit(0)
