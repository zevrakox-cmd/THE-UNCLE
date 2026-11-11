@tool
extends SceneTree

func _init() -> void:
	var scene: PackedScene = load("res://assets/environment/house/Models/House.fbx")
	var root_node = scene.instantiate()
	var house_mesh: MeshInstance3D = root_node.find_child("House", true, false)
	if house_mesh and house_mesh.mesh:
		var mat: StandardMaterial3D = house_mesh.mesh.surface_get_material(10)
		if mat:
			print("House surface 10: name=", mat.resource_name, " transparency=", mat.transparency, " albedo=", mat.albedo_color)
	quit(0)
