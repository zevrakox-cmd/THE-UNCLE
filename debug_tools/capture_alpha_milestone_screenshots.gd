extends SceneTree

var _step: int = 0
var _timer: float = 0.0
var _house: Node = null
var _sqd: StoryQuestDirector = null
var _player: CharacterBody3D = null

func _initialize() -> void:
	print("Capturing Alpha Milestone Screenshots...")
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	_house = house_scene.instantiate()
	root.add_child(_house)
	_sqd = _house.get_node_or_null("StoryQuestDirector") as StoryQuestDirector
	_player = _house.get_node_or_null("Player") as CharacterBody3D
	_step = 1

func _process(delta: float) -> bool:
	_timer += delta

	match _step:
		1:
			# Setup Bedroom Blackout
			if _timer >= 1.0:
				_sqd._start_blackout_sequence()
				_player.global_position = Vector3(2.40, 4.06, -11.80)
				_player.rotation_degrees.y = 90.0
				_step = 2
				_timer = 0.0

		2:
			# Capture 1: Bedside Flashlight
			if _timer >= 1.0:
				_capture_frame("alpha_01_bedside_flashlight.png")
				_sqd._on_pickup_flashlight()
				_step = 3
				_timer = 0.0

		3:
			# Capture 2: Flashlight Beam in Hallway
			if _timer >= 0.8:
				_player.global_position = Vector3(4.55, 4.06, -7.50)
				_player.rotation_degrees.y = 0.0
				_capture_frame("alpha_02_hallway_flashlight.png")
				_step = 4
				_timer = 0.0

		4:
			# Capture 3: Window Look & Street Sighting
			if _timer >= 0.8:
				_player.global_position = Vector3(2.04, 4.06, -5.20)
				_player.rotation_degrees.y = 180.0
				if _sqd.window_silhouette_mesh:
					_sqd.window_silhouette_mesh.visible = true
				_capture_frame("alpha_03_window_sighting.png")
				if _sqd.window_silhouette_mesh:
					_sqd.window_silhouette_mesh.visible = false
				_step = 5
				_timer = 0.0

		5:
			# Capture 4: Uncle Ravi's Empty Room & Key
			if _timer >= 0.8:
				_player.global_position = Vector3(6.42, 4.06, -10.50)
				_player.rotation_degrees.y = -90.0
				_capture_frame("alpha_04_uncle_empty_room.png")
				_step = 6
				_timer = 0.0

		6:
			# Capture 5: Chained Front Door
			if _timer >= 0.8:
				_player.global_position = Vector3(2.04, 0.45, -2.80)
				_player.rotation_degrees.y = 180.0
				_capture_frame("alpha_05_front_door_chained.png")
				_step = 7
				_timer = 0.0

		7:
			# Capture 6: Kitchen Window Escape
			if _timer >= 0.8:
				_player.global_position = Vector3(6.80, 0.45, -12.0)
				_player.rotation_degrees.y = 0.0
				_capture_frame("alpha_06_kitchen_window_escape.png")
				_step = 8
				_timer = 0.0

		8:
			# Capture 7: Stealth Horror & Cellar Workshop
			if _timer >= 0.8:
				_sqd._start_stealth_horror_survival()
				_sqd.has_cellar_key = true
				_sqd._on_interact_cellar_door()
				_player.global_position = Vector3(3.50, 0.45, -14.80)
				_player.rotation_degrees.y = 0.0
				_capture_frame("alpha_07_cellar_bolt_cutters.png")
				_step = 9
				_timer = 0.0

		9:
			# Capture 8: Colony Outer Gate Escape
			if _timer >= 0.8:
				_player.global_position = Vector3(2.04, 0.45, 13.20)
				_player.rotation_degrees.y = 180.0
				_capture_frame("alpha_08_colony_gate_escape.png")
				_step = 10
				_timer = 0.0

		10:
			# Capture 9: Alpha Ending Screen
			if _timer >= 0.8:
				_sqd._trigger_game_completion_ending()
				_capture_frame("alpha_09_ending_screen.png")
				print("All Alpha milestone screenshots captured successfully!")
				quit(0)

	return false

func _capture_frame(filename: String) -> void:
	var vp := root.get_viewport()
	if vp:
		var img: Image = vp.get_texture().get_image()
		if img and not img.is_empty():
			var out_dir := "C:/Users/error/.gemini/antigravity/brain/537b50c8-09f6-4a30-86d0-a7d347aea60f"
			var full_path := out_dir + "/" + filename
			img.save_png(full_path)
			print("Saved screenshot: ", full_path)
