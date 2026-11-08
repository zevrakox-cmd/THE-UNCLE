extends SceneTree

func _init():
	var arms = load("res://assets/player/arms/arms_rig.glb")
	if arms:
		var inst = arms.instantiate()
		print("Arms root:", inst.name)
		var ap: AnimationPlayer = null
		for c in inst.get_children():
			print("Arms child:", c.name, " (", c.get_class(), ")")
			if c is AnimationPlayer:
				ap = c
		if ap != null:
			print("Animation list:")
			for anim in ap.get_animation_list():
				print("  - ", anim)
	quit(0)
