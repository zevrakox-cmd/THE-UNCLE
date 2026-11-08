@tool
extends SceneTree

func _init():
	var scene = load("res://assets/player/arms/arms_rig.glb")
	if scene:
		var root = scene.instantiate()
		print("ARMS ROOT: ", root.name, " class=", root.get_class())
		_inspect(root, "  ")
	quit(0)

func _inspect(n: Node, prefix: String):
	print(prefix, n.name, " (", n.get_class(), ")")
	if n is AnimationPlayer:
		var anims = (n as AnimationPlayer).get_animation_list()
		print(prefix, "  ANIMATIONS (", anims.size(), "): ", anims)
	for c in n.get_children():
		_inspect(c, prefix + "  ")
