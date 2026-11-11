@tool
extends SceneTree

func _init() -> void:
	var path := "res://assets/characters/Uncle_Ravi.fbx"
	var scene: PackedScene = load(path)
	print("Uncle_Ravi.fbx loaded: ", scene)
	if scene:
		var inst: Node = scene.instantiate()
		for n in inst.find_children("*", "MeshInstance3D", true, false):
			print("MeshInstance3D: ", n.name, " transform: ", (n as Node3D).transform)
		for s in inst.find_children("*", "Skeleton3D", true, false):
			print("Skeleton3D: ", s.name, " transform: ", (s as Node3D).transform)
		inst.free()
	quit(0)
