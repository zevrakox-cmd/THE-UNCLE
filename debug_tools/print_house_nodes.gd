extends SceneTree

func _init() -> void:
	var house_res: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_res.instantiate()
	root.add_child(house)
	
	for i in range(5):
		await process_frame
		
	var hm = house.find_child("HouseModel", true, false)
	if hm:
		print("HouseModel children count: ", hm.get_child_count())
		for c in hm.get_children():
			var nm: String = c.name.to_lower()
			if "chair" in nm or "table" in nm or "flower" in nm or "dining" in nm or "desk" in nm:
				print("Child: ", c.name, " pos: ", c.position, " global_pos: ", c.global_position)
	quit(0)
