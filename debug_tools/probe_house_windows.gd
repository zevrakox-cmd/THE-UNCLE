@tool
extends SceneTree

func _init() -> void:
	var scene: PackedScene = load("res://assets/environment/house/Models/House.fbx")
	var root_node = scene.instantiate()
	var mis = root_node.find_children("*", "MeshInstance3D", true, false)
	print("Total MeshInstance3Ds in House.fbx: ", mis.size())

	for mi in mis:
		var m: Mesh = mi.mesh
		if m != null:
			for s in range(m.get_surface_count()):
				var mat: Material = m.surface_get_material(s)
				var mat_name := mat.resource_name if mat else "null"
				var m_name: String = mi.name.to_lower()
				if "win" in m_name or "glass" in m_name or "glass" in mat_name.to_lower() or "win" in mat_name.to_lower():
					print("FOUND: Mesh=", mi.name, " Surface=", s, " Mat=", mat_name, " Class=", mat.get_class() if mat else "null")
	quit(0)
