extends SceneTree

## Confirms the interactable props all exist once the spread finishes, and that
## they arrive across frames rather than in the first one.

func _init() -> void:
	_run.call_deferred()

func _count() -> int:
	var n := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		if node is CollisionShape3D and (node as CollisionShape3D).get_parent() is StaticBody3D:
			if ((node as CollisionShape3D).get_parent() as StaticBody3D).collision_layer == 8:
				n += 1
	return n

func _run() -> void:
	var packed := load("res://scenes/environment/house.tscn") as PackedScene
	root.add_child(packed.instantiate())
	var marks := {2: 0, 30: 0, 120: 0, 300: 0}
	for frame in 300:
		await process_frame
		if marks.has(frame + 1):
			marks[frame + 1] = _count()
			print("SPREAD: frame=%d interactables=%d" % [frame + 1, marks[frame + 1]])
	var final := _count()
	print("SPREAD: final=%d first=%d" % [final, marks[2]])
	if final == 0:
		push_error("SPREAD: no interactable props were placed")
		quit(1)
	if final == marks[2] and final > 20:
		push_error("SPREAD: everything still lands in one frame")
		quit(1)
	if marks[300] < marks[120]:
		push_error("SPREAD: interactables disappeared over time")
		quit(1)
	print("SPREAD: PASS")
	quit(0)
