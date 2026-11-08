@tool
extends SceneTree

func _init():
	var scene = load("res://assets/player/arms/arms_rig.glb")
	if scene:
		var root = scene.instantiate()
		var mesh_node = root.find_child("ArmsMesh", true, false) as MeshInstance3D
		if mesh_node and mesh_node.mesh:
			var aabb = mesh_node.mesh.get_aabb()
			print("ARMS AABB: pos=", aabb.position, " size=", aabb.size)
			print("ARMS MESH XFORM: pos=", mesh_node.position, " rot=", mesh_node.rotation, " scale=", mesh_node.scale)
	quit(0)
