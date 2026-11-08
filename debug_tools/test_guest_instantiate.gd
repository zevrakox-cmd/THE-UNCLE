extends SceneTree

func _initialize() -> void:
	print("Testing Guest.tscn state change to PATROL...")
	var scene: PackedScene = load("res://scenes/enemy/Guest.tscn")
	var inst = scene.instantiate()
	root.add_child(inst)
	inst.global_position = Vector3(4.55, 0.55, -6.05)
	inst.state = 1 # PATROL
	print("SUCCESS: State set to PATROL. State: ", inst.state)
	quit(0)
