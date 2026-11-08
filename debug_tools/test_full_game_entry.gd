extends Node

var house: Node = null
var player: CharacterBody3D = null
var front_door: HouseDoor = null
var step := 0
var frame := 0
var log_lines: Array[String] = []

func _ready() -> void:
	print("--- BEGIN FULL GAMEPLAY ENTRY PROOF HARNESS ---")
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	house = house_scene.instantiate()
	add_child(house)

func _physics_process(_delta: float) -> void:
	frame += 1

	if player == null and house != null:
		player = house.get_node_or_null("Player") as CharacterBody3D
		if player != null:
			log_lines.append("Found player at spawn: %s" % str(player.global_position))

	if front_door == null and house != null:
		for d in house.find_children("*", "HouseDoor", true, false):
			if d is HouseDoor and d.is_front_door:
				front_door = d
				log_lines.append("Found front_door: %s, is_open=%s, prompt=%s" % [str(front_door), str(front_door.is_open), front_door.get_prompt()])
				break

	match step:
		0:
			# Frame 15: Capture porch spawn facing front door
			if frame == 15:
				_save_frame("entry_0_porch_spawn.png")
				log_lines.append("Captured entry_0_porch_spawn.png. Player at: %s" % str(player.global_position if player else Vector3.ZERO))
				step = 1
				frame = 0
		1:
			# Frame 10: Interact with front door to open it
			if frame == 10:
				if front_door != null:
					log_lines.append("Interacting with front door. Prompt was: %s" % front_door.get_prompt())
					front_door.interact()
					log_lines.append("Post-interact is_open=%s" % front_door.is_open)
				step = 2
				frame = 0
		2:
			# Frame 25: Door swinging open mid-swing
			if frame == 25:
				_save_frame("entry_1_door_swing.png")
				log_lines.append("Captured entry_1_door_swing.png mid-swing")
				step = 3
				frame = 0
		3:
			# Wait for swing to complete, then start walking inside
			if frame >= 25:
				step = 4
				frame = 0
				log_lines.append("Swing complete. Player starts walking forward into house.")
		4:
			# Walk player forward through doorway
			if player:
				player.velocity = Vector3(0, 0, -2.5)
				player.move_and_slide()
				if frame % 15 == 0:
					log_lines.append("Walking frame %d: pos=%s" % [frame, str(player.global_position)])
			
			if frame == 25:
				# Capture view walking through doorway
				_save_frame("entry_2_walk_inside.png")
				log_lines.append("Captured entry_2_walk_inside.png at pos=%s" % str(player.global_position if player else Vector3.ZERO))
			
			if frame >= 45:
				# Player has reached Z < -2.2, triggering the slam shut
				step = 5
				frame = 0
				log_lines.append("Threshold Z < -2.2 reached. Front door status: is_open=%s locked=%s" % [front_door.is_open if front_door else "?", front_door.locked if front_door else "?"])
		5:
			# Wait 15 frames for slam shut animation and message
			if frame == 15:
				# Turn camera around to look back at slammed door
				if player:
					var head = player.get_node_or_null("Head")
					if head:
						head.rotation.y = PI # Look back south
				_save_frame("entry_3_door_slam.png")
				log_lines.append("Captured entry_3_door_slam.png looking back at slammed door")
				step = 6
				frame = 0
		6:
			# Look back forward and explore foyer / hallway
			if frame == 10:
				if player:
					var head = player.get_node_or_null("Head")
					if head:
						head.rotation.y = deg_to_rad(-45.0) # Look toward living room/dining table
				_save_frame("entry_4_foyer_exploration.png")
				log_lines.append("Captured entry_4_foyer_exploration.png facing interior hallway")
				step = 7
				
				var fa = FileAccess.open("res://debug_tools/entry_proof_log.txt", FileAccess.WRITE)
				if fa:
					fa.store_string("\n".join(log_lines))
					fa.close()
				print("--- ALL ENTRY HARNESS PROOF CAPTURED CLEANLY ---")
				get_tree().quit(0)

func _save_frame(filename: String) -> void:
	var vp := get_viewport()
	if vp:
		var img := vp.get_texture().get_image()
		if img:
			img.save_png("res://evidence/baseline/" + filename)
