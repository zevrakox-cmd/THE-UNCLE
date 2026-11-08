extends SceneTree

## Is the spawn capsule inside the front-door prop's collider? The answer picks
## the fix: move the spawn, or shrink/remove the visual's collision.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var packed := load("res://scenes/environment/house.tscn") as PackedScene
	var house := packed.instantiate()
	root.add_child(house)
	current_scene = house
	var guest := house.get_node_or_null("Guest")
	if guest != null:
		guest.process_mode = Node.PROCESS_MODE_DISABLED
	for frame in 90:
		await physics_frame
	var player := house.get_node("Player") as CharacterBody3D
	var body := house.get_node_or_null("RoomBuilder/FrontDoorVisual") as StaticBody3D
	print("SPAWN: player=%s velocity=%s" % [player.global_position, player.velocity])
	var col := player.get_node("Collision") as CollisionShape3D
	var capsule := col.shape as CapsuleShape3D
	var p_min := player.global_position + Vector3(-capsule.radius, -capsule.height * 0.5, -capsule.radius)
	var p_max := player.global_position + Vector3(capsule.radius, capsule.height * 0.5, capsule.radius)
	print("SPAWN: player_aabb min=%s max=%s" % [p_min, p_max])
	if body != null:
		var dcol: CollisionShape3D = null
		for c in body.get_children():
			if c is CollisionShape3D:
				dcol = c
				break
		var dbox := (dcol.shape as BoxShape3D).size
		var center: Vector3 = body.global_transform * dcol.position
		print("SPAWN: door center=%s size=%s" % [center, dbox])
		var d_min := center - dbox * 0.5
		var d_max := center + dbox * 0.5
		var overlap := p_min.z < d_max.z and p_max.z > d_min.z and p_min.x < d_max.x and p_max.x > d_min.x and p_min.y < d_max.y and p_max.y > d_min.y
		print("SPAWN: door_aabb min=%s max=%s overlaps_player=%s" % [d_min, d_max, overlap])
	# Try to walk away from the door and report the real travel.
	var start := player.global_position
	for i in 40:
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_W
		ev.pressed = true
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await physics_frame
	var ev2 := InputEventKey.new()
	ev2.physical_keycode = KEY_W
	ev2.pressed = false
	Input.parse_input_event(ev2)
	print("SPAWN: W travelled=%.3f" % (player.global_position - start).length())
	quit(0)
