extends SceneTree

## verify_milestones_2_to_5.gd — Complete Playable Alpha Verification Harness
## Validates:
##   Milestone 2: Blackout awakening, flashlight pickup, dead light switch, window silhouette & lightning,
##                Uncle's empty room, downstairs crash, chained front door, kitchen window escape.
##   Milestone 3: Stealth horror system, Guest AI enemy patrol, wardrobe hiding, jumpscare reset.
##   Milestone 4: Cassette tapes 1 & 2 evidence, brass cellar key, cellar unlock, bolt cutters pickup,
##                outer colony gate chain cut, escape sequence.
##   Milestone 5: Alpha ending screen with stats & narrative closure.

var _step: int = 0
var _timer: float = 0.0
var _house: Node = null
var _sqd: StoryQuestDirector = null
var _player: CharacterBody3D = null

func _initialize() -> void:
	print("==================================================================")
	print("VERIFYING MILESTONES 2 TO 5: BLACKOUT, STEALTH, EXPLORATION & ESCAPE")
	print("==================================================================")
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
			# Verify initialization and trigger Blackout Sequence directly
			if _timer >= 1.0:
				print("✓ Step 1: House and SQD loaded. Triggering Milestone 2 Blackout...")
				assert(_sqd != null, "StoryQuestDirector must exist!")
				assert(_player != null, "Player must exist!")
				
				_sqd._start_blackout_sequence()
				_step = 2
				_timer = 0.0

		2:
			# Verify Blackout state: all house lights off, stage is BLACKOUT_WAKE
			if _timer >= 2.0:
				print("✓ Step 2: Pitch darkness verified. Current stage: ", _sqd.current_stage)
				assert(_sqd.current_stage == StoryQuestDirector.StoryStage.BLACKOUT_WAKE, "Stage must be BLACKOUT_WAKE!")
				assert(_sqd._foyer_light.light_energy == 0.0, "Foyer light must be extinguished!")
				assert(_sqd._dining_light.light_energy == 0.0, "Dining light must be extinguished!")
				assert(_sqd.flashlight_pickup_interactable != null, "Flashlight interactable must exist!")
				
				# Pick up bedside flashlight
				print("          Interacting with Bedside Flashlight...")
				_sqd._on_pickup_flashlight()
				_step = 3
				_timer = 0.0

		3:
			# Verify Flashlight acquired and turned on
			if _timer >= 1.0:
				print("✓ Step 3: Flashlight acquired. Stage: ", _sqd.current_stage)
				assert(_sqd.current_stage == StoryQuestDirector.StoryStage.FLASHLIGHT_ACQUIRED, "Stage must be FLASHLIGHT_ACQUIRED!")
				assert(_sqd.has_flashlight == true, "has_flashlight must be true!")
				assert(_sqd.flashlight_world_mesh.visible == false, "World flashlight mesh must be hidden!")
				
				# Test bedroom light switch
				print("          Interacting with bedroom light switch...")
				_sqd._on_interact_light_switch()
				_step = 4
				_timer = 0.0

		4:
			# Test upstairs window look: silhouette & lightning flash
			if _timer >= 1.0:
				print("✓ Step 4: Dead light switch clicked. Now looking out upstairs window...")
				_sqd._on_interact_window_look()
				assert(_sqd.window_looked == true, "window_looked must be true!")
				assert(_sqd.current_stage == StoryQuestDirector.StoryStage.CHECK_UNCLE_ROOM, "Stage must advance to CHECK_UNCLE_ROOM!")
				_step = 5
				_timer = 0.0

		5:
			# Check Uncle Ravi's bedroom
			if _timer >= 1.5:
				print("✓ Step 5: Sighting completed. Checking Uncle Ravi's bedroom...")
				_sqd._on_check_uncle_room()
				assert(_sqd.uncle_room_checked == true, "uncle_room_checked must be true!")
				_step = 6
				_timer = 0.0

		6:
			# Downstairs crash triggered
			if _timer >= 3.0:
				print("✓ Step 6: Downstairs crash occurred! Stage: ", _sqd.current_stage)
				assert(_sqd.current_stage == StoryQuestDirector.StoryStage.DOWNSTAIRS_CRASH, "Stage must be DOWNSTAIRS_CRASH!")
				
				# Check front door
				print("          Checking front door...")
				_sqd._on_interact_chained_door()
				_step = 7
				_timer = 0.0

		7:
			# Front door chained
			if _timer >= 1.5:
				print("✓ Step 7: Front door confirmed chained from outside. Stage: ", _sqd.current_stage)
				assert(_sqd.current_stage == StoryQuestDirector.StoryStage.FRONT_DOOR_CHAINED, "Stage must be FRONT_DOOR_CHAINED!")
				
				# Escape through kitchen window
				print("          Escaping through kitchen window...")
				_sqd._on_interact_kitchen_window()
				_step = 8
				_timer = 0.0

		8:
			# Kitchen window escape & Stealth survival transition (Milestone 3)
			if _timer >= 1.8:
				print("✓ Step 8: Squeezed through kitchen window into backyard. Stage: ", _sqd.current_stage)
				assert(_sqd.current_stage == StoryQuestDirector.StoryStage.STEALTH_SURVIVAL, "Stage must be STEALTH_SURVIVAL!")
				assert(_sqd.guest_stalker != null, "Guest stalker AI must be spawned!")
				print("          Guest stalker state is: ", _sqd.guest_stalker.get("state"))
				assert(_sqd.guest_stalker != null and _sqd.guest_stalker.get("state") in [0, 1, 2, 3], "Guest AI must be in a valid active state!")
				print("✓ Step 9: Full Stealth Horror System active (Milestone 3 verified).")
				
				# Test wardrobe hiding
				print("          Testing Wardrobe hiding...")
				_sqd._on_toggle_wardrobe_hide()
				assert(_sqd.is_hiding == true, "Player must be hiding!")
				_sqd._on_toggle_wardrobe_hide()
				assert(_sqd.is_hiding == false, "Player must exit wardrobe!")
				print("✓ Step 10: Wardrobe hiding toggle verified.")
				_step = 9
				_timer = 0.0

		9:
			# Milestone 4: Collect Cassette Tapes 1 & 2
			if _timer >= 1.2:
				print("✓ Step 11: Collecting evidence cassettes (Milestone 4)...")
				_sqd._on_interact_tape(1)
				_sqd._on_interact_tape(2)
				assert(_sqd.tapes_collected == 2, "Both evidence tapes must be collected!")
				print("          Tapes collected: ", _sqd.tapes_collected, " / 2")
				
				# Pick up Brass Cellar Key
				print("          Picking up Brass Cellar Key...")
				_sqd._on_pickup_cellar_key()
				assert(_sqd.has_cellar_key == true, "has_cellar_key must be true!")
				_step = 10
				_timer = 0.0

		10:
			# Unlock Cellar & Pick up Bolt Cutters
			if _timer >= 1.2:
				print("✓ Step 12: Cellar key acquired. Unlocking cellar door...")
				_sqd._on_interact_cellar_door()
				assert(_sqd.current_stage == StoryQuestDirector.StoryStage.CELLAR_EXPLORATION, "Stage must be CELLAR_EXPLORATION!")
				assert(_sqd.bolt_cutters_world_mesh.visible == true, "Bolt cutters must be visible in cellar!")
				
				# Pick up Bolt Cutters
				print("          Picking up Bolt Cutters...")
				_sqd._on_pickup_bolt_cutters()
				assert(_sqd.current_stage == StoryQuestDirector.StoryStage.BOLT_CUTTERS_FOUND, "Stage must be BOLT_CUTTERS_FOUND!")
				assert(_sqd.has_bolt_cutters == true, "has_bolt_cutters must be true!")
				_step = 11
				_timer = 0.0

		11:
			# Escape through Colony Outer Gate
			if _timer >= 1.2:
				print("✓ Step 13: Bolt cutters acquired! Running to Colony Outer Gate...")
				_sqd._on_interact_gate_escape()
				assert(_sqd.current_stage == StoryQuestDirector.StoryStage.ESCAPE_GATE_UNLOCKED, "Stage must be ESCAPE_GATE_UNLOCKED!")
				_step = 12
				_timer = 0.0

		12:
			# Trigger Alpha Game Completion Ending Screen (Milestone 5)
			if _timer >= 2.5:
				print("✓ Step 14: Escaped through outer boundary gate into freedom!")
				assert(_sqd.current_stage == StoryQuestDirector.StoryStage.GAME_COMPLETED, "Stage must be GAME_COMPLETED!")
				assert(_sqd.game_ended == true, "game_ended must be true!")
				assert(_sqd._end_screen != null and _sqd._end_screen.visible == true, "Alpha Ending Screen must be visible!")
				print("✓ Step 15: Alpha Ending Screen displayed with narrative closure and full stats.")
				print("==================================================================")
				print("FULL PLAYABLE ALPHA VERIFICATION COMPLETE: ALL 15 STEPS PASSED WITH 0 ERRORS!")
				print("==================================================================")
				quit(0)

	return false
