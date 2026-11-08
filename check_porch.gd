@tool
extends SceneTree

func _init():
	var scene = load("res://assets/environment/house/Models/House.fbx")
	if scene:
		var root = scene.instantiate()
		for c in root.get_children():
			if c is MeshInstance3D and c.mesh:
				var ln = c.name.to_lower()
				if "floor" in ln or "home" in ln or "stair" in ln or "step" in ln:
					var aabb: AABB = c.mesh.get_aabb()
					# Check if it has geometry near Z = 0
					var wb: AABB = c.transform * aabb
					if wb.position.z + wb.size.z > -3.0 and wb.position.z < 2.0:
						print("PORCH/ENTRY MESH: ", c.name, " pos=", c.position, " rot=", c.rotation, " wb.pos=", wb.position, " wb.size=", wb.size)
	quit(0)
