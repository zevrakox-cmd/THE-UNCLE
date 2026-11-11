extends SceneTree

var _frame = 0
var house: Node = null
var player: CharacterBody3D = null
var sqd: StoryQuestDirector = null
var door: HouseDoor = null

func _init() -> void:
	var house_packed := load("res://scenes/environment/house.tscn") as PackedScene
	house = house_packed.instantiate()
	root.add_child(house)
	sqd = house.get_node_or_null("StoryQuestDirector") as StoryQuestDirector
	player = house.get_node_or_null("Player") as CharacterBody3D

func _process(delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		# Find front door and set swing angle to -95.0
		for d in house.find_children("*", "HouseDoor", true, false):
			if d is HouseDoor and d.is_front_door:
				door = d
				d.open_angle = -95.0
				print("Found front door! Set open_angle = -95.0")
				break
		if sqd:
			sqd.interact_front_door_knock()
			if sqd.uncle_actor:
				sqd.uncle_actor.position = Vector3(2.04, 0.678, -2.85)
				sqd.uncle_actor.rotation_degrees = Vector3(0, 180.0, 0)
	
	if player:
		# Stand on porch looking through doorway
		player.global_position = Vector3(2.04, 0.744, -0.50)
		if "_pitch" in player:
			player.set("_pitch", deg_to_rad(-2.0))
		if "_yaw" in player:
			player.set("_yaw", deg_to_rad(0.0))
		var head = player.get_node_or_null("Head")
		if head:
			head.rotation = Vector3(deg_to_rad(-2.0), deg_to_rad(0.0), 0.0)
			
	if _frame == 180: # Door is open with -95.0 deg
		var vp = root.get_viewport()
		if vp:
			var img = vp.get_texture().get_image()
			if img:
				img.save_png("res://evidence/baseline/test_porch_door_inward.png")
				print("SAVED test_porch_door_inward.png!")
		quit(0)
		return true
	return false
