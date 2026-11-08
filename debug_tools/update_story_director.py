import os

PATH = r"G:\Games For Playstore\the-uncle\scripts\systems\story_quest_director.gd"

with open(PATH, "r", encoding="utf-8") as f:
    code = f.read()

# 1. Update StoryStage enum
old_enum = """enum StoryStage {
	PORCH_APPROACH = 0,
	PORCH_KNOCK = 1,
	ENTER_HOUSE = 2,
	WAIT_FOR_DINNER_SEATING = 3,
	DINNER_TABLE = 4,
	DINNER_FINISHED = 5,
	TV_EVENING = 6,
	UNCLE_BEDTIME = 7,
	KITCHEN_HUNGER = 8,
	OVEN_COOKING = 9,
	POLICE_ENCOUNTER = 10,
	DOOR_LOCKED = 11,
	OVEN_RETRIEVED = 12,
	UPSTAIRS_STARTLE = 13,
	PLAYER_SLEEP = 14,
	BLACKOUT_ACTIVE = 15
}"""

new_enum = """enum StoryStage {
	PORCH_APPROACH = 0,
	PORCH_KNOCK = 1,
	ENTER_HOUSE = 2,
	WAIT_FOR_DINNER_SEATING = 3,
	DINNER_TABLE = 4,
	DINNER_FINISHED = 5,
	TV_EVENING = 6,
	UNCLE_BEDTIME = 7,
	KITCHEN_HUNGER = 8,
	OVEN_COOKING = 9,
	POLICE_ENCOUNTER = 10,
	DOOR_LOCKED = 11,
	OVEN_RETRIEVED = 12,
	UPSTAIRS_STARTLE = 13,
	PLAYER_SLEEP = 14,
	BLACKOUT_WAKE = 15,
	FLASHLIGHT_ACQUIRED = 16,
	CHECK_UNCLE_ROOM = 17,
	DOWNSTAIRS_CRASH = 18,
	FRONT_DOOR_CHAINED = 19,
	KITCHEN_WINDOW_ESCAPE = 20,
	STEALTH_SURVIVAL = 21,
	CELLAR_EXPLORATION = 22,
	BOLT_CUTTERS_FOUND = 23,
	ESCAPE_GATE_UNLOCKED = 24,
	GAME_COMPLETED = 25,
	BLACKOUT_ACTIVE = 15
}"""

assert old_enum in code, "old_enum not found"
code = code.replace(old_enum, new_enum)

# 2. Add new variables
old_interactables = """# Physical Interactables
var knock_interactable: StaticBody3D = null
var chair_interactable: StaticBody3D = null
var fridge_interactable: StaticBody3D = null
var food_pickup_interactable: StaticBody3D = null
var oven_interactable: StaticBody3D = null
var oven_dial_interactable: StaticBody3D = null
var police_door_interactable: StaticBody3D = null
var deadbolt_interactable: StaticBody3D = null
var oven_retrieve_interactable: StaticBody3D = null
var bed_interactable: StaticBody3D = null"""

new_interactables = """# Physical Interactables
var knock_interactable: StaticBody3D = null
var chair_interactable: StaticBody3D = null
var fridge_interactable: StaticBody3D = null
var food_pickup_interactable: StaticBody3D = null
var oven_interactable: StaticBody3D = null
var oven_dial_interactable: StaticBody3D = null
var police_door_interactable: StaticBody3D = null
var deadbolt_interactable: StaticBody3D = null
var oven_retrieve_interactable: StaticBody3D = null
var bed_interactable: StaticBody3D = null
var flashlight_pickup_interactable: StaticBody3D = null
var light_switch_interactable: StaticBody3D = null
var window_look_interactable: StaticBody3D = null
var uncle_room_interactable: StaticBody3D = null
var chained_door_interactable: StaticBody3D = null
var kitchen_window_interactable: StaticBody3D = null
var tape1_interactable: StaticBody3D = null
var tape2_interactable: StaticBody3D = null
var cellar_key_interactable: StaticBody3D = null
var cellar_door_interactable: StaticBody3D = null
var bolt_cutters_interactable: StaticBody3D = null
var gate_escape_interactable: StaticBody3D = null
var wardrobe_interactable: StaticBody3D = null

# Story State & Inventory (Milestones 2 to 5)
var has_flashlight: bool = false
var has_cellar_key: bool = false
var has_bolt_cutters: bool = false
var tapes_collected: int = 0
var times_spotted: int = 0
var is_hiding: bool = false
var window_looked: bool = false
var uncle_room_checked: bool = false
var game_ended: bool = false
var guest_stalker: Node3D = null

# Visual & Narrative props (Milestones 2 to 5)
var flashlight_world_mesh: Node3D = null
var tape1_world_mesh: Node3D = null
var tape2_world_mesh: Node3D = null
var cellar_key_world_mesh: Node3D = null
var bolt_cutters_world_mesh: Node3D = null
var window_silhouette_mesh: Node3D = null
var storm_lightning_light: DirectionalLight3D = null
var _end_screen: Control = null"""

assert old_interactables in code, "old_interactables not found"
code = code.replace(old_interactables, new_interactables)

# 3. Update _ready() to call milestones 2 to 4 setups
old_ready = """	_build_interactive_triggers()

	# Start Scene 2: Porch Approach
	call_deferred("_start_scene2_porch_approach")"""

new_ready = """	_build_interactive_triggers()
	_build_milestones_2_to_4_interactables()
	_setup_milestones_2_to_4_props()

	# Start Scene 2: Porch Approach
	call_deferred("_start_scene2_porch_approach")"""

assert old_ready in code, "old_ready not found"
code = code.replace(old_ready, new_ready)

# 4. Replace _start_blackout_sequence with the full implementation
old_blackout = """func _start_blackout_sequence() -> void:
	current_stage = StoryStage.BLACKOUT_ACTIVE
	print("[STORY] Milestone 1 Complete. Blackout begins (Milestone 2 active).")
	set_objective("Find your bearings in the dark.")"""

new_blackout = """func _start_blackout_sequence() -> void:
	current_stage = StoryStage.BLACKOUT_WAKE
	print("[STORY] Milestone 1 Complete. Blackout begins (Milestone 2 active).")

	# Plunge house into absolute blackout
	if _foyer_light: _foyer_light.light_energy = 0.0
	if _dining_light: _dining_light.light_energy = 0.0
	if _door_key_light: _door_key_light.light_energy = 0.0
	if _dining_key_light: _dining_key_light.light_energy = 0.0
	if uncle_actor: uncle_actor.visible = false

	# Extinguish TV screen
	var hm := get_parent().get_node_or_null("HouseModel")
	if hm:
		for n in hm.find_children("*tv*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var dark := StandardMaterial3D.new()
			dark.albedo_color = Color(0.04, 0.04, 0.05)
			dark.roughness = 0.95
			mi.material_override = dark

	# Fade in from black to pitch darkness
	get_tree().create_timer(1.6).timeout.connect(func() -> void:
		if _fade_rect:
			var tw := create_tween()
			tw.tween_property(_fade_rect, "color:a", 0.0, 2.0)

		if player:
			var head: Node3D = player.get_node_or_null("Head") as Node3D
			if head:
				var tw2 := create_tween().set_parallel(true)
				tw2.tween_property(head, "position:y", 1.65, 1.2)
				tw2.tween_property(head, "rotation_degrees:z", 0.0, 1.2)

		_play_voice_line("res://assets/audio/voice/aarav_blackout_wake.wav", "Aarav", "Power is out... It is completely pitch dark. I left my flashlight on the bedside table.", 4.8)
		set_objective("Find your flashlight on the bedside table.")

		if flashlight_pickup_interactable and flashlight_pickup_interactable.has_method("set_enabled"):
			flashlight_pickup_interactable.call("set_enabled", true)
	)


func _on_pickup_flashlight() -> void:
	current_stage = StoryStage.FLASHLIGHT_ACQUIRED
	has_flashlight = true
	_play_flashlight_click_sfx()

	if flashlight_world_mesh:
		flashlight_world_mesh.visible = false
	if flashlight_pickup_interactable and flashlight_pickup_interactable.has_method("set_enabled"):
		flashlight_pickup_interactable.call("set_enabled", false)

	# Equip player flashlight with unlimited battery
	if player:
		player.set("flashlight_on", true)
		var spot: SpotLight3D = player.find_child("FlashlightSpot", true, false) as SpotLight3D
		if spot:
			spot.light_energy = 0.85
			spot.spot_range = 16.0
			spot.visible = true

	_play_voice_line("res://assets/audio/voice/aarav_flashlight_found.wav", "Aarav", "Found it. Thank God.", 2.0)
	set_objective("Check the bedroom light switch, then look outside.")

	if light_switch_interactable and light_switch_interactable.has_method("set_enabled"):
		light_switch_interactable.call("set_enabled", true)
	if window_look_interactable and window_look_interactable.has_method("set_enabled"):
		window_look_interactable.call("set_enabled", true)


func _on_interact_light_switch() -> void:
	_play_latch_click_sfx()
	if light_switch_interactable and light_switch_interactable.has_method("set_enabled"):
		light_switch_interactable.call("set_enabled", false)

	_play_voice_line("res://assets/audio/voice/aarav_light_switch_dead.wav", "Aarav", "Nothing. The breaker tripped, or the entire colony is in blackout.", 3.5)
	if not window_looked:
		set_objective("Look out the second floor window towards the colony road.")


func _on_interact_window_look() -> void:
	if window_looked:
		return
	window_looked = true
	if window_look_interactable and window_look_interactable.has_method("set_enabled"):
		window_look_interactable.call("set_enabled", false)

	# Show distant silhouette on road
	if window_silhouette_mesh:
		window_silhouette_mesh.visible = true

	# Lightning flash & thunder
	_trigger_lightning_flash()

	get_tree().create_timer(0.3).timeout.connect(func() -> void:
		if window_silhouette_mesh:
			window_silhouette_mesh.visible = false
	)

	_play_voice_line("res://assets/audio/voice/aarav_window_silhouette.wav", "Aarav", "Who is standing out in the rain like that... right in front of the gate?", 3.5)
	current_stage = StoryStage.CHECK_UNCLE_ROOM
	set_objective("Check Uncle Ravi's bedroom across the hall.")

	if uncle_room_interactable and uncle_room_interactable.has_method("set_enabled"):
		uncle_room_interactable.call("set_enabled", true)
	if cellar_key_interactable and cellar_key_interactable.has_method("set_enabled"):
		cellar_key_interactable.call("set_enabled", true)
	if tape2_interactable and tape2_interactable.has_method("set_enabled"):
		tape2_interactable.call("set_enabled", true)


func _on_check_uncle_room() -> void:
	if uncle_room_checked:
		return
	uncle_room_checked = true
	if uncle_room_interactable and uncle_room_interactable.has_method("set_enabled"):
		uncle_room_interactable.call("set_enabled", false)

	_play_voice_line("res://assets/audio/voice/aarav_uncle_room_empty.wav", "Aarav", "Uncle Ravi? His bed is empty... Where did he go?", 3.5)

	# After 2.5 seconds, environmental crash downstairs!
	get_tree().create_timer(2.5).timeout.connect(_trigger_downstairs_crash)


func _trigger_downstairs_crash() -> void:
	current_stage = StoryStage.DOWNSTAIRS_CRASH
	_play_firm_knock_sfx()
	_play_audio_tone(55.0, 0.8, 0.95)

	# Camera shake
	if player:
		var cam: Camera3D = player.find_child("Camera3D", true, false) as Camera3D
		if cam:
			var tw := create_tween()
			tw.tween_property(cam, "rotation_degrees:x", 3.0, 0.08)
			tw.tween_property(cam, "rotation_degrees:x", -2.5, 0.08)
			tw.tween_property(cam, "rotation_degrees:x", 0.0, 0.1)

	_play_voice_line("res://assets/audio/voice/aarav_crash_react.wav", "Aarav", "What was that crash downstairs?!", 2.2)
	set_objective("Investigate the crash downstairs. Check the front door.")

	if chained_door_interactable and chained_door_interactable.has_method("set_enabled"):
		chained_door_interactable.call("set_enabled", true)


func _on_interact_chained_door() -> void:
	current_stage = StoryStage.FRONT_DOOR_CHAINED
	_play_firm_knock_sfx()
	_play_deadbolt_lock_sfx()

	if chained_door_interactable and chained_door_interactable.has_method("set_enabled"):
		chained_door_interactable.call("set_enabled", false)

	_play_voice_line("res://assets/audio/voice/aarav_front_door_chained.wav", "Aarav", "What?! The front door is chained from the outside! I am locked in!", 3.8)
	set_objective("Find another way out of the house. Check the kitchen rear window.")

	if kitchen_window_interactable and kitchen_window_interactable.has_method("set_enabled"):
		kitchen_window_interactable.call("set_enabled", true)


func _on_interact_kitchen_window() -> void:
	current_stage = StoryStage.KITCHEN_WINDOW_ESCAPE
	_play_latch_click_sfx()
	_play_door_shut_sfx()

	if kitchen_window_interactable and kitchen_window_interactable.has_method("set_enabled"):
		kitchen_window_interactable.call("set_enabled", false)

	_play_voice_line("res://assets/audio/voice/aarav_kitchen_window.wav", "Aarav", "The latch is loose. I can squeeze through this kitchen window into the backyard.", 3.8)

	# Player slips through window to backyard
	if player:
		var tw := create_tween()
		tw.tween_property(player, "global_position", Vector3(6.80, 0.45, -14.50), 1.0)

	get_tree().create_timer(1.2).timeout.connect(func() -> void:
		_start_stealth_horror_survival()
	)


# =============================================================================
# MILESTONE 3: FULL STEALTH HORROR SYSTEM
# =============================================================================
func _start_stealth_horror_survival() -> void:
	current_stage = StoryStage.STEALTH_SURVIVAL
	print("[STORY] Milestone 2 Complete. Stealth Survival Active (Milestones 3 & 4).")
	set_objective("Avoid Uncle Ravi! Search the grounds and find a way out of the colony.")

	# Instantiate Guest Enemy AI
	if guest_stalker == null:
		var guest_scene: PackedScene = load("res://scenes/enemy/Guest.tscn")
		if guest_scene:
			guest_stalker = guest_scene.instantiate()
			guest_stalker.name = "GuestStalker"
			add_child(guest_stalker)
			guest_stalker.global_position = Vector3(4.55, 0.55, -6.05)
			if guest_stalker.get("state") != null:
				guest_stalker.set("state", 1) # PATROL

	# Enable wardrobe hiding spot
	if wardrobe_interactable and wardrobe_interactable.has_method("set_enabled"):
		wardrobe_interactable.call("set_enabled", true)

	# Enable exploration interactables (Cassettes, Cellar Door)
	if tape1_interactable and tape1_interactable.has_method("set_enabled"):
		tape1_interactable.call("set_enabled", true)
	if cellar_door_interactable and cellar_door_interactable.has_method("set_enabled"):
		cellar_door_interactable.call("set_enabled", true)


func _on_toggle_wardrobe_hide() -> void:
	if not is_hiding:
		is_hiding = true
		_play_door_shut_sfx()
		show_subtitle("Aarav", "Holding breath inside wardrobe...", 2.5)
		if wardrobe_interactable:
			wardrobe_interactable.set_meta("prompt", "Exit Wardrobe")
		if player:
			player.global_position = Vector3(1.60, 4.06, -11.80)
	else:
		is_hiding = false
		_play_door_shut_sfx()
		show_subtitle("Aarav", "Stepping out...", 2.0)
		if wardrobe_interactable:
			wardrobe_interactable.set_meta("prompt", "Hide in Wardrobe")
		if player:
			player.global_position = Vector3(2.40, 4.06, -11.80)


func _trigger_uncle_catch_jumpscare() -> void:
	times_spotted += 1
	_play_audio_tone(90.0, 0.6, 1.0)
	_play_voice_line("res://assets/audio/voice/uncle_catch_whisper.wav", "Uncle Ravi", "There you are, Aarav. Where did you think you were going?", 3.2)

	# Flash screen red then black
	if _fade_rect:
		_fade_rect.color = Color(0.65, 0.05, 0.05, 0.8)
		var tw := create_tween()
		tw.tween_property(_fade_rect, "color:a", 1.0, 0.4)
		tw.tween_interval(1.8)
		tw.tween_callback(func() -> void:
			# Respawn at bedroom checkpoint
			if player:
				player.global_position = Vector3(2.40, 4.06, -11.80)
			if guest_stalker:
				guest_stalker.global_position = Vector3(4.55, 0.55, -6.05)
				if guest_stalker.get("state") != null:
					guest_stalker.set("state", 1)
			_fade_rect.color = Color(0, 0, 0, 1.0)
			var tw2 := create_tween()
			tw2.tween_property(_fade_rect, "color:a", 0.0, 1.2)
			show_subtitle("Aarav", "He found me... Need to be more careful.", 3.0)
		)


# =============================================================================
# MILESTONE 4: EXPLORATION AND ESCAPE
# =============================================================================
func _on_interact_tape(tape_id: int) -> void:
	tapes_collected += 1
	_play_latch_click_sfx()

	if tape_id == 1:
		if tape1_world_mesh: tape1_world_mesh.visible = false
		if tape1_interactable and tape1_interactable.has_method("set_enabled"):
			tape1_interactable.call("set_enabled", false)
		_play_voice_line("res://assets/audio/voice/tape1_audio.wav", "Recorded Tape", "If anyone finds this cassette... Ravi is not who he claims to be. I saw him dragging heavy bags into the cellar under the garden. God help me, I think he heard me...", 8.5)
	elif tape_id == 2:
		if tape2_world_mesh: tape2_world_mesh.visible = false
		if tape2_interactable and tape2_interactable.has_method("set_enabled"):
			tape2_interactable.call("set_enabled", false)
		_play_voice_line("res://assets/audio/voice/tape2_audio.wav", "Police Log", "Colony Patrol Log. Case 412: Neighbor Imran Siddiqui reported missing from 14 Briar Lane. Blood traces recovered near drainage canal. Suspect vehicle seen near house 12.", 9.5)


func _on_pickup_cellar_key() -> void:
	has_cellar_key = true
	_play_latch_click_sfx()

	if cellar_key_world_mesh:
		cellar_key_world_mesh.visible = false
	if cellar_key_interactable and cellar_key_interactable.has_method("set_enabled"):
		cellar_key_interactable.call("set_enabled", false)

	_play_voice_line("res://assets/audio/voice/aarav_cellar_key_found.wav", "Aarav", "A brass key labeled Cellar. This must open the locked cellar door downstairs.", 3.8)
	set_objective("Use the brass key to unlock the cellar entrance in the backyard.")


func _on_interact_cellar_door() -> void:
	if not has_cellar_key:
		_play_deadbolt_lock_sfx()
		show_subtitle("Aarav", "It's padlocked shut. Needs a small brass key.", 2.5)
		return

	current_stage = StoryStage.CELLAR_EXPLORATION
	_play_door_shut_sfx()
	if cellar_door_interactable and cellar_door_interactable.has_method("set_enabled"):
		cellar_door_interactable.call("set_enabled", false)

	set_objective("Search the cellar workshop for tools to escape.")
	show_subtitle("Aarav", "The cellar door opened... Cold air smelling of iron.", 3.5)

	# Reveal bolt cutters on cellar bench
	if bolt_cutters_world_mesh:
		bolt_cutters_world_mesh.visible = true
	if bolt_cutters_interactable and bolt_cutters_interactable.has_method("set_enabled"):
		bolt_cutters_interactable.call("set_enabled", true)


func _on_pickup_bolt_cutters() -> void:
	current_stage = StoryStage.BOLT_CUTTERS_FOUND
	has_bolt_cutters = true
	_play_latch_click_sfx()

	if bolt_cutters_world_mesh:
		bolt_cutters_world_mesh.visible = false
	if bolt_cutters_interactable and bolt_cutters_interactable.has_method("set_enabled"):
		bolt_cutters_interactable.call("set_enabled", false)

	_play_voice_line("res://assets/audio/voice/aarav_cutters_found.wav", "Aarav", "Heavy bolt cutters! I can cut the chains on the outer gate with these!", 3.8)
	set_objective("Sprint to the Colony Outer Gate and cut the chains to escape!")

	if gate_escape_interactable and gate_escape_interactable.has_method("set_enabled"):
		gate_escape_interactable.call("set_enabled", true)


func _on_interact_gate_escape() -> void:
	if not has_bolt_cutters:
		_play_deadbolt_lock_sfx()
		show_subtitle("Aarav", "The colony gate is chained shut. I need heavy bolt cutters to break through.", 3.0)
		return

	current_stage = StoryStage.ESCAPE_GATE_UNLOCKED
	if gate_escape_interactable and gate_escape_interactable.has_method("set_enabled"):
		gate_escape_interactable.call("set_enabled", false)

	# Snapping chains SFX
	_play_firm_knock_sfx()
	_play_deadbolt_lock_sfx()
	_play_voice_line("res://assets/audio/voice/aarav_escape_success.wav", "Aarav", "The chain snapped! I am out... I have to run!", 3.0)

	if player:
		var tw := create_tween()
		tw.tween_property(player, "global_position", Vector3(2.04, 0.45, 24.0), 2.5)

	get_tree().create_timer(2.0).timeout.connect(_trigger_game_completion_ending)


func _trigger_game_completion_ending() -> void:
	current_stage = StoryStage.GAME_COMPLETED
	game_ended = true
	print("[STORY] ALPHA COMPLETE: Player successfully escaped 12 Briar Lane!")

	if _end_screen:
		_end_screen.visible = true
		var tw := create_tween()
		tw.tween_property(_end_screen, "modulate:a", 1.0, 1.5)"""

assert old_blackout in code, "old_blackout not found"
code = code.replace(old_blackout, new_blackout)

# 5. Update _process to check new stage triggers
old_process_checks = """	# Staircase landing check for upstairs startle
	if current_stage == StoryStage.OVEN_RETRIEVED and not _startle_triggered:
		if pos.y > 2.5 and pos.z < -6.0:
			_trigger_upstairs_startle()"""

new_process_checks = """	# Staircase landing check for upstairs startle
	if current_stage == StoryStage.OVEN_RETRIEVED and not _startle_triggered:
		if pos.y > 2.5 and pos.z < -6.0:
			_trigger_upstairs_startle()

	# Uncle bedroom proximity check
	if current_stage == StoryStage.CHECK_UNCLE_ROOM and not uncle_room_checked:
		if pos.z < -10.0 and pos.x > 5.0 and pos.y > 3.5:
			_on_check_uncle_room()

	# Guest AI proximity check during stealth horror
	if (current_stage == StoryStage.STEALTH_SURVIVAL or current_stage == StoryStage.CELLAR_EXPLORATION) and not is_hiding and guest_stalker != null:
		var dist: float = pos.distance_to(guest_stalker.global_position)
		if dist < 1.8:
			_trigger_uncle_catch_jumpscare()"""

assert old_process_checks in code, "old_process_checks not found"
code = code.replace(old_process_checks, new_process_checks)

# 6. Add interactables and visual prop helpers to end of file
new_helpers = """

# =============================================================================
# MILESTONES 2 TO 5: INTERACTABLES & PROP CREATION
# =============================================================================
func _build_milestones_2_to_4_interactables() -> void:
	flashlight_pickup_interactable = _create_interactable("FlashlightPickupInteractable", Vector3(3.20, 4.40, -11.80), Vector3(0.8, 0.8, 0.8), "Pick up Flashlight", func():
		_on_pickup_flashlight()
	)
	flashlight_pickup_interactable.call("set_enabled", false)

	light_switch_interactable = _create_interactable("LightSwitchInteractable", Vector3(1.70, 4.80, -9.80), Vector3(0.6, 0.6, 0.6), "Flip Light Switch", func():
		_on_interact_light_switch()
	)
	light_switch_interactable.call("set_enabled", false)

	window_look_interactable = _create_interactable("WindowLookInteractable", Vector3(2.04, 4.80, -5.20), Vector3(1.2, 1.2, 0.8), "Look Outside Front Window", func():
		_on_interact_window_look()
	)
	window_look_interactable.call("set_enabled", false)

	uncle_room_interactable = _create_interactable("UncleRoomInteractable", Vector3(6.42, 4.06, -11.84), Vector3(2.0, 2.0, 2.0), "Check Uncle's Room", func():
		_on_check_uncle_room()
	)
	uncle_room_interactable.call("set_enabled", false)

	cellar_key_interactable = _create_interactable("CellarKeyInteractable", Vector3(7.20, 4.20, -10.50), Vector3(0.6, 0.6, 0.6), "Pick up Brass Cellar Key", func():
		_on_pickup_cellar_key()
	)
	cellar_key_interactable.call("set_enabled", false)

	tape2_interactable = _create_interactable("Tape2Interactable", Vector3(7.40, 4.20, -10.30), Vector3(0.6, 0.6, 0.6), "Play Cassette Tape 2", func():
		_on_interact_tape(2)
	)
	tape2_interactable.call("set_enabled", false)

	chained_door_interactable = _create_interactable("ChainedDoorInteractable", Vector3(2.04, 1.40, -1.80), Vector3(1.2, 2.0, 0.8), "Open Front Door", func():
		_on_interact_chained_door()
	)
	chained_door_interactable.call("set_enabled", false)

	kitchen_window_interactable = _create_interactable("KitchenWindowInteractable", Vector3(6.80, 1.40, -12.40), Vector3(1.2, 1.2, 0.8), "Unlatch Kitchen Window", func():
		_on_interact_kitchen_window()
	)
	kitchen_window_interactable.call("set_enabled", false)

	wardrobe_interactable = _create_interactable("WardrobeInteractable", Vector3(1.60, 4.06, -11.80), Vector3(1.2, 2.2, 1.2), "Hide in Wardrobe", func():
		_on_toggle_wardrobe_hide()
	)
	wardrobe_interactable.call("set_enabled", false)

	tape1_interactable = _create_interactable("Tape1Interactable", Vector3(6.20, 1.05, -8.20), Vector3(0.6, 0.6, 0.6), "Play Cassette Tape 1", func():
		_on_interact_tape(1)
	)
	tape1_interactable.call("set_enabled", false)

	cellar_door_interactable = _create_interactable("CellarDoorInteractable", Vector3(3.50, 0.45, -14.20), Vector3(1.6, 1.6, 1.6), "Unlock Cellar Door", func():
		_on_interact_cellar_door()
	)
	cellar_door_interactable.call("set_enabled", false)

	bolt_cutters_interactable = _create_interactable("BoltCuttersInteractable", Vector3(3.50, 0.45, -16.0), Vector3(0.8, 0.8, 0.8), "Pick up Heavy Bolt Cutters", func():
		_on_pickup_bolt_cutters()
	)
	bolt_cutters_interactable.call("set_enabled", false)

	gate_escape_interactable = _create_interactable("GateEscapeInteractable", Vector3(2.04, 0.45, 14.50), Vector3(2.5, 2.0, 1.5), "Cut Gate Chains", func():
		_on_interact_gate_escape()
	)
	gate_escape_interactable.call("set_enabled", false)


func _setup_milestones_2_to_4_props() -> void:
	# Flashlight on bedside table
	flashlight_world_mesh = _create_flashlight_mesh()
	flashlight_world_mesh.position = Vector3(3.20, 4.40, -11.80)
	add_child(flashlight_world_mesh)

	# Cellar key on Uncle's desk
	cellar_key_world_mesh = _create_key_mesh()
	cellar_key_world_mesh.position = Vector3(7.20, 4.20, -10.50)
	add_child(cellar_key_world_mesh)

	# Tape 2 on Uncle's desk
	tape2_world_mesh = _create_cassette_mesh("Tape 2")
	tape2_world_mesh.position = Vector3(7.40, 4.20, -10.30)
	add_child(tape2_world_mesh)

	# Tape 1 on Dining room sideboard
	tape1_world_mesh = _create_cassette_mesh("Tape 1")
	tape1_world_mesh.position = Vector3(6.20, 1.05, -8.20)
	add_child(tape1_world_mesh)

	# Bolt Cutters in Cellar
	bolt_cutters_world_mesh = _create_bolt_cutters_mesh()
	bolt_cutters_world_mesh.position = Vector3(3.50, 0.45, -16.0)
	bolt_cutters_world_mesh.visible = false
	add_child(bolt_cutters_world_mesh)

	# Silhouette outside on street
	window_silhouette_mesh = _create_silhouette_mesh()
	window_silhouette_mesh.position = Vector3(2.04, 0.45, 14.0)
	window_silhouette_mesh.visible = false
	add_child(window_silhouette_mesh)

	# Lightning Light
	storm_lightning_light = DirectionalLight3D.new()
	storm_lightning_light.name = "StormLightningLight"
	storm_lightning_light.light_energy = 0.0
	storm_lightning_light.light_color = Color(0.85, 0.90, 1.0)
	add_child(storm_lightning_light)

	# Build Alpha Ending Screen UI
	_build_alpha_ending_screen()


func _trigger_lightning_flash() -> void:
	if storm_lightning_light:
		storm_lightning_light.light_energy = 2.4
		_play_audio_tone(80.0, 0.4, 0.9)
		get_tree().create_timer(0.12).timeout.connect(func():
			storm_lightning_light.light_energy = 0.0
			get_tree().create_timer(0.08).timeout.connect(func():
				storm_lightning_light.light_energy = 1.8
				get_tree().create_timer(0.14).timeout.connect(func():
					storm_lightning_light.light_energy = 0.0
				)
			)
		)


func _create_flashlight_mesh() -> Node3D:
	var root_fl := Node3D.new()
	root_fl.name = "FlashlightPickupMesh"
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.035
	cyl.bottom_radius = 0.028
	cyl.height = 0.22
	cyl.radial_segments = 12
	mi.mesh = cyl
	mi.rotation_degrees = Vector3(0, 0, 90.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.20, 0.22)
	mat.metallic = 0.8
	mat.roughness = 0.3
	mi.material_override = mat
	root_fl.add_child(mi)

	var bulb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.025
	sphere.height = 0.05
	bulb.mesh = sphere
	bulb.position = Vector3(0.11, 0, 0)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.95, 0.90, 0.70)
	glow.emission_enabled = true
	glow.emission = Color(0.95, 0.90, 0.70)
	glow.emission_energy_multiplier = 0.8
	bulb.material_override = glow
	root_fl.add_child(bulb)
	return root_fl


func _create_key_mesh() -> Node3D:
	var root_k := Node3D.new()
	root_k.name = "CellarKeyMesh"
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.02, 0.08, 0.005)
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.70, 0.20)
	mat.metallic = 0.9
	mat.roughness = 0.25
	mi.material_override = mat
	root_k.add_child(mi)
	return root_k


func _create_cassette_mesh(lbl_text: String) -> Node3D:
	var root_c := Node3D.new()
	root_c.name = "CassetteMesh_" + lbl_text.replace(" ", "_")
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.10, 0.064, 0.012)
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.12, 0.14)
	mat.roughness = 0.6
	mi.material_override = mat
	root_c.add_child(mi)

	# Label strip
	var lbl := MeshInstance3D.new()
	var lbox := BoxMesh.new()
	lbox.size = Vector3(0.07, 0.035, 0.013)
	lbl.mesh = lbox
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.88, 0.85, 0.75)
	lmat.roughness = 0.8
	lbl.material_override = lmat
	root_c.add_child(lbl)
	return root_c


func _create_bolt_cutters_mesh() -> Node3D:
	var root_bc := Node3D.new()
	root_bc.name = "BoltCuttersMesh"
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.55, 0.12, 0.04)
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.15, 0.15)
	mat.metallic = 0.4
	mat.roughness = 0.4
	mi.material_override = mat
	root_bc.add_child(mi)
	return root_bc


func _create_silhouette_mesh() -> Node3D:
	var root_s := Node3D.new()
	root_s.name = "WindowSilhouetteMesh"
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.35
	cap.height = 1.85
	mi.mesh = cap
	mi.position = Vector3(0, 0.92, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.02, 0.03)
	mat.roughness = 0.9
	mi.material_override = mat
	root_s.add_child(mi)
	return root_s


func _build_alpha_ending_screen() -> void:
	if _ui == null:
		return
	_end_screen = Control.new()
	_end_screen.name = "AlphaEndingScreen"
	_end_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_screen.modulate.a = 0.0
	_end_screen.visible = false
	_ui.add_child(_end_screen)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.04, 0.06, 0.92)
	_end_screen.add_child(bg)

	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 14)
	_end_screen.add_child(center)

	var title := Label.new()
	title.text = "THE UNCLE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(0.96, 0.78, 0.38))
	center.add_child(title)

	var sub := Label.new()
	sub.text = "CHAPTER 1: ESCAPE FROM BRIAR LANE — SURVIVED"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.92, 0.92, 0.90))
	center.add_child(sub)

	var desc := Label.new()
	desc.text = "Aarav severed the chains and fled into the morning mist with the recorded evidence.\\nBy dawn, Sub-Inspector Farhan Ali and Colony Patrol breached 12 Briar Lane.\\nUncle Ravi was nowhere to be found... leaving only an open storm cellar and empty rooms."
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", Color(0.78, 0.80, 0.82))
	center.add_child(desc)

	var btn := Button.new()
	btn.text = "PLAY AGAIN / MAIN MENU"
	btn.add_theme_font_size_override("font_size", 14)
	btn.pressed.connect(func():
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	)
	center.add_child(btn)
"""

code += new_helpers

with open(PATH, "w", encoding="utf-8") as f:
    f.write(code)

print("Updated story_quest_director.gd successfully with Milestones 2-5 implementation!")
