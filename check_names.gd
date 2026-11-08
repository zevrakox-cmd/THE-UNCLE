@tool
extends SceneTree

func _init():
	var scene = load("res://assets/environment/house/Models/House.fbx")
	if scene:
		var root = scene.instantiate()
		var names = []
		_collect(root, names)
		var frames = []
		var doors = []
		for n in names:
			var ln = n.to_lower()
			if "frame" in ln:
				frames.append(n)
			if "door" in ln:
				doors.append(n)
		print("FOUND FRAMES count: ", frames.size(), " -> ", frames)
		print("FOUND DOORS count: ", doors.size(), " -> ", doors)
	quit(0)

func _collect(node: Node, arr: Array):
	arr.append(node.name)
	for c in node.get_children():
		_collect(c, arr)
