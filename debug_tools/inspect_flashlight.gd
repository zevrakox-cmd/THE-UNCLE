extends SceneTree

func _init():
	var fl = load("res://assets/player/flashlight/FlashLight_001.glb")
	if fl:
		var inst = fl.instantiate()
		print("FlashLight_001 root:", inst.name)
		for c in inst.get_children():
			print("Child:", c.name, " type:", c.get_class())
			if c is MeshInstance3D:
				var aabb = (c as MeshInstance3D).mesh.get_aabb()
				print("  AABB size:", aabb.size, " center:", aabb.get_center())
	quit(0)
