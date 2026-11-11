@tool
extends SceneTree

func _init() -> void:
	var scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = scene.instantiate()
	root.add_child(house)

	for i in range(10):
		await process_frame

	var hm = house.find_child("HouseModel", true, false)
	if hm:
		var count := 0
		var mis = hm.find_children("*", "MeshInstance3D", true, false)
		for mi in mis:
			if mi.mesh:
				for s in range(mi.mesh.get_surface_count()):
					var mat: Material = mi.get_surface_override_material(s)
					if mat is StandardMaterial3D and (mat as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
						count += 1
		print("[TEST_GLASS] Total transparent glass surfaces in HouseModel: ", count)
	quit(0)
