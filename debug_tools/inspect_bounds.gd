@tool
extends SceneTree

func _init() -> void:
	var packed: PackedScene = load('res://scenes/environment/house.tscn')
	var scene = packed.instantiate()
	root.add_child(scene)
	
	var hm: Node3D = scene.get_node_or_null('HouseModel')
	if hm:
		var min_v = Vector3(1e9, 1e9, 1e9)
		var max_v = Vector3(-1e9, -1e9, -1e9)
		var count = 0
		var meshes: Array[MeshInstance3D] = []
		_find_meshes(hm, meshes)
		for m in meshes:
			var aabb = m.global_transform * m.get_aabb()
			min_v = min_v.min(aabb.position)
			max_v = max_v.max(aabb.position + aabb.size)
			count += 1
		print('HouseModel total meshes: ', count)
		print('HouseModel bounds MIN: ', min_v, ' MAX: ', max_v)
	
	quit(0)

func _find_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		_find_meshes(child, out)
