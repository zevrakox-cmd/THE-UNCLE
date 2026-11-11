extends SceneTree

func _init() -> void:
	var house_packed := load("res://scenes/environment/house.tscn") as PackedScene
	var house := house_packed.instantiate()
	root.add_child(house)
	
	var player = house.get_node_or_null("Player") as CharacterBody3D
	var sqd = house.get_node_or_null("StoryQuestDirector") as StoryQuestDirector
	
	# Check where Door mesh actually is in world space
	for c in house.find_children("*", "MeshInstance3D", true, false):
		if c.name == "Door":
			print("Door MeshInstance3D: ", c.get_path())
			print("  global_pos: ", c.global_position)
			print("  global_basis: ", c.global_transform.basis)
			var aabb = c.get_aabb()
			print("  local aabb: ", aabb)
			var world_center = c.to_global(aabb.get_center())
			print("  world_center: ", world_center)
			
	quit(0)
