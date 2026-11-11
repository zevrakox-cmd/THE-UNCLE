extends SceneTree

func _init():
	var scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = scene.instantiate()
	root.add_child(house)
	
	print("--- PROBING RUNTIME LIGHTS IN HOUSE ---")
	var count = 0
	for c in house.find_children("*", "Light3D", true, false):
		var l: Light3D = c as Light3D
		print("%s (%s): energy=%0.3f, range=%0.2f, color=%s, pos=%s, shadows=%s, visible=%s" % [
			l.name, l.get_class(), l.light_energy,
			l.omni_range if l is OmniLight3D else -1.0,
			l.light_color, l.global_position, l.shadow_enabled, l.visible
		])
		count += 1
	print("Total lights: ", count)
	
	var env: WorldEnvironment = house.find_child("Environment", true, false) as WorldEnvironment
	if env and env.environment:
		var e = env.environment
		print("--- WORLD ENVIRONMENT ---")
		print("ambient_light_source: ", e.ambient_light_source)
		print("ambient_light_color: ", e.ambient_light_color)
		print("ambient_light_energy: ", e.ambient_light_energy)
		print("tonemap_mode: ", e.tonemap_mode)
		print("tonemap_exposure: ", e.tonemap_exposure)
	quit()
