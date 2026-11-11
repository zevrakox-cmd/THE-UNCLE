@tool
extends SceneTree

func _init() -> void:
	var scene: PackedScene = load("res://assets/environment/house/Models/House.fbx")
	var root_node = scene.instantiate()
	for name in ["Glass", "Glass_001", "Glass_003", "Glass_004", "Glass_005", "Glass_006", "Glass_007", "Glass_008"]:
		var mi: MeshInstance3D = root_node.find_child(name, true, false)
		if mi and mi.mesh:
			var mat: StandardMaterial3D = mi.mesh.surface_get_material(0)
			if mat:
				print(name, ": transparency=", mat.transparency, " albedo=", mat.albedo_color, " roughness=", mat.roughness)
	quit(0)
