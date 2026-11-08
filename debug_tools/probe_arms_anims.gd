extends SceneTree

func _initialize() -> void:
	var res: PackedScene = load("res://assets/player/arms/arms_rig.glb")
	if res == null:
		print("arms_rig.glb not found")
		quit(1)
		return
	var inst = res.instantiate()
	root.add_child(inst)
	var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
	if ap:
		print("Animations in arms_rig:")
		for anim_name in ap.get_animation_list():
			print(" - ", anim_name)
	else:
		print("No AnimationPlayer found in arms_rig")
	quit(0)
