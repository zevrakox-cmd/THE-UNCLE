extends Node3D
class_name StoryQuestDirector

## StoryQuestDirector — Authoritative Domestic Narrative Arc & Gameplay Director
##
## AUTHORITATIVE STORY SCENES:
##   Scene 1: Car Arrival (handled in intro_director.gd)
##   Scene 2: Uncle Welcomes Aarav (Porch knock, door opens, greeting, entry to house)
##   Scene 3: Dinner with Uncle Ravi (Table conversation, cutlery audio, eye contact, stand up)
##   Scene 4: Living Room & TV (Missing persons bulletin, Uncle bedtime)
##   Scene 5: Kitchen Hunger & Cooking (Fridge, food container pickup, oven dial)
##   Scene 6: Police Knock (Sub-Inspector Farhan Ali inquiry, door deadbolt lock)
##   Scene 7: Oven Retrieval & Upstairs Startle (Food retrieved, hallway shadow encounter)
##   Scene 8: Guest Bedroom Sleep -> Blackout Transition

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

# Physical Interactables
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

# Visual & Narrative props
var table_dressing: Node3D = null
var food_container_mesh: MeshInstance3D = null

# Uncle & Actor Animation State
var _uncle_anim: AnimationPlayer = null
var _uncle_is_seated: bool = false
var _player_seated: bool = false
var _door_is_open: bool = false
var _has_food_container: bool = false
var _food_heated: bool = false
var _door_deadbolted: bool = false
var _oven_ticking: bool = false
var _startle_triggered: bool = false

# Audio players
var _audio_sfx: AudioStreamPlayer
var _audio_ambience: AudioStreamPlayer
var _audio_dialogue: AudioStreamPlayer
var _audio_footsteps: AudioStreamPlayer
var _audio_ticking: AudioStreamPlayer

# UI Nodes (Clean Minimalist HUD — Zero Opaque Black Cards)
var _ui: CanvasLayer = null
var _obj_container: Control = null
var _obj_header: Label = null
var _obj_label: Label = null
var _subtitle_container: Control = null
var _subtitle_speaker: Label = null
var _subtitle_text: Label = null
var _fade_rect: ColorRect = null

var _subtitle_timer: float = 0.0
var _obj_timer: float = 0.0
var _game_time: float = 0.0
var _objective_history: Array[String] = []
var _objective_visible_manually: bool = false

# Lights
var _foyer_light: OmniLight3D = null
var _dining_light: OmniLight3D = null
var _door_key_light: OmniLight3D = null
var _dining_key_light: OmniLight3D = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("story_director")

	_reposition_dining_vase()
	_setup_audio()
	_build_narrative_hud()
	_setup_scene_lighting()
	_spawn_uncle_ravi()
	_dress_dining_table()
	_build_interactive_triggers()

	# Start Scene 2: Porch Approach
	call_deferred("_start_scene2_porch_approach")


func _reposition_dining_vase() -> void:
	if get_parent():
		var hm = get_parent().get_node_or_null("HouseModel")
		if hm:
			var fl: Node3D = hm.get_node_or_null("Flower_Table") as Node3D
			if fl:
				fl.visible = false
				fl.position.z = -7.75
				fl.scale = Vector3(0.01, 0.01, 0.01)
				print("[STORY] Dining table centerpiece Flower_Table hidden and removed from sightlines.")




func _setup_scene_lighting() -> void:
	if get_parent():
		_foyer_light = get_parent().get_node_or_null("FoyerCeilingLight") as OmniLight3D
		_dining_light = get_parent().get_node_or_null("DiningChandelierLight") as OmniLight3D
		_door_key_light = get_parent().get_node_or_null("DoorGreetingKeyLight") as OmniLight3D
		_dining_key_light = get_parent().get_node_or_null("UncleDiningKeyLight") as OmniLight3D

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
		_audio_dialogue.volume_db = 4.0
		_audio_dialogue.play()
	show_subtitle(speaker, text, duration)
	print("[STORY] %s: '%s' (VOICE: %s)" % [speaker, text, file_path.get_file()])


# =============================================================================
# SCENE 2: UNCLE WELCOMES AARAV (PORCH APPROACH & GREETING)
# =============================================================================
func _start_scene2_porch_approach() -> void:
	current_stage = StoryStage.PORCH_APPROACH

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

	set_objective("Walk up to the front porch and knock on Uncle Ravi's door.")

	if uncle_actor:
		uncle_actor.global_position = Vector3(2.04, 0.45, -2.4)
		uncle_actor.rotation_degrees = Vector3(0, -90.0, 0)
		uncle_actor.visible = true
		if _uncle_anim:
			_uncle_anim.stop()

	if knock_interactable and knock_interactable.has_method("set_enabled"):
		knock_interactable.call("set_enabled", true)


func interact_front_door_knock() -> void:
	if current_stage != StoryStage.PORCH_APPROACH:
		return

	current_stage = StoryStage.PORCH_KNOCK
	if knock_interactable and knock_interactable.has_method("set_enabled"):
		knock_interactable.call("set_enabled", false)

	_play_firm_knock_sfx()
	show_subtitle("Aarav", "Uncle? It's Aarav.", 2.2)

	get_tree().create_timer(1.4).timeout.connect(func() -> void:
		_play_foyer_footsteps()
		_play_voice_line("res://assets/audio/voice/uncle_knock_response.wav", "Uncle Ravi", "Aray, Aarav? Just a moment, beta... Coming!", 3.2)

		get_tree().create_timer(3.2).timeout.connect(func() -> void:
			_play_latch_click_sfx()
			_door_is_open = true
			if front_door and front_door.has_method("open"):
				front_door.call("open")

			get_tree().create_timer(0.6).timeout.connect(func() -> void:
				_play_voice_line("res://assets/audio/voice/uncle_door_greeting.wav", "Uncle Ravi", "Aray, Aarav! You made it. Look at you... Come in, beta. Leave your bag in the foyer.", 5.5)
				_uncle_act_gesture("nod")

				get_tree().create_timer(5.6).timeout.connect(func() -> void:
					_play_voice_line("res://assets/audio/voice/aarav_door_reply.wav", "Aarav", "Finally. I almost missed the turn onto Briar Lane. These streets all look the same at night.", 4.5)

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
	if current_stage >= StoryStage.WAIT_FOR_DINNER_SEATING:
		return

	current_stage = StoryStage.WAIT_FOR_DINNER_SEATING

	if front_door and front_door.has_method("close"):
		front_door.call("close")
	_play_door_shut_sfx()

	_walk_uncle_to_dining_table()


func _walk_uncle_to_dining_table() -> void:
	if uncle_actor == null:
		return

	if _uncle_anim and _uncle_anim.has_animation("walk"):
		_uncle_anim.play("walk", 0.3)

	var tw := create_tween()
	tw.tween_property(uncle_actor, "position", Vector3(3.4, 0.45, -4.8), 2.0)
	tw.tween_property(uncle_actor, "position", Vector3(5.2, 0.45, -6.89), 2.2)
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

	if uncle_actor:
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

	_play_chair_slide_sfx()
	_seat_player_camera()
	set_objective("Enjoy dinner with Uncle Ravi.")

	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		_play_cutlery_sfx()
		_play_voice_line("res://assets/audio/voice/uncle_dinner_line1.wav", "Uncle Ravi", "Eat, eat beta. It's late. How is your mother? She sounded tired when she called last Sunday.", 6.2)
		_uncle_act_gesture("nod")

		get_tree().create_timer(7.2).timeout.connect(func() -> void:
			_play_voice_line("res://assets/audio/voice/aarav_dinner_line1.wav", "Aarav", "She's doing well, Chacha. Just busy with work.", 3.0)

			get_tree().create_timer(4.0).timeout.connect(func() -> void:
				_play_cutlery_sfx()
				_play_voice_line("res://assets/audio/voice/uncle_dinner_line2.wav", "Uncle Ravi", "Good. You need good food. Long drive from the station. Try the mutton salan, made with Dadi's spice blend.", 6.6)
				_uncle_act_gesture("serve")

				get_tree().create_timer(7.5).timeout.connect(func() -> void:
					_play_voice_line("res://assets/audio/voice/uncle_dinner_line3.wav", "Uncle Ravi", "It's quiet here on Briar Lane. People mind their own business. I like things where they belong.", 5.7)
					_uncle_act_gesture("nod")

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
		# Lock horizontally behind chair safely outside tabletop footprint
		player.global_position = Vector3(8.70, 0.45, -6.89)
		player.rotation_degrees.y = 90.0
		cam.position = Vector3.ZERO
		head.rotation_degrees.x = -4.0
		head.position.y = 1.65

		# Strictly vertical descent — zero clipping through tabletop!
		var tw := create_tween()
		tw.tween_property(head, "position:y", 0.75, 0.65)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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

	if player:
		var head: Node3D = player.get_node_or_null("Head") as Node3D
		if head:
			var tw := create_tween()
			tw.tween_property(head, "position:y", 1.65, 0.65)\
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	set_objective("Follow Uncle Ravi to the living room.")
	show_subtitle("Aarav", "That was wonderful. Thanks, Uncle.", 3.5)

	get_tree().create_timer(1.8).timeout.connect(_advance_to_living_room)


# =============================================================================
# SCENE 4: LIVING ROOM & TV
# =============================================================================
func _advance_to_living_room() -> void:
	current_stage = StoryStage.TV_EVENING
	set_objective("Follow Uncle Ravi to the living room.")

	if uncle_actor:
		if _uncle_anim and _uncle_anim.has_animation("walk"):
			_uncle_anim.play("walk", 0.3)
		var tw := create_tween()
		tw.tween_property(uncle_actor, "global_position", Vector3(8.20, 0.45, -2.50), 3.2)\
			.set_trans(Tween.TRANS_SINE)
		tw.chain().tween_callback(func() -> void:
			uncle_actor.rotation_degrees = Vector3(0, 90.0, 0)
			if _uncle_anim:
				_uncle_anim.stop()
		)

	get_tree().create_timer(2.0).timeout.connect(func() -> void:
		_play_voice_line("res://assets/audio/voice/uncle_tv_line1.wav", "Uncle Ravi", "Let's see what's on the television before we turn in.", 4.0)
		get_tree().create_timer(4.2).timeout.connect(_play_tv_bulletin)
	)


func _play_tv_bulletin() -> void:
	_turn_on_tv_screen()
	_play_voice_line("res://assets/audio/voice/tv_news_bulletin.wav", "TV Anchor", "City Police have issued an advisory for Shanti Enclave after two residents were reported missing earlier this week. Residents are urged to lock all doors and avoid isolated streets after dark.", 9.5)

	get_tree().create_timer(10.2).timeout.connect(func() -> void:
		_play_voice_line("res://assets/audio/voice/uncle_tv_react.wav", "Uncle Ravi", "Pah! Sensationalism. Probably ran off or had family squabbles. People always look for panic where there is none.", 6.2)
		_uncle_act_gesture("nod")

		get_tree().create_timer(6.8).timeout.connect(func() -> void:
			_play_voice_line("res://assets/audio/voice/uncle_bedtime.wav", "Uncle Ravi", "I'm heading up to bed, Aarav. My knees ache in this cold. If you get hungry later, check the fridge. Lock the front door before you sleep.", 7.2)
			get_tree().create_timer(7.5).timeout.connect(_advance_to_bedtime)
		)
	)


func _turn_on_tv_screen() -> void:
	_play_audio_tone(350.0, 0.4, 0.4)
	var hm := get_parent().get_node_or_null("HouseModel")
	if hm:
		for n in hm.find_children("*tv*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var glow := StandardMaterial3D.new()
			glow.albedo_color = Color(0.2, 0.35, 0.45)
			glow.emission_enabled = true
			glow.emission = Color(0.3, 0.5, 0.7)
			glow.emission_energy_multiplier = 1.2
			mi.material_override = glow


func _advance_to_bedtime() -> void:
	current_stage = StoryStage.UNCLE_BEDTIME
	set_objective("Wait for Uncle Ravi to head upstairs.")

	if uncle_actor:
		if _uncle_anim and _uncle_anim.has_animation("walk"):
			_uncle_anim.play("walk", 0.3)
		var tw := create_tween()
		tw.tween_property(uncle_actor, "global_position", Vector3(4.55, 0.55, -6.05), 3.0)
		tw.tween_property(uncle_actor, "global_position", Vector3(1.90, 2.22, -5.50), 2.5)
		tw.tween_property(uncle_actor, "global_position", Vector3(4.75, 3.95, -5.42), 2.5)
		tw.tween_property(uncle_actor, "global_position", Vector3(6.42, 4.06, -11.84), 3.5)
		tw.chain().tween_callback(func() -> void:
			_play_door_shut_sfx()
			if uncle_actor:
				uncle_actor.visible = false
			_trigger_kitchen_hunger()
		)


# =============================================================================
# SCENE 5: KITCHEN HUNGER & COOKING
# =============================================================================
func _trigger_kitchen_hunger() -> void:
	current_stage = StoryStage.KITCHEN_HUNGER
	_play_voice_line("res://assets/audio/voice/aarav_hungry.wav", "Aarav", "11:30 PM already... Actually, I'm starving. Let me check the kitchen fridge.", 4.5)
	set_objective("Go to the kitchen and check the refrigerator for something to eat.")

	if fridge_interactable and fridge_interactable.has_method("set_enabled"):
		fridge_interactable.set_meta("prompt", "Open Refrigerator")
		fridge_interactable.set_meta("callback", func():
			_on_fridge_open()
		)
		fridge_interactable.call("set_enabled", true)


func _on_fridge_open() -> void:
	_play_latch_click_sfx()
	if fridge_interactable and fridge_interactable.has_method("set_enabled"):
		fridge_interactable.call("set_enabled", false)

	# Spawn leftover mutton container inside fridge
	if food_container_mesh == null:
		food_container_mesh = _create_food_container_mesh()
		food_container_mesh.position = Vector3(8.25, 1.05, -12.30)
		add_child(food_container_mesh)

	set_objective("Pick up the food container from the refrigerator.")

	if food_pickup_interactable and food_pickup_interactable.has_method("set_enabled"):
		food_pickup_interactable.set_meta("prompt", "Pick up Leftovers")
		food_pickup_interactable.set_meta("callback", func():
			_on_food_pickup()
		)
		food_pickup_interactable.call("set_enabled", true)


func _on_food_pickup() -> void:
	_has_food_container = true
	_play_cutlery_sfx()
	if food_container_mesh:
		food_container_mesh.visible = false
	if food_pickup_interactable and food_pickup_interactable.has_method("set_enabled"):
		food_pickup_interactable.call("set_enabled", false)

	_play_door_shut_sfx()
	set_objective("Place the food container in the kitchen oven.")

	if oven_interactable and oven_interactable.has_method("set_enabled"):
		oven_interactable.set_meta("prompt", "Place Food in Oven")
		oven_interactable.set_meta("callback", func():
			_on_oven_place()
		)
		oven_interactable.call("set_enabled", true)


func _on_oven_place() -> void:
	current_stage = StoryStage.OVEN_COOKING
	_play_latch_click_sfx()
	if oven_interactable and oven_interactable.has_method("set_enabled"):
		oven_interactable.call("set_enabled", false)

	set_objective("Turn on the oven cooking timer dial.")

	if oven_dial_interactable and oven_dial_interactable.has_method("set_enabled"):
		oven_dial_interactable.set_meta("prompt", "Turn Timer Dial")
		oven_dial_interactable.set_meta("callback", func():
			_on_oven_timer_dial()
		)
		oven_dial_interactable.call("set_enabled", true)


func _on_oven_timer_dial() -> void:
	_play_latch_click_sfx()
	if oven_dial_interactable and oven_dial_interactable.has_method("set_enabled"):
		oven_dial_interactable.call("set_enabled", false)

	_start_oven_ticking()
	set_objective("Wait for your food to heat up.")

	# After 2.5 seconds of ticking, sudden police knocking at front door!
	get_tree().create_timer(2.5).timeout.connect(_trigger_police_encounter)


func _start_oven_ticking() -> void:
	_oven_ticking = true
	_audio_ticking.volume_db = -6.0
	_play_audio_tone(800.0, 0.05, 0.3)


# =============================================================================
# SCENE 6: POLICE KNOCK (SUB-INSPECTOR FARHAN ALI)
# =============================================================================
func _trigger_police_encounter() -> void:
	current_stage = StoryStage.POLICE_ENCOUNTER
	_play_police_knock_sfx()

	show_subtitle("Aarav", "Who could that be at this hour?", 3.0)
	set_objective("Answer the knocking at the front door.")

	_spawn_police_officer()

	if police_door_interactable and police_door_interactable.has_method("set_enabled"):
		police_door_interactable.set_meta("prompt", "Open Front Door")
		police_door_interactable.set_meta("callback", func():
			_on_open_door_for_police()
		)
		police_door_interactable.call("set_enabled", true)


func _spawn_police_officer() -> void:
	if officer_actor == null:
		var officer_mesh := _create_officer_mesh()
		officer_actor = officer_mesh
		add_child(officer_actor)
	officer_actor.global_position = Vector3(2.04, 0.45, -0.60)
	officer_actor.rotation_degrees = Vector3(0, 0, 0)
	officer_actor.visible = true


func _on_open_door_for_police() -> void:
	if police_door_interactable and police_door_interactable.has_method("set_enabled"):
		police_door_interactable.call("set_enabled", false)

	_play_latch_click_sfx()
	if front_door and front_door.has_method("open"):
		front_door.call("open")

	get_tree().create_timer(0.8).timeout.connect(func() -> void:
		_play_voice_line("res://assets/audio/voice/police_farhan_greet.wav", "Sub-Inspector Farhan Ali", "Good evening. Sub-Inspector Farhan Ali, Colony Patrol. Sorry to disturb you so late.", 5.0)

		get_tree().create_timer(5.4).timeout.connect(func() -> void:
			_play_voice_line("res://assets/audio/voice/police_farhan_ask.wav", "Sub-Inspector Farhan Ali", "We are checking every house along Briar Lane. Have you seen anyone lurking outside or heard anything unusual tonight?", 6.2)

			get_tree().create_timer(6.6).timeout.connect(func() -> void:
				_play_voice_line("res://assets/audio/voice/aarav_police_reply.wav", "Aarav", "No, officer. I just arrived from out of town to visit my uncle, Ravi.", 4.2)

				get_tree().create_timer(4.6).timeout.connect(func() -> void:
					_play_voice_line("res://assets/audio/voice/police_farhan_warn.wav", "Sub-Inspector Farhan Ali", "Keep your doors deadbolted and don't open for strangers. If you notice anything out of place, call the precinct immediately.", 6.8)

					get_tree().create_timer(7.2).timeout.connect(func() -> void:
						_play_voice_line("res://assets/audio/voice/aarav_police_thanks.wav", "Aarav", "Understood, officer. Thank you.", 2.2)

						get_tree().create_timer(2.6).timeout.connect(func() -> void:
							_play_voice_line("res://assets/audio/voice/police_farhan_farewell.wav", "Sub-Inspector Farhan Ali", "Stay safe, son.", 2.0)
							_officer_depart()
						)
					)
				)
			)
		)
	)


func _officer_depart() -> void:
	if officer_actor:
		var tw := create_tween()
		tw.tween_property(officer_actor, "global_position", Vector3(2.04, 0.45, 6.0), 3.5)
		tw.chain().tween_callback(func() -> void:
			officer_actor.visible = false
		)

	set_objective("Lock the front door deadbolt.")

	if deadbolt_interactable and deadbolt_interactable.has_method("set_enabled"):
		deadbolt_interactable.set_meta("prompt", "Lock Front Door Deadbolt")
		deadbolt_interactable.set_meta("callback", func():
			_on_lock_deadbolt()
		)
		deadbolt_interactable.call("set_enabled", true)


func _on_lock_deadbolt() -> void:
	current_stage = StoryStage.DOOR_LOCKED
	_door_deadbolted = true
	if deadbolt_interactable and deadbolt_interactable.has_method("set_enabled"):
		deadbolt_interactable.call("set_enabled", false)

	if front_door and front_door.has_method("close"):
		front_door.call("close")
	_play_door_shut_sfx()
	get_tree().create_timer(0.4).timeout.connect(_play_deadbolt_lock_sfx)

	# Ding! Oven timer rings
	get_tree().create_timer(1.2).timeout.connect(func() -> void:
		_play_oven_ding_sfx()
		_oven_ticking = false
		set_objective("Return to the kitchen and retrieve your heated food.")

		if oven_retrieve_interactable and oven_retrieve_interactable.has_method("set_enabled"):
			oven_retrieve_interactable.set_meta("prompt", "Retrieve Heated Food")
			oven_retrieve_interactable.set_meta("callback", func():
				_on_oven_retrieve()
			)
			oven_retrieve_interactable.call("set_enabled", true)
	)


func _on_oven_retrieve() -> void:
	current_stage = StoryStage.OVEN_RETRIEVED
	_food_heated = true
	_play_latch_click_sfx()
	if oven_retrieve_interactable and oven_retrieve_interactable.has_method("set_enabled"):
		oven_retrieve_interactable.call("set_enabled", false)

	set_objective("Head upstairs to the guest bedroom.")


# =============================================================================
# SCENE 7 & 8: UPSTAIRS STARTLE & SLEEP
# =============================================================================
func _trigger_upstairs_startle() -> void:
	if _startle_triggered or current_stage != StoryStage.OVEN_RETRIEVED:
		return
	_startle_triggered = true
	current_stage = StoryStage.UPSTAIRS_STARTLE

	# Uncle Ravi stands silhouetted at upper hallway corner (5.5, 4.06, -9.5)
	if uncle_actor:
		uncle_actor.global_position = Vector3(5.5, 4.06, -9.5)
		uncle_actor.rotation_degrees = Vector3(0, 45.0, 0)
		uncle_actor.visible = true

	_play_door_shut_sfx()
	_play_voice_line("res://assets/audio/voice/aarav_hallway_startle.wav", "Aarav", "Chacha? You startled me... I thought you were asleep.", 3.2)

	get_tree().create_timer(3.6).timeout.connect(func() -> void:
		_play_voice_line("res://assets/audio/voice/uncle_hallway_reply.wav", "Uncle Ravi", "Could not sleep. House makes sounds when the weather turns. Go to bed, Aarav. Don't wander in the dark.", 6.4)

		get_tree().create_timer(6.8).timeout.connect(func() -> void:
			if uncle_actor:
				var tw := create_tween()
				tw.tween_property(uncle_actor, "global_position", Vector3(6.42, 4.06, -11.84), 2.2)
				tw.chain().tween_callback(func() -> void:
					_play_door_shut_sfx()
					uncle_actor.visible = false
				)
			set_objective("Enter the guest bedroom and go to sleep.")
			if bed_interactable and bed_interactable.has_method("set_enabled"):
				bed_interactable.set_meta("prompt", "Lie Down and Sleep")
				bed_interactable.set_meta("callback", func():
					_on_player_sleep()
				)
				bed_interactable.call("set_enabled", true)
		)
	)


func _on_player_sleep() -> void:
	current_stage = StoryStage.PLAYER_SLEEP
	if bed_interactable and bed_interactable.has_method("set_enabled"):
		bed_interactable.call("set_enabled", false)

	_play_chair_slide_sfx()
	set_objective("Resting for the night...")

	if player:
		var head: Node3D = player.get_node_or_null("Head") as Node3D
		if head:
			var tw := create_tween().set_parallel(true)
			tw.tween_property(player, "global_position", Vector3(2.40, 4.06, -11.80), 1.2)
			tw.tween_property(head, "position:y", 0.50, 1.2)
			tw.tween_property(head, "rotation_degrees:z", 15.0, 1.2)

	# Eyelid transition to black
	var t := create_tween()
	t.tween_property(_fade_rect, "color:a", 1.0, 2.5)
	t.chain().tween_callback(func() -> void:
		_start_blackout_sequence()
	)


func _start_blackout_sequence() -> void:
	current_stage = StoryStage.BLACKOUT_ACTIVE
	print("[STORY] Milestone 1 Complete. Blackout begins (Milestone 2 active).")
	set_objective("Find your bearings in the dark.")


# =============================================================================
# PROCESS LOOP & TAB INPUT
# =============================================================================
func _process(delta: float) -> void:
	_game_time += delta

	if _subtitle_timer > 0.0:
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0 and _subtitle_container:
			var tw := create_tween()
			tw.tween_property(_subtitle_container, "modulate:a", 0.0, 0.35)

	if _obj_timer > 0.0:
		_obj_timer -= delta
		if _obj_timer <= 0.0 and not _objective_visible_manually and _obj_container:
			var tw := create_tween()
			tw.tween_property(_obj_container, "modulate:a", 0.0, 0.6)

	if player == null:
		player = get_parent().get_node_or_null("Player") as CharacterBody3D

	if player == null:
		return

	var pos: Vector3 = player.global_position

	# Foyer entry check
	if current_stage == StoryStage.ENTER_HOUSE or (current_stage == StoryStage.PORCH_KNOCK and _door_is_open):
		if pos.z < -1.8 and pos.x > 1.0 and pos.x < 4.2:
			_on_player_entered_foyer()

	# Staircase landing check for upstairs startle
	if current_stage == StoryStage.OVEN_RETRIEVED and not _startle_triggered:
		if pos.y > 2.5 and pos.z < -6.0:
			_trigger_upstairs_startle()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB:
			_toggle_objective_display()


func _toggle_objective_display() -> void:
	if _obj_container == null:
		return
	if _obj_container.modulate.a > 0.2:
		_objective_visible_manually = false
		_obj_timer = 0.0
		var tw := create_tween()
		tw.tween_property(_obj_container, "modulate:a", 0.0, 0.25)
	else:
		_objective_visible_manually = true
		_obj_timer = 6.0
		var tw := create_tween()
		tw.tween_property(_obj_container, "modulate:a", 1.0, 0.25)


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
				_sanitize_animation_in_place(w_anim)
				var lib = _uncle_anim.get_animation_library("")
				if lib == null:
					lib = AnimationLibrary.new()
					_uncle_anim.add_animation_library("", lib)
				lib.add_animation("walk", w_anim)
			walk_temp.free()

		if _uncle_anim and _uncle_anim.has_animation("guest_idle"):
			_sanitize_animation_in_place(_uncle_anim.get_animation("guest_idle"))

		uncle_actor.position = Vector3(2.04, 0.45, -2.4)
		uncle_actor.rotation_degrees = Vector3(0, -90.0, 0)
		uncle_actor.visible = true
		if _uncle_anim:
			_uncle_anim.stop()


func _sanitize_animation_in_place(anim: Animation) -> void:
	if anim == null:
		return
	for t in range(anim.get_track_count()):
		if anim.track_get_type(t) == Animation.TYPE_POSITION_3D:
			var path_str := str(anim.track_get_path(t))
			if "hips" in path_str.to_lower() or "root" in path_str.to_lower():
				for k in range(anim.track_get_key_count(t)):
					var pos: Vector3 = anim.track_get_key_value(t, k)
					anim.track_set_key_value(t, k, Vector3(0.0, pos.y, 0.0))


func _dress_dining_table() -> void:
	if table_dressing != null:
		return

	table_dressing = Node3D.new()
	table_dressing.name = "TableDressing"
	add_child(table_dressing)

	var plate_ravi := _create_plate_mesh()
	plate_ravi.position = Vector3(6.95, 1.14, -6.89)
	table_dressing.add_child(plate_ravi)

	var plate_aarav := _create_plate_mesh()
	plate_aarav.position = Vector3(8.25, 1.14, -6.89)
	table_dressing.add_child(plate_aarav)

	var platter := _create_food_platter()
	platter.position = Vector3(7.57, 1.14, -6.89)
	table_dressing.add_child(platter)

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
	mat.albedo_color = Color(0.48, 0.24, 0.12)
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
	mat.albedo_color = Color(0.85, 0.88, 0.92, 0.9)
	mat.metallic = 0.85
	mat.roughness = 0.25
	mi.material_override = mat
	return mi


func _create_food_container_mesh() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.24, 0.12, 0.18)
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.65, 0.25)
	mat.roughness = 0.35
	mi.material_override = mat
	return mi


func _create_officer_mesh() -> Node3D:
	var root_node := Node3D.new()
	root_node.name = "SubInspectorFarhanAli"
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.32
	cap.height = 1.80
	mi.mesh = cap
	mi.position = Vector3(0, 0.9, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.16, 0.24)
	mat.roughness = 0.6
	mi.material_override = mat
	root_node.add_child(mi)
	return root_node


# =============================================================================
# INTERACTIVE TRIGGERS SETUP
# =============================================================================
func _build_interactive_triggers() -> void:
	knock_interactable = _create_interactable("PorchKnockInteractable", Vector3(2.04, 1.4, -1.60), Vector3(1.2, 2.0, 0.6), "Knock on Front Door", func():
		interact_front_door_knock()
	)
	knock_interactable.call("set_enabled", true)

	chair_interactable = _create_interactable("ChairInteractable", Vector3(8.50, 0.8, -6.90), Vector3(1.4, 1.2, 1.4), "Sit Down for Dinner", func():
		advance_to_dinner()
	)
	chair_interactable.call("set_enabled", false)

	fridge_interactable = _create_interactable("FridgeInteractable", Vector3(8.25, 1.0, -12.36), Vector3(1.0, 1.8, 0.9), "Open Refrigerator", func():
		_on_fridge_open()
	)
	fridge_interactable.call("set_enabled", false)

	food_pickup_interactable = _create_interactable("FoodPickupInteractable", Vector3(8.25, 1.05, -12.30), Vector3(0.8, 0.8, 0.8), "Pick up Leftovers", func():
		_on_food_pickup()
	)
	food_pickup_interactable.call("set_enabled", false)

	oven_interactable = _create_interactable("OvenInteractable", Vector3(9.10, 1.0, -11.60), Vector3(1.0, 1.2, 1.0), "Place Food in Oven", func():
		_on_oven_place()
	)
	oven_interactable.call("set_enabled", false)

	oven_dial_interactable = _create_interactable("OvenDialInteractable", Vector3(9.10, 1.25, -11.60), Vector3(0.8, 0.6, 0.8), "Turn Timer Dial", func():
		_on_oven_timer_dial()
	)
	oven_dial_interactable.call("set_enabled", false)

	police_door_interactable = _create_interactable("PoliceDoorInteractable", Vector3(2.04, 1.4, -1.80), Vector3(1.2, 2.0, 0.8), "Open Front Door", func():
		_on_open_door_for_police()
	)
	police_door_interactable.call("set_enabled", false)

	deadbolt_interactable = _create_interactable("DeadboltInteractable", Vector3(2.04, 1.4, -1.80), Vector3(1.0, 1.6, 0.8), "Lock Front Door Deadbolt", func():
		_on_lock_deadbolt()
	)
	deadbolt_interactable.call("set_enabled", false)

	oven_retrieve_interactable = _create_interactable("OvenRetrieveInteractable", Vector3(9.10, 1.0, -11.60), Vector3(1.0, 1.2, 1.0), "Retrieve Heated Food", func():
		_on_oven_retrieve()
	)
	oven_retrieve_interactable.call("set_enabled", false)

	bed_interactable = _create_interactable("BedInteractable", Vector3(2.40, 4.40, -11.80), Vector3(1.8, 1.0, 2.0), "Lie Down and Sleep", func():
		_on_player_sleep()
	)
	bed_interactable.call("set_enabled", false)


func _create_interactable(node_name: String, pos: Vector3, size: Vector3, default_prompt: String, on_interact: Callable) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1 << 3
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
	_audio_dialogue.bus = "Voice"
	add_child(_audio_dialogue)

	_audio_ambience = AudioStreamPlayer.new()
	_audio_ambience.bus = "Master"
	add_child(_audio_ambience)

	_audio_footsteps = AudioStreamPlayer.new()
	_audio_footsteps.bus = "Master"
	add_child(_audio_footsteps)

	_audio_ticking = AudioStreamPlayer.new()
	_audio_ticking.bus = "Master"
	add_child(_audio_ticking)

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


func _play_police_knock_sfx() -> void:
	_play_audio_tone(120.0, 0.12, 0.9)
	get_tree().create_timer(0.18).timeout.connect(func(): _play_audio_tone(120.0, 0.12, 0.9))
	get_tree().create_timer(0.36).timeout.connect(func(): _play_audio_tone(120.0, 0.12, 0.9))


func _play_foyer_footsteps() -> void:
	if ResourceLoader.exists("res://assets/audio/footstep_wood.tres"):
		_audio_footsteps.stream = load("res://assets/audio/footstep_wood.tres")
		_audio_footsteps.volume_db = -2.0
		_audio_footsteps.play()
		get_tree().create_timer(0.6).timeout.connect(func(): _audio_footsteps.play())
		get_tree().create_timer(1.2).timeout.connect(func(): _audio_footsteps.play())


func _play_latch_click_sfx() -> void:
	if ResourceLoader.exists("res://assets/audio/ui/switch_001.wav"):
		_audio_sfx.stream = load("res://assets/audio/ui/switch_001.wav")
		_audio_sfx.volume_db = 3.0
		_audio_sfx.play()


func _play_deadbolt_lock_sfx() -> void:
	_play_audio_tone(220.0, 0.15, 0.9)
	get_tree().create_timer(0.15).timeout.connect(func(): _play_audio_tone(160.0, 0.25, 0.8))


func _play_oven_ding_sfx() -> void:
	_play_audio_tone(1200.0, 0.8, 0.8)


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
		_audio_sfx.volume_db = -4.0
		_audio_sfx.play()
	elif ResourceLoader.exists("res://assets/audio/sfx/metal_clank.tres"):
		_audio_sfx.stream = load("res://assets/audio/sfx/metal_clank.tres")
		_audio_sfx.volume_db = -6.0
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
# CLEAN MINIMALIST NARRATIVE HUD (ZERO OPAQUE CARDS)
# =============================================================================
func _build_narrative_hud() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 95
	add_child(_ui)

	# Clean top-left objective text container (no panel, no box)
	_obj_container = Control.new()
	_obj_container.name = "ObjectiveContainer"
	_obj_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obj_container.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_obj_container.offset_left = 36.0
	_obj_container.offset_top = 28.0
	_obj_container.offset_right = 520.0
	_obj_container.offset_bottom = 120.0
	_obj_container.modulate.a = 0.0

	var obj_vbox := VBoxContainer.new()
	obj_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_vbox.add_theme_constant_override("separation", 2)
	_obj_container.add_child(obj_vbox)

	_obj_header = Label.new()
	_obj_header.text = "OBJECTIVE"
	_obj_header.add_theme_font_size_override("font_size", 11)
	_obj_header.add_theme_color_override("font_color", Color(0.88, 0.72, 0.36, 0.9))
	_obj_header.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	_obj_header.add_theme_constant_override("shadow_offset_x", 1)
	_obj_header.add_theme_constant_override("shadow_offset_y", 1)
	_obj_header.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_obj_header.add_theme_constant_override("outline_size", 2)
	obj_vbox.add_child(_obj_header)

	_obj_label = Label.new()
	_obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_obj_label.add_theme_font_size_override("font_size", 14)
	_obj_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.90, 0.95))
	_obj_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	_obj_label.add_theme_constant_override("shadow_offset_x", 1)
	_obj_label.add_theme_constant_override("shadow_offset_y", 1)
	_obj_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_obj_label.add_theme_constant_override("outline_size", 2)
	obj_vbox.add_child(_obj_label)

	_ui.add_child(_obj_container)

	# Clean bottom dialogue container (no panel, no box)
	_subtitle_container = Control.new()
	_subtitle_container.name = "SubtitleContainer"
	_subtitle_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_container.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_subtitle_container.offset_top = -88.0
	_subtitle_container.offset_bottom = -20.0
	_subtitle_container.offset_left = 140.0
	_subtitle_container.offset_right = -140.0
	_subtitle_container.modulate.a = 0.0

	var sub_vbox := VBoxContainer.new()
	sub_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	sub_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_vbox.add_theme_constant_override("separation", 2)
	_subtitle_container.add_child(sub_vbox)

	_subtitle_speaker = Label.new()
	_subtitle_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_speaker.add_theme_font_size_override("font_size", 12)
	_subtitle_speaker.add_theme_color_override("font_color", Color(0.96, 0.78, 0.38))
	_subtitle_speaker.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	_subtitle_speaker.add_theme_constant_override("shadow_offset_x", 1)
	_subtitle_speaker.add_theme_constant_override("shadow_offset_y", 1)
	_subtitle_speaker.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_subtitle_speaker.add_theme_constant_override("outline_size", 2)
	sub_vbox.add_child(_subtitle_speaker)

	_subtitle_text = Label.new()
	_subtitle_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_text.add_theme_font_size_override("font_size", 15)
	_subtitle_text.add_theme_color_override("font_color", Color(0.95, 0.95, 0.92))
	_subtitle_text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	_subtitle_text.add_theme_constant_override("shadow_offset_x", 1)
	_subtitle_text.add_theme_constant_override("shadow_offset_y", 1)
	_subtitle_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_subtitle_text.add_theme_constant_override("outline_size", 3)
	sub_vbox.add_child(_subtitle_text)

	_ui.add_child(_subtitle_container)

	# Fullscreen fade rect for bedtime eyelid closure
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fade_rect)


func set_objective(text: String) -> void:
	if _obj_label:
		_obj_label.text = text
	if not _objective_history.has(text):
		_objective_history.append(text)
	_obj_timer = 5.0
	if _obj_container:
		var tw := create_tween()
		tw.tween_property(_obj_container, "modulate:a", 1.0, 0.35)


func show_subtitle(speaker: String, text: String, duration: float = 4.0) -> void:
	if _subtitle_speaker:
		_subtitle_speaker.text = speaker.to_upper()
	if _subtitle_text:
		_subtitle_text.text = "\"" + text + "\""
	_subtitle_timer = duration

	if _subtitle_container:
		var tw := create_tween()
		tw.tween_property(_subtitle_container, "modulate:a", 1.0, 0.2)
