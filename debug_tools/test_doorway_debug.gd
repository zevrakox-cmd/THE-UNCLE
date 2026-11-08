extends Node

var player: CharacterBody3D = null
var front_door: HouseDoor = null
var step := 0
var frame := 0
var log_lines: Array[String] = []

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	player = house.get_node_or_null("Player") as CharacterBody3D
	if player:
		# Centered on doorway (X in [1.58, 2.52], center=2.05), standing on porch floor (Y=0.72)
		player.global_position = Vector3(2.05, 0.72, 0.8)

func _physics_process(_delta: float) -> void:
	frame += 1

	if front_door == null:
		var house = get_child(0)
		if house:
			for d in house.find_children("*", "HouseDoor", true, false):
				if d is HouseDoor and d.is_front_door:
					front_door = d
					log_lines.append("Found front_door on frame %d: %s" % [frame, str(front_door)])
					break

	match step:
		0:
			if frame >= 5 and front_door != null:
				log_lines.append("Step 0: Opening front door. Pre-interact is_open: %s, layer: %d" % [front_door.is_open, front_door.collision_layer])
				front_door.interact()
				log_lines.append("Step 0: Post-interact is_open: %s, layer: %d" % [front_door.is_open, front_door.collision_layer])
				step = 1
				frame = 0
		1:
			# Wait 45 frames for door to swing open fully
			if frame >= 45:
				step = 2
				frame = 0
				log_lines.append("Step 1 -> 2: Door swing done. is_open: %s, layer: %d, player_pos: %s" % [front_door.is_open, front_door.collision_layer, str(player.global_position if player else Vector3.ZERO)])
		2:
			if player:
				player.velocity = Vector3(0, 0, -2.5)
				player.move_and_slide()
				if player.get_slide_collision_count() > 0:
					for i in range(player.get_slide_collision_count()):
						var col := player.get_slide_collision(i)
						var obj = col.get_collider()
						var sub_name: String = "unknown"
						if obj is CollisionObject3D:
							var shape_idx: int = col.get_collider_shape_index()
							var owner_id = obj.shape_find_owner(shape_idx)
							var owner_node = obj.shape_owner_get_owner(owner_id)
							if owner_node:
								sub_name = owner_node.name
						log_lines.append("Walk frame %d Hit: name=%s sub=%s class=%s layer=%s norm=%s pos=%s" % [
							frame,
							obj.name if obj else "null",
							sub_name,
							obj.get_class() if obj else "null",
							str(obj.get("collision_layer") if obj and "collision_layer" in obj else "n/a"),
							str(col.get_normal()),
							str(player.global_position)
						])
				if frame % 10 == 0:
					log_lines.append("Walking frame %d: player pos=%s" % [frame, str(player.global_position)])

			if frame >= 90:
				step = 3
				log_lines.append("Finished walk. Final player pos: %s" % str(player.global_position if player else Vector3.ZERO))
				
				# Capture view inside hallway
				var vp := get_viewport()
				if vp:
					var img := vp.get_texture().get_image()
					if img:
						img.save_png("res://evidence/baseline/walkthrough_hallway_open.png")
						log_lines.append("Saved walkthrough_hallway_open.png")

				var fa = FileAccess.open("res://debug_tools/hit_result.txt", FileAccess.WRITE)
				if fa:
					fa.store_string("\n".join(log_lines))
					fa.close()
				get_tree().quit(0)


