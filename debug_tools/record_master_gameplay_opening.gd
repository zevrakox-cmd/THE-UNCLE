extends SceneTree

## record_master_gameplay_opening.gd
## Continuous 60 FPS master gameplay recording of the complete opening experience:
## 1. Main Menu diorama & New Game selection
## 2. Car arrival on Briar Lane, radio missing-persons bulletin, parking outside house, exiting vehicle
## 3. Walking up to porch, knocking on door, Uncle Nadeem greeting, door opening, stepping aside
## 4. Entering foyer, following Uncle down hallway to dining room, Uncle seating at Chair 04
## 5. Player seating at Chair 01, cutlery SFX, domestic Hinglish conversation with seated gestures
## 6. Standing from table, following Uncle to living room TV, TV news bulletin, Uncle reaction
## 7. Uncle walking upstairs to bedroom, bedroom door shutting, player exploring kitchen & upstairs bedtime.

var _phase: int = 0
var _timer: float = 0.0
var _frame_count: int = 0

var _main_menu: Control = null
var _intro_node: Node = null
var _house_node: Node = null
var _sqd: StoryQuestDirector = null
var _player: CharacterBody3D = null

func _init() -> void:
	print("==================================================================")
	print("THE UNCLE — MASTER CONTINUOUS GAMEPLAY RECORDING INITIALIZING")
	print("==================================================================")
	# Start at Main Menu
	var menu_res: PackedScene = load("res://scenes/ui/main_menu.tscn")
	_main_menu = menu_res.instantiate()
	root.add_child(_main_menu)
	_phase = 1

func _process(delta: float) -> bool:
	_timer += delta
	_frame_count += 1

	match _phase:
		1:
			# Main Menu resting diorama
			if _timer >= 2.0:
				print("[Record 1] Main Menu: Hovering New Game...")
				if _main_menu and _main_menu.has_method("_on_action_focused"):
					_main_menu._on_action_focused("new_game")
				_phase = 2
				_timer = 0.0

		2:
			# New Game hover & trigger
			if _timer >= 1.5:
				print("[Record 2] Main Menu: Starting New Game -> Loading Intro Prologue...")
				_main_menu.queue_free()
				_main_menu = null
				var intro_res: PackedScene = load("res://scenes/cinematics/intro_embedded.tscn")
				_intro_node = intro_res.instantiate()
				root.add_child(_intro_node)
				_phase = 3
				_timer = 0.0

		3:
			# In Intro Prologue: Beat 1 (Drive & Radio) runs automatically
			# Let the drive and radio broadcast play (~11.0s)
			if _timer >= 11.5:
				print("[Record 3] Car turning into driveway (Beat 2)...")
				_phase = 4
				_timer = 0.0

		4:
			# Beat 2: Parking in driveway (~4.5s) + Beat 3: Door open & exit (~3.5s)
			if _timer >= 7.5:
				print("[Record 4] Intro complete. Transitioning to House scene...")
				_intro_node.queue_free()
				_intro_node = null
				var house_res: PackedScene = load("res://scenes/environment/house.tscn")
				_house_node = house_res.instantiate()
				root.add_child(_house_node)
				_sqd = _house_node.get_node_or_null("StoryQuestDirector") as StoryQuestDirector
				_player = _house_node.get_node_or_null("Player") as CharacterBody3D
				if _player:
					# Spawn on driveway outside car, zero body yaw
					_player.global_position = Vector3(0.0, 0.40, 5.0)
					_player.rotation_degrees = Vector3.ZERO
					if _player.head:
						_player.head.rotation = Vector3(deg_to_rad(-2.0), deg_to_rad(-15.0), 0.0)
						if "_pitch" in _player:
							_player.set("_pitch", deg_to_rad(-2.0))
				_phase = 5
				_timer = 0.0

		5:
			# Walk from driveway to porch steps (0.40m -> 1.102m), zero body yaw, centered on front door
			var walk_k: float = clampf(_timer / 4.0, 0.0, 1.0)
			if _player:
				_player.rotation_degrees = Vector3.ZERO
				var px: float = lerpf(0.0, 2.04, walk_k)
				var pz: float = lerpf(5.0, 0.50, walk_k)
				var py: float = lerpf(0.40, 1.102, clampf(walk_k * 1.5 - 0.2, 0.0, 1.0))
				_player.global_position = Vector3(px, py, pz)
				if _player.head:
					var cam_tilt: float = lerpf(-2.0, -5.0, walk_k)
					var cam_pan: float = lerpf(-15.0, 0.0, walk_k)
					_player.head.rotation = Vector3(deg_to_rad(cam_tilt), deg_to_rad(cam_pan), 0.0)
					if "_pitch" in _player:
						_player.set("_pitch", deg_to_rad(cam_tilt))

			if _timer >= 4.5:
				print("[Record 5] On front porch. Knocking on Uncle's front door...")
				if _sqd:
					_sqd.interact_front_door_knock()
				_phase = 6
				_timer = 0.0

		6:
			# Waiting for Uncle's voice response, door unlock, and door open
			# Uncle greets Aarav, Aarav replies, Uncle invites him in and steps aside (~15.0s)
			if _player:
				_player.rotation_degrees = Vector3.ZERO
				_player.global_position = Vector3(2.04, 1.102, 0.50)
				if _player.head:
					_player.head.rotation = Vector3(deg_to_rad(-5.0), 0.0, 0.0)
					if "_pitch" in _player:
						_player.set("_pitch", deg_to_rad(-5.0))

			if _timer >= 15.5:
				print("[Record 6] Uncle stepped aside. Entering foyer...")
				_phase = 7
				_timer = 0.0

		7:
			# Player walks forward through open front door into foyer with full clearance (1.102m -> 0.704m)
			var enter_k: float = clampf(_timer / 2.5, 0.0, 1.0)
			if _player:
				_player.rotation_degrees = Vector3.ZERO
				var px: float = 2.04
				var pz: float = lerpf(0.50, -2.40, enter_k)
				var py: float = lerpf(1.102, 0.704, enter_k)
				_player.global_position = Vector3(px, py, pz)
				if _player.head:
					_player.head.rotation = Vector3(deg_to_rad(-3.0), 0.0, 0.0)
					if "_pitch" in _player:
						_player.set("_pitch", deg_to_rad(-3.0))

			if _timer >= 2.6:
				print("[Record 7] Inside foyer. Triggering _on_player_entered_foyer (front door closes, Uncle leads to dining)...")
				if _sqd:
					_sqd._on_player_entered_foyer()
				_phase = 8
				_timer = 0.0

		8:
			# Following Uncle down hallway (0.704m -> 0.642m -> 0.6114m)
			var follow_k: float = clampf(_timer / 5.5, 0.0, 1.0)
			if _player:
				_player.rotation_degrees = Vector3.ZERO
				var px: float = 2.04
				var pz: float = -2.40
				var py: float = 0.704
				if follow_k < 0.4:
					var k0: float = follow_k / 0.4
					px = lerpf(2.04, 3.2, k0)
					pz = lerpf(-2.40, -4.5, k0)
					py = lerpf(0.704, 0.642, k0)
				elif follow_k < 0.8:
					var k1: float = (follow_k - 0.4) / 0.4
					px = lerpf(3.2, 5.5, k1)
					pz = lerpf(-4.5, -6.89, k1)
					py = lerpf(0.642, 0.6114, k1)
				else:
					var k2: float = (follow_k - 0.8) / 0.2
					px = lerpf(5.5, 8.5, k2)
					pz = -6.89
					py = 0.6114
				_player.global_position = Vector3(px, py, pz)
				if _player.head:
					var pan: float = lerpf(0.0, -90.0, follow_k)
					_player.head.rotation = Vector3(deg_to_rad(-4.0), deg_to_rad(pan), 0.0)
					if "_pitch" in _player:
						_player.set("_pitch", deg_to_rad(-4.0))

			if _timer >= 5.8:
				print("[Record 8] Reached dining table. Sitting down across from Uncle Nadeem...")
				if _sqd:
					_sqd.advance_to_dinner()
				_phase = 9
				_timer = 0.0

		9:
			# Dinner scene: domestic conversation, cutlery SFX, Uncle gestures (26.0s total)
			if _timer >= 26.5:
				print("[Record 9] Dinner conversation complete. Standing up from table...")
				if _sqd:
					_sqd._conclude_dinner_scene()
					_sqd._stand_up_from_table()
				_phase = 10
				_timer = 0.0

		10:
			# Standing up, following Uncle to living room TV (0.6114m)
			var tv_follow_k: float = clampf(_timer / 3.5, 0.0, 1.0)
			if _player:
				var px: float = lerpf(8.70, 7.8, tv_follow_k)
				var pz: float = lerpf(-6.89, -3.2, tv_follow_k)
				_player.global_position = Vector3(px, 0.6114, pz)
				if _player.head:
					_player.head.rotation = Vector3(deg_to_rad(-3.0), deg_to_rad(65.0), 0.0)

			# Living room TV broadcast, Uncle commentary, and bedtime dialogue (~22.0s)
			if _timer >= 22.5:
				print("[Record 10] Uncle heading upstairs to bed...")
				_phase = 11
				_timer = 0.0

		11:
			# Uncle climbs stairs, bedroom door closes (~10.0s)
			# Aarav walks to kitchen to inspect fridge and stove
			var kitchen_k: float = clampf(_timer / 4.0, 0.0, 1.0)
			if _player:
				var px: float = lerpf(7.8, 7.2, kitchen_k)
				var pz: float = lerpf(-3.2, -10.5, kitchen_k)
				_player.global_position = Vector3(px, 0.6114, pz)
				if _player.head:
					_player.head.rotation = Vector3(deg_to_rad(-8.0), deg_to_rad(-175.0), 0.0)

			if _timer >= 10.5:
				print("[Record 11] Aarav heading upstairs to guest bedroom...")
				_phase = 12
				_timer = 0.0

		12:
			# Climbing staircase to second floor
			var stair_k: float = clampf(_timer / 5.0, 0.0, 1.0)
			if _player:
				var sx: float = lerpf(4.5, 1.6, stair_k)
				var sy: float = lerpf(0.6114, 2.22, stair_k)
				var sz: float = lerpf(-6.05, -5.50, stair_k)
				_player.global_position = Vector3(sx, sy, sz)
				if _player.head:
					_player.head.rotation = Vector3(deg_to_rad(12.0), deg_to_rad(90.0), 0.0)

			if _timer >= 5.5:
				print("[Record 12] Upstairs hall reached. Bedtime established. Complete!")
				_phase = 13
				_timer = 0.0

		13:
			if _timer >= 1.5:
				print("==================================================================")
				print(">>> [Record] ALL OPENING SEQUENCES CAPTURED SUCCESSFULLY! <<<")
				print("==================================================================")
				quit(0)
				return true

	return false
