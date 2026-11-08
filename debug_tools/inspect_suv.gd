extends Node

func _ready() -> void:
	var glb: PackedScene = load("res://assets/models/vehicles/suvinterior.glb")
	if glb:
		var car = glb.instantiate()
		print("SUV instantiated successfully!")
		for child in car.get_children():
			if child is MeshInstance3D:
				var aabb = child.mesh.get_aabb() if child.mesh else AABB()
				print("Child: ", child.name, " pos: ", child.position, " aabb: ", aabb)
		car.free()
	get_tree().quit(0)
