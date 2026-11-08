extends SceneTree

func _init() -> void:
	var p = load("res://assets/player/arms/arms_rig.glb") as PackedScene
	var inst = p.instantiate()
	root.add_child(inst)
	print("Instantiated arms_rig.glb:")
	_dump(inst, "")
	
	var ap: AnimationPlayer = null
	var skel: Skeleton3D = null
	for c in inst.find_children("*"):
		if c is AnimationPlayer:
			ap = c
		if c is Skeleton3D:
			skel = c
			
	if ap:
		print("\nAnimations:")
		for anim in ap.get_animation_list():
			var a = ap.get_animation(anim)
			print("  - ", anim, " (len: ", a.length, " loop: ", a.loop_mode, ")")
			
	if skel:
		print("\nBones:")
		for i in range(skel.get_bone_count()):
			var bname = skel.get_bone_name(i)
			var parent_idx = skel.get_bone_parent(i)
			var parent_name = skel.get_bone_name(parent_idx) if parent_idx >= 0 else "ROOT"
			var rest = skel.get_bone_rest(i)
			print("  [%02d] %s (parent: %s) pos=%v rot_deg=%v" % [i, bname, parent_name, rest.origin, rest.basis.get_euler() * 180.0 / PI])
			
	quit(0)

func _dump(node: Node, indent: String) -> void:
	print(indent, "- ", node.name, " (", node.get_class(), ")")
	if node is Node3D:
		print(indent, "  pos: ", node.position, " rot: ", node.rotation_degrees, " scale: ", node.scale)
	if node is VisualInstance3D and node.has_method("get_aabb"):
		print(indent, "  aabb: ", node.get_aabb())
	for c in node.get_children():
		_dump(c, indent + "  ")
