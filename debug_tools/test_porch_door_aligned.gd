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
		if sqd:
			sqd.interact_front_door_knock()
			if sqd.uncle_actor:
				sqd.uncle_actor.position = Vector3(1.70, 0.678, -2.85)
				sqd.uncle_actor.rotation_degrees = Vector3(0, 180.0, 0)
	
	if player:
		# Stand on porch at X=2.04, Y=0.744, Z=-0.5 looking at Uncle
		player.global_position = Vector3(2.04, 0.744, -0.50)
		if "_pitch" in player:
			player.set("_pitch", deg_to_rad(-2.0))
		if "_yaw" in player:
			player.set("_yaw", deg_to_rad(6.0))
		var head = player.get_node_or_null("Head")
		if head:
			head.rotation = Vector3(deg_to_rad(-2.0), deg_to_rad(6.0), 0.0)
			
	if _frame == 180: # Door is open, Uncle is greeting
		var vp = root.get_viewport()
		if vp:
			var img = vp.get_texture().get_image()
			if img:
				img.save_png("res://evidence/baseline/test_porch_door_open_centered.png")
				print("SAVED test_porch_door_open_centered.png!")
		quit(0)
		return true
	return false
