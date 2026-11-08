extends Node3D
class_name StoryQuestDirector

## StoryQuestDirector — Manages Authoritative Domestic Narrative Arc (Chapter 1)
##
## AUTHORITATIVE SCENES:
##   Scene 1: Car Arrival (handled in intro_director.gd)
##   Scene 2: Uncle Welcomes Aarav (Porch knock, door opens, greeting, entry to house)
##   Scene 3: Dinner with Uncle Ravi (Table conversation, cutlery audio, eye contact, stand up)
##   Scene 4: Living Room & TV (Missing persons bulletin, Uncle bedtime)
##   Scene 5+: Kitchen hunger, police knock, blackout transition

enum StoryStage {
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
}

var current_stage: StoryStage = StoryStage.PORCH_APPROACH

# Character references
var player: CharacterBody3D = null
var uncle_actor: Node3D = null
var officer_actor: Node3D = null
var front_door: Node = null

# Interactables
var knock_interactable: StaticBody3D = null
var chair_interactable: StaticBody3D = null
var fridge_interactable: StaticBody3D = null
var oven_interactable: StaticBody3D = null
var door_encounter_interactable: StaticBody3D = null
var bed_interactable: StaticBody3D = null
var flashlight_interactable: StaticBody3D = null

# Table dressing nodes
var table_dressing: Node3D = null

# Uncle Animation & State
var _uncle_anim: AnimationPlayer = null
var _uncle_is_seated: bool = false
var _player_seated: bool = false
var _door_is_open: bool = false
var _original_cam_y: float = 1.60

# Audio players
var _audio_sfx: AudioStreamPlayer
var _audio_ambience: AudioStreamPlayer
var _audio_dialogue: AudioStreamPlayer
var _audio_footsteps: AudioStreamPlayer

# UI Nodes
var _ui: CanvasLayer = null
var _obj_panel: PanelContainer = null
var _obj_label: Label = null
var _subtitle_panel: PanelContainer = null
var _subtitle_speaker: Label = null
var _subtitle_text: Label = null
var _fade_rect: ColorRect = null

var _subtitle_timer: float = 0.0
var _game_time: float = 0.0
var _startle_triggered: bool = false

# Warm Interior Chandelier Lights
var _foyer_light: OmniLight3D = null
var _dining_light: OmniLight3D = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("story_director")

	_setup_audio()
	_build_narrative_hud()
	_setup_scene_lighting()
	_spawn_uncle_ravi()
	_dress_dining_table()
	_build_interactive_triggers()

	# Start Scene 2: Porch Approach
	call_deferred("_start_scene2_porch_approach")


func _setup_scene_lighting() -> void:
	if get_parent():
		_foyer_light = get_parent().get_node_or_null("FoyerCeilingLight") as OmniLight3D
		_dining_light = get_parent().get_node_or_null("DiningChandelierLight") as OmniLight3D

	if _foyer_light == null:
		_foyer_light = OmniLight3D.new()
		_foyer_light.name = "FoyerCeilingLight"
		_foyer_light.position = Vector3(2.04, 2.6, -2.4)
		_foyer_light.light_color = Color(1.0, 0.88, 0.68)
		_foyer_light.light_energy = 1.35
		_foyer_light.omni_range = 6.0
		_foyer_light.shadow_enabled = true
		add_child(_foyer_light)

	if _dining_light == null:
		_dining_light = OmniLight3D.new()
		_dining_light.name = "DiningChandelierLight"
		_dining_light.position = Vector3(7.57, 2.7, -6.81)
		_dining_light.light_color = Color(1.0, 0.90, 0.72)
		_dining_light.light_energy = 1.50
		_dining_light.omni_range = 6.5
		_dining_light.shadow_enabled = true
		add_child(_dining_light)


func is_blackout_active() -> bool:
	return current_stage == StoryStage.BLACKOUT_ACTIVE


func _play_voice_line(file_path: String, speaker: String, text: String, duration: float) -> void:
	var stream: AudioStream = null
	var mp3_path := file_path.get_basename() + ".mp3"
	if ResourceLoader.exists(mp3_path):
		stream = load(mp3_path) as AudioStream
	elif ResourceLoader.exists(file_path):
		stream = load(file_path) as AudioStream
	if stream:
		_audio_dialogue.stream = stream
		_audio_dialogue.volume_db = 1.0
		_audio_dialogue.play()
	show_subtitle(speaker, text, duration)
	print("[STORY] %s: '%s' (VOICE: %s)" % [speaker, text, file_path.get_file()])


# =============================================================================
# SCENE 2: UNCLE WELCOMES AARAV (PORCH APPROACH & GREETING)
# =============================================================================
func _start_scene2_porch_approach() -> void:
	current_stage = StoryStage.PORCH_APPROACH

	# Locate Front Door
	var doors := get_tree().get_nodes_in_group("front_door")
	if not doors.is_empty():
		front_door = doors[0]
	else:
		var hm := get_parent().get_node_or_null("HouseModel")
		if hm != null:
			var dm := hm.get_node_or_null("Door")
			if dm != null:
				front_door = dm.get_node_or_null("HouseDoor")

	if front_door != null:
		front_door.set("enabled", true)
		print("[STORY] Front door successfully acquired: %s" % str(front_door))
	else:
		printerr("[STORY ERROR] Could not find front door node!")

	# Set initial objective
	set_objective("Walk up to the front porch and knock on Uncle Ravi's door.")

	# Uncle Ravi stands inside the foyer waiting behind the door
	if uncle_actor:
		uncle_actor.global_position = Vector3(2.04, 0.45, -2.4)
		uncle_actor.rotation_degrees = Vector3(0, -90.0, 0) # Facing South (+Z) directly at Aarav on porch
		uncle_actor.visible = true
		if _uncle_anim:
			_uncle_anim.stop()

	# Porch knock interactable enabled
	if knock_interactable and knock_interactable.has_method("set_enabled"):
		knock_interactable.call("set_enabled", true)


func interact_front_door_knock() -> void:
	if current_stage != StoryStage.PORCH_APPROACH:
		return

	current_stage = StoryStage.PORCH_KNOCK
	if knock_interactable and knock_interactable.has_method("set_enabled"):
		knock_interactable.call("set_enabled", false)

	# 1. Firm wooden knock sound
	_play_firm_knock_sfx()
	show_subtitle("Aarav", "Uncle? It's Aarav.", 2.2)

	# 2. Footsteps approaching from inside foyer + spoken response (t=1.4s)
	get_tree().create_timer(1.4).timeout.connect(func() -> void:
		_play_foyer_footsteps()
		_play_voice_line("res://assets/audio/voice/uncle_knock_response.wav", "Uncle Ravi", "Aray, Aarav? Just a moment, beta... Coming!", 3.2)

		# 3. Latch click and door swing open (t=3.2s later -> cumulative 4.6s)
		get_tree().create_timer(3.2).timeout.connect(func() -> void:
			_play_latch_click_sfx()
			_door_is_open = true
			if front_door and front_door.has_method("open"):
				front_door.call("open")

			# 4. Uncle Ravi revealed in warm doorway greeting Aarav (t=0.6s later -> cumulative 5.2s)
			get_tree().create_timer(0.6).timeout.connect(func() -> void:
				_play_voice_line("res://assets/audio/voice/uncle_door_greeting.wav", "Uncle Ravi", "Aray, Aarav! You made it. Look at you... Come in, beta. Leave your bag in the foyer.", 5.5)
				_uncle_act_gesture("nod")

				# 5. Aarav responds with genuine spoken voice (t=5.6s later -> cumulative 10.8s)
				get_tree().create_timer(5.6).timeout.connect(func() -> void:
					_play_voice_line("res://assets/audio/voice/aarav_door_reply.wav", "Aarav", "Finally. I almost missed the turn onto Briar Lane. These streets all look the same at night.", 4.5)

					# 6. Uncle invites him in and steps aside (t=4.6s later -> cumulative 15.4s)
					get_tree().create_timer(4.6).timeout.connect(func() -> void:
						_play_voice_line("res://assets/audio/voice/uncle_dinner_ready.wav", "Uncle Ravi", "Come inside, dinner is ready. Leave your shoes by the mat. I just put the plates on the table.", 5.0)
						_uncle_step_aside()
						set_objective("Enter the house and follow Uncle Ravi to the dining room.")
						current_stage = StoryStage.ENTER_HOUSE
					)
				)
			)
		)
	)


func _uncle_step_aside() -> void:
	if uncle_actor:
		var tw := create_tween()
		tw.tween_property(uncle_actor, "position", Vector3(3.2, 0.45, -3.2), 1.6)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(uncle_actor, "rotation_degrees:y", -145.0, 1.2)


func _on_player_entered_foyer() -> void:
	if current_stage == StoryStage.WAIT_FOR_DINNER_SEATING or current_stage == StoryStage.DINNER_TABLE or current_stage == StoryStage.DINNER_FINISHED:
		return

	current_stage = StoryStage.WAIT_FOR_DINNER_SEATING

	# Front door closes firmly behind player
	if front_door and front_door.has_method("close"):
		front_door.call("close")
	_play_door_shut_sfx()

	# Uncle Ravi walks down hallway toward dining table Chair_04
	_walk_uncle_to_dining_table()


func _walk_uncle_to_dining_table() -> void:
	if uncle_actor == null:
		return

	var tw := create_tween()
	# Leg 1: hallway down
	tw.tween_property(uncle_actor, "position", Vector3(3.4, 0.45, -4.8), 2.0)
	# Leg 2: turn toward dining room
	tw.tween_property(uncle_actor, "position", Vector3(5.2, 0.45, -6.89), 2.2)
	# Leg 3: arrive at Chair_04 at dining table directly opposite Aarav's Chair_01
	tw.tween_property(uncle_actor, "position", Vector3(6.39, 0.45, -6.89), 1.8)

	tw.chain().tween_callback(func() -> void:
		_sit_uncle_at_table()
		set_objective("Take your seat at the dining table with Uncle Ravi.")
		if chair_interactable and chair_interactable.has_method("set_enabled"):
			chair_interactable.call("set_enabled", true)
	)


func _sit_uncle_at_table() -> void:
	_uncle_is_seated = true
	if _uncle_anim:
		_uncle_anim.stop()

	# Seated at Chair_04 facing Chair_01 directly across table
	if uncle_actor:
		var sk = uncle_actor.find_child("Skeleton3D", true, false) as Skeleton3D
		if sk:
			sk.reset_bone_poses()
		uncle_actor.position = Vector3(6.39, 0.45, -6.89)
		uncle_actor.rotation_degrees = Vector3(0, 0, 0)


func _uncle_act_gesture(gesture: String) -> void:
	if uncle_actor == null:
		return
	if gesture == "nod":
		var tw := create_tween()
		tw.tween_property(uncle_actor, "rotation_degrees:x", 6.0, 0.4)
		tw.tween_property(uncle_actor, "rotation_degrees:x", -3.0, 0.4)
		tw.tween_property(uncle_actor, "rotation_degrees:x", 0.0, 0.3)
	elif gesture == "serve":
		var tw := create_tween()
		tw.tween_property(uncle_actor, "rotation_degrees:x", 10.0, 0.6)
		tw.tween_property(uncle_actor, "rotation_degrees:y", 8.0, 0.6)
		tw.tween_interval(0.5)
		tw.tween_property(uncle_actor, "rotation_degrees:x", 0.0, 0.6)
		tw.tween_property(uncle_actor, "rotation_degrees:y", 0.0, 0.6)


# =============================================================================
# SCENE 3: DINNER WITH UNCLE RAVI (DOMESTIC CONVERSATION)
# =============================================================================
func advance_to_dinner() -> void:
	if current_stage != StoryStage.WAIT_FOR_DINNER_SEATING:
		return

	current_stage = StoryStage.DINNER_TABLE
	_player_seated = true

	if chair_interactable and chair_interactable.has_method("set_enabled"):
		chair_interactable.call("set_enabled", false)

	# Chair slide SFX
	_play_chair_slide_sfx()

	# Smooth camera glide into seated position looking across table at Uncle Ravi
	_seat_player_camera()

	set_objective("Enjoy dinner with Uncle Ravi.")

	# Timed Domestic Acting & Dialogue Performance Sheet:
	# Beat 1 (t=1.0s): Line 1 (Uncle Ravi: mother and health)
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		_play_cutlery_sfx()
		_play_voice_line("res://assets/audio/voice/uncle_dinner_line1.wav", "Uncle Ravi", "Eat, eat beta. It's late. How is your mother? She sounded tired when she called last Sunday.", 6.2)
		_uncle_act_gesture("nod")

		# Beat 2 (t=7.2s): Line 2 (Aarav: she's doing well)
		get_tree().create_timer(7.2).timeout.connect(func() -> void:
			_play_voice_line("res://assets/audio/voice/aarav_dinner_line1.wav", "Aarav", "She's doing well, Chacha. Just busy with work.", 3.0)

			# Beat 3 (t=4.0s): Line 3 (Uncle serves mutton salan with Dadi's spices)
			get_tree().create_timer(4.0).timeout.connect(func() -> void:
				_play_cutlery_sfx()
				_play_voice_line("res://assets/audio/voice/uncle_dinner_line2.wav", "Uncle Ravi", "Good. You need good food. Long drive from the station. Try the mutton salan, made with Dadi's spice blend.", 6.6)
				_uncle_act_gesture("serve")

				# Beat 4 (t=7.5s): Line 4 (Uncle domestic life on Briar Lane)
				get_tree().create_timer(7.5).timeout.connect(func() -> void:
					_play_voice_line("res://assets/audio/voice/uncle_dinner_line3.wav", "Uncle Ravi", "It's quiet here on Briar Lane. People mind their own business. I like things where they belong.", 5.7)
					_uncle_act_gesture("nod")

					# Beat 5 (t=6.8s): Line 5 (Dinner finish)
					get_tree().create_timer(6.8).timeout.connect(func() -> void:
						_play_voice_line("res://assets/audio/voice/uncle_dinner_finish.wav", "Uncle Ravi", "Take your time. When you're ready, stand up. I have your old room prepared upstairs.", 5.4)
						_conclude_dinner_scene()
					)
				)
			)
		)
	)


func _seat_player_camera() -> void:
	if player == null:
		return

	var cam: Camera3D = player.get_node_or_null("Head/Camera3D") as Camera3D
	var head: Node3D = player.get_node_or_null("Head") as Node3D
	if cam and head:
		_original_cam_y = head.position.y
		var tw := create_tween().set_parallel(true)
		tw.tween_property(player, "global_position", Vector3(8.70, 0.45, -6.89), 0.8)
		tw.tween_property(head, "position:y", 0.70, 0.8)
		tw.tween_property(cam, "position", Vector3.ZERO, 0.8)
		# Face Uncle Ravi directly across the dining table at Chair_04
		tw.tween_property(player, "rotation_degrees:y", 90.0, 0.8)
		tw.tween_property(head, "rotation_degrees:x", -4.0, 0.8)


func _conclude_dinner_scene() -> void:
	current_stage = StoryStage.DINNER_FINISHED
	set_objective("Press [E] to stand up from the dining table.")

	if chair_interactable and chair_interactable.has_method("set_enabled"):
		chair_interactable.set_meta("prompt", "Stand Up")
		chair_interactable.set_meta("callback", func():
			_stand_up_from_table()
		)
		chair_interactable.call("set_enabled", true)


func _stand_up_from_table() -> void:
	if not _player_seated:
		return

	_player_seated = false
	_play_chair_slide_sfx()

	if chair_interactable and chair_interactable.has_method("set_enabled"):
		chair_interactable.call("set_enabled", false)

	# Camera glides back up to standing eye height
	if player:
		var head: Node3D = player.get_node_or_null("Head") as Node3D
		if head:
			var tw := create_tween().set_parallel(true)
			tw.tween_property(head, "position:y", 1.65, 0.7)
			tw.tween_property(head, "rotation_degrees:x", 0.0, 0.7)

	set_objective("Dinner finished. Follow Uncle Ravi to the living room.")
	show_subtitle("Aarav", "That was wonderful. Thanks, Uncle.", 3.5)

	# Transition to Stage 6 (Living room)
	get_tree().create_timer(2.0).timeout.connect(_advance_to_living_room)


# =============================================================================
# SCENE 4: LIVING ROOM & TV (Ready for next sequence)
# =============================================================================
func _advance_to_living_room() -> void:
	current_stage = StoryStage.TV_EVENING
	set_objective("Follow Uncle Ravi to the living room.")
	show_subtitle("Uncle Ravi", "Let's see what's on the television before we turn in.", 4.5)
	print("[STORY] Uncle Ravi dialogue (VOICE PENDING): 'Let's see what's on the television before we turn in.'")

	# Uncle stands and walks to living room
	if uncle_actor:
		if _uncle_anim and _uncle_anim.has_animation("walk"):
			_uncle_anim.play("walk", 0.3)
		var tw := create_tween()
		tw.tween_property(uncle_actor, "global_position", Vector3(8.2, 0.45, -2.5), 3.5).set_trans(Tween.TRANS_SINE)
		tw.chain().tween_callback(func() -> void:
			uncle_actor.rotation_degrees = Vector3(0, 90, 0)
			if _uncle_anim and _uncle_anim.has_animation("guest_idle"):
				_uncle_anim.play("guest_idle", 0.3)
		)

	get_tree().create_timer(4.0).timeout.connect(_play_tv_bulletin)


func _play_tv_bulletin() -> void:
	_play_audio_tone(350.0, 0.6, 0.3)
	show_subtitle("TV Anchor", "[ ...City Police have issued an advisory for Shanti Enclave after two residents were reported missing earlier this week... ]", 5.5)

	get_tree().create_timer(6.0).timeout.connect(func() -> void:
		show_subtitle("Uncle Ravi", "Pah! Sensationalism. Probably ran off or had family squabbles. People always look for panic where there is none.", 5.5)
		print("[STORY] Uncle Ravi dialogue (VOICE PENDING): 'Pah! Sensationalism...'")

		get_tree().create_timer(6.0).timeout.connect(func() -> void:
			show_subtitle("Uncle Ravi", "I'm heading up to bed, Aarav. My knees ache in this cold. If you get hungry later, check the fridge. Lock the front door before you sleep.", 6.0)
			print("[STORY] Uncle Ravi dialogue (VOICE PENDING): 'I'm heading up to bed, Aarav...'")
			_advance_to_bedtime()
		)
	)


func _advance_to_bedtime() -> void:
	current_stage = StoryStage.UNCLE_BEDTIME
	set_objective("Wait for Uncle Ravi to head upstairs.")

	if uncle_actor:
		if _uncle_anim and _uncle_anim.has_animation("walk"):
			_uncle_anim.play("walk", 0.3)
		var tw := create_tween()
		tw.tween_property(uncle_actor, "global_position", Vector3(4.55, 0.55, -6.05), 3.5)
		tw.tween_property(uncle_actor, "global_position", Vector3(1.90, 2.22, -5.50), 3.0)
		tw.tween_property(uncle_actor, "global_position", Vector3(4.75, 3.95, -5.42), 3.0)
		tw.tween_property(uncle_actor, "global_position", Vector3(6.42, 4.06, -11.84), 4.0)
		tw.chain().tween_callback(func() -> void:
			_play_door_shut_sfx()
			if uncle_actor:
				uncle_actor.visible = false
			_trigger_kitchen_hunger()
		)


func _trigger_kitchen_hunger() -> void:
	current_stage = StoryStage.KITCHEN_HUNGER
	show_subtitle("Aarav", "11:30 PM already... Actually, I'm starving. Let me check the kitchen fridge.", 5.0)
	set_objective("Go to the kitchen and check the refrigerator for something to eat.")

	if fridge_interactable and fridge_interactable.has_method("set_enabled"):
		fridge_interactable.call("set_enabled", true)


# =============================================================================
# PROCESS LOOP (PLAYER DISTANCE & FOYER ENTRY CHECK)
# =============================================================================
func _process(delta: float) -> void:
	_game_time += delta

	if _subtitle_timer > 0.0:
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0:
			var tw := create_tween()
			tw.tween_property(_subtitle_panel, "modulate:a", 0.0, 0.35)

	if player == null:
		player = get_parent().get_node_or_null("Player") as CharacterBody3D

	if player == null:
		return

	var pos: Vector3 = player.global_position

	# Check for foyer entry when stage is ENTER_HOUSE or when door is open
	if current_stage == StoryStage.ENTER_HOUSE or (current_stage == StoryStage.PORCH_KNOCK and _door_is_open):
		# Player crosses door threshold (Z < -1.8 inside foyer)
		if pos.z < -1.8 and pos.x > 1.0 and pos.x < 4.2:
			_on_player_entered_foyer()


# =============================================================================
# SPAWN & VISUAL SETUP
# =============================================================================
func _spawn_uncle_ravi() -> void:
	if uncle_actor == null and get_parent():
		uncle_actor = get_parent().get_node_or_null("UncleRaviActor")

	if uncle_actor == null:
		var idle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
		if idle_scene:
			uncle_actor = idle_scene.instantiate()
			uncle_actor.name = "UncleRaviActor"
			add_child(uncle_actor)

	if uncle_actor:
		_uncle_anim = uncle_actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var walk_scene: PackedScene = load("res://assets/animations/guest_walk.glb")
		if walk_scene and _uncle_anim and not _uncle_anim.has_animation("walk"):
			var walk_temp = walk_scene.instantiate()
			var walk_ap = walk_temp.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if walk_ap and walk_ap.has_animation("guest_walk"):
				var w_anim: Animation = walk_ap.get_animation("guest_walk")
				var lib = _uncle_anim.get_animation_library("")
				if lib == null:
					lib = AnimationLibrary.new()
					_uncle_anim.add_animation_library("", lib)
				lib.add_animation("walk", w_anim)
			walk_temp.free()

		uncle_actor.position = Vector3(2.04, 0.45, -2.4)
		uncle_actor.rotation_degrees = Vector3(0, -90.0, 0)
		uncle_actor.visible = true
		if _uncle_anim:
			_uncle_anim.stop()


func _dress_dining_table() -> void:
	if table_dressing != null:
		return

	table_dressing = Node3D.new()
	table_dressing.name = "TableDressing"
	if get_parent():
		get_parent().add_child(table_dressing)
	else:
		add_child(table_dressing)

	# 1. Ceramic plate for Uncle Ravi at Chair_04 (6.95, 1.14, -6.89)
	var plate_ravi := _create_plate_mesh()
	plate_ravi.position = Vector3(6.95, 1.14, -6.89)
	table_dressing.add_child(plate_ravi)

	# 2. Ceramic plate for Aarav at Chair_01 (8.25, 1.14, -6.89)
	var plate_aarav := _create_plate_mesh()
	plate_aarav.position = Vector3(8.25, 1.14, -6.89)
	table_dressing.add_child(plate_aarav)

	# 3. Serving platter with mutton salan curry and rotis in center (7.57, 1.14, -6.89)
	var platter := _create_food_platter()
	platter.position = Vector3(7.57, 1.14, -6.89)
	table_dressing.add_child(platter)

	# 4. Two water tumblers (7.05, 1.14, -6.60) and (8.15, 1.14, -6.60)
	var tumbler1 := _create_tumbler_mesh()
	tumbler1.position = Vector3(7.05, 1.14, -6.60)
	table_dressing.add_child(tumbler1)

	var tumbler2 := _create_tumbler_mesh()
	tumbler2.position = Vector3(8.15, 1.14, -6.60)
	table_dressing.add_child(tumbler2)


func _create_plate_mesh() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.13
	cyl.height = 0.018
	cyl.radial_segments = 16
	mi.mesh = cyl

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.94, 0.90)
	mat.roughness = 0.28
	mi.material_override = mat
	return mi


func _create_food_platter() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.24
	cyl.bottom_radius = 0.20
	cyl.height = 0.035
	cyl.radial_segments = 16
	mi.mesh = cyl

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.48, 0.24, 0.12)  # Rich brown mutton salan & roti tones
	mat.roughness = 0.65
	mi.material_override = mat
	return mi


func _create_tumbler_mesh() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.045
	cyl.bottom_radius = 0.038
	cyl.height = 0.12
	cyl.radial_segments = 12
	mi.mesh = cyl

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.88, 0.92, 0.9)  # Steel water tumbler
	mat.metallic = 0.85
	mat.roughness = 0.25
	mi.material_override = mat
	return mi


# =============================================================================
# INTERACTIVE TRIGGERS SETUP
# =============================================================================
func _build_interactive_triggers() -> void:
	# 1. Front Porch Knock Interactable at (2.04, 1.4, -1.60) directly on the door leaf
	knock_interactable = _create_interactable("PorchKnockInteractable", Vector3(2.04, 1.4, -1.60), Vector3(1.2, 2.0, 0.6), "Knock on Front Door", func():
		interact_front_door_knock()
	)
	knock_interactable.call("set_enabled", true)

	# 2. Dining Chair Interactable at (8.50, 0.8, -6.90)
	chair_interactable = _create_interactable("ChairInteractable", Vector3(8.50, 0.8, -6.90), Vector3(1.4, 1.2, 1.4), "Sit Down for Dinner", func():
		advance_to_dinner()
	)
	chair_interactable.call("set_enabled", false)

	# 3. Refrigerator Interactable at (8.25, 1.0, -12.36)
	fridge_interactable = _create_interactable("FridgeInteractable", Vector3(8.25, 1.0, -12.36), Vector3(1.0, 1.8, 0.9), "Open Refrigerator", func():
		pass
	)
	fridge_interactable.call("set_enabled", false)


func _create_interactable(node_name: String, pos: Vector3, size: Vector3, default_prompt: String, on_interact: Callable) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1 << 3  # INTERACTABLE_LAYER (layer 4 = mask 8)
	body.collision_mask = 0

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	body.add_child(col)

	body.set_meta("prompt", default_prompt)
	body.set_meta("enabled", true)
	body.set_meta("callback", on_interact)
	body.set_script(load("res://scripts/interactables/story_interactable_proxy.gd"))

	add_child(body)
	body.global_position = pos
	return body


# =============================================================================
# AUDIO SFX & CUES
# =============================================================================
func _setup_audio() -> void:
	_audio_sfx = AudioStreamPlayer.new()
	_audio_sfx.bus = "Master"
	add_child(_audio_sfx)

	_audio_dialogue = AudioStreamPlayer.new()
	_audio_dialogue.bus = "Master"
	add_child(_audio_dialogue)

	_audio_ambience = AudioStreamPlayer.new()
	_audio_ambience.bus = "Master"
	add_child(_audio_ambience)

	_audio_footsteps = AudioStreamPlayer.new()
	_audio_footsteps.bus = "Master"
	add_child(_audio_footsteps)

	# Ambient wind outside
	if ResourceLoader.exists("res://assets/audio/amb_wind_trees.tres"):
		_audio_ambience.stream = load("res://assets/audio/amb_wind_trees.tres")
		_audio_ambience.volume_db = -8.0
		_audio_ambience.play()


func _play_firm_knock_sfx() -> void:
	if ResourceLoader.exists("res://assets/audio/guest_thump.tres"):
		_audio_sfx.stream = load("res://assets/audio/guest_thump.tres")
		_audio_sfx.volume_db = 2.0
		_audio_sfx.play()
	else:
		_play_audio_tone(180.0, 0.18, 0.8)


func _play_foyer_footsteps() -> void:
	if ResourceLoader.exists("res://assets/audio/footstep_wood.tres"):
		_audio_footsteps.stream = load("res://assets/audio/footstep_wood.tres")
		_audio_footsteps.volume_db = -2.0
		_audio_footsteps.play()
		get_tree().create_timer(0.6).timeout.connect(func():
			_audio_footsteps.play()
		)
		get_tree().create_timer(1.2).timeout.connect(func():
			_audio_footsteps.play()
		)


func _play_latch_click_sfx() -> void:
	if ResourceLoader.exists("res://assets/audio/ui/switch_001.wav"):
		_audio_sfx.stream = load("res://assets/audio/ui/switch_001.wav")
		_audio_sfx.volume_db = 3.0
		_audio_sfx.play()


func _play_door_shut_sfx() -> void:
	if ResourceLoader.exists("res://assets/audio/sfx/wood_door.tres"):
		_audio_sfx.stream = load("res://assets/audio/sfx/wood_door.tres")
		_audio_sfx.volume_db = 0.0
		_audio_sfx.play()


func _play_chair_slide_sfx() -> void:
	if ResourceLoader.exists("res://assets/audio/sfx/wood_furniture.tres"):
		_audio_sfx.stream = load("res://assets/audio/sfx/wood_furniture.tres")
		_audio_sfx.volume_db = -2.0
		_audio_sfx.play()


func _play_cutlery_sfx() -> void:
	if ResourceLoader.exists("res://assets/audio/sfx/glass_clink.tres"):
		_audio_sfx.stream = load("res://assets/audio/sfx/glass_clink.tres")
		_audio_sfx.volume_db = -6.0
		_audio_sfx.play()
	elif ResourceLoader.exists("res://assets/audio/sfx/metal_clank.tres"):
		_audio_sfx.stream = load("res://assets/audio/sfx/metal_clank.tres")
		_audio_sfx.volume_db = -8.0
		_audio_sfx.play()


func _play_audio_tone(freq: float, duration: float, vol: float = 0.5) -> void:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var frames := PackedByteArray()
	var total := int(duration * 22050.0)
	for i in range(total):
		var t := float(i) / 22050.0
		var env := sin((float(i) / float(total)) * PI)
		var s := int(sin(t * freq * TAU) * 14000.0 * env * vol)
		frames.append(s & 0xFF)
		frames.append((s >> 8) & 0xFF)
	stream.data = frames
	_audio_sfx.stream = stream
	_audio_sfx.play()


# =============================================================================
# HUD & SUBTITLE SYSTEM
# =============================================================================
func _build_narrative_hud() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 95
	add_child(_ui)

	# Top objective banner
	_obj_panel = PanelContainer.new()
	_obj_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_obj_panel.offset_top = 18.0
	_obj_panel.offset_bottom = 54.0
	_obj_panel.offset_left = 160.0
	_obj_panel.offset_right = -160.0

	var obj_style := StyleBoxFlat.new()
	obj_style.bg_color = Color(0.04, 0.05, 0.08, 0.85)
	obj_style.border_color = Color(0.75, 0.60, 0.25, 0.85)
	obj_style.set_border_width_all(1)
	obj_style.set_corner_radius_all(3)
	_obj_panel.add_theme_stylebox_override("panel", obj_style)

	_obj_label = Label.new()
	_obj_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_obj_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_obj_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_obj_label.add_theme_font_size_override("font_size", 14)
	_obj_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.65))
	_obj_panel.add_child(_obj_label)
	_ui.add_child(_obj_panel)

	# Bottom subtitle panel
	_subtitle_panel = PanelContainer.new()
	_subtitle_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_subtitle_panel.offset_top = -105.0
	_subtitle_panel.offset_bottom = -25.0
	_subtitle_panel.offset_left = 120.0
	_subtitle_panel.offset_right = -120.0
	_subtitle_panel.modulate.a = 0.0

	var sub_style := StyleBoxFlat.new()
	sub_style.bg_color = Color(0.02, 0.03, 0.05, 0.90)
	sub_style.border_color = Color(0.35, 0.35, 0.40, 0.5)
	sub_style.set_border_width_all(1)
	sub_style.set_corner_radius_all(3)
	_subtitle_panel.add_theme_stylebox_override("panel", sub_style)

	var sub_vbox := VBoxContainer.new()
	sub_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	sub_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_vbox.add_theme_constant_override("separation", 3)
	_subtitle_panel.add_child(sub_vbox)

	_subtitle_speaker = Label.new()
	_subtitle_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_speaker.add_theme_font_size_override("font_size", 13)
	_subtitle_speaker.add_theme_color_override("font_color", Color(0.95, 0.75, 0.35))
	sub_vbox.add_child(_subtitle_speaker)

	_subtitle_text = Label.new()
	_subtitle_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_text.add_theme_font_size_override("font_size", 15)
	_subtitle_text.add_theme_color_override("font_color", Color(0.95, 0.95, 0.92))
	sub_vbox.add_child(_subtitle_text)

	_ui.add_child(_subtitle_panel)


func set_objective(text: String) -> void:
	if _obj_label:
		_obj_label.text = "OBJECTIVE: " + text
	if _obj_panel:
		_obj_panel.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_obj_panel, "modulate:a", 1.0, 0.4)


func show_subtitle(speaker: String, text: String, duration: float = 4.0) -> void:
	if _subtitle_speaker:
		_subtitle_speaker.text = speaker.to_upper()
	if _subtitle_text:
		_subtitle_text.text = "\"" + text + "\""
	_subtitle_timer = duration

	if _subtitle_panel:
		_subtitle_panel.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_subtitle_panel, "modulate:a", 1.0, 0.25)
