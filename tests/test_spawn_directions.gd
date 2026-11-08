extends SceneTree

## Which directions actually work from spawn, and what stops the player?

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
	for frame in 120:
		await physics_frame
	var player := house.get_node("Player") as CharacterBody3D
	print("DIRS: spawn=%s" % player.global_position)
	for pair in [[KEY_W, "W"], [KEY_A, "A"], [KEY_S, "S"], [KEY_D, "D"]]:
		var start := player.global_position
		_key(pair[0], true)
		for frame in 40:
			await physics_frame
		var blockers := {}
		for i in player.get_slide_collision_count():
			var col := player.get_slide_collision(i)
			var who := col.get_collider() as Node
			if who != null:
				blockers[who.name] = col.get_normal()
		_key(pair[0], false)
		for frame in 6:
			await physics_frame
		var moved: float = (player.global_position - start).length()
		print("DIRS: %s moved=%.2f blockers=%s" % [pair[1], moved, blockers])
		if moved < 0.25:
			push_error("DIRS: %s is blocked from spawn" % pair[1])
			quit(1)
			return
	print("DIRS: PASS all four directions free")
	quit(0)

func _key(keycode: int, is_pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.pressed = is_pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
