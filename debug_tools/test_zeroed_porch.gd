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
				# Stand Uncle at Y = 0.704 on the foyer floor
				sqd.uncle_actor.position = Vector3(2.04, 0.704, -2.20)
				sqd.uncle_actor.rotation_degrees = Vector3(0, 180.0, 0)
	
	if player:
		player.rotation_degrees = Vector3.ZERO
		# Stand on porch deck at Y = 1.102, Z = 0.50
		player.global_position = Vector3(2.04, 1.102, 0.50)
		if "_pitch" in player:
			player.set("_pitch", deg_to_rad(-6.0))
		var head = player.get_node_or_null("Head")
		if head:
			head.rotation = Vector3(deg_to_rad(-6.0), 0.0, 0.0)
			
	if _frame == 180: # 3.0s after knock: door is open
		var vp = root.get_viewport()
		if vp:
			var img = vp.get_texture().get_image()
			if img:
				img.save_png("res://evidence/baseline/test_porch_deck_corrected.png")
				print("SAVED test_porch_deck_corrected.png!")
		quit(0)
		return true
	return false
