extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var packed := load("res://scenes/environment/house.tscn") as PackedScene
	if packed == null:
		_fail("House scene cannot load")
		return
	var house := packed.instantiate()
	root.add_child(house)
	current_scene = house
	var guest := house.get_node_or_null("Guest")
	if guest != null:
		guest.process_mode = Node.PROCESS_MODE_DISABLED
	for frame in 20:
		await physics_frame
	var overlay := root.get_node_or_null("Game/TutorialOverlay")
	if overlay == null:
		_fail("Tutorial overlay is missing at run start")
		return
	var card := overlay.get("_controls_card") as Control
	if card == null:
		_fail("No on-screen controls card exists at run start")
		return
	if not card.visible:
		_fail("Controls card is hidden at run start")
		return
	var label := overlay.get("_controls_label") as Label
	var text: String = label.text
	print("CONTROLS_HUD: text=", text.replace("\n", " | "))
	for key in ["W", "A", "S", "D", "E", "F"]:
		if not text.contains(key):
			_fail("Controls card does not name the " + key + " key")
			return
	_set_key(KEY_W)
	for frame in 10:
		await physics_frame
	if card.visible:
		_fail("Controls card stayed up after the player started moving")
		return
	print("CONTROLS_HUD: PASS")
	quit(0)

func _set_key(key: Key) -> void:
	var pressed := InputEventKey.new()
	pressed.physical_keycode = key
	pressed.pressed = true
	Input.parse_input_event(pressed)
	Input.flush_buffered_events()

func _fail(message: String) -> void:
	push_error("CONTROLS_HUD: " + message)
	quit(1)
