extends SceneTree

var _frame = 0

func _init() -> void:
	var house_packed := load("res://scenes/environment/house.tscn") as PackedScene
	var house := house_packed.instantiate()
	root.add_child(house)

func _process(delta: float) -> bool:
	_frame += 1
	if _frame == 5:
		var space_state = root.get_world_3d().direct_space_state
		var query = PhysicsRayQueryParameters3D.create(Vector3(2.04, 2.0, -2.0), Vector3(2.04, -1.0, -2.0))
		var result = space_state.intersect_ray(query)
		if result:
			print("REAL FOYER FLOOR RAY HIT: ", result.collider.name, " pos: ", result.position)
			
		var q_porch = PhysicsRayQueryParameters3D.create(Vector3(2.04, 2.0, 0.5), Vector3(2.04, -1.0, 0.5))
		var res_porch = space_state.intersect_ray(q_porch)
		if res_porch:
			print("REAL PORCH FLOOR RAY HIT: ", res_porch.collider.name, " pos: ", res_porch.position)
		quit(0)
		return true
	return false
