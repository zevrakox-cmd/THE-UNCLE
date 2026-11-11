@tool
extends SceneTree

func _init() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.own_world_3d = true
	root.add_child(vp)

	var menu_scene: PackedScene = load("res://scenes/ui/main_menu.tscn")
	var menu = menu_scene.instantiate()
	vp.add_child(menu)

	for i in range(10):
		await process_frame

	var diorama = menu.find_child("Diorama", true, false)
	print("Diorama found: ", diorama)
	if diorama:
		var uncle = diorama.find_child("UncleNadeem", true, false)
		if uncle == null:
			uncle = diorama.find_child("UncleRavi", true, false)
		print("Uncle in diorama: ", uncle)
		if uncle:
			print("Uncle visible: ", uncle.visible)
			print("Uncle global_position: ", uncle.global_position)
			print("Uncle scale: ", uncle.scale)
			for mi in uncle.find_children("*", "MeshInstance3D", true, false):
				print("MeshInstance3D: ", mi.name, " visible=", mi.visible, " aabb=", mi.get_aabb(), " mat_override=", mi.material_override)
			for sk in uncle.find_children("*", "Skeleton3D", true, false):
				print("Skeleton3D: ", sk.name, " bone count=", sk.get_bone_count())
				var head = sk.find_bone("mixamorig_Head")
				if head != -1:
					print("Head pose rotation: ", sk.get_bone_pose_rotation(head))
			for ap in uncle.find_children("*", "AnimationPlayer", true, false):
				print("AnimationPlayer: ", ap.name, " is_playing=", ap.is_playing(), " current_anim=", ap.current_animation)

	quit(0)
