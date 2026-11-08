extends SceneTree

func _initialize() -> void:
	var f = FileAccess.open("debug_tools/house_load_log.txt", FileAccess.WRITE)
	var house_scene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	root.add_child(house)
	f.store_line("House instantiated cleanly with " + str(house.get_child_count()) + " children")
	var sqd = house.get_node_or_null("StoryQuestDirector")
	f.store_line("SQD: " + str(sqd) + " current_stage: " + str(sqd.current_stage))
	f.store_line("Door key light: " + str(house.get_node_or_null("DoorGreetingKeyLight")))
	f.store_line("Dining key light: " + str(house.get_node_or_null("UncleDiningKeyLight")))
	f.close()
	quit(0)
