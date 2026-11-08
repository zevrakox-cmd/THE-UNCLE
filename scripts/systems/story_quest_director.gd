extends Node
class_name StoryQuestDirector

## StoryQuestDirector — Manages Authoritative Domestic Narrative Arc (Chapter 1 & 2)
##
## 11-STAGE DOMESTIC FLOW (Fears to Fathom / Chilla's Art style):
##   0. PROLOGUE_ENTRY    — Aarav enters foyer; Ravi welcomes him from dining room.
##   1. DINNER_TABLE      — Sit with Uncle Ravi; warm conversation (mother, city, travel).
##   2. TV_EVENING        — Living room CRT TV; missing persons bulletin; Ravi goes to bed.
##   3. UNCLE_BEDTIME     — Ravi ascends to master bedroom; clock advances to 11:30 PM.
##   4. KITCHEN_HUNGER    — Aarav hungry; opens fridge; retrieves leftover pasta container.
##   5. OVEN_COOKING      — Place food in oven; starts heating timer (~20s).
##   6. POLICE_ENCOUNTER  — Knock at front door; Sub-Inspector Farhan Ali check.
##   7. DOOR_LOCKED       — Aarav locks front door deadbolt with key.
##   8. OVEN_RETRIEVED    — Oven dings; Aarav retrieves warm food, finishes meal.
##   9. UPSTAIRS_STARTLE  — Aarav climbs stairs; Ravi comes out for water; domestic startle.
##  10. PLAYER_SLEEP      — Aarav enters bedroom, lies in bed, turns off lamp; fade to black.
##  11. BLACKOUT_ACTIVE   — Circuit breaker trips; pitch black; flashlight pickup on nightstand.

enum StoryStage {
	PROLOGUE_ENTRY = 0,
	DINNER_TABLE = 1,
	TV_EVENING = 2,
	UNCLE_BEDTIME = 3,
	KITCHEN_HUNGER = 4,
	OVEN_COOKING = 5,
	POLICE_ENCOUNTER = 6,
	DOOR_LOCKED = 7,
	OVEN_RETRIEVED = 8,
	UPSTAIRS_STARTLE = 9,
	PLAYER_SLEEP = 10,
	BLACKOUT_ACTIVE = 11
}

var current_stage: StoryStage = StoryStage.PROLOGUE_ENTRY

# References
var player: CharacterBody3D = null
var guest_actor: Node3D = null
var officer_actor: Node3D = null

# Interactables owned by the director
var chair_interactable: StaticBody3D = null
var fridge_interactable: StaticBody3D = null
var oven_interactable: StaticBody3D = null
var door_interactable: StaticBody3D = null
var bed_interactable: StaticBody3D = null
var flashlight_interactable: StaticBody3D = null

# Audio players
var _audio_sfx: AudioStreamPlayer
var _audio_ambience: AudioStreamPlayer
var _audio_dialogue: AudioStreamPlayer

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
var _cooking_timer: float = 0.0
var _cooking_active: bool = false

# Stage flags
var _sitting_at_table: bool = false
var _has_food: bool = false
var _food_ready: bool = false
var _door_is_locked: bool = false
var _startle_triggered: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("story_director")

	_setup_audio()
	_build_narrative_hud()
	_spawn_or_find_guest()
	_build_interactive_triggers()

	# Start Prologue welcome sequence after 1.2 seconds
	get_tree().create_timer(1.2).timeout.connect(_start_prologue_welcome)


func is_blackout_active() -> bool:
	return current_stage == StoryStage.BLACKOUT_ACTIVE


# =============================================================================
# STAGE 0: PROLOGUE ENTRY & WELCOME
# =============================================================================
func _start_prologue_welcome() -> void:
	current_stage = StoryStage.PROLOGUE_ENTRY
	show_subtitle("Uncle Ravi", "Aray, Aarav! Wash your hands if you need to. Dinner is on the table, beta.", 5.0)
	set_objective("Head to the dining room and take your seat for dinner.")

	if guest_actor:
		guest_actor.global_position = Vector3(7.51, 0.45, -7.54)
		guest_actor.rotation_degrees = Vector3(0, 180, 0)
		guest_actor.visible = true


# =============================================================================
# STAGE 1: DINNER TABLE CONVERSATION
# =============================================================================
func advance_to_dinner() -> void:
	if current_stage != StoryStage.PROLOGUE_ENTRY:
		return

	current_stage = StoryStage.DINNER_TABLE
	_sitting_at_table = true
	if chair_interactable and chair_interactable.has_method("set_enabled"):
		chair_interactable.call("set_enabled", false)

	_play_audio_tone(180.0, 0.4, 0.6)  # Chair slide sfx
	set_objective("Enjoy dinner with Uncle Ravi.")
	show_subtitle("Aarav", "Smells wonderful, Uncle. Fresh rotis and mutton salan.", 4.0)

	get_tree().create_timer(4.5).timeout.connect(func() -> void:
		_play_cutlery_sfx()
		show_subtitle("Uncle Ravi", "Eat properly, beta. You've gotten too thin in the city. How is your mother?", 5.0)

		get_tree().create_timer(5.5).timeout.connect(func() -> void:
			show_subtitle("Aarav", "She's doing well, Uncle. She sends her love and told me to make sure you're taking care of yourself.", 5.0)

			get_tree().create_timer(5.5).timeout.connect(func() -> void:
				show_subtitle("Uncle Ravi", "Hah! As you can see, I manage. Family should always stay close. I like things where they belong.", 5.5)

				get_tree().create_timer(6.0).timeout.connect(func() -> void:
					_sitting_at_table = false
					_advance_to_living_room()
				)
			)
		)
	)


# =============================================================================
# STAGE 2: LIVING ROOM & TV NEWS BULLETIN
# =============================================================================
func _advance_to_living_room() -> void:
	current_stage = StoryStage.TV_EVENING
	set_objective("Follow Uncle Ravi to the living room.")
	show_subtitle("Uncle Ravi", "Let's see what's on the television before we turn in.", 4.5)

	# Uncle walks smoothly into the living room
	if guest_actor:
		var tw := create_tween()
		tw.tween_property(guest_actor, "global_position", Vector3(8.2, 0.45, -2.5), 3.5).set_trans(Tween.TRANS_SINE)
		tw.chain().tween_callback(func() -> void:
			guest_actor.rotation_degrees = Vector3(0, 90, 0)
		)

	# Trigger TV bulletin when player enters living room area
	get_tree().create_timer(4.0).timeout.connect(func() -> void:
		_play_tv_bulletin()
	)


func _play_tv_bulletin() -> void:
	_play_audio_tone(350.0, 0.6, 0.3)  # TV switch on buzz
	show_subtitle("TV Anchor", "[ ...City Police have issued an advisory for Shanti Enclave after two residents were reported missing earlier this week... ]", 5.5)

	get_tree().create_timer(6.0).timeout.connect(func() -> void:
		show_subtitle("Uncle Ravi", "Pah! Sensationalism. Probably ran off or had family squabbles. People always look for panic where there is none.", 5.5)

		get_tree().create_timer(6.0).timeout.connect(func() -> void:
			show_subtitle("Uncle Ravi", "I'm heading up to bed, Aarav. My knees ache in this cold. If you get hungry later, check the fridge. Lock the front door before you sleep.", 6.0)
			_advance_to_bedtime()
		)
	)


# =============================================================================
# STAGE 3: UNCLE BEDTIME & NIGHT ROUTINE
# =============================================================================
func _advance_to_bedtime() -> void:
	current_stage = StoryStage.UNCLE_BEDTIME
	set_objective("Wait for Uncle Ravi to head upstairs.")

	# Uncle walks to stairs and ascends
	if guest_actor:
		var tw := create_tween()
		# Walk to stair base
		tw.tween_property(guest_actor, "global_position", Vector3(4.55, 0.55, -6.05), 3.5)
		# Ascend to landing
		tw.tween_property(guest_actor, "global_position", Vector3(1.90, 2.22, -5.50), 3.0)
		# Ascend to top landing
		tw.tween_property(guest_actor, "global_position", Vector3(4.75, 3.95, -5.42), 3.0)
		# Walk into master bedroom
		tw.tween_property(guest_actor, "global_position", Vector3(6.42, 4.06, -11.84), 4.0)
		tw.chain().tween_callback(func() -> void:
			_play_door_shut_sfx()
			if guest_actor:
				guest_actor.visible = false
			_trigger_kitchen_hunger()
		)


func _trigger_kitchen_hunger() -> void:
	current_stage = StoryStage.KITCHEN_HUNGER
	show_subtitle("Aarav", "11:30 PM already... Actually, I'm starving. Let me check the kitchen fridge.", 5.0)
	set_objective("Go to the kitchen and check the refrigerator for something to eat.")

	if fridge_interactable and fridge_interactable.has_method("set_enabled"):
		fridge_interactable.call("set_enabled", true)


# =============================================================================
# STAGE 4: KITCHEN FRIDGE INTERACTION
# =============================================================================
func interact_fridge() -> void:
	if current_stage != StoryStage.KITCHEN_HUNGER:
		return

	_play_audio_tone(120.0, 0.4, 0.5)  # Refrigerator suction door open
	_has_food = true
	current_stage = StoryStage.OVEN_COOKING
	show_subtitle("Aarav", "A container of leftover pasta. Perfect. I'll heat it in the oven.", 4.5)
	set_objective("Place the food in the kitchen oven to heat it.")

	if fridge_interactable and fridge_interactable.has_method("set_enabled"):
		fridge_interactable.call("set_enabled", false)
	if oven_interactable and oven_interactable.has_method("set_enabled"):
		oven_interactable.call("set_enabled", true)
		oven_interactable.set("prompt", "Heat Food in Oven")


# =============================================================================
# STAGE 5: OVEN COOKING & POLICE KNOCK
# =============================================================================
func interact_oven() -> void:
	if current_stage == StoryStage.OVEN_COOKING and not _cooking_active:
		_cooking_active = true
		_cooking_timer = 22.0
		_play_audio_tone(150.0, 1.0, 0.25)  # Microwave hum
		show_subtitle("Aarav", "Heating for a minute...", 3.0)
		set_objective("Wait for the food to finish heating.")

		if oven_interactable and oven_interactable.has_method("set_enabled"):
			oven_interactable.call("set_enabled", false)

		# Schedule the police knock at 10 seconds into cooking
		get_tree().create_timer(10.0).timeout.connect(_trigger_police_knock)

	elif current_stage == StoryStage.OVEN_RETRIEVED and _food_ready:
		_collect_heated_food()


func _trigger_police_knock() -> void:
	current_stage = StoryStage.POLICE_ENCOUNTER
	_play_heavy_knocks()
	show_subtitle("Aarav", "Who could that be knocking at the front door this late?", 4.5)
	set_objective("Go to the front door and check who is knocking.")

	_spawn_officer_farhan()

	if door_interactable and door_interactable.has_method("set_enabled"):
		door_interactable.call("set_enabled", true)
		door_interactable.set("prompt", "Answer Door")


# =============================================================================
# STAGE 6: POLICE ENCOUNTER (Sub-Inspector Farhan Ali)
# =============================================================================
func _spawn_officer_farhan() -> void:
	if officer_actor == null:
		officer_actor = Node3D.new()
		officer_actor.name = "OfficerFarhan"
		var body_mesh := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.35
		capsule.height = 1.8
		body_mesh.mesh = capsule
		body_mesh.position = Vector3(0, 0.9, 0)

		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.15, 0.20, 0.35)  # Police dark navy
		mat.roughness = 0.8
		body_mesh.material_override = mat
		officer_actor.add_child(body_mesh)

		var flashlight := SpotLight3D.new()
		flashlight.light_color = Color(0.9, 0.95, 1.0)
		flashlight.light_energy = 3.5
		flashlight.spot_range = 15.0
		flashlight.spot_angle = 35.0
		flashlight.position = Vector3(0.2, 1.2, 0.2)
		flashlight.rotation_degrees = Vector3(0, 180, 0)
		officer_actor.add_child(flashlight)

		add_child(officer_actor)

	# Stand outside on the porch in front of the door
	officer_actor.global_position = Vector3(1.9, 0.5, 0.5)
	officer_actor.rotation_degrees = Vector3(0, 180, 0)
	officer_actor.visible = true


func interact_front_door() -> void:
	if current_stage == StoryStage.POLICE_ENCOUNTER:
		# Open door slightly for conversation
		_play_audio_tone(220.0, 0.3, 0.5)  # Door latch click
		show_subtitle("Sub-Inspector Farhan Ali", "Assalam-o-alaikum, son. Sorry to disturb you so late. Sub-Inspector Farhan Ali from the local post.", 5.0)

		get_tree().create_timer(5.5).timeout.connect(func() -> void:
			show_subtitle("Aarav", "Walaikum assalam, Officer. Is everything alright?", 4.0)

			get_tree().create_timer(4.5).timeout.connect(func() -> void:
				show_subtitle("Sub-Inspector Farhan Ali", "Routine security check. Two residents in the enclave haven't returned since Tuesday. Make sure your boundary gate and this front door are deadbolted tonight. You live here?", 6.5)

				get_tree().create_timer(7.0).timeout.connect(func() -> void:
					show_subtitle("Aarav", "I'm visiting my uncle, Ravi.", 3.5)

					get_tree().create_timer(4.0).timeout.connect(func() -> void:
						show_subtitle("Sub-Inspector Farhan Ali", "Ravi sahib. Right. Just turn the deadbolt and don't open for anyone else tonight. Stay safe.", 5.5)

						get_tree().create_timer(6.0).timeout.connect(func() -> void:
							if officer_actor:
								var tw := create_tween()
								tw.tween_property(officer_actor, "global_position:z", 10.0, 4.0)
								tw.chain().tween_callback(func() -> void:
									officer_actor.visible = false
								)
							_advance_to_door_locking()
						)
					)
				)
			)
		)

	elif current_stage == StoryStage.DOOR_LOCKED and not _door_is_locked:
		_lock_front_door()


# =============================================================================
# STAGE 7: DOOR LOCKING & OVEN DING
# =============================================================================
func _advance_to_door_locking() -> void:
	current_stage = StoryStage.DOOR_LOCKED
	show_subtitle("Aarav", "I should lock the deadbolt like he said.", 3.5)
	set_objective("Turn the key to lock the front door deadbolt.")

	if door_interactable and door_interactable.has_method("set_enabled"):
		door_interactable.call("set_enabled", true)
		door_interactable.set("prompt", "Lock Front Door (Turn Key)")


func _lock_front_door() -> void:
	_door_is_locked = true
	_play_deadbolt_sfx()
	show_subtitle("Aarav", "Locked tight. Now where is my dinner...", 3.5)

	if door_interactable and door_interactable.has_method("set_enabled"):
		door_interactable.call("set_enabled", false)

	# Oven dings!
	get_tree().create_timer(2.0).timeout.connect(func() -> void:
		_food_ready = true
		current_stage = StoryStage.OVEN_RETRIEVED
		_play_oven_ding()
		set_objective("Return to the kitchen oven to collect your warm food.")

		if oven_interactable and oven_interactable.has_method("set_enabled"):
			oven_interactable.call("set_enabled", true)
			oven_interactable.set("prompt", "Take Warm Food")
	)


# =============================================================================
# STAGE 8: RETRIEVE FOOD & EAT
# =============================================================================
func _collect_heated_food() -> void:
	_play_audio_tone(240.0, 0.4, 0.4)
	show_subtitle("Aarav", "That hit the spot. Exhausted now... Time to head upstairs and sleep.", 4.5)
	set_objective("Head upstairs to the guest bedroom to sleep.")

	if oven_interactable and oven_interactable.has_method("set_enabled"):
		oven_interactable.call("set_enabled", false)

	current_stage = StoryStage.UPSTAIRS_STARTLE


# =============================================================================
# STAGE 9: UPSTAIRS STARTLE (Uncle Ravi Getting Water)
# =============================================================================
func _trigger_upstairs_startle() -> void:
	if _startle_triggered or current_stage != StoryStage.UPSTAIRS_STARTLE:
		return
	_startle_triggered = true

	# Uncle steps out from master bedroom door holding a water glass
	if guest_actor:
		guest_actor.global_position = Vector3(5.5, 3.95, -7.5)
		guest_actor.rotation_degrees = Vector3(0, 0, 0)
		guest_actor.visible = true

	_play_audio_tone(400.0, 0.25, 0.3)  # Gentle startle sting
	show_subtitle("Uncle Ravi", "Aarav? Oh... you startled me, beta. Just getting some water. You should get some sleep now. Goodnight.", 5.5)

	get_tree().create_timer(5.8).timeout.connect(func() -> void:
		_finish_upstairs_startle()
	)


func _finish_upstairs_startle() -> void:
	show_subtitle("Aarav", "Sorry, Uncle! Goodnight.", 3.0)
	if guest_actor:
		var tw := create_tween()
		tw.tween_property(guest_actor, "global_position:z", -11.0, 2.0)
		tw.chain().tween_callback(func() -> void:
			guest_actor.visible = false
		)
	current_stage = StoryStage.PLAYER_SLEEP
	set_objective("Enter the guest bedroom and go to sleep.")

	if bed_interactable and bed_interactable.has_method("set_enabled"):
		bed_interactable.call("set_enabled", true)


# =============================================================================
# STAGE 10: PLAYER SLEEP SEQUENCE
# =============================================================================
func interact_bed() -> void:
	if current_stage != StoryStage.PLAYER_SLEEP:
		return

	if bed_interactable and bed_interactable.has_method("set_enabled"):
		bed_interactable.call("set_enabled", false)

	_play_audio_tone(140.0, 0.5, 0.5)  # Bed spring creak
	show_subtitle("Aarav", "Finally... Rest.", 2.5)

	# Deep fade to black
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 2.0)
	tw.chain().tween_callback(func() -> void:
		set_objective("")
		get_tree().create_timer(3.0).timeout.connect(_trigger_blackout)
	)


# =============================================================================
# STAGE 11: CHAPTER TWO — THE BLACKOUT
# =============================================================================
func _trigger_blackout() -> void:
	current_stage = StoryStage.BLACKOUT_ACTIVE

	# Circuit breaker loud trip sound
	_play_breaker_trip_sfx()

	# Kill all house lights
	var lights := get_tree().get_nodes_in_group("house_lights")
	for l in lights:
		if l is Light3D:
			l.visible = false

	# Dim ambient world environment
	var env_node := get_parent().get_node_or_null("Environment") as WorldEnvironment
	if env_node and env_node.environment:
		env_node.environment.ambient_light_energy = 0.04

	# Fade in slightly to pitch darkness
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, 2.5)

	get_tree().create_timer(2.5).timeout.connect(func() -> void:
		show_subtitle("Aarav", "What was that? The fan stopped... The lights are completely dead.", 5.0)
		set_objective("Find your flashlight on the bedside table.")

		# Enable flashlight pickup on nightstand
		if flashlight_interactable and flashlight_interactable.has_method("set_enabled"):
			flashlight_interactable.call("set_enabled", true)
	)


func interact_flashlight() -> void:
	if current_stage != StoryStage.BLACKOUT_ACTIVE:
		return

	_play_audio_tone(880.0, 0.15, 0.4)  # Flashlight switch click
	show_subtitle("Aarav", "Got it. Unlimited battery. Now let's see what happened to the power.", 4.5)
	set_objective("Investigate the breaker box downstairs or check on Uncle Ravi.")

	if flashlight_interactable:
		flashlight_interactable.queue_free()

	# Automatically turn on player flashlight
	if player and player.has_method("toggle_flashlight"):
		player.call("toggle_flashlight")
	elif Game and Game.has_method("toggle_flashlight"):
		Game.call("toggle_flashlight")


# =============================================================================
# PROCESS LOOP & DISTANCE DETECTION
# =============================================================================
func _process(delta: float) -> void:
	_game_time += delta

	# Subtitle timer decay
	if _subtitle_timer > 0.0:
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0:
			var tw := create_tween()
			tw.tween_property(_subtitle_panel, "modulate:a", 0.0, 0.35)

	# Locate player if needed
	if player == null:
		player = get_parent().get_node_or_null("Player") as CharacterBody3D

	if player == null:
		return

	var pos: Vector3 = player.global_position

	# Check for upstairs startle trigger
	if current_stage == StoryStage.UPSTAIRS_STARTLE and not _startle_triggered:
		# Player is near top of stairs (Y > 3.0 and Z in [-7.5, -4.5])
		if pos.y > 3.0 and pos.distance_to(Vector3(4.75, 3.95, -5.42)) < 3.2:
			_trigger_upstairs_startle()


# =============================================================================
# INTERACTIVE TRIGGERS SETUP
# =============================================================================
func _build_interactive_triggers() -> void:
	# 1. Dining Chair Interactable at (8.70, 0.5, -6.89)
	chair_interactable = _create_interactable("ChairInteractable", Vector3(8.70, 0.7, -6.89), Vector3(0.7, 0.8, 0.7), "Sit Down for Dinner", func():
		advance_to_dinner()
	)
	chair_interactable.call("set_enabled", true)

	# 2. Refrigerator Interactable at (8.25, 1.0, -12.36)
	fridge_interactable = _create_interactable("FridgeInteractable", Vector3(8.25, 1.0, -12.36), Vector3(1.0, 1.8, 0.9), "Open Refrigerator", func():
		interact_fridge()
	)
	fridge_interactable.call("set_enabled", false)

	# 3. Oven / Stove Interactable at (9.19, 1.0, -11.74)
	oven_interactable = _create_interactable("OvenInteractable", Vector3(9.19, 1.0, -11.74), Vector3(0.8, 0.9, 0.8), "Heat Food in Oven", func():
		interact_oven()
	)
	oven_interactable.call("set_enabled", false)

	# 4. Front Door Encounter Interactable at (1.9, 1.1, -1.9)
	door_interactable = _create_interactable("FrontDoorEncounter", Vector3(1.9, 1.1, -1.9), Vector3(1.2, 2.2, 0.6), "Answer Door", func():
		interact_front_door()
	)
	door_interactable.call("set_enabled", false)

	# 5. Guest Bed Interactable at (4.59, 3.8, -1.46)
	bed_interactable = _create_interactable("GuestBedInteractable", Vector3(4.59, 4.0, -1.46), Vector3(1.6, 0.8, 2.2), "Sleep", func():
		interact_bed()
	)
	bed_interactable.call("set_enabled", false)

	# 6. Flashlight Pickup at (3.6, 4.1, -1.5)
	flashlight_interactable = _create_interactable("FlashlightPickup", Vector3(3.6, 4.1, -1.5), Vector3(0.5, 0.4, 0.5), "Take Flashlight", func():
		interact_flashlight()
	)
	flashlight_interactable.call("set_enabled", false)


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

	# Attach dynamic interactable proxy
	body.set_meta("prompt", default_prompt)
	body.set_meta("enabled", true)
	body.set_meta("callback", on_interact)
	body.set_script(load("res://scripts/interactables/story_interactable_proxy.gd"))

	add_child(body)
	body.global_position = pos
	return body


func _spawn_or_find_guest() -> void:
	guest_actor = get_parent().get_node_or_null("Guest") as Node3D
	if guest_actor == null:
		var guest_scene: PackedScene = load("res://scenes/enemy/Guest.tscn")
		if guest_scene:
			guest_actor = guest_scene.instantiate()
			guest_actor.name = "Guest"
			add_child(guest_actor)

	if guest_actor and guest_actor.is_inside_tree():
		guest_actor.global_position = Vector3(7.51, 0.45, -7.54)
		guest_actor.rotation_degrees = Vector3(0, 180, 0)
		guest_actor.visible = true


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


func _play_cutlery_sfx() -> void:
	_play_audio_tone(1200.0, 0.15, 0.3)
	get_tree().create_timer(0.25).timeout.connect(func():
		_play_audio_tone(1600.0, 0.12, 0.25)
	)


func _play_door_shut_sfx() -> void:
	_play_audio_tone(110.0, 0.4, 0.6)


func _play_heavy_knocks() -> void:
	for i in range(3):
		get_tree().create_timer(i * 0.35).timeout.connect(func():
			_play_audio_tone(90.0, 0.18, 0.8)
		)


func _play_deadbolt_sfx() -> void:
	_play_audio_tone(600.0, 0.12, 0.5)
	get_tree().create_timer(0.15).timeout.connect(func():
		_play_audio_tone(450.0, 0.18, 0.7)
	)


func _play_oven_ding() -> void:
	_play_audio_tone(1800.0, 0.8, 0.6)


func _play_breaker_trip_sfx() -> void:
	_play_audio_tone(80.0, 0.6, 1.0)


# =============================================================================
# UI CREATION & MANAGEMENT
# =============================================================================
func _build_narrative_hud() -> void:
	_ui = CanvasLayer.new()
	_ui.name = "StoryHUD"
	_ui.layer = 105
	add_child(_ui)

	# Full-screen fade overlay for sleep/blackout
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fade_rect)

	# Top-Left Objective Toast
	_obj_panel = PanelContainer.new()
	_obj_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_obj_panel.offset_left = 28.0
	_obj_panel.offset_top = 24.0
	_obj_panel.offset_right = 440.0
	_obj_panel.offset_bottom = 86.0
	_obj_panel.modulate.a = 0.0

	var obj_style := StyleBoxFlat.new()
	obj_style.bg_color = Color(0.02, 0.02, 0.03, 0.50)
	obj_style.border_color = Color(0.85, 0.70, 0.25, 0.75)
	obj_style.set_border_width_all(0)
	obj_style.border_width_left = 3
	obj_style.set_corner_radius_all(3)
	obj_style.content_margin_left = 14.0
	obj_style.content_margin_right = 14.0
	obj_style.content_margin_top = 5.0
	obj_style.content_margin_bottom = 5.0
	_obj_panel.add_theme_stylebox_override("panel", obj_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	_obj_panel.add_child(vbox)

	var header := Label.new()
	header.text = "OBJECTIVE"
	header.add_theme_font_size_override("font_size", 11)
	header.add_theme_color_override("font_color", Color(0.88, 0.72, 0.30))
	vbox.add_child(header)

	_obj_label = Label.new()
	_obj_label.text = ""
	_obj_label.add_theme_font_size_override("font_size", 13)
	_obj_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94))
	_obj_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_obj_label.add_theme_constant_override("shadow_offset_x", 1)
	_obj_label.add_theme_constant_override("shadow_offset_y", 1)
	_obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_obj_label)
	_ui.add_child(_obj_panel)

	# Bottom-Center Subtitle Monologue Card
	_subtitle_panel = PanelContainer.new()
	_subtitle_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_subtitle_panel.offset_left = 160.0
	_subtitle_panel.offset_right = -160.0
	_subtitle_panel.offset_top = -115.0
	_subtitle_panel.offset_bottom = -30.0
	_subtitle_panel.modulate.a = 0.0

	var sub_style := StyleBoxFlat.new()
	sub_style.bg_color = Color(0.01, 0.01, 0.02, 0.50)
	sub_style.set_border_width_all(0)
	sub_style.set_corner_radius_all(4)
	sub_style.content_margin_left = 22.0
	sub_style.content_margin_right = 22.0
	sub_style.content_margin_top = 7.0
	sub_style.content_margin_bottom = 7.0
	_subtitle_panel.add_theme_stylebox_override("panel", sub_style)

	var svbox := VBoxContainer.new()
	svbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_subtitle_panel.add_child(svbox)

	_subtitle_speaker = Label.new()
	_subtitle_speaker.text = "Aarav"
	_subtitle_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_speaker.add_theme_font_size_override("font_size", 12)
	_subtitle_speaker.add_theme_color_override("font_color", Color(0.95, 0.82, 0.35))
	_subtitle_speaker.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_subtitle_speaker.add_theme_constant_override("shadow_offset_x", 1)
	_subtitle_speaker.add_theme_constant_override("shadow_offset_y", 1)
	svbox.add_child(_subtitle_speaker)

	_subtitle_text = Label.new()
	_subtitle_text.text = ""
	_subtitle_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_text.add_theme_font_size_override("font_size", 15)
	_subtitle_text.add_theme_color_override("font_color", Color(0.98, 0.98, 0.95))
	_subtitle_text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_subtitle_text.add_theme_constant_override("shadow_offset_x", 1)
	_subtitle_text.add_theme_constant_override("shadow_offset_y", 1)
	_subtitle_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	svbox.add_child(_subtitle_text)
	_ui.add_child(_subtitle_panel)


var _obj_tween: Tween = null

func set_objective(text: String) -> void:
	if _obj_label == null or _obj_panel == null:
		return
	if text.strip_edges() == "":
		_obj_panel.modulate.a = 0.0
		return

	_obj_label.text = text
	if _obj_tween and _obj_tween.is_valid():
		_obj_tween.kill()

	_obj_tween = create_tween()
	_obj_panel.modulate.a = 0.0
	_obj_panel.scale = Vector2(1.02, 1.02)
	_obj_tween.tween_property(_obj_panel, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_obj_tween.parallel().tween_property(_obj_panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_obj_tween.tween_interval(5.0)
	_obj_tween.tween_property(_obj_panel, "modulate:a", 0.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func show_subtitle(speaker: String, text: String, duration: float = 4.5) -> void:
	if _subtitle_panel == null:
		return
	_subtitle_speaker.text = speaker
	_subtitle_text.text = text
	_subtitle_timer = duration

	var tw := create_tween()
	tw.tween_property(_subtitle_panel, "modulate:a", 1.0, 0.25)
