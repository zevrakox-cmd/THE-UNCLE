extends Node

func _ready() -> void:
	print("--- INSPECT HOUSE RENDERING ---")
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	# Check lights in house
	var lights := house.find_children("*", "Light3D", true, false)
	print("Total lights in house: ", lights.size())
	for l in lights:
		if l is Light3D:
			print("  Light: ", l.name, " type=", l.get_class(), " energy=", l.light_energy, " visible=", l.visible, " pos=", l.global_position)

	# Check world environment
	var envs := house.find_children("*", "WorldEnvironment", true, false)
	print("Total WorldEnvironments: ", envs.size())
	for we in envs:
		if we is WorldEnvironment and we.environment:
			var env = we.environment
			print("  Env: bg_mode=", env.background_mode, " amb_src=", env.ambient_light_source, " amb_energy=", env.ambient_light_energy, " amb_color=", env.ambient_light_color)

	# Check HouseModel structure
	var hm = house.get_node_or_null("HouseModel")
	if hm:
		print("HouseModel found. Children: ", hm.get_child_count())
		var mesh_count := 0
		var null_mat_count := 0
		var zero_alpha_count := 0
		for c in hm.find_children("*", "MeshInstance3D", true, false):
			mesh_count += 1
			if c is MeshInstance3D:
				var mat = c.get_active_material(0)
				if mat == null:
					null_mat_count += 1
				elif mat is StandardMaterial3D:
					if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and mat.albedo_color.a < 0.1:
						zero_alpha_count += 1
		print("HouseModel meshes: ", mesh_count, " null_mat: ", null_mat_count, " zero_alpha: ", zero_alpha_count)

	# Check Player spawn position
	var player = house.get_node_or_null("Player")
	if player:
		print("Player found at pos: ", player.global_position, " visible=", player.visible)

	get_tree().quit(0)
