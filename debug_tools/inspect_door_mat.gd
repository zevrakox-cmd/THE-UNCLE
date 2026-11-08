extends Node

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	var hm = house.get_node_or_null("HouseModel")
	if hm:
		var front_door = hm.get_node_or_null("Door") as MeshInstance3D
		if front_door:
			print("Front door mesh found: ", front_door.name)
			print("Active material: ", front_door.get_active_material(0))
			if front_door.get_active_material(0) is StandardMaterial3D:
				var m: StandardMaterial3D = front_door.get_active_material(0)
				print("  Albedo color: ", m.albedo_color)
				print("  Albedo texture: ", m.albedo_texture)
				print("  Roughness: ", m.roughness)
			if front_door.material_override:
				print("  Material override: ", front_door.material_override)
	get_tree().quit(0)
