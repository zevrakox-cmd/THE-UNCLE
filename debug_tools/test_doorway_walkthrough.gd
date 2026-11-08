extends Node

var player: CharacterBody3D = null
var front_door: HouseDoor = null
var step := 0
var frame := 0

func _ready() -> void:
	print("--- TEST DOORWAY WALKTHROUGH ---")
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	await get_tree().process_frame
	await get_tree().process_frame

	player = house.get_node_or_null("Player") as CharacterBody3D
	if player:
		player.global_position = Vector3(2.49, 0.45, 0.8)

	for d in house.find_children("*", "HouseDoor", true, false):
		if d is HouseDoor and d.is_front_door:
			front_door = d
			break

	print("Player: ", player.global_position if player else null, " FrontDoor: ", front_door)

func _physics_process(_delta: float) -> void:
	frame += 1

	match step:
		0:
			# Open front door
			if frame == 10:
				if front_door:
					print("Interacting with front door...")
					front_door.interact()
				step = 1
				frame = 0
		1:
			# Wait for door to swing open (30 frames)
			if frame >= 30:
				step = 2
				frame = 0
				print("Starting walk through doorway...")
		2:
			# Walk player forward using move_and_slide
			if player:
				player.velocity = Vector3(0, 0, -2.5) # walk at 2.5 m/s into house
				player.move_and_slide()
				if frame % 10 == 0:
					print("Player pos: ", player.global_position, " on_floor=", player.is_on_floor(), " slide_count=", player.get_slide_collision_count())
					for i in range(player.get_slide_collision_count()):
						var col := player.get_slide_collision(i)
						print("  Colliding with: ", col.get_collider().name)

			if frame >= 60:
				# Capture view inside hallway
				_save_frame("walkthrough_hallway.png")
				print("Saved walkthrough_hallway.png at pos: ", player.global_position)
				step = 3
				get_tree().quit(0)

func _save_frame(filename: String) -> void:
	var vp := get_viewport()
	if vp:
		var img := vp.get_texture().get_image()
		if img:
			img.save_png("res://evidence/baseline/" + filename)
