extends Node

func _ready() -> void:
	for p in ["res://assets/animations/guest_idle.glb", "res://assets/animations/guest_walk.glb"]:
		var res: PackedScene = load(p)
		if res:
			var inst = res.instantiate()
			print("=== %s ===" % p)
			var ap = inst.find_children("*", "AnimationPlayer", true, false)
			for a in ap:
				if a is AnimationPlayer:
					print("AnimationPlayer: %s has anims: %s" % [a.name, str(a.get_animation_list())])
	get_tree().quit(0)
