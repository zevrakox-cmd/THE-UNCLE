extends Node3D

func _ready() -> void:
	var suv_scene: PackedScene = load("res://assets/models/vehicles/suvinterior.glb")
	if suv_scene == null:
		print("FAILED to load suvinterior.glb")
		get_tree().quit(1)
		return
	var suv = suv_scene.instantiate()
	add_child(suv)
	suv.rotation_degrees.y = 180.0
	print("SUV loaded and instantiated successfully!")
	
	var fl: Node3D = suv.get_node_or_null("FLWheel") as Node3D
	var fr: Node3D = suv.get_node_or_null("FRWheel") as Node3D
	var rl: Node3D = suv.get_node_or_null("RLWheel") as Node3D
	var rr: Node3D = suv.get_node_or_null("RRWheel") as Node3D
	var ldoor: Node3D = suv.get_node_or_null("LDoor") as Node3D
	var sw: Node3D = suv.get_node_or_null("SteeringWheel") as Node3D
	
	print("Wheels found: FL=%s, FR=%s, RL=%s, RR=%s" % [fl != null, fr != null, rl != null, rr != null])
	print("LDoor found=%s, SteeringWheel found=%s" % [ldoor != null, sw != null])
	
	if ldoor:
		print("LDoor base rot: ", ldoor.rotation_degrees)
	get_tree().quit(0)
