@tool
extends SceneTree

func _init() -> void:
	var packed: PackedScene = load('res://scenes/environment/house.tscn')
	var scene = packed.instantiate()
	root.add_child(scene)
	
	var hm: Node3D = scene.get_node_or_null('HouseModel')
	if hm:
		print('HouseModel transform: ', hm.transform)
		print('HouseModel scale: ', hm.scale)
		for c in hm.get_children():
			if c is Node3D:
				print('Child: ', c.name, ' scale: ', c.scale, ' pos: ', c.position)
				for gc in c.get_children():
					if gc is MeshInstance3D:
						print('  Grandchild Mesh: ', gc.name, ' gtrans: ', gc.global_transform, ' aabb: ', gc.get_aabb())
						break
				break
	quit(0)
