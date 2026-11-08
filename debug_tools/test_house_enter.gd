extends Node

var player: CharacterBody3D = null
var front_door: HouseDoor = null
var step := 0
var frame := 0

func _ready() -> void:
	print("--- TEST ENTERING HOUSE ---")
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	player = house.get_node_or_null("Player") as CharacterBody3D

	# Find front door
	for d in house.find_children("*", "HouseDoor", true, false):
		if d is HouseDoor and d.is_front_door:
			front_door = d
			break

	print("Player: ", player, " FrontDoor: ", front_door)

func _process(_delta: float) -> void:
	frame += 1

	match step:
		0:
			# Step 0: Open the door
			if frame == 10:
				if front_door:
					print("Opening front door...")
					front_door.interact()
				step = 1
				frame = 0
		1:
			# Step 1: Wait for door to swing open
			if frame == 35:
				_save_frame("house_door_opened.png")
				print("Saved house_door_opened.png")
				step = 2
				frame = 0
		2:
			# Step 2: Move player forward through the doorway
			# Player starts at (6, 1, 1.5). Front door is around Z=0.0. Hallway is Z < -2.2.
			if player:
				player.global_position.z -= 0.15 # walk forward
			if frame >= 40:
				_save_frame("house_hallway_inside.png")
				print("Saved house_hallway_inside.png. Player pos: ", player.global_position)
				step = 3
				get_tree().quit(0)

func _save_frame(filename: String) -> void:
	var vp := get_viewport()
	if vp:
		var img := vp.get_texture().get_image()
		if img:
			img.save_png("res://evidence/baseline/" + filename)
