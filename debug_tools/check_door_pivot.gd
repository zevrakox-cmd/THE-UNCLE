extends Node

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	var hm = house.get_node_or_null("HouseModel")
	if hm:
		var door = hm.get_node_or_null("Door") as MeshInstance3D
		if door:
			print("Door mesh: ", door.name)
			print("Door transform: ", door.transform)
			print("Door AABB: ", door.get_aabb())
			print("Door global position: ", door.global_position)
	get_tree().quit(0)
