extends Node

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	var house_model = house.get_node("HouseModel")
	var door_009 = house_model.get_node_or_null("Door_009")
	var out: Array[String] = []

	if door_009:
		out.append("Door_009 global_pos=%s global_rot=%s" % [str(door_009.global_position), str(door_009.global_rotation_degrees)])
		var hd = door_009.get_node_or_null("HouseDoor")
		if hd:
			out.append("HouseDoor col_layer=%d col_mask=%d is_open=%s locked=%s prompt=%s" % [hd.collision_layer, hd.collision_mask, hd.is_open, hd.locked, hd.get_prompt()])
			var col = hd.get_node_or_null("DoorCollision")
			if col:
				out.append("DoorCollision global_pos=%s shape_size=%s" % [str(col.global_position), str((col.shape as BoxShape3D).size)])

	var fa = FileAccess.open("res://debug_tools/door_009_inspect.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(out))
		fa.close()
	print("SAVED door_009_inspect.txt")
	get_tree().quit(0)
