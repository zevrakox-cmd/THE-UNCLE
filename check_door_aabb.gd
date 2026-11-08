@tool
extends SceneTree

func _init():
	var scene = load("res://assets/environment/house/Models/House.fbx")
	if scene:
		var root = scene.instantiate()
		for dname in ["Door", "Door_008", "Door_009", "Door_001", "Door_002", "Door_003", "Door_004", "Door_005", "Door_006"]:
			var dnode = root.find_child(dname, true, false)
			if dnode and dnode is MeshInstance3D and dnode.mesh:
				var aabb: AABB = dnode.mesh.get_aabb()
				print("DOOR ", dname, ": pos=", dnode.position, " rot=", dnode.rotation, " scale=", dnode.scale, " aabb.pos=", aabb.position, " aabb.size=", aabb.size)
	quit(0)
