extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	print("PC_MOVEMENT: configured ui_up=", ProjectSettings.get_setting("input/ui_up"))
	print("PC_MOVEMENT: runtime ui_up=", InputMap.action_get_events("ui_up"))
	for binding in [[KEY_W, "ui_up"], [KEY_S, "ui_down"], [KEY_A, "ui_left"], [KEY_D, "ui_right"]]:
		_set_key(binding[0], true)
		var active := Input.is_action_pressed(binding[1])
		_set_key(binding[0], false)
		if not active:
			_fail("Physical keyboard binding is inactive: " + binding[1])
			return
	print("PC_MOVEMENT: physical WASD bindings pass")
	var accessibility := root.get_node("A11y")
	var other_events: Array[InputEvent] = []
	for event in InputMap.action_get_events("ui_up"):
		if not event is InputEventKey:
			other_events.append(event)
	accessibility.remap_action("ui_up", KEY_I)
	_set_key(KEY_I, true)
	var custom_active := Input.is_action_pressed("ui_up")
	_set_key(KEY_I, false)
	if not custom_active:
		_fail("Custom physical key remapping stopped working")
		return
	accessibility.remap_action("ui_up", 0)
	_set_key(KEY_W, true)
	var default_active := Input.is_action_pressed("ui_up")
	_set_key(KEY_W, false)
	if not default_active or accessibility.remapped_keys["ui_up"] != KEY_W:
		_fail("Unset key remapping did not restore the default W key")
		return
	for event in other_events:
		if not InputMap.action_has_event("ui_up", event):
			_fail("Remapping removed a non-keyboard input")
			return
	print("PC_MOVEMENT: custom/default remapping and gamepad preservation pass")
	var ending_card_script := load("res://scripts/ui/ending_card.gd") as Script
	if ending_card_script == null or not ending_card_script.can_instantiate():
		_fail("Ending card script cannot compile")
		return
	var ending_card: Control = ending_card_script.new()
	root.add_child(ending_card)
	await process_frame
	var table_viewport := ending_card.get("_table_subviewport") as SubViewport
	var viewport_ok := table_viewport != null and table_viewport.get_child_count() > 0
	ending_card.queue_free()
	if not viewport_ok:
		_fail("Ending card table viewport failed to initialize")
		return
	print("PC_MOVEMENT: ending-card viewport initialization pass")
	if "--input-only" in OS.get_cmdline_user_args():
		quit(0)
		return

	var room_script := load("res://scripts/systems/room_builder.gd") as Script
	if room_script == null or not room_script.can_instantiate():
		_fail("RoomBuilder cannot compile; gameplay cannot initialize")
		return
	var packed := load("res://scenes/environment/house.tscn") as PackedScene
	if packed == null:
		_fail("House scene cannot load")
		return
	var house := packed.instantiate()
	root.add_child(house)
	current_scene = house
	var player := house.get_node_or_null("Player") as CharacterBody3D
	if player == null or not player.has_method("_get_input_dir"):
		_fail("Player movement script did not initialize")
		return
	var guest := house.get_node_or_null("Guest")
	if guest != null:
		guest.process_mode = Node.PROCESS_MODE_DISABLED
	for frame in 30:
		await physics_frame
	var game := root.get_node("Game")
	print("PC_MOVEMENT: spawn=", player.global_position, " ui_open=", game.is_ui_open(), " paused=", paused)
	if game.is_ui_open() or paused:
		_fail("Gameplay begins with movement blocked by UI/pause")
		return
	var start := player.global_position
	_set_key(KEY_S, true)
	for frame in 30:
		await physics_frame
	_set_key(KEY_S, false)
	var offset := player.global_position - start
	var travelled := Vector2(offset.x, offset.z).length()
	print("PC_MOVEMENT: start=", start, " end=", player.global_position, " distance=", travelled)
	for index in player.get_slide_collision_count():
		var collision := player.get_slide_collision(index)
		var collider := collision.get_collider() as Node
		if collider != null:
			print("PC_MOVEMENT: collider=", collider.get_path(), " normal=", collision.get_normal())
	if travelled < 0.25:
		_fail("Holding S at spawn did not move the player at least 0.25 m")
		return
	print("PC_MOVEMENT: PASS")
	quit(0)

func _set_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _fail(message: String) -> void:
	push_error("PC_MOVEMENT: " + message)
	quit(1)
