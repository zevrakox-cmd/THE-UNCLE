extends SceneTree

func _init():
	var h_scene = load("res://scenes/environment/house.tscn")
	var h = h_scene.instantiate()
	var hm = h.get_node("HouseModel")
	var d = hm.find_child("Door", true, false) as Node3D
	if d:
		print("Door global pos in HouseModel:", hm.global_transform * d.position)
		print("Door local pos in HouseModel:", d.position)
	var kd = h.get_node_or_null("KnockingDoor") as Node3D
	if kd:
		print("KnockingDoor global pos:", kd.position)
	quit(0)
