extends Node

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	var hm = house.get_node_or_null("HouseModel")
	var lines: Array[String] = []
	if hm:
		for child in hm.get_children():
			lines.append(child.name + " => " + str(child.position))
	var fa = FileAccess.open("res://debug_tools/all_house_names.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(lines))
		fa.close()
	get_tree().quit(0)
