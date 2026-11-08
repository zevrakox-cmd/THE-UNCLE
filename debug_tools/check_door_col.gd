extends Node

func _ready() -> void:
	var lines: Array[String] = []
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	await get_tree().process_frame
	await get_tree().process_frame

	var front_door: HouseDoor = null
	for d in house.find_children("*", "HouseDoor", true, false):
		if d is HouseDoor and d.is_front_door:
			front_door = d
			break

	lines.append("BEFORE INTERACT:")
	lines.append("  front_door: %s" % str(front_door))
	if front_door:
		lines.append("  is_open: %s" % str(front_door.is_open))
		lines.append("  collision_layer: %d" % front_door.collision_layer)
		lines.append("  blocking_player: %s" % str(front_door.is_blocking_player()))

		front_door.interact()

		lines.append("AFTER INTERACT:")
		lines.append("  is_open: %s" % str(front_door.is_open))
		lines.append("  collision_layer: %d" % front_door.collision_layer)
		lines.append("  blocking_player: %s" % str(front_door.is_blocking_player()))

		var col = front_door.get_node_or_null("DoorCollision") as CollisionShape3D
		if col:
			lines.append("  DoorCollision disabled: %s" % str(col.disabled))
			lines.append("  DoorCollision global_transform: %s" % str(col.global_transform))
			lines.append("  DoorCollision shape: %s" % str(col.shape))
			if col.shape is BoxShape3D:
				lines.append("  Box size: %s" % str((col.shape as BoxShape3D).size))
	
	var fa = FileAccess.open("res://debug_tools/door_col_result.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(lines))
		fa.close()
	get_tree().quit(0)
