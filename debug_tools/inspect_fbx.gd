@tool
extends SceneTree

func _init() -> void:
	var fbx: PackedScene = load('res://assets/environment/house/Models/House.fbx')
	var inst = fbx.instantiate()
	print('House.fbx root name: ', inst.name)
	print('House.fbx children count: ', inst.get_child_count())
	for i in range(mini(inst.get_child_count(), 20)):
		var c = inst.get_child(i)
		print('Child ', i, ': ', c.name, ' type: ', c.get_class(), ' pos: ', c.position if c is Node3D else '', ' scale: ', c.scale if c is Node3D else '')
	quit(0)
