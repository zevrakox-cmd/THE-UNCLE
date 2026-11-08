extends SceneTree

func _init():
	var h_scene = load("res://scenes/environment/house.tscn")
	var h = h_scene.instantiate()
	var hm = h.get_node("HouseModel")
	var d9 = hm.find_child("Door_009", true, false) as Node3D
	if d9:
		print("Door_009 name:", d9.name, " pos:", d9.position, " rot:", d9.rotation_degrees)
		if d9 is MeshInstance3D:
			print("Door_009 AABB:", (d9 as MeshInstance3D).mesh.get_aabb())
	# Check if there are other doors near back
	for c in hm.get_children():
		var ln = c.name.to_lower()
		if "door" in ln or "glass" in ln:
			print(c.name, " -> pos=", (c as Node3D).position)
	quit(0)
