extends SceneTree

var _frame = 0
var house: Node = null
var player: CharacterBody3D = null
var sqd: StoryQuestDirector = null

func _init() -> void:
	var house_packed := load("res://scenes/environment/house.tscn") as PackedScene
	house = house_packed.instantiate()
	root.add_child(house)
	sqd = house.get_node_or_null("StoryQuestDirector") as StoryQuestDirector
	player = house.get_node_or_null("Player") as CharacterBody3D

func _process(delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		# Trigger door knock and open
		if sqd:
			sqd.interact_front_door_knock()
	
	if _frame >= 30 and player:
		# Position player on porch looking at Uncle through the open doorway
		player.global_position = Vector3(2.10, 0.744, -0.70)
		var head = player.get_node_or_null("Head")
		if head:
			head.rotation = Vector3(deg_to_rad(-2.0), deg_to_rad(-5.0), 0.0)
		if "_pitch" in player:
			player.set("_pitch", deg_to_rad(-2.0))
		if "_yaw" in player:
			player.set("_yaw", deg_to_rad(-5.0))
	
	if _frame == 60:
		var vp = root.get_viewport()
		if vp:
			var img = vp.get_texture().get_image()
			if img:
				img.save_png("res://evidence/baseline/test_porch_greeting_view.png")
				print("SAVED test_porch_greeting_view.png!")
		quit(0)
		return true
	return false
