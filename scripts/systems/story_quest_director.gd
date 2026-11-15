extends Node3D
class_name StoryQuestDirector

const RecordedSFX := preload("res://scripts/audio/recorded_sfx.gd")

## StoryQuestDirector — Authoritative Domestic Narrative Arc & Gameplay Director
##
## AUTHORITATIVE STORY SCENES:
##   Scene 1: Car Arrival (handled in intro_director.gd)
##   Scene 2: Uncle Welcomes Arham (Porch knock, door opens, greeting, entry to house)
##   Scene 3: Dinner with Uncle Nadeem (Table conversation, cutlery audio, eye contact, stand up)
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
	CAPTIVE_ESCAPE = 26,
	BLACKOUT_ACTIVE = 15
}

var current_stage: StoryStage = StoryStage.PORCH_APPROACH
var _checkpoint_stage := -1
var _checkpoint_saved_stage := -1
var _checkpoint_stable_seconds := 0.0
var _objective_source := ""

# Character references
var player: CharacterBody3D = null
var uncle_actor: Node3D = null
var officer_actor: Node3D = null
var _uncle_acting: Node = null
var _uncle_face: Node = null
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
var flashlight_pickup_interactable: StaticBody3D = null
var light_switch_interactable: StaticBody3D = null
var window_look_interactable: StaticBody3D = null
var uncle_room_interactable: StaticBody3D = null
var chained_door_interactable: StaticBody3D = null
var kitchen_window_interactable: StaticBody3D = null
var cellar_key_interactable: StaticBody3D = null
var cellar_door_interactable: StaticBody3D = null
var bolt_cutters_interactable: StaticBody3D = null
var gate_escape_interactable: StaticBody3D = null
var wardrobe_interactable: StaticBody3D = null
var closet_hide_spot: Node3D = null
var captive: Node = null
const GoreFX := preload("res://scripts/fx/gore_fx.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
const JumpScareFX := preload("res://scripts/fx/jumpscare_fx.gd")
var shotgun_interactable: StaticBody3D = null
var shotgun_world_mesh: Node3D = null
var has_shotgun: bool = false
var inventory: Node = null      # scripts/systems/inventory.gd (created by the captive escape)
var gun_system: Node = null
var _gore_placed: bool = false
var _hide_toggle_ms: int = -1000

# Story State & Inventory (Milestones 2 to 5)
var has_flashlight: bool = false
var has_cellar_key: bool = false
var has_bolt_cutters: bool = false
var times_spotted: int = 0
var is_hiding: bool = false
var window_looked: bool = false
var uncle_room_checked: bool = false
var game_ended: bool = false
var guest_stalker: Node3D = null

# Visual & Narrative props (Milestones 2 to 5)
var flashlight_world_mesh: Node3D = null
var cellar_key_world_mesh: Node3D = null
var bolt_cutters_world_mesh: Node3D = null
var window_silhouette_mesh: Node3D = null
var storm_lightning_light: DirectionalLight3D = null
var _end_screen: Control = null

# Visual & Narrative props
var table_dressing: Node3D = null
var food_container_mesh: MeshInstance3D = null
var cellar_hatch_mesh: Node3D = null
var cellar_world: Node3D = null
var gate_chain_mesh: Node3D = null

# Uncle & Actor Animation State
var _uncle_anim: AnimationPlayer = null
var _uncle_skeleton: Skeleton3D = null
var _uncle_is_seated: bool = false

# Skeletal bone indices & rest transforms for procedural acting & seating
var _bone_hips: int = -1
var _bone_l_upleg: int = -1
var _bone_r_upleg: int = -1
var _bone_l_leg: int = -1
var _bone_r_leg: int = -1
var _bone_spine1: int = -1
var _bone_head: int = -1
var _bone_l_arm: int = -1
var _bone_r_arm: int = -1
var _bone_l_fa: int = -1
var _bone_r_fa: int = -1

var _rest_hips_pos: Vector3 = Vector3.ZERO
var _rest_l_upleg_rot: Quaternion = Quaternion.IDENTITY
var _rest_r_upleg_rot: Quaternion = Quaternion.IDENTITY
var _rest_l_leg_rot: Quaternion = Quaternion.IDENTITY
var _rest_r_leg_rot: Quaternion = Quaternion.IDENTITY
var _rest_spine1_rot: Quaternion = Quaternion.IDENTITY
var _rest_head_rot: Quaternion = Quaternion.IDENTITY
var _rest_l_arm_rot: Quaternion = Quaternion.IDENTITY
var _rest_r_arm_rot: Quaternion = Quaternion.IDENTITY
var _rest_l_fa_rot: Quaternion = Quaternion.IDENTITY
var _rest_r_fa_rot: Quaternion = Quaternion.IDENTITY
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

# Lights
var _foyer_light: OmniLight3D = null
var _dining_light: OmniLight3D = null
var _door_key_light: OmniLight3D = null
var _dining_key_light: OmniLight3D = null


func _ready() -> void:
	# graphics options (shadow quality, AA, render scale, brightness...) apply to the freshly loaded level too
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		(load("res://scripts/systems/graphics_settings.gd") as GDScript).call("apply_all", get_tree()))
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("story_director")

	_reposition_dining_vase()
	_setup_audio()
	_build_narrative_hud()
	_setup_scene_lighting()
	_spawn_uncle_nadeem()
	_dress_dining_table()
	_build_interactive_triggers()
	_build_milestones_2_to_4_interactables()
	_setup_milestones_2_to_4_props()
	var notes := preload("res://scripts/lore/authored_notes.gd").new()
	notes.name = "StoryNotes"
	add_child(notes)

	# Start Scene 2: Porch Approach
	call_deferred("_restore_or_start")

func _restore_or_start() -> void:
	var saves := preload("res://scripts/systems/save_manager.gd")
	var snapshot: Dictionary = saves.pending_story_restore
	saves.pending_story_restore = {}
	if Game.pending_load_slot >= 0:
		var slot: int = Game.consume_pending_load()
		var loaded: Variant = saves.read_slot(slot)
		if typeof(loaded) == TYPE_DICTIONARY:
			snapshot = loaded
	player = get_parent().get_node_or_null("Player") as CharacterBody3D
	_start_scene2_porch_approach()
	if snapshot.is_empty():
		return
	saves.restore_difficulty(snapshot)
	if snapshot.has("story"):
		if _fade_rect != null:
			_fade_rect.color.a = 1.0
		var restored: bool = await preload("res://scripts/systems/story_checkpoint.gd").restore(self, snapshot.story)
		if restored:
			var resume_position := player.global_position
			saves.apply_save(snapshot)
			if int(snapshot.story.stage) == StoryStage.KITCHEN_WINDOW_ESCAPE:
				player.global_position = resume_position
			print("[STORY-SAVE] restored stage=", current_stage)
			set_meta("restore_finished", true)
		else:
			Game.show_message("This save could not be restored.", 4.0)
		if _fade_rect != null:
			create_tween().tween_property(_fade_rect, "color:a", 0.0, 0.5)
		var global_fade := Game.get("_flash") as ColorRect
		if global_fade != null:
			global_fade.color.a = 0.0
	else:
		Game.show_message("Older save: starting at arrival. Previous save retained.", 5.0)

func _tick_story_checkpoint(delta: float) -> void:
	if "qa-no-autosave" in OS.get_cmdline_user_args() or get_tree().paused:
		return
	if int(current_stage) != _checkpoint_stage:
		_checkpoint_stage = int(current_stage)
		_checkpoint_stable_seconds = 0.0
		return
	if _checkpoint_saved_stage == _checkpoint_stage:
		return
	var checkpoint := preload("res://scripts/systems/story_checkpoint.gd")
	if not checkpoint.can_save(self):
		_checkpoint_stable_seconds = 0.0
		return
	_checkpoint_stable_seconds += delta
	if _checkpoint_stable_seconds >= 3.0:
		if preload("res://scripts/systems/save_manager.gd").auto_save():
			_checkpoint_saved_stage = _checkpoint_stage
			Game.flash_save_indicator(-1)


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

	# C.1: the front door/porch was pitch black (door leaf rendered as a black silhouette), so the
	# opening read as an empty void. A warm, low-energy porch lamp lights the door and the steps
	# while the surrounding street stays dark.
	if get_parent() and get_parent().get_node_or_null("PorchLampLight") == null:
		var porch := OmniLight3D.new()
		porch.name = "PorchLampLight"
		porch.position = Vector3(2.04, 2.45, 0.9)
		porch.light_color = Color(1.0, 0.80, 0.58)
		porch.light_energy = 0.6
		porch.omni_range = 4.6
		porch.shadow_enabled = false
		get_parent().add_child.call_deferred(porch)

	# C.3: the upstairs hall/landing/front bedroom had almost no light after the earlier energy cuts (the
	# original room lamps sit at old coordinates). Three dim warm lamps; the blackout switches them off.
	if get_parent():
		var up_lamps := {
			"UpstairsLandingLamp": Vector3(4.2, 5.6, -5.2),
			"UpstairsHallLamp": Vector3(5.2, 5.6, -9.6),
			"FrontBedroomLamp": Vector3(5.2, 5.6, -1.8),
		}
		for ln in up_lamps:
			if get_parent().get_node_or_null(ln) == null:
				var lamp := OmniLight3D.new()
				lamp.name = ln
				lamp.position = up_lamps[ln]
				lamp.light_color = Color(1.0, 0.82, 0.6)
				lamp.light_energy = 0.55
				lamp.omni_range = 5.0
				lamp.shadow_enabled = false
				get_parent().add_child.call_deferred(lamp)

	if _dining_light == null:
		_dining_light = OmniLight3D.new()
		_dining_light.name = "DiningChandelierLight"
		_dining_light.position = Vector3(7.57, 2.7, -6.81)
		_dining_light.light_color = Color(1.0, 0.90, 0.72)
		_dining_light.light_energy = 1.50
		_dining_light.omni_range = 6.5
		_dining_light.shadow_enabled = true
		add_child(_dining_light)
	_set_ambient(true)
	_add_room_fill_lights()
	get_tree().create_timer(1.2).timeout.connect(_setup_bedroom_tube)
	# Compatibility has no dynamic indirect light. A low table bounce keeps
	# the existing chin readable under the ceiling lamp without glowing skin.
	if get_node_or_null("DiningTableBounce") == null:
		var bounce := OmniLight3D.new()
		bounce.name = "DiningTableBounce"
		bounce.position = Vector3(7.0,1.45,-6.81)
		bounce.light_color = Color(1.0,.78,.56)
		bounce.light_energy = .3
		bounce.omni_range = 3.2
		bounce.omni_attenuation = 1.5
		bounce.shadow_enabled = false
		add_child(bounce)


## Readable interiors in Compatibility (no GI): a brighter neutral ambient before the blackout, practical warm fill lights in rooms that had
## none (kitchen, living room, ground-floor hall). The blackout hides every Light3D and drops the ambient back to dark moonlit blue.
const AMBIENT_LIT := Color(0.24, 0.23, 0.26)
const AMBIENT_LIT_ENERGY := 0.26
const AMBIENT_DARK := Color(0.06, 0.07, 0.13)
const AMBIENT_DARK_ENERGY := 0.4

func _house_environment() -> Environment:
	var we := get_parent().get_node_or_null("Environment") as WorldEnvironment if get_parent() else null
	return we.environment if we != null else null


func _set_ambient(lit: bool, seconds: float = 0.0) -> void:
	var env := _house_environment()
	if env == null:
		return
	var col := AMBIENT_LIT if lit else AMBIENT_DARK
	var en := AMBIENT_LIT_ENERGY if lit else AMBIENT_DARK_ENERGY
	if seconds <= 0.0:
		env.ambient_light_color = col
		env.ambient_light_energy = en
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(env, "ambient_light_color", col, seconds)
	tw.tween_property(env, "ambient_light_energy", en, seconds)


func _add_room_fill_lights() -> void:
	var root := get_parent()
	if root == null:
		return
	var fills := {
		"KitchenFillLight": [Vector3(6.9, 2.5, -11.0), 0.42, 6.0],
		"LivingFillLight": [Vector3(7.6, 2.5, -3.3), 0.42, 6.5],
		"GroundHallFillLight": [Vector3(3.2, 2.5, -5.4), 0.34, 5.5],
	}
	for fname in fills:
		if root.get_node_or_null(fname) != null:
			continue
		var l := OmniLight3D.new()
		l.name = fname
		l.position = fills[fname][0]
		l.light_color = Color(1.0, 0.84, 0.64)
		l.light_energy = fills[fname][1]
		l.omni_range = fills[fname][2]
		l.omni_attenuation = 1.3
		l.shadow_enabled = false
		root.add_child.call_deferred(l)


func is_blackout_active() -> bool:
	return current_stage == StoryStage.BLACKOUT_ACTIVE


## Voice lines never interrupt each other: if a line is still playing, the next one is queued and
## starts when it ends. Subtitle length follows the REAL stream length (the scripted durations were
## 40-60% shorter than the audio, which cut voices off and dropped subtitles early).
var _voice_queue: Array = []
var _speech_serial := 0

func _play_voice_line(file_path: String, speaker: String, text: String, duration: float) -> float:
	if _audio_dialogue != null and _audio_dialogue.playing:
		_voice_queue.append([file_path, speaker, text, duration])
		return duration
	return _start_voice_line(file_path, speaker, text, duration)


func _start_voice_line(file_path: String, speaker: String, text: String, duration: float) -> float:
	var stream: AudioStream = null
	var line_stem := I18N.stem_of(file_path)
	# Voice language: the Urdu take when chosen; otherwise a generated English take from voice_or/ (Piper) when it exists
	var voiced_path := I18N.voice_path(file_path)
	if voiced_path != file_path:
		file_path = voiced_path
	else:
		var or_path := file_path.replace("/audio/voice/", "/audio/voice_or/")
		if or_path != file_path and ResourceLoader.exists(or_path):
			file_path = or_path
	var mp3_path := file_path.get_basename() + ".mp3"
	if ResourceLoader.exists(mp3_path):
		stream = load(mp3_path) as AudioStream
		file_path = mp3_path
	elif ResourceLoader.exists(file_path):
		stream = load(file_path) as AudioStream
	var real_len := duration
	if stream:
		real_len = maxf(duration, stream.get_length())
		_audio_dialogue.stream = stream
		_audio_dialogue.volume_db = 0.0   # Voice bus is -1 dB; master compressor/limiter handle peaks
		_audio_dialogue.play()
		var audio_mgr := get_node_or_null("/root/Audio")
		if audio_mgr != null and audio_mgr.has_method("_begin_voice_duck"):
			audio_mgr._begin_voice_duck(real_len)
		if _beds != null:
			_beds.call("duck", real_len)
		_duck_story_ambience(real_len)
	_act_speaking(speaker, real_len, line_stem, file_path)
	var sub_arr := I18N.sub(speaker, text, line_stem)
	_show_subtitle_raw(sub_arr[0], sub_arr[1], real_len + 0.3)
	print("[STORY] t=%.1f %s: '%s' (VOICE: %s, %.1fs)" % [Time.get_ticks_msec() / 1000.0, speaker, text.left(40), file_path.get_file(), real_len])
	return real_len


## Drives the speaking acting layer (head nods, hand beats) of whoever is talking for the length of the line.
const FACE_SOFT := ["uncle_knock_response", "uncle_door_greeting", "uncle_dinner_ready", "uncle_dinner_line1", "uncle_dinner_line2"]
const FACE_STERN := ["uncle_dinner_line3", "uncle_dinner_finish", "uncle_tv_react", "uncle_bedtime", "uncle_hallway_reply", "uncle_catch_whisper", "police_farhan_warn", "police_farhan_farewell"]

func _act_speaking(speaker: String, seconds: float, stem: String = "", voice_path: String = "") -> void:
	_speech_serial += 1
	var serial := _speech_serial
	var transformed_face: Node = guest_stalker.get("face") if is_instance_valid(guest_stalker) else null
	# Facial playback is independent of the seated body's authored pose.
	for face in [_uncle_face, transformed_face, officer_actor.get("face") if is_instance_valid(officer_actor) else null]:
		if is_instance_valid(face):
			face.set("speaking", false)
	var active_face: Node = null
	# facial expression follows the scene: warm at the door and the first dinner lines, stern when he turns cold
	var expr := "soft" if stem in FACE_SOFT else ("stern" if stem in FACE_STERN else "neutral")
	if speaker.begins_with("Sub-Inspector") and officer_actor != null:
		officer_actor.call("set_expression", expr)
		active_face = officer_actor.get("face")
	elif speaker.begins_with("Uncle") and is_instance_valid(transformed_face) and current_stage >= StoryStage.STEALTH_SURVIVAL:
		active_face = transformed_face
		active_face.set("expression", "stern")
	elif speaker.begins_with("Uncle") and _uncle_face != null:
		_uncle_face.set("expression", expr)
		active_face = _uncle_face
	if is_instance_valid(active_face):
		active_face.call("begin_speech", _audio_dialogue, voice_path)
	var who: Node = null
	if speaker.begins_with("Sub-Inspector") and officer_actor != null:
		who = officer_actor
	elif speaker.begins_with("Uncle") and _uncle_acting != null:
		who = _uncle_acting
	if who == null:
		return
	var setter := "set_speaking" if who == officer_actor else ""
	if setter != "":
		who.call("set_speaking", true)
	else:
		who.set("speaking", true)
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if serial != _speech_serial:
			return
		if is_instance_valid(active_face):
			active_face.set("speaking", false)
		if is_instance_valid(who):
			if who == officer_actor:
				who.call("set_speaking", false)
			else:
				who.set("speaking", false))


## Play a line and wait for it to finish (plus a short breath) before the caller continues.
func _say(file_path: String, speaker: String, text: String, fallback_dur: float = 3.0, gap: float = 0.35) -> void:
	# Wait for any earlier line (and queued lines) to finish so this one starts clean and its real
	# length can be awaited.
	while _audio_dialogue != null and (_audio_dialogue.playing or not _voice_queue.is_empty()):
		await get_tree().process_frame
	var length := _start_voice_line(file_path, speaker, text, fallback_dur)
	await get_tree().create_timer(length + gap).timeout


var _amb_tween: Tween = null
func _duck_story_ambience(seconds: float) -> void:
	if _audio_ambience == null or not _audio_ambience.playing:
		return
	if _amb_tween and _amb_tween.is_valid():
		_amb_tween.kill()
	_amb_tween = create_tween()
	_amb_tween.tween_property(_audio_ambience, "volume_db", -14.0, 0.3)
	_amb_tween.tween_interval(maxf(0.0, seconds - 0.3))
	_amb_tween.tween_property(_audio_ambience, "volume_db", -8.0, 0.8)


# =============================================================================
# SCENE 2: UNCLE WELCOMES ARHAM (PORCH APPROACH & GREETING)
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
		# C.1: leave the door itself non-interactive until the greeting is done; otherwise "Open Front
		# Door" competes with "Knock" and lets the player skip the Uncle's welcome (sequence break).
		front_door.set("enabled", false)

	set_objective("Knock on Chacha's door.")

	if uncle_actor:
		_reset_uncle_skeletal_pose()
		uncle_actor.global_position = Vector3(2.04, 0.704, -2.20)
		# Face the front door / porch (+Z): rig faces +X at yaw 0, so yaw = atan2(-1, 0) = -90.
		uncle_actor.rotation_degrees = Vector3(0, -90.0, 0)
		uncle_actor.visible = true
		_play_uncle_anim("guest_idle", 0.1)

	if knock_interactable and knock_interactable.has_method("set_enabled"):
		knock_interactable.call("set_enabled", true)


func interact_front_door_knock() -> void:
	if current_stage != StoryStage.PORCH_APPROACH:
		return

	current_stage = StoryStage.PORCH_KNOCK
	if knock_interactable and knock_interactable.has_method("set_enabled"):
		knock_interactable.call("set_enabled", false)

	_play_firm_knock_sfx()
	show_subtitle("Arham", "Uncle? It's Arham.", 2.2)

	_porch_greeting_sequence()


## World position of the Uncle's face (Head bone when the rig is ready), used by the conversation camera.
func _uncle_head_pos() -> Vector3:
	if uncle_actor == null:
		return Vector3.ZERO
	if _uncle_skeleton != null:
		var b := _sk_bone("Head")
		if b >= 0:
			return _bone_world_pos(b) + Vector3(0.0, 0.06, 0.0)
	return uncle_actor.global_position + Vector3(0.0, 1.62, 0.0)


## Conversation camera: the view settles on the speaker's face with a gentle zoom; control returns with _talk_cam_off().
func _talk_cam_on(fn: Callable, fov: float = 54.0) -> void:
	if player != null and player.has_method("cine_follow"):
		player.call("cine_follow", fn, fov)


func _officer_head_pos() -> Vector3:
	if officer_actor == null:
		return Vector3.ZERO
	var sk: Skeleton3D = officer_actor.get("skeleton") as Skeleton3D
	if sk != null:
		var b := sk.find_bone("mixamorig_Head")
		if b >= 0:
			return sk.global_transform * sk.get_bone_global_pose(b).origin + Vector3(0, 0.05, 0)
	return officer_actor.global_position + Vector3(0, 1.62, 0)


func _talk_cam_off() -> void:
	if player != null and player.has_method("cine_release"):
		player.call("cine_release")


func _porch_greeting_sequence() -> void:
	await get_tree().create_timer(1.4).timeout
	_play_foyer_footsteps()
	await _say("res://assets/audio/voice/uncle_knock_response.wav", "Uncle Nadeem", "Coming... one moment, beta. Don't go away.", 3.2, 0.2)
	_play_latch_click_sfx()
	_door_is_open = true
	if front_door and front_door.has_method("open"):
		front_door.call("open")
	await get_tree().create_timer(0.6).timeout
	_talk_cam_on(_uncle_head_pos)
	_uncle_act_gesture("nod")
	await _say("res://assets/audio/voice/uncle_door_greeting_n2.wav", "Uncle Nadeem", "Arham. You came. You look so much like your father. Come in, come in. Leave the bag by the door.", 5.5)
	await _say("res://assets/audio/voice/aarav_door_reply.wav", "Arham", "Sorry I'm late, Chacha. Every street here looks the same in the dark. Even your house was hard to find.", 4.5)
	_talk_cam_off()
	# If the player already walked in (foyer trigger advanced the stage) the Uncle is already leading
	# them to dinner; do not rewind the stage or start a second walk.
	if current_stage == StoryStage.PORCH_KNOCK:
		_uncle_step_aside()
		set_objective("Follow Chacha inside.")
		current_stage = StoryStage.ENTER_HOUSE
	_play_voice_line("res://assets/audio/voice/uncle_dinner_ready.wav", "Uncle Nadeem", "Shoes by the mat. The table is set. I cooked for two... I always cook for two.", 5.0)


func _uncle_step_aside() -> void:
	if uncle_actor:
		# Step out of the doorway to the east, then turn back toward the door to welcome Arham.
		_uncle_walk_path([Vector3(3.1, 0.0, -2.9)], _yaw_for_dir(Vector3(-1.0, 0.0, 1.0)), func() -> void:
			_play_uncle_anim("guest_idle", 0.3)
		)


func _on_player_entered_foyer() -> void:
	if current_stage >= StoryStage.WAIT_FOR_DINNER_SEATING:
		return

	current_stage = StoryStage.WAIT_FOR_DINNER_SEATING

	if front_door and front_door.has_method("close"):
		front_door.call("close")
	if front_door != null:
		front_door.set("enabled", true)   # greeting finished: normal door behaviour resumes
	_play_door_shut_sfx()

	_walk_uncle_to_dining_table()


# ----- Uncle locomotion (rig faces +X at yaw 0 -> yaw = atan2(-dz, dx)) -----
const UNCLE_WALK_SPEED := 1.25
var _uncle_snap_ground: bool = false

func _yaw_for_dir(d: Vector3) -> float:
	return rad_to_deg(atan2(-d.z, d.x))

## Walk the Uncle along XZ waypoints (floor height comes from real collision), then turn to final_yaw.
func _uncle_walk_path(points: Array, final_yaw: float, on_done: Callable = Callable()) -> void:
	if uncle_actor == null:
		return
	_uncle_snap_ground = true
	_play_uncle_anim("walk", 0.2)
	var tw := create_tween()
	var cur := uncle_actor.global_position
	for pt in points:
		var target: Vector3 = pt
		var d := Vector3(target.x - cur.x, 0.0, target.z - cur.z)
		var dist := d.length()
		if dist < 0.01:
			continue
		var yaw := _yaw_for_dir(d)
		tw.tween_method(func(w: float) -> void:
			var cy := uncle_actor.rotation_degrees.y
			uncle_actor.rotation_degrees.y = cy + wrapf(yaw - cy, -180.0, 180.0) * clampf(w * 1.0, 0.0, 1.0)
		, 0.0, 1.0, 0.25)
		var from_xz := Vector2(cur.x, cur.z)
		var to_xz := Vector2(target.x, target.z)
		# A waypoint with y > 0 is an explicit-height segment (stairs): the ground-snap ray starts only
		# 1 m above the Uncle and would drop him back to the floor below, so interpolate Y instead.
		var explicit_y: bool = target.y > 0.0
		var from_y: Array = [uncle_actor.global_position.y]   # array: lambdas capture by value
		var to_y: float = target.y
		tw.tween_callback(func() -> void:
			_uncle_snap_ground = not explicit_y
			if explicit_y:
				from_y[0] = uncle_actor.global_position.y
		)
		tw.tween_method(func(w: float) -> void:
			var q := from_xz.lerp(to_xz, w)
			uncle_actor.global_position.x = q.x
			uncle_actor.global_position.z = q.y
			if explicit_y:
				uncle_actor.global_position.y = lerpf(float(from_y[0]), to_y, w)
		, 0.0, 1.0, dist / UNCLE_WALK_SPEED)
		cur = target
	tw.tween_method(func(w: float) -> void:
		var cy := uncle_actor.rotation_degrees.y
		uncle_actor.rotation_degrees.y = cy + wrapf(final_yaw - cy, -180.0, 180.0) * clampf(w, 0.0, 1.0)
	, 0.0, 1.0, 0.3)
	tw.tween_callback(func() -> void:
		if on_done.is_valid():
			on_done.call()
	)

## C.5: Uncle and the officer are scripted actors with no body, so the player walked straight through them.
## A capsule on the SOLID_BLOCK_LAYER (bit 5, already in the player's mask only) stops the player without
## affecting the Guest, AI sight rays, interact rays or the Uncle's own ground/path raycasts (all mask 1/8).
func _ensure_actor_collider(actor: Node3D) -> StaticBody3D:
	var body := actor.get_node_or_null("ActorCollider") as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = "ActorCollider"
		body.collision_layer = 16
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.34
		cap.height = 1.75
		cs.shape = cap
		cs.position = Vector3(0, 0.875, 0)
		body.add_child(cs)
		actor.add_child(body)
	return body


func _sync_actor_colliders() -> void:
	for a in [uncle_actor, officer_actor]:
		if a != null and is_instance_valid(a):
			var b := _ensure_actor_collider(a)
			# (not during the doorway greeting: he stands in the door frame until he steps aside)
			b.collision_layer = 16 if (a.is_visible_in_tree() and current_stage >= StoryStage.ENTER_HOUSE) else 0


func _physics_process(_delta: float) -> void:
	_sync_actor_colliders()
	if not _uncle_snap_ground or uncle_actor == null or _uncle_is_seated:
		return
	var space := uncle_actor.get_world_3d().direct_space_state
	var p := uncle_actor.global_position
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, -1.2, 0), 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		uncle_actor.global_position.y = lerpf(p.y, float(hit["position"].y), 0.5)

## Plan a collision-free XZ route for the Uncle (capsule BFS over the real world colliders) so scripted
## walks go around furniture instead of straight through it. Falls back to the direct line.
func _plan_walk_path(from: Vector3, to: Vector3, step: float = 0.35) -> Array:
	var space := uncle_actor.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34   # a little wider than the body so thinned polylines never cut a corner through a wall
	cap.height = 1.2
	var y_ref := from.y
	var free_cache := {}
	var is_free := func(c: Vector2i) -> bool:
		if free_cache.has(c):
			return free_cache[c]
		var x := c.x * step
		var z := c.y * step
		var ray := PhysicsRayQueryParameters3D.create(Vector3(x, y_ref + 0.7, z), Vector3(x, y_ref - 0.8, z), 1)
		var hit := space.intersect_ray(ray)
		var ok := false
		if not hit.is_empty() and absf(float(hit["position"].y) - y_ref) < 0.35:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = cap
			q.collision_mask = 1
			q.transform = Transform3D(Basis.IDENTITY, Vector3(x, float(hit["position"].y) + 0.75, z))
			ok = space.intersect_shape(q, 1).is_empty()
		free_cache[c] = ok
		return ok
	var start := Vector2i(roundi(from.x / step), roundi(from.z / step))
	var goal := Vector2i(roundi(to.x / step), roundi(to.z / step))
	var came := {start: start}
	var queue: Array[Vector2i] = [start]
	var qi := 0
	var found := false
	while qi < queue.size() and queue.size() < 4000:
		var c: Vector2i = queue[qi]
		qi += 1
		if maxi(absi(c.x - goal.x), absi(c.y - goal.y)) <= 1:
			goal = c
			found = true
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var n: Vector2i = c + d
			if came.has(n) or not is_free.call(n):
				continue
			came[n] = c
			queue.append(n)
	if not found:
		return [to]
	var path: Array = []
	var cur: Vector2i = goal
	while cur != start:
		path.append(Vector3(cur.x * step, 0.0, cur.y * step))
		cur = came[cur]
	path.reverse()
	var thin: Array = []
	for i in path.size():
		if i % 2 == 1 or i == path.size() - 1:
			thin.append(path[i])
	thin.append(to)
	return thin


## Route validator (tests/tools): number of samples along the polyline where a standing-person capsule overlaps solid world / door colliders.
func debug_route_hits(points: Array, ref_y: float, radius: float = 0.28) -> Array:
	var hits: Array = []
	if uncle_actor == null:
		return hits
	var space := uncle_actor.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = 1.5
	for i in range(points.size() - 1):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		if absf(a.y) < 0.001:
			a.y = ref_y
		if absf(b.y) < 0.001:
			b.y = ref_y
		var n := maxi(1, int(a.distance_to(b) / 0.1))
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			var y := ref_y if absf(p.y) < 0.001 else p.y
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = cap
			q.collision_mask = 0xFFFFFFEF   # everything except the actors' own layer (bit 5)
			q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, y + 0.85, p.z))
			var r := space.intersect_shape(q, 4)
			if not r.is_empty():
				hits.append(Vector3(p.x, y, p.z))
	return hits


func _walk_uncle_to_dining_table() -> void:
	if uncle_actor == null:
		return
	var seat_front := Vector3(UNCLE_SEAT_ROOT.x - 0.5, 0.0, UNCLE_SEAT_ROOT.z)
	# collision-planned route from wherever he stands (the old hand-written waypoints cut through the foyer wall at x ~3.3)
	var route: Array = _plan_walk_path(uncle_actor.global_position, seat_front)
	_uncle_walk_path(route, 0.0, func() -> void:
		_uncle_snap_ground = false
		_sit_uncle_at_table()
		set_objective("Sit at the table.")
		if chair_interactable and chair_interactable.has_method("set_enabled"):
			chair_interactable.call("set_enabled", true)
	)


func _sit_uncle_at_table() -> void:
	_uncle_is_seated = true
	if uncle_actor:
		# Arham sits at the east end (+X) of the table, so Nadeem must face +X.
		# The rig faces +X at yaw 0 (measured via hip L-R vector), so yaw 0 is correct.
		uncle_actor.global_position = UNCLE_SEAT_ROOT
		uncle_actor.rotation_degrees = Vector3(0, 0.0, 0)
	_apply_uncle_seated_pose(SEATED_BASE)


func _uncle_act_gesture(gesture: String) -> void:
	if uncle_actor == null:
		return
	if _uncle_is_seated and _uncle_skeleton:
		var target: Dictionary = SEATED_BASE.duplicate()
		var hold := 0.5
		if gesture == "nod":
			target["head_x"] = SEATED_BASE["head_x"] + 14.0
			hold = 0.1
		elif gesture == "serve":
			# Right hand lifts and opens toward the dishes, then settles back.
			target["r_arm_x"] = -42.0
			target["r_fore_x"] = -85.0
			target["r_arm_z"] = 22.0
			hold = 0.6
		var tw := create_tween()
		tw.tween_method(func(w: float) -> void:
			if _uncle_is_seated:
				_apply_uncle_seated_pose(_lerp_pose(SEATED_BASE, target, w))
		, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_SINE)
		tw.tween_interval(hold)
		tw.tween_method(func(w: float) -> void:
			if _uncle_is_seated:
				_apply_uncle_seated_pose(_lerp_pose(target, SEATED_BASE, w))
		, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_SINE)
	elif gesture == "nod":
		var tw2 := create_tween()
		tw2.tween_property(uncle_actor, "rotation_degrees:x", 3.0, 0.4)
		tw2.tween_property(uncle_actor, "rotation_degrees:x", 0.0, 0.4)


# =============================================================================
# SCENE 3: DINNER WITH UNCLE NADEEM (DOMESTIC CONVERSATION)
# =============================================================================
func advance_to_dinner() -> void:
	if current_stage != StoryStage.WAIT_FOR_DINNER_SEATING:
		return

	if not _uncle_is_seated:
		_sit_uncle_at_table()

	current_stage = StoryStage.DINNER_TABLE
	_player_seated = true

	if chair_interactable and chair_interactable.has_method("set_enabled"):
		chair_interactable.call("set_enabled", false)

	_play_chair_slide_sfx()
	_seat_player_camera()
	set_objective("Eat.")

	_dinner_sequence()


func _dinner_sequence() -> void:
	await get_tree().create_timer(1.0).timeout
	_talk_cam_on(_uncle_head_pos, 58.0)
	_play_cutlery_sfx()
	_uncle_act_gesture("nod")
	await _say("res://assets/audio/voice/uncle_dinner_line1.wav", "Uncle Nadeem", "Eat. Eat, beta. You're thin. Your mother called last Sunday. She sounded tired. She worries too much.", 6.2)
	await _say("res://assets/audio/voice/aarav_dinner_line1.wav", "Arham", "She's fine, Chacha. Just busy. She sends her love.", 3.0, 0.5)
	_play_cutlery_sfx()
	_uncle_act_gesture("serve")
	await _say("res://assets/audio/voice/uncle_dinner_line2.wav", "Uncle Nadeem", "Good. Good. The mutton is from the cold room. Dadi's recipe. Nothing is wasted in this house.", 6.6)
	_uncle_act_gesture("nod")
	await _say("res://assets/audio/voice/uncle_dinner_line3.wav", "Uncle Nadeem", "It is quiet on Briar Lane. Nobody asks questions here. I like that. People should stay where they belong.", 5.7)
	await _say("res://assets/audio/voice/uncle_dinner_finish.wav", "Uncle Nadeem", "Take your time. When you are done, stand up. Your room is ready upstairs. You will sleep well. Everyone sleeps well here.", 5.4, 0.2)
	_talk_cam_off()
	_conclude_dinner_scene()


## Seated eye height above the dining floor (metres). World eye Y = floor 0.6114 + this.
const PLAYER_SEATED_EYE_LOCAL_Y := 1.25

func _seat_player_camera() -> void:
	if player == null:
		return
	var head: Node3D = player.get_node_or_null("Head") as Node3D
	var cam: Camera3D = player.get_node_or_null("Head/Camera3D") as Camera3D
	if cam == null or head == null:
		return
	# Chair_01 footprint spans x 8.27..8.88; sit inside it, facing -X toward Nadeem.
	player.global_position = Vector3(8.62, 0.6114, -6.89)
	player.rotation_degrees.y = 90.0
	cam.position = Vector3.ZERO
	if "_pitch" in player:
		player.set("_pitch", deg_to_rad(-4.0))
	head.rotation.x = deg_to_rad(-4.0)
	# The player controller owns head height (it used to overwrite a tween done here every frame).
	if player.has_method("set_seated"):
		player.call("set_seated", true, PLAYER_SEATED_EYE_LOCAL_Y)


func _conclude_dinner_scene() -> void:
	current_stage = StoryStage.DINNER_FINISHED
	set_objective("Stand up when you are done.")

	if chair_interactable and chair_interactable.has_method("set_enabled"):
		chair_interactable.set_meta("prompt", "Stand Up")
		chair_interactable.set_meta("callback", func():
			_stand_up_from_table()
		)
		chair_interactable.call("set_enabled", true)


## The seat position is inside the chair's solid collider; on standing, step the player to the
## nearest clear spot (checked against real collision) instead of leaving them embedded.
func _move_player_to_free_spot_near_chair() -> void:
	if player == null:
		return
	var space := player.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.30
	cap.height = 1.6
	for c in [Vector3(9.15, 0.0, -6.90), Vector3(8.95, 0.0, -6.05), Vector3(8.95, 0.0, -7.75), Vector3(9.15, 0.0, -7.2)]:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.collision_mask = 1
		q.transform = Transform3D(Basis.IDENTITY, Vector3(c.x, 0.6114 + 0.05 + 0.8, c.z))
		if space.intersect_shape(q, 1).is_empty():
			player.global_position = Vector3(c.x, 0.6114, c.z)
			player.velocity = Vector3.ZERO
			return

func _stand_up_from_table() -> void:
	if not _player_seated:
		return

	_player_seated = false
	_play_chair_slide_sfx()

	if chair_interactable and chair_interactable.has_method("set_enabled"):
		chair_interactable.call("set_enabled", false)

	if player and player.has_method("set_seated"):
		player.call("set_seated", false)
		_move_player_to_free_spot_near_chair()

	# Transition Uncle from seated pose back to standing
	_uncle_is_seated = false
	_reset_uncle_skeletal_pose()
	_play_uncle_anim("guest_idle", 0.3)

	set_objective("Go to the living room.")
	show_subtitle("Arham", "Thank you, Chacha.", 2.5)

	get_tree().create_timer(1.8).timeout.connect(_advance_to_living_room)


# =============================================================================
# SCENE 4: LIVING ROOM & TV
# =============================================================================
func _advance_to_living_room() -> void:
	current_stage = StoryStage.TV_EVENING
	set_objective("Go to the living room.")
	_tv_sequence()


## Living-room spots (probed against the real model): the remote lies on the north arm of the L-sofa at (6.15, 1.26, -2.59), reachable from the
## open lane north of it; the three-seater at (7.69, -4.16) faces south with its seat at the floor + 0.47 m, so he stands in the lane in front of
## it, turns his back to it and sits. The TV is on the east wall (x 9.25, z -2.23).
const REMOTE_SPOT := Vector3(6.20, 0.0, -3.12)
const SOFA_STAND_SPOT := Vector3(8.20, 0.0, -3.30)
const SOFA_SEAT_ROOT := Vector3(8.20, 0.65, -4.02)
const SOFA_SEAT_YAW := -76.0   # the sofa faces south (-90); he angles slightly toward the TV
const POSE_ZERO := {
	"hips_back": 0.0, "thigh_x": 0.0, "thigh_spread": 0.0, "shin_x": 0.0, "spine_x": 0.0, "spine1_x": 0.0, "spine2_x": 0.0,
	"neck_x": 0.0, "head_x": 0.0, "head_y": 0.0,
	"l_arm_x": 0.0, "l_arm_z": 0.0, "l_fore_x": 0.0, "r_arm_x": 0.0, "r_arm_z": 0.0, "r_fore_x": 0.0,
}
var _uncle_pose_hold: bool = false
var _uncle_pose_cur: Dictionary = {}
var _remote_node: MeshInstance3D = null
var _remote_carried: bool = false
var _tv_fx: Node = null
var _living_tv_on: bool = false
var _bedroom_tv_active: bool = false
signal _uncle_walk_finished


func _uncle_walk_wait(points: Array, yaw: float) -> void:
	_uncle_walk_path(points, yaw, func() -> void: _uncle_walk_finished.emit())
	await _uncle_walk_finished


## Tween the held pose (standing or seated) toward `target`.
func _uncle_pose_to(target: Dictionary, dur: float) -> void:
	var from: Dictionary = _uncle_pose_cur if not _uncle_pose_cur.is_empty() else POSE_ZERO
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(w: float) -> void:
		_uncle_pose_cur = _lerp_pose(from, target, w)
		_apply_uncle_seated_pose(_uncle_pose_cur), 0.0, 1.0, dur)
	await tw.finished


func _ensure_remote() -> bool:
	if _remote_node != null and is_instance_valid(_remote_node):
		return true
	var hm := get_parent().get_node_or_null("HouseModel") if get_parent() else null
	if hm == null:
		return false
	_remote_node = hm.find_child("Control", true, false) as MeshInstance3D
	return _remote_node != null


func _update_carried_remote() -> void:
	if not _remote_carried or _remote_node == null or _uncle_skeleton == null or uncle_actor == null:
		return
	var hand := _sk_bone("RightHand")
	var fore := _sk_bone("RightForeArm")
	if hand < 0 or fore < 0:
		return
	var hp := _bone_world_pos(hand)
	var dir := (hp - _bone_world_pos(fore)).normalized()
	var ref := Vector3.UP
	if absf(dir.dot(ref)) > 0.92:
		ref = uncle_actor.global_transform.basis.x   # arm hanging: lay the remote across the palm
	var yv := (ref - dir * dir.dot(ref)).normalized()
	var zv := dir.cross(yv).normalized()
	_remote_node.global_transform = Transform3D(Basis(dir, yv, zv), hp + dir * 0.06 + yv * 0.012)


## Reach down to the arm of the sofa, pick the remote up and carry it.
func _uncle_take_remote() -> void:
	if not _ensure_remote():
		return
	_uncle_pose_hold = true
	_uncle_pose_cur = POSE_ZERO.duplicate()
	var reach := POSE_ZERO.duplicate()
	reach["r_arm_x"] = -52.0
	reach["r_fore_x"] = -34.0
	reach["spine_x"] = 10.0
	reach["spine1_x"] = 6.0
	reach["head_x"] = 8.0
	await _uncle_pose_to(reach, 0.75)
	_remote_carried = true
	await get_tree().create_timer(0.25).timeout
	var carry := POSE_ZERO.duplicate()
	carry["r_arm_x"] = -22.0
	carry["r_fore_x"] = -78.0
	await _uncle_pose_to(carry, 0.7)
	_uncle_pose_hold = false   # the walk clip takes over again; the remote keeps following his hand
	_uncle_pose_cur = {}


func _uncle_sit_on_sofa(with_remote: bool = true) -> void:
	_uncle_snap_ground = false
	_uncle_is_seated = true
	if _uncle_anim:
		_uncle_anim.pause()
	var a := uncle_actor
	a.global_position = Vector3(SOFA_STAND_SPOT.x, SOFA_SEAT_ROOT.y, SOFA_STAND_SPOT.z)
	a.rotation_degrees.y = -90.0
	_uncle_pose_cur = POSE_ZERO.duplicate()
	var seated := SEATED_BASE.duplicate()
	if with_remote:
		seated["r_arm_x"] = -30.0
		seated["r_fore_x"] = -78.0   # remote in the right hand
		seated["r_arm_z"] = 8.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(a, "global_position", SOFA_SEAT_ROOT, 1.2)
	tw.tween_property(a, "rotation_degrees:y", SOFA_SEAT_YAW, 1.2)
	tw.tween_method(func(w: float) -> void:
		_uncle_pose_cur = _lerp_pose(POSE_ZERO, seated, w)
		_apply_uncle_seated_pose(_uncle_pose_cur), 0.0, 1.0, 1.2)
	await tw.finished
	_uncle_pose_cur = seated


func _uncle_stand_from_sofa() -> void:
	var a := uncle_actor
	var back: Dictionary = _uncle_pose_cur if not _uncle_pose_cur.is_empty() else SEATED_BASE
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(a, "global_position", Vector3(SOFA_STAND_SPOT.x, SOFA_SEAT_ROOT.y, SOFA_STAND_SPOT.z), 1.0)
	tw.tween_property(a, "rotation_degrees:y", -90.0, 1.0)
	tw.tween_method(func(w: float) -> void:
		_uncle_pose_cur = _lerp_pose(back, POSE_ZERO, w)
		_apply_uncle_seated_pose(_uncle_pose_cur), 0.0, 1.0, 1.0)
	await tw.finished
	# put the remote down on the seat he just left, then back to the walking/standing clips
	_remote_carried = false
	if _remote_node != null:
		_remote_node.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(20.0)), Vector3(7.75, 1.14, -3.95))
	_uncle_is_seated = false
	_uncle_pose_cur = {}
	_uncle_pose_hold = false
	_reset_uncle_skeletal_pose()
	_play_uncle_anim("guest_idle", 0.25)


## Aim the remote at the TV and press the button; `on_click` fires at the moment of the click.
func _uncle_press_remote(on_click: Callable = Callable()) -> void:
	var base: Dictionary = _uncle_pose_cur if not _uncle_pose_cur.is_empty() else SEATED_BASE
	var aim := base.duplicate()
	aim["r_arm_x"] = -62.0
	aim["r_fore_x"] = -34.0
	aim["r_arm_z"] = 0.0
	aim["head_y"] = -14.0
	await _uncle_pose_to(aim, 0.55)
	await get_tree().create_timer(0.25).timeout
	_play_audio_tone(1800.0, 0.05, 0.25)   # the button click
	if on_click.is_valid():
		on_click.call()
	await get_tree().create_timer(0.25).timeout
	await _uncle_pose_to(base, 0.6)


func _ensure_tv_fx() -> Node:
	if _tv_fx == null or not is_instance_valid(_tv_fx):
		_tv_fx = (load("res://scripts/fx/tv_news_screen.gd") as GDScript).new()
		_tv_fx.name = "TvNewsScreen"
		add_child(_tv_fx)
	return _tv_fx


func _living_tv_glow(on: bool) -> void:
	var l := get_parent().get_node_or_null("LivingTVLight") as OmniLight3D
	if on and l == null:
		l = OmniLight3D.new()
		l.name = "LivingTVLight"
		l.light_color = Color(0.55, 0.7, 1.0)
		l.light_energy = 0.6
		l.omni_range = 4.5
		l.shadow_enabled = false
		get_parent().add_child(l)
		l.global_position = Vector3(8.4, 1.9, -2.23)
	elif not on and l != null:
		l.queue_free()


## Hard cut (Chilla's Art style): quick fade to black, `setup` changes the scene while it is dark, hold, fade back in.
## Replaces long scripted walks/carries: fewer moving parts, nothing to get stuck.
func _cut(setup: Callable, hold: float = 0.4) -> void:
	if _fade_rect == null:
		setup.call()
		return
	_fade_rect.color = Color(0, 0, 0, _fade_rect.color.a)
	var t1 := create_tween()
	t1.tween_property(_fade_rect, "color:a", 1.0, 0.25)
	await t1.finished
	setup.call()
	await get_tree().create_timer(hold).timeout
	var t2 := create_tween()
	t2.tween_property(_fade_rect, "color:a", 0.0, 0.5)
	await t2.finished


## Instant seated pose on the three-seater (no walk, no sit-down tween).
func _uncle_place_on_sofa() -> void:
	if uncle_actor == null:
		return
	_uncle_snap_ground = false
	_uncle_is_seated = true
	if _uncle_anim:
		_uncle_anim.pause()
	uncle_actor.visible = true
	uncle_actor.global_position = SOFA_SEAT_ROOT
	uncle_actor.rotation_degrees = Vector3(0, SOFA_SEAT_YAW, 0)
	var seated := SEATED_BASE.duplicate()
	seated["r_arm_x"] = -30.0
	seated["r_fore_x"] = -78.0
	seated["r_arm_z"] = 8.0
	_uncle_pose_cur = seated
	_apply_uncle_seated_pose(seated)


## Instant: Uncle lying on his own bed upstairs (same end pose the old walk + lie-down produced).
func _uncle_place_in_bed() -> void:
	if uncle_actor == null:
		return
	_uncle_is_seated = false
	_uncle_pose_cur = {}
	_uncle_pose_hold = false
	_reset_uncle_skeletal_pose()
	_play_uncle_anim("guest_idle", 0.0)
	_uncle_snap_ground = false
	uncle_actor.visible = true
	var q1 := Quaternion(Basis(Vector3(0, 0, 1), -PI * 0.5) * Basis(Vector3.UP, PI))   # face up, head toward +X
	uncle_actor.global_transform = Transform3D(Basis(q1), UNCLE_BED_LIE)


## The TV evening: he waits standing by the sofa with the news on, tells you to sit, and only lowers himself onto the sofa
## after you have sat down (no cut to him already seated). At bedtime he gets up properly before the cut upstairs.
const PLAYER_SOFA_SEAT := Vector3(7.15, 0.6114, -4.0)
const PLAYER_SOFA_STAND := Vector3(7.15, 0.6114, -3.15)
var sofa_interactable: StaticBody3D = null
var _player_on_sofa := false

func _tv_sequence() -> void:
	if uncle_actor == null:
		return
	await _cut(func() -> void:
		_uncle_wait_by_sofa()
		_turn_on_tv_screen(), 0.6)
	await _say("res://assets/audio/voice/uncle_tv_line1.wav", "Uncle Nadeem", "Sit. Let's see if the world has ended yet.", 4.0, 0.2)
	set_objective("Sit on the sofa.")
	_player_on_sofa = false
	if sofa_interactable == null:
		sofa_interactable = _create_interactable("SofaInteractable", PLAYER_SOFA_SEAT + Vector3(0, 0.5, 0), Vector3(1.1, 1.0, 1.0), "Sit on the Sofa", _on_player_sit_sofa)
	else:
		sofa_interactable.call("set_enabled", true)
	var waited := 0.0
	while not _player_on_sofa and is_inside_tree():
		await get_tree().create_timer(0.5).timeout
		waited += 0.5
		if is_equal_approx(waited, 14.0) or is_equal_approx(waited, 40.0):
			show_subtitle("Uncle Nadeem", "Arham. Sit with me.", 2.6)
	await get_tree().create_timer(0.6).timeout
	await _uncle_sit_on_sofa(false)
	set_objective("")
	await _say("res://assets/audio/voice/tv_news_bulletin_n2.wav", "TV Anchor", "City Police advise residents of Gulshan Enclave to lock all doors after dark. Two residents have been missing since Tuesday. A third report was filed this evening. Anyone with information is asked to come forward.", 9.5, 0.5)
	await _say("res://assets/audio/voice/uncle_tv_react.wav", "Uncle Nadeem", "Missing. People go missing everywhere. They wander off. They always come back... or they don't.", 6.2, 0.3)
	_play_voice_line("res://assets/audio/voice/uncle_bedtime_n2.wav", "Uncle Nadeem", "I'm going up. My knees. Lock the front door before you sleep, Arham. And whatever you hear tonight... the house is old. It talks.", 7.2)
	await get_tree().create_timer(4.2).timeout
	await _uncle_stand_from_sofa()
	_play_uncle_anim("guest_idle", 0.4)
	await get_tree().create_timer(3.0).timeout   # let the bedtime line finish before the cut
	_player_leave_sofa()
	_advance_to_bedtime()


## Standing beside the sofa, facing the room, waiting.
func _uncle_wait_by_sofa() -> void:
	_uncle_is_seated = false
	_uncle_pose_cur = {}
	_uncle_pose_hold = false
	_reset_uncle_skeletal_pose()
	_play_uncle_anim("guest_idle", 0.0)
	_uncle_snap_ground = false
	uncle_actor.visible = true
	uncle_actor.global_position = Vector3(SOFA_STAND_SPOT.x, SOFA_SEAT_ROOT.y, SOFA_STAND_SPOT.z)
	uncle_actor.rotation_degrees = Vector3(0, -90.0, 0)


func _on_player_sit_sofa() -> void:
	if _player_on_sofa or player == null:
		return
	_player_on_sofa = true
	sofa_interactable.call("set_enabled", false)
	_play_chair_slide_sfx()
	var head := player.get_node_or_null("Head") as Node3D
	player.global_position = PLAYER_SOFA_SEAT
	var tv := Vector3(9.25, 1.2, -2.23)
	var d := tv - PLAYER_SOFA_SEAT
	player.rotation.y = atan2(-d.x, -d.z)
	if "_pitch" in player:
		player.set("_pitch", deg_to_rad(-6.0))
	if head != null:
		head.rotation.x = deg_to_rad(-6.0)
	player.call("set_seated", true, 1.05)


func _player_leave_sofa() -> void:
	if player == null or not _player_on_sofa:
		return
	_player_on_sofa = false
	player.call("set_seated", false)
	player.global_position = PLAYER_SOFA_STAND
	player.velocity = Vector3.ZERO


func _turn_off_living_tv() -> void:
	_play_audio_tone(250.0, 0.12, 0.3)
	var hm := get_parent().get_node_or_null("HouseModel")
	if hm:
		var tv := hm.find_child("TV_03", true, false) as MeshInstance3D
		if tv != null:
			_set_tv_screen(tv, _tv_material("off"))
	_living_tv_glow(false)
	_living_tv_on = false
	if _tv_fx != null and not _bedroom_tv_active:
		_tv_fx.call("set_mode", "off")


func _play_tv_bulletin() -> void:
	pass  # superseded by _tv_sequence()


## Only the SCREEN surfaces of a TV mesh (the ones HouseModelSetup replaced with the dark "TVScreenOff" glass) take a screen material;
## the cabinet/frame surfaces keep their own look.
func _set_tv_screen(mi: MeshInstance3D, mat: Material) -> void:
	if mi.mesh == null:
		return
	for sidx in mi.mesh.get_surface_count():
		var ov := mi.get_surface_override_material(sidx)
		if ov != null and (ov.resource_name == "TVScreenOff" or ov.resource_name == "TVScreenOn"):
			mi.set_surface_override_material(sidx, mat)


func _tv_material(kind: String) -> StandardMaterial3D:
	if kind == "off":
		var m := StandardMaterial3D.new()
		m.resource_name = "TVScreenOff"
		m.albedo_color = Color(0.02, 0.02, 0.03)
		m.roughness = 0.2
		return m
	var fx := _ensure_tv_fx()
	fx.call("set_mode", "static" if kind == "static" else "news")
	return fx.call("screen_material") as StandardMaterial3D


func _bedroom_tv() -> MeshInstance3D:
	var hm := get_parent().get_node_or_null("HouseModel") if get_parent() else null
	return hm.find_child("TV_04", true, false) as MeshInstance3D if hm != null else null


func _bedroom_tv_on() -> void:
	var tv := _bedroom_tv()
	_bedroom_tv_active = true
	if tv != null:
		_set_tv_screen(tv, _tv_material("news"))
		if get_parent().get_node_or_null("BedroomTVLight") == null:
			var l := OmniLight3D.new()
			l.name = "BedroomTVLight"
			l.light_color = Color(0.55, 0.7, 1.0)
			l.light_energy = 0.55
			l.omni_range = 4.0
			l.shadow_enabled = false
			get_parent().add_child(l)
			l.global_position = Vector3(6.6, 5.3, -1.54)
	_play_audio_tone(350.0, 0.4, 0.4)
	_play_tv_murmur()


func _play_tv_murmur() -> void:
	# a low, muffled broadcast murmur from the TV's position while it is on (quiet; replaced by static at the wake)
	var path := "res://assets/audio/ambience/fs_tv_static.ogg"   # recorded (Freesound CC0)
	if not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer3D.new()
	p.name = "BedroomTVSound"
	p.stream = load(path)
	p.bus = "SFX"
	p.volume_db = -26.0
	p.unit_size = 4.0
	get_parent().add_child(p)
	p.global_position = Vector3(7.3, 5.3, -1.54)
	p.play()


func _bedroom_tv_static() -> void:
	var tv := _bedroom_tv()
	var snd := get_parent().get_node_or_null("BedroomTVSound") as AudioStreamPlayer3D
	if snd != null:
		snd.volume_db = -2.0   # the signal drops: static, loud
		snd.pitch_scale = 1.15
	if tv != null:
		_set_tv_screen(tv, _tv_material("static"))
		var l := get_parent().get_node_or_null("BedroomTVLight") as OmniLight3D
		if l != null:
			l.light_color = Color(0.9, 0.9, 1.0)
			l.light_energy = 1.1


func _bedroom_tv_dead() -> void:
	var tv := _bedroom_tv()
	_bedroom_tv_active = false
	if _tv_fx != null and not _living_tv_on:
		_tv_fx.call("set_mode", "off")
	if tv != null:
		_set_tv_screen(tv, _tv_material("off"))
	var snd := get_parent().get_node_or_null("BedroomTVSound")
	if snd != null:
		snd.queue_free()
	var l := get_parent().get_node_or_null("BedroomTVLight")
	if l != null:
		l.queue_free()


func _turn_on_tv_screen() -> void:
	_play_audio_tone(350.0, 0.4, 0.4)
	var hm := get_parent().get_node_or_null("HouseModel")
	if hm:
		var tv := hm.find_child("TV_03", true, false) as MeshInstance3D
		if tv != null:
			_set_tv_screen(tv, _tv_material("news"))
	_living_tv_on = true
	_living_tv_glow(true)


## Nadeem's own bed (Bed_02, x 5.19..7.65, z -12.66..-11.02, mattress top ~4.74). He stops at the south edge, turns to face the feet end (+X),
## sits (lowered, leaning), then swings round and lies on his back with his head toward -X: the same lying pose the player uses.
const UNCLE_BED_EDGE := Vector3(6.95, 4.06, -10.75)
const UNCLE_BED_LIE := Vector3(5.70, 4.80, -11.84)   # feet end; the headboard is at +X, so he lies with his head toward +X

func _uncle_lie_in_bed() -> void:
	if uncle_actor == null:
		return
	uncle_actor.visible = true
	_uncle_snap_ground = false
	_play_uncle_anim("guest_idle", 0.3)
	var a := uncle_actor
	var t1 := create_tween()
	t1.tween_property(a, "rotation_degrees", Vector3(0, 0, 0), 0.7)   # turn to face +X (feet end)
	await t1.finished
	var t2 := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t2.tween_property(a, "global_position", a.global_position + Vector3(0.0, -0.22, -0.28), 0.8)    # sit on the edge
	await t2.finished
	await get_tree().create_timer(0.5).timeout
	var t3 := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t3.tween_property(a, "global_position", UNCLE_BED_LIE, 1.8)
	var q0 := Quaternion(a.global_transform.basis.orthonormalized())
	var q1 := Quaternion(Basis(Vector3(0, 0, 1), -PI * 0.5) * Basis(Vector3.UP, PI))   # face up, head toward +X
	t3.tween_method(func(w: float) -> void:
		a.global_transform = Transform3D(Basis(q0.slerp(q1, w)), a.global_position), 0.0, 1.0, 1.8)
	await t3.finished


func _advance_to_bedtime() -> void:
	if current_stage >= StoryStage.UNCLE_BEDTIME:
		return
	current_stage = StoryStage.UNCLE_BEDTIME
	set_objective("")
	# cut: TV off, he has gone up to bed (no stair walk); a door shuts somewhere upstairs
	await _cut(func() -> void:
		_turn_off_living_tv()
		_uncle_place_in_bed(), 1.2)
	_play_door_shut_sfx()
	await get_tree().create_timer(1.5).timeout
	_trigger_kitchen_hunger()


# =============================================================================
# SCENE 5: KITCHEN HUNGER & COOKING
# =============================================================================
func _trigger_kitchen_hunger() -> void:
	if current_stage >= StoryStage.KITCHEN_HUNGER:
		return
	current_stage = StoryStage.KITCHEN_HUNGER
	_play_voice_line("res://assets/audio/voice/aarav_hungry_v3.wav", "Arham", "Half past eleven. I barely touched the meat. It tasted sweet. Something from the fridge, then sleep.", 4.8)
	set_objective("Find something to eat in the kitchen.")

	if fridge_interactable and fridge_interactable.has_method("set_enabled"):
		fridge_interactable.set_meta("prompt", "Take Leftovers from the Refrigerator")
		fridge_interactable.set_meta("callback", func():
			_on_fridge_take_leftovers()
		)
		fridge_interactable.call("set_enabled", true)


## Physical appliances (scripts/systems/kitchen_appliances.gd): fridge door and the upper-right microwave.
var appliances: Node3D = null
var fridge_door_open: bool = false      # mirrored for story_checkpoint
var micro_state: int = 0                # KitchenAppliances.MW_* (mirrored for story_checkpoint)

func _ensure_appliances() -> void:
	if appliances != null or get_parent() == null:
		return
	var hm := get_parent().get_node_or_null("HouseModel") as Node3D
	if hm == null:
		return
	appliances = (load("res://scripts/systems/kitchen_appliances.gd") as GDScript).new() as Node3D
	get_parent().add_child(appliances)
	appliances.call("setup", hm)


func _appliances_restore() -> void:
	_ensure_appliances()
	if appliances == null:
		return
	if food_container_mesh == null and (micro_state > 0 or _has_food_container):
		food_container_mesh = _create_food_container_mesh()
		add_child(food_container_mesh)
	appliances.call("apply_state", fridge_door_open, micro_state, food_container_mesh)
	_micro_refresh()


## One prompt: short cut, the leftovers are in your hands, the fridge is shut again.
func _on_fridge_take_leftovers() -> void:
	get_tree().create_timer(2.2, false).timeout.connect(_overhead_steps)
	if fridge_interactable and fridge_interactable.has_method("set_enabled"):
		fridge_interactable.call("set_enabled", false)
	_ensure_appliances()
	_play_latch_click_sfx()
	await _cut(func() -> void:
		_has_food_container = true
		if food_container_mesh == null:
			food_container_mesh = _create_food_container_mesh()
			add_child(food_container_mesh)
		food_container_mesh.visible = false
		if appliances != null:
			appliances.call("set_fridge", false, false)
		fridge_door_open = false, 0.35)
	_play_door_shut_sfx()
	show_subtitle("Arham", "Cold dal and rice. It'll do.", 2.8)
	micro_state = 0
	set_objective("Heat it in the microwave.")
	_micro_refresh()


## One prompt: food goes in, door shuts, it starts (a cut hides the steps).
func _microwave_heat_food() -> void:
	_ensure_appliances()
	if appliances == null:
		return
	oven_interactable.call("set_enabled", false)
	await _cut(func() -> void:
		appliances.call("apply_state", false, 3, food_container_mesh)   # MW_CLOSED_FOOD
		appliances.call("start_cooking")
		micro_state = 4, 0.35)
	_on_oven_timer_dial()
	_micro_refresh()


## One prompt: the heated bowl comes out (door left shut, oven empty).
func _microwave_take_food() -> void:
	_ensure_appliances()
	oven_interactable.call("set_enabled", false)
	await _cut(func() -> void:
		if appliances != null:
			appliances.call("apply_state", false, 0, food_container_mesh)   # MW_CLOSED_EMPTY
		micro_state = 0, 0.3)
	_on_oven_retrieve()
	_micro_refresh()


## Legacy multi-step fridge (kept only for old saves that stopped with the fridge open).
func _on_fridge_open() -> void:
	_play_latch_click_sfx()
	if fridge_interactable and fridge_interactable.has_method("set_enabled"):
		fridge_interactable.call("set_enabled", false)
	_ensure_appliances()
	# the door physically swings open first; the leftovers are reachable only afterwards
	if appliances != null:
		appliances.call("set_fridge", true)
		fridge_door_open = true
		await get_tree().create_timer(1.0).timeout

	if food_container_mesh == null:
		food_container_mesh = _create_food_container_mesh()
		add_child(food_container_mesh)
	food_container_mesh.visible = true
	food_container_mesh.position = Vector3(8.80, 1.60, -9.25)   # on the upper shelf of the open fridge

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
	# fridge door swings shut behind you
	if appliances != null:
		appliances.call("set_fridge", false)
		fridge_door_open = false
	_play_door_shut_sfx()
	micro_state = 0
	set_objective("Put the food in the microwave: the one on the upper right of the counter.")
	_micro_refresh()


## One proxy (OvenInteractable, in front of the microwave) drives the whole microwave state machine, so its callback never changes and a saved
## game only has to remember `micro_state`.
func _micro_prompt_for(state: int) -> String:
	match state:
		0: return "Heat the Leftovers" if _has_food_container and not _food_heated else "Open Microwave"
		1: return "Place Food in Microwave" if _has_food_container and not _food_heated else "Close Microwave Door"
		2: return "Close Microwave Door"
		3: return "Start Microwave"
		5, 6: return "Take the Heated Food"
	return ""


func _micro_refresh() -> void:
	if oven_interactable == null:
		return
	var st := micro_state
	var enabled := false
	if st in [0, 1, 2, 3]:
		enabled = _has_food_container and not _food_heated and current_stage in [StoryStage.KITCHEN_HUNGER, StoryStage.OVEN_COOKING]
	elif st in [5, 6]:
		enabled = not _food_heated and current_stage >= StoryStage.DOOR_LOCKED and current_stage < StoryStage.OVEN_RETRIEVED
	oven_interactable.set_meta("prompt", _micro_prompt_for(st))
	oven_interactable.call("set_enabled", enabled)


func _microwave_interact() -> void:
	_ensure_appliances()
	if appliances == null:
		return
	var before := micro_state
	if before == 0 and _has_food_container and not _food_heated:
		_microwave_heat_food()
		return
	if before in [5, 6] and not _food_heated:
		_microwave_take_food()
		return
	if food_container_mesh != null:
		appliances.call("set_bowl", food_container_mesh)
	micro_state = int(appliances.call("interact_microwave", _has_food_container and not _food_heated))
	_play_latch_click_sfx()
	if before == 3 and micro_state == 4:
		_on_oven_timer_dial()
	elif before == 6 and not _food_heated:
		_on_oven_retrieve()
	_micro_refresh()


func _on_oven_timer_dial() -> void:
	current_stage = StoryStage.OVEN_COOKING
	set_objective("Wait for the food.")
	_start_oven_ticking()
	# After 2.5 seconds of ticking, sudden police knocking at front door!
	# process_always=false: the knock must wait while a note reader owns the pause.
	get_tree().create_timer(2.5, false).timeout.connect(_trigger_police_encounter)


func _start_oven_ticking() -> void:
	_oven_ticking = true
	_audio_ticking.volume_db = -6.0
	_play_audio_tone(800.0, 0.05, 0.3)


# =============================================================================
# SCENE 6: POLICE KNOCK (SUB-INSPECTOR FARHAN ALI)
# =============================================================================
func _trigger_police_encounter() -> void:
	if current_stage >= StoryStage.POLICE_ENCOUNTER:
		return
	current_stage = StoryStage.POLICE_ENCOUNTER
	set_objective("Someone is outside...")
	_spawn_police_officer()


## The officer walks in from the colony gate, climbs the porch steps, stops at the door and knocks (then waits, looking at it).
func _spawn_police_officer() -> void:
	# from the first knock-preparation moment only the story's own door interaction may answer (otherwise the player can open the door
	# while the officer is still walking up and skip the whole scene)
	if front_door != null:
		front_door.set("enabled", false)
	if officer_actor == null:
		officer_actor = _create_officer_mesh()
		_attach_footsteps(officer_actor)
		add_child(officer_actor)
	officer_actor.visible = true
	officer_actor.global_position = Vector3(2.04, 0.40, 6.0)
	officer_actor.rotation_degrees = Vector3(0, OFFICER_YAW_NORTH, 0)
	officer_actor.call("play", "walk", 0.1)
	var path := [Vector3(2.04, 0.40, 2.3), Vector3(2.04, 0.75, 1.4), Vector3(2.04, 0.74, -0.45)]
	var tw := create_tween()
	var prev: Vector3 = officer_actor.global_position
	for p in path:
		var dur: float = maxf(0.4, Vector2(p.x - prev.x, p.z - prev.z).length() / 1.45)
		tw.tween_property(officer_actor, "global_position", p, dur)
		prev = p
	tw.tween_callback(func() -> void:
		officer_actor.call("play", "idle", 0.3)
		_play_police_knock_sfx()
		show_subtitle("Arham", "Who could that be at this hour?", 3.0)
		set_objective("Someone is knocking. Answer the door.")
		# the story's own door interaction must be the only way to answer: the door rig's generic "open" would skip the whole police scene
		if front_door != null:
			front_door.set("enabled", false)
		if police_door_interactable and police_door_interactable.has_method("set_enabled"):
			police_door_interactable.set_meta("prompt", "Open Front Door")
			police_door_interactable.set_meta("callback", func():
				_on_open_door_for_police()
			)
			police_door_interactable.call("set_enabled", true)
	)


## Rig yaw that faces -Z (north, into the house) / +Z (south, to the gate); the rig faces +X at yaw 0.
const OFFICER_YAW_NORTH := 90.0
const OFFICER_YAW_SOUTH := -90.0


func _on_open_door_for_police() -> void:
	if police_door_interactable and police_door_interactable.has_method("set_enabled"):
		police_door_interactable.call("set_enabled", false)

	_play_latch_click_sfx()
	if front_door and front_door.has_method("open"):
		front_door.call("open")
	if officer_actor != null:
		officer_actor.call("look_at_world", func() -> Vector3: return player.global_position + Vector3(0, 1.55, 0) if player != null else Vector3.ZERO)

	_police_dialogue_sequence()


func _police_dialogue_sequence() -> void:
	await get_tree().create_timer(0.8).timeout
	_talk_cam_on(_officer_head_pos, 56.0)
	await _say("res://assets/audio/voice/police_farhan_greet.wav", "Sub-Inspector Farhan Ali", "Good evening. Sub-Inspector Farhan Ali, Colony Patrol. Sorry for the hour.", 5.0)
	await _say("res://assets/audio/voice/police_farhan_ask.wav", "Sub-Inspector Farhan Ali", "We are going house to house on Briar Lane. Have you seen or heard anything strange tonight? Anything at all?", 6.2)
	await _say("res://assets/audio/voice/aarav_police_reply.wav", "Arham", "No, officer. I only arrived tonight. I'm here to see my uncle. Nadeem.", 4.2)
	await _say("res://assets/audio/voice/police_farhan_warn.wav", "Sub-Inspector Farhan Ali", "Nadeem. Yes. Is he with you right now? ... Never mind. Keep the doors deadbolted. If something feels wrong, you call the precinct. Not your uncle. Us.", 6.8)
	await _say("res://assets/audio/voice/aarav_police_thanks.wav", "Arham", "Okay. Thank you, officer.", 2.2)
	await _say("res://assets/audio/voice/police_farhan_farewell.wav", "Sub-Inspector Farhan Ali", "Lock it, son. Right now.", 2.0, 0.2)
	_talk_cam_off()
	_officer_depart()


func _officer_depart() -> void:
	if officer_actor:
		officer_actor.call("set_speaking", false)
		officer_actor.call("look_at_world", Callable())
		var tw := create_tween()
		tw.tween_callback(func() -> void:
			officer_actor.rotation_degrees.y = OFFICER_YAW_SOUTH
			officer_actor.call("play", "walk", 0.3))
		tw.tween_property(officer_actor, "global_position", Vector3(2.04, 0.74, 1.4), 1.9).set_delay(0.5)
		tw.tween_property(officer_actor, "global_position", Vector3(2.04, 0.40, 2.3), 0.7)
		tw.tween_property(officer_actor, "global_position", Vector3(2.04, 0.40, 6.0), 2.6)
		# he keeps walking down the colony road until he is far out of sight (no gate any more), then is removed
		tw.tween_property(officer_actor, "global_position", Vector3(2.04, 0.40, 22.0), 11.0)
		tw.tween_callback(func() -> void:
			officer_actor.visible = false
			officer_actor.call("play", "idle", 0.0))

	set_objective("Lock the deadbolt.")

	if deadbolt_interactable and deadbolt_interactable.has_method("set_enabled"):
		deadbolt_interactable.set_meta("prompt", "Lock Front Door Deadbolt")
		deadbolt_interactable.set_meta("callback", func():
			_on_lock_deadbolt()
		)
		deadbolt_interactable.call("set_enabled", true)


func _on_lock_deadbolt() -> void:
	current_stage = StoryStage.DOOR_LOCKED
	_door_deadbolted = true
	if front_door != null:
		front_door.set("enabled", true)
	if deadbolt_interactable and deadbolt_interactable.has_method("set_enabled"):
		deadbolt_interactable.call("set_enabled", false)

	if front_door and front_door.has_method("close"):
		front_door.call("close")
	_play_door_shut_sfx()
	get_tree().create_timer(0.4).timeout.connect(_play_deadbolt_lock_sfx)
	get_tree().create_timer(1.6).timeout.connect(func() -> void:
		show_subtitle("Arham", "\"Is he with you right now?\" ...Why would he ask that?", 4.0))

	# The microwave finishes on its own timer; once the door is locked AND the countdown is over, the food can be taken out
	_after_lock_check_ding()
	_stairs_w_lock_t = _game_time


func _after_lock_check_ding() -> void:
	if appliances == null or _food_heated:
		return
	if bool(appliances.call("cooking_done")):
		_oven_ticking = false
		micro_state = int(appliances.get("micro_state"))
		set_objective("The food is ready.")
		_micro_refresh()
	elif not appliances.is_connected("cook_finished", _after_lock_check_ding):
		appliances.connect("cook_finished", _after_lock_check_ding, CONNECT_ONE_SHOT)


func _on_oven_retrieve() -> void:
	current_stage = StoryStage.OVEN_RETRIEVED
	_food_heated = true
	_play_latch_click_sfx()
	if oven_retrieve_interactable and oven_retrieve_interactable.has_method("set_enabled"):
		oven_retrieve_interactable.call("set_enabled", false)
	if food_container_mesh != null:
		food_container_mesh.visible = false   # the warm bowl is in your hands now

	set_objective("Go up to bed.")


# =============================================================================
# SCENE 7 & 8: UPSTAIRS STARTLE & SLEEP
# =============================================================================
func _trigger_upstairs_startle() -> void:
	if _startle_triggered or current_stage != StoryStage.OVEN_RETRIEVED:
		return
	_startle_triggered = true
	current_stage = StoryStage.UPSTAIRS_STARTLE

	# Uncle Nadeem stands silhouetted at upper hallway corner (5.5, 4.06, -9.5)
	if uncle_actor:
		uncle_actor.global_position = Vector3(5.5, 4.06, -9.5)
		uncle_actor.rotation_degrees = Vector3(0, 45.0, 0)
		uncle_actor.visible = true

	_play_door_shut_sfx()
	_play_voice_line("res://assets/audio/voice/aarav_hallway_startle_v3.wav", "Arham", "Chacha? You scared me. I thought you were asleep.", 3.2)

	get_tree().create_timer(3.6).timeout.connect(func() -> void:
		_play_voice_line("res://assets/audio/voice/uncle_hallway_reply_n2.wav", "Uncle Nadeem", "I don't sleep much. The house makes sounds when the weather turns. When it is hungry. Go to bed, Arham. Don't wander in the dark.", 6.4)

		get_tree().create_timer(6.8).timeout.connect(func() -> void:
			if uncle_actor:
				var tw := create_tween()
				_play_uncle_anim("walk", 0.3)
				uncle_actor.rotation_degrees = Vector3(0, _yaw_for_dir(UNCLE_BED_EDGE - uncle_actor.global_position), 0)
				tw.tween_property(uncle_actor, "global_position", UNCLE_BED_EDGE, 2.2)
				tw.chain().tween_callback(func() -> void:
					_play_door_shut_sfx()
					_uncle_lie_in_bed()
				)
			set_objective("Go to sleep.")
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

	# Get into bed, drift off, overhead shot of the sleeper (scripts/fx/sleep_sequence.gd); the blackout follows and the same node wakes Arham.
	_sleep_seq = (load("res://scripts/fx/sleep_sequence.gd") as GDScript).new()
	add_child(_sleep_seq)
	if player != null and _fade_rect != null:
		await _sleep_seq.call("play", player, _fade_rect, Callable(self, "_bedroom_tv_on"), func(t: String) -> void: show_subtitle("Arham", t, 3.2))
	else:
		await get_tree().create_timer(2.5).timeout
	# Build the captive house now, while the screen is dark between sleep and the blackout: on a phone this is seconds of
	# work, and doing it when the cellar door opened froze the game mid-play.
	_ensure_captive()
	_start_blackout_sequence()


var _sleep_seq: Node = null

var _blackout_hidden_lights: Array[Light3D] = []

## Switch off every house lamp (not the player's flashlight, not the faint directional moonlight) and
## leave a very dim cool glow by the bed so the flashlight on the bedside table is findable.
func _set_house_lights_for_blackout() -> void:
	var root := get_parent()
	if root == null:
		return
	for n in root.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if l is DirectionalLight3D or not l.visible:
			continue
		if player != null and player.is_ancestor_of(l):
			continue
		if l.name == "BlackoutMoonGlow":
			continue
		if cellar_world != null and cellar_world.is_ancestor_of(l):
			continue   # the cellar bulb is on its own line: he keeps it lit
		l.visible = false
		_blackout_hidden_lights.append(l)
	# Lamp / bulb fixtures keep their emissive glow unless their material is switched off too (a glowing bulb in a blackout).
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or (player != null and player.is_ancestor_of(mi)) or mi.name.begins_with("Tube") or mi.get_parent().name == "TubeLightFX":
			continue
		for si in mi.mesh.get_surface_count():
			var m := mi.get_active_material(si) as StandardMaterial3D
			if m != null and m.emission_enabled and (m.emission.r + m.emission.g + m.emission.b > 0.03 or m.emission_texture != null) and m.emission_energy_multiplier > 0.05 and not String(mi.name).to_lower().contains("tv"):
				var off := m.duplicate() as StandardMaterial3D
				off.emission_enabled = false
				off.albedo_color = off.albedo_color.darkened(0.55)
				mi.set_surface_override_material(si, off)
	_set_ambient(false, 1.5)
	if _tube_fx != null:
		_tube_fx.call("power_cut")
	if light_switch_interactable != null:
		light_switch_interactable.set_meta("prompt", "Try the Light Switch")
		light_switch_interactable.set_meta("ambient", false)
	if root.get_node_or_null("BlackoutMoonGlow") == null:
		var glow := OmniLight3D.new()
		glow.name = "BlackoutMoonGlow"
		glow.position = Vector3(4.3, 5.2, -2.2)
		glow.light_color = Color(0.45, 0.55, 0.95)
		glow.light_energy = 0.16
		glow.omni_range = 4.5
		glow.shadow_enabled = false
		root.add_child(glow)


var _rain: Node3D = null

## C.5: visible rain around the player from the blackout on (audio layers already come from audio_manager).
var _ambience_node: Node = null

func _start_rain() -> void:
	if _ambience_node == null and player != null:
		_ambience_node = (load("res://scripts/systems/horror_ambience.gd") as GDScript).new()
		add_child(_ambience_node)
		_ambience_node.call("setup", player, self)
	if _beds != null:
		_beds.call("set_rain", true)
	if _rain != null or player == null:
		return
	_rain = (load("res://scripts/fx/rain_fx.gd") as GDScript).new() as Node3D
	_rain.name = "RainFX"
	add_child(_rain)
	_rain.call("setup", player)


func _start_blackout_sequence() -> void:
	if current_stage >= StoryStage.BLACKOUT_WAKE:
		return
	current_stage = StoryStage.BLACKOUT_WAKE
	print("[STORY] Milestone 1 Complete. Blackout begins (Milestone 2 active).")
	_start_rain()

	# Plunge house into absolute blackout. C.2: only four named lights used to be zeroed, leaving ~29
	# lamps (room lights, shadow spots, chandeliers, porch lamp) burning through the "blackout".
	_set_house_lights_for_blackout()
	if uncle_actor: uncle_actor.visible = false

	# Both TVs lose power (screens only; the sets themselves keep their look)
	var hm := get_parent().get_node_or_null("HouseModel")
	if hm:
		for tvn in ["TV_03", "TV_04", "TV_03_001"]:
			var tvm := hm.find_child(tvn, true, false) as MeshInstance3D
			if tvm != null:
				_set_tv_screen(tvm, _tv_material("off"))

	# Waking in the dark: eyelids flutter open, the dialogue starts as Arham pushes up, turns and sits on the bed edge, then stands
	get_tree().create_timer(0.8).timeout.connect(func() -> void:
		if _sleep_seq != null and is_instance_valid(_sleep_seq) and player != null and _fade_rect != null:
			await _sleep_seq.call("wake_up", player, _fade_rect, func() -> void:
				_play_voice_line("res://assets/audio/voice/aarav_blackout_wake.wav", "Arham", "The power is out. Totally black. My flashlight... it was on the bedside table.", 4.8),
				Callable(self, "_bedroom_tv_static"), Callable(self, "_bedroom_tv_dead"))
			_sleep_seq.queue_free()
			_sleep_seq = null
		else:
			if _fade_rect:
				create_tween().tween_property(_fade_rect, "color:a", 0.0, 2.0)
			if player and player.has_method("set_seated"):
				player.call("set_seated", false)
			_play_voice_line("res://assets/audio/voice/aarav_blackout_wake.wav", "Arham", "The power is out. Totally black. My flashlight... it was on the bedside table.", 4.8)
		set_objective("Find the torch. Bedside table.")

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
		player.call("equip_flashlight", true)
		var spot: SpotLight3D = player.find_child("FlashlightSpot", true, false) as SpotLight3D
		if spot:
			spot.light_energy = float(player.get("flashlight_energy"))
			spot.spot_range = 16.0
			spot.visible = true

	_play_voice_line("res://assets/audio/voice/aarav_flashlight_found.wav", "Arham", "Got it. Okay. Okay.", 2.0)
	set_objective("Try the light switch.")

	if light_switch_interactable and light_switch_interactable.has_method("set_enabled"):
		light_switch_interactable.set_meta("prompt", _light_switch_prompt())
		light_switch_interactable.call("set_enabled", true)
	if window_look_interactable and window_look_interactable.has_method("set_enabled"):
		window_look_interactable.call("set_enabled", true)


## Bedroom wall switch (Light_switch_013 on the north wall by the door) and the ceiling tube above the bed.
const LIGHT_SWITCH_POS := Vector3(4.65, 5.40, -4.57)
var _tube_fx: Node3D = null

func _ensure_tube_fx() -> void:
	if _tube_fx != null or player == null:
		return
	var ceil_y := 6.4
	var ceil_n := Vector3.DOWN
	var q := PhysicsRayQueryParameters3D.create(Vector3(4.6, 4.8, -2.4), Vector3(4.6, 10.0, -2.4))
	q.collision_mask = 1
	q.hit_back_faces = true
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		ceil_y = float(hit["position"].y) - 0.01
		ceil_n = hit["normal"] as Vector3
		if ceil_n.y > 0.0:
			ceil_n = -ceil_n   # a back face: the normal must point down into the room
	_tube_fx = (load("res://scripts/fx/tube_light_fx.gd") as GDScript).new() as Node3D
	get_parent().add_child(_tube_fx)
	_tube_fx.call("setup", Vector3(4.6, ceil_y, -2.4), LIGHT_SWITCH_POS, 4.06, Vector3(0, 0, 1), ceil_n)


var _tube_broken: bool = false

## The bedroom tube light exists from the start and is a normal switchable light until the blackout; after the blackout and once the
## torch is in hand, the switch makes it fail (flicker, burst) for good.
func _setup_bedroom_tube() -> void:
	_ensure_tube_fx()
	if _tube_fx == null:
		return
	if _tube_broken:
		_tube_fx.call("set_broken")
	elif current_stage >= StoryStage.BLACKOUT_WAKE:
		_tube_fx.call("power_cut")
	else:
		_tube_fx.call("set_lit", true)
	if light_switch_interactable and not _tube_broken:
		light_switch_interactable.set_meta("prompt", _light_switch_prompt())
		# an ordinary working switch before the blackout: usable, but not an objective (the marker ignores it)
		light_switch_interactable.set_meta("ambient", current_stage < StoryStage.BLACKOUT_WAKE)
		light_switch_interactable.call("set_enabled", true)


## After the power cut the switch is something you TRY (the tube may still be "lit" in its own state from before the cut).
func _light_switch_prompt() -> String:
	if current_stage >= StoryStage.BLACKOUT_WAKE:
		return "Try the Light Switch"
	return "Switch Bedroom Light Off" if _tube_fx != null and bool(_tube_fx.get("lit")) else "Switch Bedroom Light On"


func _on_interact_light_switch() -> void:
	_ensure_tube_fx()
	if _tube_broken or _tube_fx == null:
		return
	if current_stage < StoryStage.BLACKOUT_WAKE:
		# ordinary switch: on / off with a short flicker-on
		light_switch_interactable.call("set_enabled", false)
		await _tube_fx.call("toggle")
		light_switch_interactable.set_meta("prompt", _light_switch_prompt())
		light_switch_interactable.call("set_enabled", true)
		return
	if current_stage < StoryStage.FLASHLIGHT_ACQUIRED:
		_play_switch_sfx()
		show_subtitle("Arham", "Nothing. The power is out. I need my torch first.", 3.0)
		return
	_tube_broken = true
	if light_switch_interactable and light_switch_interactable.has_method("set_enabled"):
		light_switch_interactable.call("set_enabled", false)
	_ensure_tube_fx()
	# Hand reaches for the switch (free-hand clip), camera follows the action: switch first, then up at the tube.
	if player != null and player.has_method("_play_arms_clip"):
		player.call("_play_arms_clip", "grab_L", 0.12)
		get_tree().create_timer(1.1).timeout.connect(func() -> void:
			if player != null and player.has_method("_pickup_settle_back"):
				player.call("_pickup_settle_back"))
	_talk_cam_on(func() -> Vector3: return LIGHT_SWITCH_POS, 62.0)
	if _tube_fx != null:
		get_tree().create_timer(0.9).timeout.connect(func() -> void:
			if _tube_fx != null and is_instance_valid(_tube_fx):
				_talk_cam_on(func() -> Vector3: return _tube_fx.global_position, 60.0))
		await _tube_fx.call("flip")
	else:
		_play_switch_sfx()
	_talk_cam_off()
	_play_voice_line("res://assets/audio/voice/aarav_light_switch_dead.wav", "Arham", "Dead. The whole colony must be out.", 3.5)
	if not window_looked:
		set_objective("Look outside.")


## The bedroom window (Window_frame_011) is centred at x 5.44 and faces +Z; the figure stands on the road right in front of it.
const WINDOW_FIGURE_POS := Vector3(6.5, 0.45, 11.2)   # on the pavement, clear of the hedge and the window mullion
const WINDOW_LOOK_POS := Vector3(6.2, 1.3, 11.2)

## Reference rule: near-silence just before a reveal. Ambient/music drop; voice and SFX stay.
func _silence_before_reveal(hold: float) -> void:
	var audio_mgr := get_node_or_null("/root/Audio")
	if audio_mgr != null and audio_mgr.has_method("silence_window"):
		audio_mgr.call("silence_window", hold)


func _on_interact_window_look() -> void:
	if window_looked:
		return
	window_looked = true
	_silence_before_reveal(2.4)
	# Camera: swing to the window, ease in towards the road, hold through the lightning, then give control back.
	_talk_cam_on(func() -> Vector3: return WINDOW_LOOK_POS, 48.0)
	get_tree().create_timer(5.2).timeout.connect(_talk_cam_off)
	if window_look_interactable and window_look_interactable.has_method("set_enabled"):
		window_look_interactable.call("set_enabled", false)

	# He is out there: the real Uncle model at the gate, still, lit by one cold street light, for the whole look. Lightning once.
	# When the camera comes back he is gone, and his bed upstairs is empty.
	_window_figure_on()
	get_tree().create_timer(1.6).timeout.connect(_trigger_lightning_flash)
	get_tree().create_timer(2.4).timeout.connect(func() -> void:
		_play_voice_line("res://assets/audio/voice/aarav_window_silhouette.wav", "Arham", "There is someone standing at the gate. In the rain. Not moving. Just looking at the house.", 3.5))
	get_tree().create_timer(5.4).timeout.connect(_window_figure_off)
	current_stage = StoryStage.CHECK_UNCLE_ROOM
	set_objective("Check on Chacha. His room is across the upstairs hall.")

	if uncle_room_interactable and uncle_room_interactable.has_method("set_enabled"):
		uncle_room_interactable.call("set_enabled", true)
	if cellar_key_interactable and cellar_key_interactable.has_method("set_enabled"):
		cellar_key_interactable.call("set_enabled", true)


var _window_lamp: OmniLight3D = null

func _window_figure_on() -> void:
	if uncle_actor == null:
		return
	var pos := WINDOW_FIGURE_POS
	pos.y = _floor_y_at(pos.x, pos.z, 1.0, pos.y)
	_uncle_is_seated = false
	_uncle_pose_cur = {}
	_uncle_pose_hold = false
	_reset_uncle_skeletal_pose()
	_play_uncle_anim("guest_idle", 0.0)
	if _uncle_anim:
		_uncle_anim.pause()
	_uncle_snap_ground = false
	# facing the house (north, -Z): rig faces +X at yaw 0
	uncle_actor.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), pos)
	uncle_actor.visible = true
	if _window_lamp == null:
		_window_lamp = OmniLight3D.new()
		_window_lamp.name = "GateStreetLight"
		_window_lamp.light_color = Color(0.62, 0.72, 0.9)
		_window_lamp.light_energy = 1.4
		_window_lamp.omni_range = 5.0
		get_parent().add_child(_window_lamp)
	_window_lamp.global_position = pos + Vector3(0.8, 3.2, 0.6)
	_window_lamp.visible = true


func _window_figure_off() -> void:
	if uncle_actor != null:
		uncle_actor.visible = false
		if _uncle_anim:
			_uncle_anim.play()
	if _window_lamp != null:
		_window_lamp.visible = false


func _on_check_uncle_room() -> void:
	if uncle_room_checked:
		return
	uncle_room_checked = true
	if uncle_room_interactable and uncle_room_interactable.has_method("set_enabled"):
		uncle_room_interactable.call("set_enabled", false)

	_play_voice_line("res://assets/audio/voice/aarav_uncle_room_empty.wav", "Arham", "Chacha? The bed is empty... and cold. Like nobody has slept here in years.", 3.5)
	get_tree().create_timer(4.2).timeout.connect(func() -> void: show_subtitle("Arham", "His slippers are by the bed. There is dust on them.", 3.4))

	# After 2.5 seconds, environmental crash downstairs!
	get_tree().create_timer(2.5, false).timeout.connect(_trigger_downstairs_crash)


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

	_play_voice_line("res://assets/audio/voice/aarav_crash_react.wav", "Arham", "Something just broke downstairs. Something heavy.", 2.2)
	set_objective("Downstairs. The front door.")

	if chained_door_interactable and chained_door_interactable.has_method("set_enabled"):
		chained_door_interactable.call("set_enabled", true)


func _on_interact_chained_door() -> void:
	current_stage = StoryStage.FRONT_DOOR_CHAINED
	_play_firm_knock_sfx()
	_play_deadbolt_lock_sfx()

	if chained_door_interactable and chained_door_interactable.has_method("set_enabled"):
		chained_door_interactable.call("set_enabled", false)

	_play_voice_line("res://assets/audio/voice/aarav_front_door_chained.wav", "Arham", "Chained. From the outside. Chacha locked me in...", 3.8)
	set_objective("Another way out. The kitchen window.")

	if kitchen_window_interactable and kitchen_window_interactable.has_method("set_enabled"):
		kitchen_window_interactable.call("set_enabled", true)


func _on_interact_kitchen_window() -> void:
	current_stage = StoryStage.KITCHEN_WINDOW_ESCAPE
	_play_latch_click_sfx()
	_play_door_shut_sfx()

	if kitchen_window_interactable and kitchen_window_interactable.has_method("set_enabled"):
		kitchen_window_interactable.call("set_enabled", false)

	_play_voice_line("res://assets/audio/voice/aarav_kitchen_window.wav", "Arham", "The latch is loose. I can fit through. Quietly. Don't make a sound.", 3.8)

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
	if current_stage >= StoryStage.STEALTH_SURVIVAL:
		return
	current_stage = StoryStage.STEALTH_SURVIVAL
	print("[STORY] Milestone 2 Complete. Stealth Survival Active (Milestones 3 & 4).")
	set_objective("Follow the trail into the garden.")
	get_tree().create_timer(1.0).timeout.connect(_place_story_gore)
	# No chase out here (the captive house is where he hunts). He is only SEEN: standing at the far end of the garden, gone when
	# you look back. Then the cellar.
	_presence_watch(Vector3(7.6, 0.4, -27.0), Vector3(5.0, 0.4, -17.0))
	if wardrobe_interactable and wardrobe_interactable.has_method("set_enabled"):
		wardrobe_interactable.call("set_enabled", true)
	if cellar_door_interactable and cellar_door_interactable.has_method("set_enabled"):
		cellar_door_interactable.call("set_enabled", true)


## "Seen once, gone on look-back": Uncle stands motionless at `spot`, facing `face_to`. Once the player has had him in view for
## a moment and turns away, he is simply not there any more. Uses the real Uncle model, no stand-in.
var _presence_spot := Vector3.INF
var _presence_seen_t := 0.0
var _presence_active := false
var _presence_light: OmniLight3D = null

func _presence_watch(spot: Vector3, face_to: Vector3) -> void:
	if uncle_actor == null:
		return
	_uncle_is_seated = false
	_uncle_pose_cur = {}
	_uncle_pose_hold = false
	_reset_uncle_skeletal_pose()
	_play_uncle_anim("guest_idle", 0.0)
	if _uncle_anim:
		_uncle_anim.pause()   # not even breathing
	_uncle_snap_ground = false
	uncle_actor.global_transform = Transform3D(Basis(Vector3.UP, atan2(-(face_to.z - spot.z), face_to.x - spot.x)), spot)
	uncle_actor.visible = true
	# backlit: one cold light just behind him (a neighbour's yard light over the fence), so he reads as a dark shape
	if _presence_light == null:
		_presence_light = OmniLight3D.new()
		_presence_light.name = "PresenceBacklight"
		_presence_light.light_color = Color(0.6, 0.7, 0.95)
		_presence_light.light_energy = 2.2
		_presence_light.omni_range = 4.5
		get_parent().add_child(_presence_light)
	var away := Vector3(spot.x - face_to.x, 0.0, spot.z - face_to.z).normalized()
	_presence_light.global_position = spot + away * 1.6 + Vector3(0, 2.4, 0)
	_presence_light.visible = true
	_presence_spot = spot
	_presence_seen_t = 0.0
	_presence_active = true


func _presence_tick(delta: float) -> void:
	if not _presence_active or player == null or uncle_actor == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var to := (_presence_spot + Vector3(0, 1.3, 0)) - cam.global_position
	var looking := (-cam.global_transform.basis.z).dot(to.normalized()) > 0.93 and to.length() < 30.0
	if looking:
		_presence_seen_t += delta
	elif _presence_seen_t > 0.6:
		_presence_active = false
		uncle_actor.visible = false
		get_tree().create_timer(0.9).timeout.connect(func() -> void: show_subtitle("Arham", "...He was right there.", 2.6))
		if _presence_light != null:
			_presence_light.visible = false
		if _uncle_anim:
			_uncle_anim.play()


func _floor_y_at(x: float, z: float, from_y: float, fallback: float) -> float:
	if player == null:
		return fallback
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y + 0.6, z), Vector3(x, from_y - 3.0, z), 1)
	var h := space.intersect_ray(q)
	return float(h["position"].y) if not h.is_empty() else fallback


## C.5 gore set-dressing revealed when the stealth chapter starts: the house shows what happened to the missing
## residents. Floor smears are placed by raycast; the cellar walls are known planes so prints go there.
func _place_story_gore() -> void:
	if _gore_placed:
		return
	_gore_placed = true
	var root: Node = get_parent()
	# Few, meaningful stains (2026-11-11). GoreFX places each one on the real surface by raycast; the positions below
	# are hints. Nothing on the lawn (the grass mesh sits below the ground collider) and nothing on the stone steps.
	# upstairs: dragged from Chacha's room to the top of the stairs
	GoreFX.drag_trail(root, Vector3(6.4, 4.0, -11.2), Vector3(5.2, 4.0, -7.6))
	# kitchen: out through the back door
	GoreFX.drag_trail(root, Vector3(7.2, 0.7, -12.0), Vector3(5.8, 0.7, -13.4))
	# cellar: the landing in front of the door, under the chair, the wall behind the bench, a hand on the door frame
	GoreFX.floor_splat(root, Vector3(5.0, -2.3, -23.55), 0.42, 5, true)
	GoreFX.floor_splat(root, Vector3(6.5, -2.3, -24.4), 0.7, 9)
	GoreFX.floor_splat(root, Vector3(4.4, -2.3, -25.0), 0.4, 14)
	GoreFX.drag_trail(root, Vector3(5.0, -2.3, -23.6), Vector3(5.1, -2.3, -24.3), 0.0, 0.35)
	GoreFX.wall_splat(root, Vector3(5.6, -1.25, -25.95), Vector3(0, 0, 1), 0.55, 22)
	GoreFX.wall_streak(root, Vector3(5.6, -1.2, -25.95), Vector3(0, 0, 1), 0.1, 1.2, 22)
	GoreFX.handprint(root, Vector3(4.3, -1.25, -23.32), Vector3(0, 0, -1))
	get_tree().create_timer(2.5).timeout.connect(func() -> void:
		_play_voice_line("res://assets/audio/voice/aarav_blood_trail.wav", "Arham", "That is blood. Someone was dragged through here. Toward the garden.", 5.0))


var _active_hide: Node3D = null
var _active_hide_ia: StaticBody3D = null

func _on_toggle_wardrobe_hide() -> void:
	toggle_hide_spot(closet_hide_spot, wardrobe_interactable)


## Enter / leave any StoryHideSpot (upstairs closet, or the captive-house closets). The body stays where it is,
## frozen at a low eye height; player.hidden_in_spot blinds the Guest's sight test.
func toggle_hide_spot(spot: Node3D, ia: StaticBody3D) -> void:
	if spot == null or player == null:
		return
	var now_ms := Time.get_ticks_msec()
	if now_ms - _hide_toggle_ms < 450:
		return
	_hide_toggle_ms = now_ms
	_active_hide = spot
	_active_hide_ia = ia
	spot.call("toggle", player)
	is_hiding = bool(spot.call("is_player_inside"))
	_play_door_shut_sfx()
	if is_hiding:
		show_subtitle("Arham", "Holding breath inside the closet...", 2.5)
		if ia:
			ia.set_meta("prompt", "Exit Closet")
	else:
		show_subtitle("Arham", "Stepping out...", 2.0)
		if ia:
			ia.set_meta("prompt", "Hide in Closet")


var _catch_active: bool = false
## Where the player / Guest reappear after a catch (the captive chapter moves them to the abandoned house).
var respawn_point: Vector3 = Vector3(5.30, 3.99, -4.30)
var respawn_guest_point: Vector3 = Vector3(-2.00, 0.40, -8.00)
const GUEST_SPAWN := Vector3(-2.00, 0.40, -8.00)   # garage, far from the stair base / checkpoint route (the old spawn sat against the stair base)

## Called by the Guest AI when its own catch resolves (Game.on_player_caught does not exist).
func on_guest_caught() -> void:
	if current_stage < StoryStage.STEALTH_SURVIVAL or is_hiding:
		return
	_trigger_uncle_catch_jumpscare()


func _trigger_uncle_catch_jumpscare() -> void:
	# C.3: this fired every frame while the Guest stayed within 1.8 m (39 triggers in one catch).
	if _catch_active or game_ended:
		return
	_catch_active = true
	times_spotted += 1
	# Build -> silence -> burst -> cut (the reference's one rule for a real jump scare):
	# a beat of dead silence, the camera snaps to him as he lunges to arm's length with his face lit from below, the
	# burst (sting, red flash, jolt) lands on the face, a short hold, then a hard cut to black with his whisper.
	_silence_before_reveal(1.2)
	var cam := player.get_node_or_null("Head/Camera3D") as Camera3D if player != null else null
	var g := guest_stalker as Node3D
	var face_light: OmniLight3D = null
	if cam != null and g != null and is_instance_valid(g):
		g.set_physics_process(false)
		var fwd := -cam.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
		var to_pl := cam.global_position - g.global_position
		to_pl.y = 0.0
		if to_pl.length() > 0.1 and fwd.dot(-to_pl.normalized()) < 0.2:
			fwd = -to_pl.normalized()   # he is behind or beside: the camera turns to him, he lunges from there
		var lunge_to := Vector3(cam.global_position.x, g.global_position.y, cam.global_position.z) + fwd * 0.62
		var face_dir := cam.global_position - lunge_to
		face_dir.y = 0.0
		var lt := create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		lt.tween_property(g, "global_position", lunge_to, 0.2)
		g.rotation.y = atan2(-face_dir.x, -face_dir.z)   # the hunter body faces -Z (guest_ai convention)
		face_light = OmniLight3D.new()
		face_light.light_color = Color(1.0, 0.82, 0.62)
		face_light.light_energy = 1.6
		face_light.omni_range = 1.6
		add_child(face_light)
		face_light.global_position = lunge_to + Vector3(0, 0.95, 0) + face_dir.normalized() * 0.35
		# his hands come for your face (two-bone IK, into the frame)
		var hb: Node = (load("res://scripts/ai/hunter_body.gd") as GDScript).call("ensure", g)
		if hb != null:
			hb.call("reach", cam, 0.2)
	if player != null and player.has_method("cine_follow") and g != null:
		player.call("cine_follow", func() -> Vector3:
			return g.global_position + Vector3(0, 1.58, 0) if is_instance_valid(g) else Vector3.ZERO, 50.0, 22.0)
	await get_tree().create_timer(0.16).timeout
	JumpScareFX.sting(self, 1.0)
	JumpScareFX.flash(self, Color(0.55, 0.02, 0.02), 0.05)
	JumpScareFX.shake(player, 0.09, 0.45)
	GoreFX.screen_splatter(self, 1.6)
	await get_tree().create_timer(0.55).timeout
	if _fade_rect:
		_fade_rect.color = Color(0, 0, 0, 1.0)   # hard cut
	if face_light != null:
		face_light.queue_free()
	_play_voice_line("res://assets/audio/voice/uncle_catch_whisper.wav", "Uncle Nadeem", "There you are, beta. Where would you go? This is your family's house. Stay.", 3.2)
	if g != null and is_instance_valid(g):
		g.set_physics_process(true)
		var hb2 := g.get_node_or_null("HunterBody")
		if hb2 != null:
			hb2.call("release")
	if player != null and player.has_method("cine_release"):
		player.call("cine_release")
	if current_stage == StoryStage.CAPTIVE_ESCAPE:
		_captive_catches += 1
		if _captive_catches >= captive_nights():
			_catch_active = false
			_trigger_bad_ending()
			return
		if captive != null and is_instance_valid(captive):
			captive.call("on_caught")
	var nights_left := captive_nights() - _captive_catches
	var card_title := "CAUGHT" if current_stage != StoryStage.CAPTIVE_ESCAPE else I18N.tf("NIGHT %d OF %d", [_captive_catches + 1, captive_nights()])
	var card_body := "He carried you back to the room. He was not angry. That was the worst part." if nights_left > 1 else "Once more and he will not let you go."
	if current_stage == StoryStage.CAPTIVE_ESCAPE and captive != null and is_instance_valid(captive):
		var hint := String(captive.call("night_hint"))
		if hint != "":
			card_body = I18N.t(card_body) + "

" + I18N.t(hint)
	await _show_result_card(card_title, card_body, 4.6)
	if player:
		if player.has_method("set_seated"):
			player.call("set_seated", false)
		is_hiding = false
		player.global_position = respawn_point
		player.velocity = Vector3.ZERO
	if guest_stalker:
		guest_stalker.global_position = respawn_guest_point
		if guest_stalker.get("state") != null:
			guest_stalker.set("state", 0)
		if guest_stalker.get("_state_timer") != null:
			guest_stalker.set("_state_timer", 10.0)   # a head start after waking
	_catch_active = false
	if _fade_rect:
		var tw2 := create_tween()
		tw2.tween_property(_fade_rect, "color:a", 0.0, 2.0)
	show_subtitle("Arham", "Again. Quieter this time.", 3.0)


## Chilla's-Art style result card: white serif title and one line on black, then gone.
func _show_result_card(title: String, line: String, hold: float) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	var t := Label.new()
	t.text = I18N.t(title)
	I18N.style_text(t, I18N.ui_lang(), 46)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 46)
	t.add_theme_color_override("font_color", Color(0.86, 0.84, 0.8))
	box.add_child(t)
	var l := Label.new()
	l.text = I18N.t(line)
	I18N.style_text(l, I18N.ui_lang(), 20)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(620, 0)
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color(0.6, 0.58, 0.55))
	box.add_child(l)
	box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(box, "modulate:a", 1.0, 0.8)
	tw.tween_interval(hold)
	tw.tween_property(box, "modulate:a", 0.0, 0.6)
	await tw.finished
	layer.queue_free()


# =============================================================================
# MILESTONE 4: EXPLORATION AND ESCAPE
# =============================================================================
func _on_pickup_cellar_key() -> void:
	# jump scare: a few seconds after taking the key from his desk, he is standing right behind you
	get_tree().create_timer(2.4).timeout.connect(func() -> void: _silence_before_reveal(3.0))
	get_tree().create_timer(5.5).timeout.connect(func() -> void:
		if player != null and current_stage < StoryStage.STEALTH_SURVIVAL and not is_hiding:
			JumpScareFX.full(self, player))
	has_cellar_key = true
	_play_latch_click_sfx()

	if cellar_key_world_mesh:
		cellar_key_world_mesh.visible = false
	if cellar_key_interactable and cellar_key_interactable.has_method("set_enabled"):
		cellar_key_interactable.call("set_enabled", false)

	_play_voice_line("res://assets/audio/voice/aarav_cellar_key_v3.wav", "Arham", "A brass key. The tag says Cellar.", 3.8)
	set_objective("The cellar. In the garden, behind the house.")


func _on_interact_cellar_door() -> void:
	if not has_cellar_key:
		_play_deadbolt_lock_sfx()
		show_subtitle("Arham", "Padlocked. A small brass lock... newer than the door.", 3.0)
		return
	if current_stage >= StoryStage.CELLAR_EXPLORATION:
		return
	current_stage = StoryStage.CELLAR_EXPLORATION
	if cellar_door_interactable and cellar_door_interactable.has_method("set_enabled"):
		cellar_door_interactable.call("set_enabled", false)
	_play_latch_click_sfx()
	get_tree().create_timer(0.35).timeout.connect(_play_deadbolt_lock_sfx)
	if cellar_world != null:
		cellar_world.call("open_door")
	set_objective("")
	_play_voice_line("res://assets/audio/voice/aarav_cellar_open.wav", "Arham", "The key turns. The air down here is cold... and it smells of iron.", 3.8)
	# normally already built during the sleep fade (_ensure_captive); this is the fallback for a game continued past it
	_ensure_captive()
	_enable_cellar_belongings()


var cellar_belongings_interactable: StaticBody3D = null
var _cellar_trap_started := false

## The cardboard box on the workbench: what is left of the missing residents. Reading it is the last thing he lets you do.
func _enable_cellar_belongings() -> void:
	if cellar_belongings_interactable == null:
		cellar_belongings_interactable = _create_interactable("CellarBelongingsInteractable", Vector3(5.25, -1.3, -25.6), Vector3(0.9, 0.6, 0.8), "Look in the Box", func() -> void: _cellar_trap())
	cellar_belongings_interactable.call("set_enabled", true)
	set_objective("Look around the cellar. The box on the workbench.")


var _belongings_out := 0

func _ensure_captive() -> void:
	if captive != null and is_instance_valid(captive):
		return
	var cc := (load("res://scripts/systems/captive_chapter.gd") as GDScript).new() as Node
	if cc.call("available"):
		captive = cc
		add_child(cc)
		cc.call("setup", self)
		cc.call("prepare")
	else:
		cc.free()


func _take_out_belonging() -> void:
	if cellar_world != null and is_instance_valid(cellar_world) and cellar_world.has_method("take_out_next_belonging"):
		cellar_world.call("take_out_next_belonging")
		# dry paper / card handled in the box; the first one is the stiff cardboard flap (lower, heavier)
		Audio.call("play_sfx_by_id", "fabric_paper", -12.0 if _belongings_out == 0 else -16.0, 0.72 if _belongings_out == 0 else randf_range(0.95, 1.12))
		_belongings_out += 1


func _cellar_trap() -> void:
	if _cellar_trap_started:
		return
	_cellar_trap_started = true
	cellar_belongings_interactable.call("set_enabled", false)
	set_objective("")
	if player != null and player.has_method("set_seated"):
		player.call("set_seated", true, 1.55)   # crouched over the box: no walking away mid-read
	# the flap comes off, and each thing he names is lifted out and laid on the bench where he can see it
	var bench_look := Vector3(4.95, -1.45, -25.68)
	if cellar_world != null and cellar_world.has_method("belongings_focus"):
		bench_look = cellar_world.call("belongings_focus")
	if player != null and player.has_method("cine_follow"):
		player.call("cine_follow", func() -> Vector3: return bench_look, 48.0, 2.4)
	_take_out_belonging()
	await get_tree().create_timer(0.7).timeout
	_take_out_belonging()
	await _say("res://assets/audio/voice/aarav_box_1_v3.wav", "Arham", "Shoes. A school ID card. A boy... fourteen.", 3.6, 0.6)
	_take_out_belonging()
	await _say("res://assets/audio/voice/aarav_box_2_n2.wav", "Arham", "A woman's bangle. A bus pass. Gulshan Enclave. All of them.", 3.8, 0.6)
	_take_out_belonging()
	await _say("res://assets/audio/voice/aarav_box_3.wav", "Arham", "And under them... a photo of me. From Mum's album.", 3.8, 0.2)
	if player != null and player.has_method("cine_release"):
		player.call("cine_release")
	# engineered silence, then one creak on the stairs behind
	_silence_before_reveal(3.2)
	await get_tree().create_timer(2.4).timeout
	if cellar_world != null:
		cellar_world.call("bulb_flicker")
	_play_foyer_footsteps()
	await get_tree().create_timer(0.8).timeout
	if captive == null or not is_instance_valid(captive):
		var cc := (load("res://scripts/systems/captive_chapter.gd") as GDScript).new() as Node
		if cc.call("available"):
			captive = cc
			add_child(cc)
			cc.call("setup", self)
		else:
			cc.free()
	if captive != null:
		captive.call("cellar_trap")
	else:
		# no captive house on this build: the old ending route (colony gate) still works
		if player != null and player.has_method("set_seated"):
			player.call("set_seated", false)
		set_objective("The colony gate is chained. Find something to cut it.")
		if bolt_cutters_interactable != null:
			bolt_cutters_interactable.call("set_enabled", true)   # the cutters on the bench: this fallback must stay finishable


func _on_pickup_shotgun() -> void:
	if has_shotgun or player == null:
		return
	has_shotgun = true
	_play_latch_click_sfx()
	if shotgun_world_mesh:
		shotgun_world_mesh.visible = false
	shotgun_interactable.call("set_enabled", false)
	gun_system = (load("res://scripts/player/gun_system.gd") as GDScript).new()
	gun_system.name = "GunSystem"
	player.add_child(gun_system)
	gun_system.call("setup", player)
	_play_voice_line("res://assets/audio/voice/aarav_shotgun_found.wav", "Arham", "His shotgun. Two shells. That is all he left down here. It will not kill him... but it might stop him.", 6.0)
	set_objective("Shotgun: [2] raise / lower, Left Click fires. Two shells. He will get back up.")


func _on_pickup_bolt_cutters() -> void:
	current_stage = StoryStage.BOLT_CUTTERS_FOUND
	has_bolt_cutters = true
	_play_latch_click_sfx()

	if bolt_cutters_world_mesh:
		bolt_cutters_world_mesh.visible = false
	if bolt_cutters_interactable and bolt_cutters_interactable.has_method("set_enabled"):
		bolt_cutters_interactable.call("set_enabled", false)

	_play_voice_line("res://assets/audio/voice/aarav_cutters_found.wav", "Arham", "Bolt cutters. Heavy. The gate chain... I can break it.", 3.8)
	# C.5 captive chapter: instead of walking to the colony gate, a new door appears in the cellar wall.
	var cc := (load("res://scripts/systems/captive_chapter.gd") as GDScript).new() as Node
	if cc.call("available"):
		captive = cc
		add_child(cc)
		cc.call("setup", self)
		cc.call("begin_door_appears")
		return
	cc.free()
	set_objective("The colony gate is chained. Run to it and cut the chain.")

	if gate_escape_interactable and gate_escape_interactable.has_method("set_enabled"):
		gate_escape_interactable.call("set_enabled", true)


func _on_interact_gate_escape() -> void:
	if not has_bolt_cutters:
		_play_deadbolt_lock_sfx()
		show_subtitle("Arham", "The colony gate is chained shut. I need heavy bolt cutters to break through.", 3.0)
		return

	current_stage = StoryStage.ESCAPE_GATE_UNLOCKED
	if gate_escape_interactable and gate_escape_interactable.has_method("set_enabled"):
		gate_escape_interactable.call("set_enabled", false)

	if gate_chain_mesh:
		gate_chain_mesh.visible = false
	# Snapping chains SFX
	_play_firm_knock_sfx()
	_play_deadbolt_lock_sfx()
	_play_voice_line("res://assets/audio/voice/aarav_escape_success.wav", "Arham", "It's open. Run. Don't look back. Just run.", 3.0)

	# C.4: the chain falls, the leaf swings open and the gap in the perimeter wall is free: the player must walk out.
	if gate_block != null and is_instance_valid(gate_block):
		gate_block.queue_free()
		gate_block = null
	var gate_prop := get_node_or_null("ColonyGateProp")
	if gate_prop:
		var leaf := gate_prop.get_node_or_null("GateLeaf") as Node3D
		if leaf:
			create_tween().tween_property(leaf, "rotation_degrees:y", 100.0, 1.4)
	set_objective("Run.")


var _end_sub: Label = null
var _end_desc: Label = null
var _captive_catches := 0

## Granny-style strikes in the captive house: each catch costs a night. Normal 5, Hard 4, Nightmare 3, Practice/Easy 6.
func captive_nights() -> int:
	var g := get_node_or_null("/root/Game")
	var d := String(g.get("selected_difficulty")) if g != null else "normal"
	return {"practice": 6, "easy": 6, "normal": 5, "hard": 4, "nightmare": 3}.get(d, 5)
const ENDING_A_LINES := [
	"You ran until the road had streetlights again.",
	"At dawn the police went into 12 Briar Lane. The cellar was open. The box was empty. Chacha was not there.",
	"You called your mother from the station. She was quiet for a long time.",
	"Then she asked who was calling.",
	"At home, in her album, there is an empty square where a photo used to be.",
	"On her table, every night, she sets one plate.",
]
const ENDING_B_LINES := [
	"He was not angry. He washed your face. He set a second plate.",
	"In the morning the colony was quiet.",
	"Nobody asked questions. Nobody ever does on Briar Lane.",
]
## The fourth way out (the captive house): your phone, Sub-Inspector Farhan, the police at the gate.
const ENDING_POLICE_LINES := [
	"The sirens came up the forest road at 4:40 in the morning.",
	"Sub-Inspector Farhan found you at the gate, your dead phone still in your hand.",
	"They searched the house until noon. Upstairs, they found the Polaroids. Four pins. Three faces.",
	"Chacha was never found.",
	"Your phone still buzzes sometimes, at 3:07. From a number that does not exist.",
]
var _ending_lines: Array = ENDING_A_LINES


## Caught three times in the other house: he keeps you.
func _trigger_bad_ending() -> void:
	_ending_lines = ENDING_B_LINES
	if _end_sub != null:
		_end_sub.text = I18N.t("ENDING B — FAMILY STAYS")
	if _end_desc != null:
		_end_desc.text = I18N.t("You stayed.")
	_trigger_game_completion_ending()


## Text on black, one line at a time (the reference's epilogue). Crisp UI font over nothing.
func _play_epilogue(lines: Array) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 110
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var fade_in := create_tween()
	fade_in.tween_property(bg, "color:a", 1.0, 1.4)
	await fade_in.finished
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(760, 0)
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.84, 0.83, 0.8))
	I18N.style_text(l, I18N.ui_lang(), 22)
	center.add_child(l)
	var audio_mgr := get_node_or_null("/root/Audio")
	if audio_mgr != null and audio_mgr.has_method("silence_window"):
		audio_mgr.call("silence_window", 3.0)
	await get_tree().create_timer(1.2).timeout
	for line in lines:
		l.text = I18N.t(String(line))
		l.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(l, "modulate:a", 1.0, 0.9)
		tw.tween_interval(clampf(String(line).length() * 0.055, 2.4, 5.2))
		tw.tween_property(l, "modulate:a", 0.0, 0.7)
		await tw.finished
		await get_tree().create_timer(0.5).timeout
	await get_tree().create_timer(0.8).timeout
	layer.queue_free()


func _trigger_game_completion_ending() -> void:
	if game_ended:
		return   # one ending only (the car, the door, the gate and the police can never stack)
	current_stage = StoryStage.GAME_COMPLETED
	game_ended = true
	print("[STORY] ALPHA COMPLETE: Player successfully escaped 12 Briar Lane!")

	# C.3 post-ending behaviour: stop the Guest, freeze the player, release the mouse so the button works.
	if guest_stalker != null and is_instance_valid(guest_stalker):
		guest_stalker.set_physics_process(false)
		guest_stalker.set_process(false)
	if player != null and player.has_method("set_seated"):
		player.call("set_seated", true, 1.6)
	Game.begin_story_ending()
	# Gameplay meters belong to separate canvas layers. Hide their owners,
	# keeping this director's terminal panel and the world background intact.
	if player != null:
		for layer: CanvasLayer in player.find_children("*","CanvasLayer",true,false):
			layer.hide()
	if _obj_container != null: _obj_container.hide()
	if _subtitle_container != null: _subtitle_container.hide()
	set_objective("")
	await _play_epilogue(_ending_lines)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _end_screen:
		_end_screen.visible = true
		var actions := _end_screen.find_children("*","Button",true,false)
		if not actions.is_empty(): (actions[0] as Button).grab_focus()
		var tw := create_tween()
		tw.tween_property(_end_screen, "modulate:a", 1.0, 1.5)


# =============================================================================
# PROCESS LOOP & TAB INPUT
# =============================================================================
var _beds: Node = null

func _process(delta: float) -> void:
	_presence_tick(delta)
	_tick_hall_figure(delta)
	_tick_stairs_watcher(delta)
	if _beds != null and _beds.get("player") == null and player != null:
		_beds.call("setup", player)
	_tick_story_checkpoint(delta)
	if _uncle_acting != null and uncle_actor != null:
		_uncle_acting.set("enabled", not _uncle_is_seated and not _uncle_pose_hold and uncle_actor.visible)
	_update_carried_remote()
	_game_time += delta
	if not _voice_queue.is_empty() and _audio_dialogue != null and not _audio_dialogue.playing:
		var nxt: Array = _voice_queue.pop_front()
		_start_voice_line(nxt[0], nxt[1], nxt[2], nxt[3])

	if _subtitle_timer > 0.0 and not get_tree().paused:
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0 and _subtitle_container:
			if _sub_tween and _sub_tween.is_valid():
				_sub_tween.kill()
			_sub_tween = create_tween()
			_sub_tween.tween_property(_subtitle_container, "modulate:a", 0.0, 0.35)

	if _obj_timer > 0.0:
		_obj_timer -= delta
		if _obj_timer <= 0.0:
			_dim_objective()   # stays readable at all times (no Tab needed); a new objective / Tab brings it back to full strength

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

	# Uncle bedroom proximity check
	if current_stage == StoryStage.CHECK_UNCLE_ROOM and not uncle_room_checked:
		if pos.z < -10.0 and pos.x > 5.0 and pos.y > 3.5:
			_on_check_uncle_room()

	# C.4: the ending fires when the player physically walks out through the open gate
	if current_stage == StoryStage.ESCAPE_GATE_UNLOCKED and not _gate_exit_done and pos.z > 8.2 and absf(pos.x - 2.04) < 2.2:
		_gate_exit_done = true
		_trigger_game_completion_ending()

	# Guest AI proximity check during stealth horror
	if (current_stage == StoryStage.STEALTH_SURVIVAL or current_stage == StoryStage.CELLAR_EXPLORATION or current_stage == StoryStage.CAPTIVE_ESCAPE) and not is_hiding and guest_stalker != null:
		var dist: float = pos.distance_to(guest_stalker.global_position)
		if dist < 1.8 and not _catch_active:
			# Route through the Guest AI so the grab clip, recovery timer and catch counters run; the AI hands
			# back to on_guest_caught() for the flash/whisper/respawn.
			if guest_stalker.has_method("_catch_player"):
				guest_stalker.call("_catch_player")
			else:
				_trigger_uncle_catch_jumpscare()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_TAB:
			_toggle_objective_display()
	# C.1: the seated camera sits INSIDE the chair interact volume, so the world interact ray can never
	# hit it and the player was locked in the chair. Standing up is therefore handled directly.
	# C.4: while hidden the controller is frozen (no interact poll), so E leaves the closet directly.
	if is_hiding and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if _active_hide != null:
			toggle_hide_spot(_active_hide, _active_hide_ia)
		else:
			_on_toggle_wardrobe_hide()
		return
	if _player_seated and current_stage == StoryStage.DINNER_FINISHED and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_stand_up_from_table()


func _toggle_objective_display() -> void:
	if _obj_container == null or _obj_label == null or _obj_label.text == "":
		return
	# TAB: recall the current objective for 6 s (it auto-fades like any other update);
	# pressing TAB again while it is showing dismisses it. Never pins the HUD.
	_show_objective(6.0)


# =============================================================================
# SPAWN & VISUAL SETUP
# =============================================================================
func _spawn_uncle_nadeem() -> void:
	if uncle_actor == null and get_parent():
		uncle_actor = get_parent().get_node_or_null("UncleNadeemActor")
	if uncle_actor == null:
		uncle_actor = get_parent().get_node_or_null("UncleNadeemActor")

	if uncle_actor == null:
		var idle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
		if idle_scene:
			uncle_actor = idle_scene.instantiate()
			uncle_actor.name = "UncleNadeemActor"
			add_child(uncle_actor)
			_attach_footsteps(uncle_actor)

	if uncle_actor:
		preload("res://scripts/characters/character_appearance.gd").apply(uncle_actor, "res://assets/characters/Uncle_Nadeem_baked.png")
		_uncle_anim = uncle_actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
		# Skeleton is needed before animations are sanitised (hips rest height).
		for c0 in uncle_actor.find_children("*", "Skeleton3D", true, false):
			_uncle_skeleton = c0 as Skeleton3D
			break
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

		# Upright symmetric "stand" clip (from the police rig's rest pose) replaces the guest idle for standing: that clip leans hard to one side
		if _uncle_anim and not _uncle_anim.has_animation("stand"):
			var stand_a: Animation = (load("res://scripts/characters/officer_actor.gd") as GDScript).call("stand_clip", "Armature/Skeleton3D", true)
			var stand_lib := _uncle_anim.get_animation_library("")
			if stand_lib != null and stand_a != null:
				stand_lib.add_animation("stand", stand_a)

		# Setup animation loops
		if _uncle_anim:
			if _uncle_anim.has_animation("guest_idle"):
				var idl = _uncle_anim.get_animation("guest_idle")
				_sanitize_animation_in_place(idl)
				idl.loop_mode = Animation.LOOP_LINEAR
			if _uncle_anim.has_animation("walk"):
				var wlk = _uncle_anim.get_animation("walk")
				_sanitize_animation_in_place(wlk)
				wlk.loop_mode = Animation.LOOP_LINEAR

		# Cache Skeleton and bone indices for procedural seating and acting
		# The supplied PSX library has been baked to this exact rig. Only the
		# standing/walking clips change; the authored dinner pose is preserved.
		if _uncle_anim != null:
			var upright_lib := _uncle_anim.get_animation_library("")
			for pair in [["stand", "idle"], ["walk", "walk"]]:
				if upright_lib.has_animation(pair[0]):
					upright_lib.remove_animation(pair[0])
				upright_lib.add_animation(pair[0], load("res://assets/animations/retargeted/uncle_%s.tres" % pair[1]) as Animation)
		for c in uncle_actor.find_children("*", "Skeleton3D", true, false):
			_uncle_skeleton = c as Skeleton3D
			break

		if _uncle_skeleton:
			_bone_hips = _uncle_skeleton.find_bone("mixamorig_Hips")
			_bone_l_upleg = _uncle_skeleton.find_bone("mixamorig_LeftUpLeg")
			_bone_r_upleg = _uncle_skeleton.find_bone("mixamorig_RightUpLeg")
			_bone_l_leg = _uncle_skeleton.find_bone("mixamorig_LeftLeg")
			_bone_r_leg = _uncle_skeleton.find_bone("mixamorig_RightLeg")
			_bone_spine1 = _uncle_skeleton.find_bone("mixamorig_Spine1")
			_bone_head = _uncle_skeleton.find_bone("mixamorig_Head")
			_bone_l_arm = _uncle_skeleton.find_bone("mixamorig_LeftArm")
			_bone_r_arm = _uncle_skeleton.find_bone("mixamorig_RightArm")
			_bone_l_fa = _uncle_skeleton.find_bone("mixamorig_LeftForeArm")
			_bone_r_fa = _uncle_skeleton.find_bone("mixamorig_RightForeArm")

			if _bone_hips >= 0:
				_rest_hips_pos = _uncle_skeleton.get_bone_rest(_bone_hips).origin
			if _bone_l_upleg >= 0:
				_rest_l_upleg_rot = _uncle_skeleton.get_bone_rest(_bone_l_upleg).basis.get_rotation_quaternion()
			if _bone_r_upleg >= 0:
				_rest_r_upleg_rot = _uncle_skeleton.get_bone_rest(_bone_r_upleg).basis.get_rotation_quaternion()
			if _bone_l_leg >= 0:
				_rest_l_leg_rot = _uncle_skeleton.get_bone_rest(_bone_l_leg).basis.get_rotation_quaternion()
			if _bone_r_leg >= 0:
				_rest_r_leg_rot = _uncle_skeleton.get_bone_rest(_bone_r_leg).basis.get_rotation_quaternion()
			if _bone_spine1 >= 0:
				_rest_spine1_rot = _uncle_skeleton.get_bone_rest(_bone_spine1).basis.get_rotation_quaternion()
			if _bone_head >= 0:
				_rest_head_rot = _uncle_skeleton.get_bone_rest(_bone_head).basis.get_rotation_quaternion()
			if _bone_l_arm >= 0:
				_rest_l_arm_rot = _uncle_skeleton.get_bone_rest(_bone_l_arm).basis.get_rotation_quaternion()
			if _bone_r_arm >= 0:
				_rest_r_arm_rot = _uncle_skeleton.get_bone_rest(_bone_r_arm).basis.get_rotation_quaternion()
			if _bone_l_fa >= 0:
				_rest_l_fa_rot = _uncle_skeleton.get_bone_rest(_bone_l_fa).basis.get_rotation_quaternion()
			if _bone_r_fa >= 0:
				_rest_r_fa_rot = _uncle_skeleton.get_bone_rest(_bone_r_fa).basis.get_rotation_quaternion()

		# Acting layer: breathing, glances at the player, speech beats (disabled while the seated pose owns the skeleton)
		if _uncle_skeleton != null and _uncle_acting == null:
			_uncle_acting = (load("res://scripts/characters/actor_acting.gd") as GDScript).new()
			uncle_actor.add_child(_uncle_acting)
			_uncle_acting.call("setup", uncle_actor, _uncle_skeleton)
			_uncle_acting.set("anim", _uncle_anim)
			_uncle_acting.set("authored_posture", true)
			_uncle_face = (load("res://scripts/characters/face_rig.gd") as GDScript).new()
			uncle_actor.add_child(_uncle_face)
			_uncle_face.call("setup", uncle_actor, _uncle_skeleton, "res://assets/characters/Uncle_Nadeem_baked.png")
			_uncle_acting.set("face", _uncle_face)
			_uncle_acting.set("look_fn", func() -> Vector3:
				var cam: Node3D = player.get_node_or_null("Head/Camera3D") as Node3D if player != null else null
				return cam.global_position if cam != null else Vector3.ZERO)

		# Position on foyer floor (0.678m) facing front entrance
		uncle_actor.position = Vector3(2.04, 0.678, -2.4)
		uncle_actor.rotation_degrees = Vector3(0, -90.0, 0)
		uncle_actor.visible = true
		_play_uncle_anim("guest_idle", 0.1)


func _play_uncle_anim(clip: String, blend: float = 0.2) -> void:
	if clip == "guest_idle" and _uncle_anim and _uncle_anim.has_animation("stand"):
		clip = "stand"
	if _uncle_anim and _uncle_anim.has_animation(clip):
		if _uncle_anim.current_animation != clip or not _uncle_anim.is_playing():
			_uncle_anim.play(clip, blend)


# ----- Seated pose (world-space authored, so it does not depend on Mixamo's local bone axes) -----
# MEASURED: at yaw 0 the Nadeem rig faces +X (hip L-R vector lies on Z, left hip at -Z).
# Angles are degrees about ACTOR-space axes. Pitch axis = -Z (so negative angle swings a
# down-pointing limb FORWARD and a positive angle leans the torso FORWARD), roll axis = +X.
const UNCLE_SEAT_ROOT := Vector3(6.364, 0.6114, -6.888)   # +5 cm off the chair back
const SEATED_BASE := {
	"hips_back": 0.0,
	"thigh_x": -90.0, "thigh_spread": 4.0,
	"shin_x": 94.0,
	"spine_x": 5.0, "spine1_x": 4.0, "spine2_x": 2.0,
	"neck_x": -3.0, "head_x": -4.0, "head_y": 0.0,
	"l_arm_x": -14.0, "l_arm_z": -12.0, "l_fore_x": -62.0,
	"r_arm_x": -14.0, "r_arm_z": 12.0, "r_fore_x": -62.0,
}

## The glb BIND pose is not the standing pose (it faces a different way), so the seated pose is
## authored on top of frame 0 of guest_idle, snapshotted once.
var _stand_snap: Array[Transform3D] = []

func _capture_standing_snapshot() -> void:
	var sk := _uncle_skeleton
	# the upright, symmetric "stand" clip (retargeted idle): guest_idle frame 0 twists the upper body ~65 deg, which put one
	# shoulder inside the chair back and made the shoulders look pinched from the front
	var base_clip := "stand" if _uncle_anim and _uncle_anim.has_animation("stand") else "guest_idle"
	if _uncle_anim and _uncle_anim.has_animation(base_clip):
		_uncle_anim.play(base_clip)
		_uncle_anim.seek(0.0, true)
		_uncle_anim.pause()
	_stand_snap.clear()
	for i in sk.get_bone_count():
		_stand_snap.append(sk.get_bone_pose(i))

func _restore_standing_snapshot() -> void:
	if _stand_snap.is_empty():
		_capture_standing_snapshot()
	var sk := _uncle_skeleton
	for i in mini(sk.get_bone_count(), _stand_snap.size()):
		sk.set_bone_pose(i, _stand_snap[i])

func _lerp_pose(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var out := {}
	for k in a.keys():
		out[k] = lerpf(float(a[k]), float(b.get(k, a[k])), w)
	return out

func _sk_bone(nm: String) -> int:
	return _uncle_skeleton.find_bone("mixamorig_" + nm)

## Rotate a bone about an actor-space axis (pre-multiplying its current global rotation).
## Must be called parent-first so each bone sees its parents' final pose.
func _rot_bone_world(bone: int, axis_actor: Vector3, deg: float) -> void:
	if bone < 0 or absf(deg) < 0.001:
		return
	var sk := _uncle_skeleton
	var sk_basis := sk.global_transform.basis.orthonormalized()
	var act_basis := uncle_actor.global_transform.basis.orthonormalized()
	var axis_sk: Vector3 = (sk_basis.inverse() * (act_basis * axis_actor)).normalized()
	var parent := sk.get_bone_parent(bone)
	var parent_g := sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	var cur_g := (parent_g * Basis(sk.get_bone_pose_rotation(bone))).orthonormalized()
	var new_g := Basis(axis_sk, deg_to_rad(deg)) * cur_g
	sk.set_bone_pose_rotation(bone, (parent_g.inverse() * new_g).get_rotation_quaternion())

func _set_bone_world_basis_actor(bone: int, basis_actor: Basis) -> void:
	var sk := _uncle_skeleton
	var sk_basis := sk.global_transform.basis.orthonormalized()
	var act_basis := uncle_actor.global_transform.basis.orthonormalized()
	var parent := sk.get_bone_parent(bone)
	var parent_g := sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	var g_sk := sk_basis.inverse() * act_basis * basis_actor
	sk.set_bone_pose_rotation(bone, (parent_g.inverse() * g_sk).get_rotation_quaternion())

func _bone_basis_actor(bone: int) -> Basis:
	var sk := _uncle_skeleton
	var g := sk.global_transform.basis.orthonormalized() * sk.get_bone_global_pose(bone).basis.orthonormalized()
	return uncle_actor.global_transform.basis.orthonormalized().inverse() * g

func _bone_world_pos(bone: int) -> Vector3:
	return _uncle_skeleton.global_transform * _uncle_skeleton.get_bone_global_pose(bone).origin

func _apply_uncle_seated_pose(p: Dictionary) -> void:
	if not _uncle_skeleton or uncle_actor == null:
		return
	if _stand_snap.is_empty():
		_capture_standing_snapshot()
	if _uncle_anim and _uncle_anim.is_playing():
		_uncle_anim.pause()
	_restore_standing_snapshot()
	var sk := _uncle_skeleton
	var X := Vector3(0, 0, -1)   # pitch axis (see header comment)
	var Y := Vector3.UP
	var Z := Vector3.RIGHT       # roll axis == actor forward (+X)
	var hips := _sk_bone("Hips")
	var l_up := _sk_bone("LeftUpLeg"); var r_up := _sk_bone("RightUpLeg")
	var l_leg := _sk_bone("LeftLeg"); var r_leg := _sk_bone("RightLeg")
	var l_ft := _sk_bone("LeftFoot"); var r_ft := _sk_bone("RightFoot")
	# Remember the standing foot orientation (flat soles) and standing ankle height.
	var l_ft_basis := _bone_basis_actor(l_ft)
	var r_ft_basis := _bone_basis_actor(r_ft)
	var floor_y := uncle_actor.global_position.y
	var ankle_rest_h := _bone_world_pos(l_ft).y - floor_y
	var act_basis := uncle_actor.global_transform.basis.orthonormalized()
	var rest_hips := sk.get_bone_pose(hips).origin
	var back_w: Vector3 = act_basis * (Vector3.RIGHT * -float(p["hips_back"]))
	# Legs: thighs forward (about actor X), slight outward spread, shins down, flat feet.
	_rot_bone_world(l_up, X, float(p["thigh_x"])); _rot_bone_world(r_up, X, float(p["thigh_x"]))
	_rot_bone_world(l_up, Y, float(p["thigh_spread"])); _rot_bone_world(r_up, Y, -float(p["thigh_spread"]))
	_rot_bone_world(l_leg, X, float(p["shin_x"])); _rot_bone_world(r_leg, X, float(p["shin_x"]))
	_set_bone_world_basis_actor(l_ft, l_ft_basis); _set_bone_world_basis_actor(r_ft, r_ft_basis)
	# Drop hips so the lowest ankle rests on the floor.
	var ankle_y := minf(_bone_world_pos(l_ft).y, _bone_world_pos(r_ft).y)
	var drop := (ankle_y - (floor_y + ankle_rest_h))
	var hips_parent := sk.get_bone_parent(hips)
	var hp_basis := sk.get_bone_global_pose(hips_parent).basis if hips_parent >= 0 else Basis.IDENTITY
	var delta_world := Vector3(0, -drop, 0) + back_w
	var delta_local: Vector3 = hp_basis.inverse() * (sk.global_transform.basis.inverse() * delta_world)
	sk.set_bone_pose_position(hips, rest_hips + delta_local)
	# Spine / neck / head (parent-first).
	_rot_bone_world(_sk_bone("Spine"), X, float(p["spine_x"]))
	_rot_bone_world(_sk_bone("Spine1"), X, float(p["spine1_x"]))
	_rot_bone_world(_sk_bone("Spine2"), X, float(p["spine2_x"]))
	_rot_bone_world(_sk_bone("Neck"), X, float(p["neck_x"]))
	_rot_bone_world(_sk_bone("Head"), X, float(p["head_x"]))
	_rot_bone_world(_sk_bone("Head"), Y, float(p["head_y"]))
	# Arms: hands rest in the lap, below the table top and well clear of the camera line.
	for side in ["Left", "Right"]:
		var k := "l" if side == "Left" else "r"
		_rot_bone_world(_sk_bone(side + "Arm"), X, float(p[k + "_arm_x"]))
		_rot_bone_world(_sk_bone(side + "Arm"), Z, float(p[k + "_arm_z"]))
		_rot_bone_world(_sk_bone(side + "ForeArm"), X, float(p[k + "_fore_x"]))


func _reset_uncle_skeletal_pose() -> void:
	if not _uncle_skeleton:
		return
	_uncle_skeleton.reset_bone_poses()


## The Mixamo clips ship with the hips position track baked to (0,0,0). Playing them as-is
## collapses the pelvis onto the actor origin, so the Uncle stands waist-deep in the floor
## (measured: hips y == floor, feet 0.9 m below it). Bake the skeleton's standing hips position
## into every key so the clips play in place at the correct height.
func _sanitize_animation_in_place(anim: Animation) -> void:
	if anim == null or _uncle_skeleton == null:
		return
	var hips := _uncle_skeleton.find_bone("mixamorig_Hips")
	if hips < 0:
		return
	var rest_pos: Vector3 = _uncle_skeleton.get_bone_rest(hips).origin
	for t in range(anim.get_track_count()):
		if anim.track_get_type(t) == Animation.TYPE_POSITION_3D:
			var path_str := str(anim.track_get_path(t))
			if "hips" in path_str.to_lower():
				for k in range(anim.track_get_key_count(t)):
					anim.track_set_key_value(t, k, rest_pos)


func _dress_dining_table() -> void:
	if table_dressing != null:
		return

	table_dressing = Node3D.new()
	table_dressing.name = "TableDressing"
	add_child(table_dressing)

	# C.2: the house model's Cereal_bowl_001 sits at Nadeem's seat (x 6.53, z -6.95) and covered his chest in
	# Arham's seated view. (The TableDressing meshes below sit at y 1.13, UNDER the 1.5 m table top, so they
	# were never visible; the visible plates/bowl belong to the house model.) Shift the bowl to the table's
	# north side, clear of the Arham -> Nadeem sight line.
	# (the house model's own bowl of food stays exactly where the model puts it: no shifting)

	var plate_nadeem := _create_plate_mesh()
	plate_nadeem.position = Vector3(6.95, 1.14, -6.89)
	table_dressing.add_child(plate_nadeem)

	var plate_aarav := _create_plate_mesh()
	plate_aarav.position = Vector3(8.25, 1.14, -6.89)
	table_dressing.add_child(plate_aarav)

	var platter := _create_food_platter()
	platter.position = Vector3(7.45, 1.14, -6.34)   # C.2: moved off the Arham->Nadeem sight line (it hid his chest)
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
	# a covered ceramic bowl of leftovers (rounded: 20-segment cones, rim, food surface)
	var mi := MeshInstance3D.new()
	var bowl := CylinderMesh.new()
	bowl.top_radius = 0.105
	bowl.bottom_radius = 0.06
	bowl.height = 0.085
	bowl.radial_segments = 20
	mi.mesh = bowl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.88, 0.86, 0.8)
	mat.roughness = 0.35
	mi.material_override = mat
	var food := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 0.094
	fm.bottom_radius = 0.094
	fm.height = 0.012
	fm.radial_segments = 20
	food.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.62, 0.3, 0.12)
	fmat.roughness = 0.8
	food.material_override = fmat
	food.position = Vector3(0, 0.036, 0)
	mi.add_child(food)
	var rim := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.098
	rm.outer_radius = 0.112
	rm.rings = 20
	rm.ring_segments = 8
	rim.mesh = rm
	rim.material_override = mat
	rim.position = Vector3(0, 0.043, 0)
	mi.add_child(rim)
	return mi


func _create_officer_mesh() -> Node3D:
	# Sub-Inspector Farhan Ali: rigged police model + retargeted Mixamo clips + acting layer (scripts/characters/officer_actor.gd)
	return (load("res://scripts/characters/officer_actor.gd") as GDScript).new() as Node3D


# =============================================================================
# INTERACTIVE TRIGGERS SETUP
# =============================================================================
## C.2: the kitchen props were authored for a different layout. The real refrigerator mesh is at
## x 8.7-9.5, z -9.75..-8.77 (the old box sat at z -12.4 inside the counter run), and the stove face is
## behind a 1.6 m deep counter whose collider shielded the old oven boxes. Boxes below start in front of
## those colliders (x ~7.95) so the interact ray reaches them from the walkable floor (x <= 7.7).
func _build_interactive_triggers() -> void:
	knock_interactable = _create_interactable("PorchKnockInteractable", Vector3(2.04, 1.4, -1.60), Vector3(1.2, 2.0, 0.6), "Knock on Front Door", func():
		interact_front_door_knock()
	)
	knock_interactable.call("set_enabled", true)

	# C.1: the old box (centre y 0.8, top 1.4) sat entirely inside Chair_01's solid world collider
	# (x 8.27..8.88, y 0.60..1.98), so the interact ray always hit the chair first and the prompt never
	# appeared in real play. This box is taller and wider than the chair so the ray meets it first.
	chair_interactable = _create_interactable("ChairInteractable", Vector3(8.58, 1.4, -6.90), Vector3(1.7, 1.6, 1.7), "Sit Down for Dinner", func():
		advance_to_dinner()
	)
	chair_interactable.call("set_enabled", false)

	fridge_interactable = _create_interactable("FridgeInteractable", Vector3(8.45, 1.5, -9.25), Vector3(1.0, 2.0, 1.0), "Take Leftovers from the Refrigerator", func():
		_on_fridge_take_leftovers()
	)
	fridge_interactable.call("set_enabled", false)

	food_pickup_interactable = _create_interactable("FoodPickupInteractable", Vector3(8.45, 1.5, -9.25), Vector3(1.0, 1.4, 1.0), "Pick up Leftovers", func():
		_on_food_pickup()
	)
	food_pickup_interactable.call("set_enabled", false)

	oven_interactable = _create_interactable("OvenInteractable", Vector3(8.74, 1.80, -10.54), Vector3(0.9, 0.55, 0.9), "Open Microwave", func():
		_microwave_interact()
	)
	oven_interactable.call("set_enabled", false)

	oven_dial_interactable = _create_interactable("OvenDialInteractable", Vector3(8.20, 1.5, -11.75), Vector3(1.0, 1.3, 1.0), "Turn Timer Dial", func():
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

	oven_retrieve_interactable = _create_interactable("OvenRetrieveInteractable", Vector3(8.20, 1.5, -11.75), Vector3(1.0, 1.3, 1.0), "Retrieve Heated Food", func():
		_on_oven_retrieve()
	)
	oven_retrieve_interactable.call("set_enabled", false)

	bed_interactable = _create_interactable("BedInteractable", Vector3(4.60, 4.60, -1.55), Vector3(2.9, 1.4, 2.1), "Lie Down and Sleep", func():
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
	body.set_meta("enabled_at", Time.get_ticks_msec())   # objective marker: created enabled counts as newly enabled
	body.set_meta("callback", on_interact)
	body.set_script(load("res://scripts/interactables/story_interactable_proxy.gd"))

	add_child(body)
	body.global_position = pos
	return body


# =============================================================================
# AUDIO SFX & CUES
# =============================================================================
func _setup_audio() -> void:
	# C.1: route to the real buses (they previously all played straight into Master, so the
	# Voice duck in audio_manager could never lower ambience or SFX under dialogue).
	_audio_sfx = AudioStreamPlayer.new()
	_audio_sfx.bus = "SFX"
	add_child(_audio_sfx)

	_audio_dialogue = AudioStreamPlayer.new()
	_audio_dialogue.bus = "Voice"
	add_child(_audio_dialogue)

	_audio_ambience = AudioStreamPlayer.new()
	_audio_ambience.bus = "Ambient"
	add_child(_audio_ambience)

	_audio_footsteps = AudioStreamPlayer.new()
	_audio_footsteps.bus = "SFX"
	add_child(_audio_footsteps)

	_audio_ticking = AudioStreamPlayer.new()
	_audio_ticking.bus = "SFX"
	add_child(_audio_ticking)

	# recorded ambience beds (crickets / wind / rain) that follow the player outside, inside and in the cellar
	_beds = (load("res://scripts/audio/ambience_beds.gd") as GDScript).new()
	add_child(_beds)
	_start_house_clock.call_deferred()
	# audio role hook: the audio agent owns scripts/audio/audio_director.gd (music, positional sources, zones)
	if ResourceLoader.exists("res://scripts/audio/audio_director.gd"):
		var ad: Node = (load("res://scripts/audio/audio_director.gd") as GDScript).new()
		ad.name = "AudioDirector"
		add_child(ad)
		if ad.has_method("setup"):
			ad.call_deferred("setup", self)
	# one-time performance pass once the house, the batcher and the cellar have settled (scripts/systems/perf_tuner.gd)
	get_tree().create_timer(2.5).timeout.connect(func() -> void:
		if is_inside_tree() and get_parent() != null:
			var t0 := Time.get_ticks_msec()
			print("[Dress] set: ", (load("res://scripts/world/set_dressing.gd") as GDScript).call("apply", get_parent()))
			var t1 := Time.get_ticks_msec()
			print("[Light] pass: ", (load("res://scripts/systems/lighting_pass.gd") as GDScript).call("apply", get_parent()))
			var t2 := Time.get_ticks_msec()
			print("[Perf] tuner: ", (load("res://scripts/systems/perf_tuner.gd") as GDScript).call("apply", get_parent()))
			print("[Timing] dressing %d ms, lighting %d ms, perf tuner+occluder %d ms" % [t1 - t0, t2 - t1, Time.get_ticks_msec() - t2]))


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


## Recorded steps (Kenney, CC0) on any walking actor, locked to how far it really moves.
func _attach_footsteps(actor: Node) -> void:
	if actor != null and actor.get_node_or_null("ActorFootsteps") == null:
		actor.add_child((load("res://scripts/audio/actor_footsteps.gd") as GDScript).new())


## Three slow steps on wood somewhere close (recorded takes, never the same one twice in a row).
func _play_foyer_footsteps() -> void:
	for i in 3:
		var path := "res://assets/audio/sfx/footsteps/footstep_wood_%03d.ogg" % ((i * 2) % 5)
		if not ResourceLoader.exists(path):
			return
		get_tree().create_timer(0.62 * i).timeout.connect(func() -> void:
			if is_instance_valid(self) and is_instance_valid(_audio_footsteps):
				_audio_footsteps.stream = load(path)
				_audio_footsteps.volume_db = -10.0
				_audio_footsteps.pitch_scale = 0.9
				_audio_footsteps.play())


func _play_flashlight_click_sfx() -> void:
	_play_latch_click_sfx()


## A real wall switch (Freesound CC0), at the bedroom switch.
func _play_switch_sfx() -> void:
	var path := "res://assets/audio/foley/fs_light_switch.ogg"
	if not ResourceLoader.exists(path):
		_play_latch_click_sfx()
		return
	var sp := AudioStreamPlayer3D.new()
	sp.stream = load(path)
	sp.bus = "SFX"
	sp.volume_db = -8.0
	sp.finished.connect(sp.queue_free)
	var parent := get_parent()
	if parent != null:
		parent.add_child(sp)
	else:
		add_child(sp)
	sp.global_position = LIGHT_SWITCH_POS
	sp.play()


## A slow wall clock in the living room: the only steady sound in a quiet house (Freesound CC0).
func _start_house_clock() -> void:
	var path := "res://assets/audio/ambience/fs_clock_tick_loop.ogg"
	if not ResourceLoader.exists(path) or get_parent() == null or get_parent().get_node_or_null("LivingRoomClock") != null:
		return
	var c := AudioStreamPlayer3D.new()
	c.name = "LivingRoomClock"
	c.stream = load(path)
	c.bus = "Ambient"
	c.volume_db = -20.0
	c.unit_size = 1.5
	c.max_distance = 10.0
	get_parent().add_child(c)
	c.global_position = Vector3(9.0, 2.0, -4.6)
	c.play()


func _play_latch_click_sfx() -> void:
	_audio_sfx.stream = RecordedSFX.stream("lock_turn")
	_audio_sfx.volume_db = -16.0
	_audio_sfx.play()


func _play_deadbolt_lock_sfx() -> void:
	_play_audio_tone(220.0, 0.15, 0.9)
	get_tree().create_timer(0.15).timeout.connect(func(): _play_audio_tone(160.0, 0.25, 0.8))


func _play_oven_ding_sfx() -> void:
	_play_audio_tone(1200.0, 0.8, 0.8)


func _play_door_shut_sfx() -> void:
	_audio_sfx.stream = RecordedSFX.stream("door_slam")
	_audio_sfx.volume_db = -12.0
	_audio_sfx.play()


func _play_chair_slide_sfx() -> void:
	if ResourceLoader.exists("res://assets/audio/sfx/wood_furniture.tres"):
		_audio_sfx.stream = load("res://assets/audio/sfx/wood_furniture.tres")
		_audio_sfx.volume_db = -14.0
		_audio_sfx.play()


func _play_cutlery_sfx() -> void:
	_audio_sfx.stream = RecordedSFX.stream("plate_clink")
	_audio_sfx.volume_db = -16.0
	_audio_sfx.play()


func _play_audio_tone(freq: float, duration: float, vol: float = 0.5) -> void:
	# Frequency/duration arguments are retained for existing callers; they select physical cues now.
	var cue: String = "light_click"
	if is_equal_approx(freq, 55.0):
		cue = "wood_impact"
	elif is_equal_approx(freq, 80.0):
		cue = "thunder"
	elif is_equal_approx(freq, 120.0) or is_equal_approx(freq, 180.0):
		cue = "door_knock"
	elif is_equal_approx(freq, 160.0) or is_equal_approx(freq, 220.0):
		cue = "lock_turn"
	elif is_equal_approx(freq, 350.0):
		cue = "tv_static_burst"
	elif is_equal_approx(freq, 1200.0):
		cue = "oven_ping"
	var recording: AudioStream = RecordedSFX.stream(cue)
	if recording == null:
		return
	var fx: AudioStreamPlayer = AudioStreamPlayer.new()
	fx.stream = recording
	fx.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	fx.volume_db = linear_to_db(clampf(vol, 0.01, 1.0)) - 6.0
	fx.finished.connect(fx.queue_free)
	add_child(fx)
	fx.play()


# =============================================================================
# CLEAN MINIMALIST NARRATIVE HUD (ZERO OPAQUE CARDS)
# =============================================================================
var _obj_tween: Tween = null
var _sub_tween: Tween = null

func _outline(l: Label, size_px: int, outline: int) -> void:
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	l.add_theme_constant_override("outline_size", outline)

func _build_narrative_hud() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 95
	add_child(_ui)

	# Objective: auto-sizing top-left block. Width is derived from the viewport in _layout_hud()
	# and height comes from the wrapped text, so nothing is clipped at any resolution.
	var obj := VBoxContainer.new()
	obj.name = "ObjectiveContainer"
	obj.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj.add_theme_constant_override("separation", 3)
	obj.modulate.a = 0.0
	_obj_container = obj
	# navigation: where the current objective is (scripts/ui/objective_marker.gd)
	if get_node_or_null("ObjectiveMarker") == null:
		var marker: CanvasLayer = (load("res://scripts/ui/objective_marker.gd") as GDScript).new()
		marker.name = "ObjectiveMarker"
		marker.set("director", self)
		add_child(marker)
	# Arham's breathing follows his fear (scripts/player/fear_breath.gd)
	if get_node_or_null("FearBreath") == null:
		var fb: Node = (load("res://scripts/player/fear_breath.gd") as GDScript).new()
		fb.call("setup", self)
		add_child(fb)
	# Arham's phone through the night (scripts/systems/phone_story.gd)
	if get_node_or_null("PhoneStory") == null:
		var ps: Node = (load("res://scripts/systems/phone_story.gd") as GDScript).new()
		ps.call("setup", self)
		add_child(ps)

	_obj_header = Label.new()
	_obj_header.text = I18N.t("OBJECTIVE")
	_obj_header.add_theme_color_override("font_color", Color(0.86, 0.10, 0.09, 0.97))   # Chilla HUD: blood-red header
	_outline(_obj_header, 11, 2)
	obj.add_child(_obj_header)

	_obj_label = Label.new()
	_obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_obj_label.add_theme_color_override("font_color", Color(0.86, 0.83, 0.76, 0.97))
	_outline(_obj_label, 14, 2)
	obj.add_child(_obj_label)
	_ui.add_child(obj)

	# Subtitles: bottom-anchored block that grows UPWARD with its wrapped text.
	var sub := VBoxContainer.new()
	sub.name = "SubtitleContainer"
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.alignment = BoxContainer.ALIGNMENT_END
	sub.add_theme_constant_override("separation", 2)
	sub.modulate.a = 0.0
	_subtitle_container = sub

	_subtitle_speaker = Label.new()
	_subtitle_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_speaker.add_theme_color_override("font_color", Color(0.86, 0.10, 0.09))
	_outline(_subtitle_speaker, 12, 2)
	sub.add_child(_subtitle_speaker)

	_subtitle_text = Label.new()
	_subtitle_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_text.add_theme_color_override("font_color", Color(0.95, 0.95, 0.92))
	_outline(_subtitle_text, 15, 3)
	sub.add_child(_subtitle_text)
	_ui.add_child(sub)

	# Fullscreen fade rect for bedtime eyelid closure
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fade_rect)

	get_viewport().size_changed.connect(_layout_hud)
	_layout_hud()


## Responsive layout: margins/width/font scale with the viewport (tested 1280x720 and smaller).
func _layout_hud() -> void:
	if not is_inside_tree() or get_viewport() == null:
		return
	if _obj_container == null or _subtitle_container == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var scale_h := clampf(vp.y / 720.0, 0.75, 1.6)
	var margin_x := clampf(vp.x * 0.04, 16.0, 56.0)
	if get_tree().get_first_node_in_group("touch_controls") != null:
		margin_x += 96.0   # the touch pause button owns the top-left corner
	# Objective block
	var obj_w := clampf(vp.x * 0.36, 220.0, 560.0)
	_obj_container.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_obj_container.position = Vector2(margin_x, clampf(vp.y * 0.04, 14.0, 40.0))
	_obj_label.custom_minimum_size = Vector2(obj_w, 0.0)
	_obj_header.custom_minimum_size = Vector2(obj_w, 0.0)
	_obj_label.add_theme_font_size_override("font_size", int(round(14.0 * scale_h)))
	_obj_header.add_theme_font_size_override("font_size", int(round(11.0 * scale_h)))
	_obj_container.reset_size()
	# Subtitle block: full width minus margins, capped for readability, anchored to the bottom.
	var sub_w := minf(vp.x - margin_x * 2.0, 1000.0)
	var bottom_margin := clampf(vp.y * 0.07, 28.0, 90.0)
	_subtitle_container.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_subtitle_text.custom_minimum_size = Vector2(sub_w, 0.0)
	_subtitle_speaker.custom_minimum_size = Vector2(sub_w, 0.0)
	_subtitle_text.add_theme_font_size_override("font_size", int(round(15.0 * scale_h)))
	_subtitle_speaker.add_theme_font_size_override("font_size", int(round(12.0 * scale_h)))
	_subtitle_container.reset_size()
	_subtitle_container.position = Vector2((vp.x - sub_w) * 0.5, vp.y - bottom_margin - _subtitle_container.size.y)


func set_objective(text: String) -> void:
	_objective_source = text
	if text == "":
		_hide_objective(0.4)
		return
	text = I18N.t(text)   # written language (English source strings are translated; already-translated text passes through)
	if _obj_label:
		I18N.style_text(_obj_label, I18N.ui_lang(), 14)
		_obj_label.text = text
	if not _objective_history.has(text):
		_objective_history.append(text)
	_show_objective(9.0)   # long enough to read twice on a phone; the marker keeps pointing after it fades


## Fade the objective in and (re)start the auto-fade timer. Always kills the previous fade tween so
## repeated updates can neither flicker nor leave a stale fade-out running.
func _show_objective(seconds: float) -> void:
	if _obj_container == null:
		return
	_obj_timer = seconds
	if _obj_tween and _obj_tween.is_valid():
		_obj_tween.kill()
	_obj_tween = create_tween()
	_obj_tween.tween_property(_obj_container, "modulate:a", 1.0, 0.3)
	_obj_container.reset_size.call_deferred()


## Objective settles to a calm, still readable level instead of vanishing.
func _dim_objective() -> void:
	if _obj_container == null or _obj_label == null or _obj_label.text == "":
		return
	_obj_timer = 0.0
	if _obj_tween and _obj_tween.is_valid():
		_obj_tween.kill()
	_obj_tween = create_tween()
	_obj_tween.tween_property(_obj_container, "modulate:a", 0.68, 1.2)


func _hide_objective(duration: float) -> void:
	if _obj_container == null:
		return
	_obj_timer = 0.0
	if _obj_tween and _obj_tween.is_valid():
		_obj_tween.kill()
	_obj_tween = create_tween()
	_obj_tween.tween_property(_obj_container, "modulate:a", 0.0, duration)


func show_subtitle(speaker: String, text: String, duration: float = 4.0) -> void:
	var tr_sub := I18N.sub_text(speaker, text)   # subtitle language (English / Urdu / off)
	if tr_sub[1] == "" and I18N.sub_lang() == "off":
		return
	_show_subtitle_raw(tr_sub[0], tr_sub[1], duration)


## Show an already-localised subtitle (voiced lines resolve their own Urdu text by voice-file stem).
func _show_subtitle_raw(speaker: String, text: String, duration: float) -> void:
	if I18N.sub_lang() == "off" or text == "":
		return
	var sl := I18N.sub_lang()
	if _subtitle_speaker:
		I18N.style_text(_subtitle_speaker, sl, 12, true)
		_subtitle_speaker.text = speaker if sl == "ur" else speaker.to_upper()
	if _subtitle_text:
		I18N.style_text(_subtitle_text, sl, 16, true)
		_subtitle_text.text = "\"" + text + "\""
	_subtitle_timer = duration
	if _subtitle_container:
		if _sub_tween and _sub_tween.is_valid():
			_sub_tween.kill()
		_sub_tween = create_tween()
		_sub_tween.tween_property(_subtitle_container, "modulate:a", 1.0, 0.2)
	# Re-measure after the new text wraps so the block stays inside the screen margins.
	_layout_hud.call_deferred()


# =============================================================================
# MILESTONES 2 TO 5: INTERACTABLES & PROP CREATION
# =============================================================================
## C.2: the guest bed/flashlight used to sit at (2.4/3.2, -11.8) - behind a wall with no bed mesh. They now
## use the real front bedroom bed (bed_03, x 3.35-5.85, z -2.37..-0.68), reachable from the stair landing.
func _build_milestones_2_to_4_interactables() -> void:
	flashlight_pickup_interactable = _create_interactable("FlashlightPickupInteractable", Vector3(3.58, 5.05, -2.78), Vector3(0.7, 0.5, 0.7), "Pick up Flashlight", func():
		_on_pickup_flashlight()
	)
	flashlight_pickup_interactable.call("set_enabled", false)

	light_switch_interactable = _create_interactable("LightSwitchInteractable", Vector3(4.65, 5.40, -4.35), Vector3(0.55, 0.55, 0.4), "Flip Light Switch", func():
		_on_interact_light_switch()
	)
	light_switch_interactable.call("set_enabled", false)

	window_look_interactable = _create_interactable("WindowLookInteractable", Vector3(5.44, 5.10, -0.35), Vector3(2.0, 1.6, 0.9), "Look Outside Front Window", func():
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

	chained_door_interactable = _create_interactable("ChainedDoorInteractable", Vector3(2.04, 1.40, -1.80), Vector3(1.2, 2.0, 0.8), "Open Front Door", func():
		_on_interact_chained_door()
	)
	chained_door_interactable.call("set_enabled", false)

	kitchen_window_interactable = _create_interactable("KitchenWindowInteractable", Vector3(6.80, 1.40, -12.40), Vector3(1.2, 1.2, 0.8), "Unlatch Kitchen Window", func():
		_on_interact_kitchen_window()
	)
	kitchen_window_interactable.call("set_enabled", false)

	wardrobe_interactable = _create_interactable("WardrobeInteractable", Vector3(6.20, 4.80, -9.90), Vector3(1.6, 2.4, 1.4), "Hide in Closet", func():
		_on_toggle_wardrobe_hide()
	)
	wardrobe_interactable.call("set_enabled", false)
	closet_hide_spot = (load("res://scripts/systems/story_hide_spot.gd") as GDScript).new() as Node3D
	closet_hide_spot.name = "ClosetHideSpot"
	add_child(closet_hide_spot)
	closet_hide_spot.global_position = Vector3(6.20, 3.97, -9.90)
	closet_hide_spot.set("search_point", Vector3(6.20, 3.97, -9.00))
	closet_hide_spot.connect("hidden_changed", func(h: bool) -> void:
		is_hiding = h   # also fires when the Guest finds the player and drags them out
		if wardrobe_interactable:
			wardrobe_interactable.set_meta("prompt", "Exit Closet" if h else "Hide in Closet")
	)

	cellar_door_interactable = _create_interactable("CellarDoorInteractable", Vector3(5.00, -1.35, -23.05), Vector3(1.3, 2.1, 0.5), "Unlock the Cellar Door", func():
		_on_interact_cellar_door()
	)
	cellar_door_interactable.call("set_enabled", false)

	bolt_cutters_interactable = _create_interactable("BoltCuttersInteractable", Vector3(5.00, -1.30, -25.20), Vector3(1.6, 0.5, 1.0), "Pick up Heavy Bolt Cutters", func():
		_on_pickup_bolt_cutters()
	)
	bolt_cutters_interactable.call("set_enabled", false)

	shotgun_interactable = _create_interactable("ShotgunInteractable", Vector3(2.90, -1.25, -25.00), Vector3(0.9, 0.5, 0.8), "Take the Shotgun", func():
		_on_pickup_shotgun()
	)
	shotgun_interactable.call("set_enabled", false)

	gate_escape_interactable = _create_interactable("GateEscapeInteractable", Vector3(2.04, 1.00, 5.80), Vector3(3.0, 2.0, 1.2), "Cut Gate Chains", func():
		_on_interact_gate_escape()
	)
	gate_escape_interactable.call("set_enabled", false)


func _setup_milestones_2_to_4_props() -> void:
	# Flashlight on bedside table
	flashlight_world_mesh = _create_flashlight_mesh()
	flashlight_world_mesh.position = Vector3(3.58, 4.90, -2.82)   # on the south nightstand top (Chest_drawers_03_012, top y ~4.87)
	add_child(flashlight_world_mesh)

	# Cellar key on Uncle's desk
	cellar_key_world_mesh = _create_key_mesh()
	cellar_key_world_mesh.position = Vector3(7.20, 4.20, -10.50)
	add_child(cellar_key_world_mesh)

	# Bolt Cutters in Cellar
	bolt_cutters_world_mesh = _create_bolt_cutters_mesh()
	bolt_cutters_world_mesh.position = Vector3(5.00, -1.42, -25.70)
	bolt_cutters_world_mesh.visible = false
	add_child(bolt_cutters_world_mesh)

	# C.5: the Uncle's sawed-off double-barrel lies on the crate in the cellar (revealed with the hatch).
	shotgun_world_mesh = (load("res://scripts/player/gun_system.gd") as GDScript).make_fitted_model(0.72)
	shotgun_world_mesh.name = "ShotgunWorldMesh"
	shotgun_world_mesh.position = Vector3(2.90, -1.43, -25.40)
	shotgun_world_mesh.rotation_degrees = Vector3(0, 20, 0)
	shotgun_world_mesh.visible = false
	add_child(shotgun_world_mesh)

	# C.3: the colony gate and cellar hatch had no visible geometry at all (invisible interact boxes).
	# The property is walled by an invisible perimeter at z 6..7, so the gate sits on the front boundary
	# (z 5.4) and the cellar hatch in the open backyard. Both are simple props.
	# (the artificial house-front gate prop and its collider are removed: the colony is open to explore; the real gate is in the captive house)
	cellar_hatch_mesh = null   # replaced by the padlocked door at the bottom of the cellar stairwell (cellar_world.gd)
	_build_cellar_environment()
	# (no front-gate collider)
	_build_car_collision.call_deferred()

	# Silhouette outside on street
	# (the window figure is now the real Uncle model, placed by _window_figure_on)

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
		_play_audio_tone(80.0, 0.4, 0.9)
		if A11y.reduce_flashing:
			storm_lightning_light.light_energy = 0.0
			return
		storm_lightning_light.light_energy = 2.4
		get_tree().create_timer(0.12).timeout.connect(func():
			storm_lightning_light.light_energy = 0.0
			get_tree().create_timer(0.08).timeout.connect(func():
				storm_lightning_light.light_energy = 0.0 if A11y.reduce_flashing else 1.8
				get_tree().create_timer(0.14).timeout.connect(func():
					storm_lightning_light.light_energy = 0.0
				)
			)
		)


func _prop_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, metallic := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = 0.7
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _create_gate_mesh() -> Node3D:
	# Two brick pillars (supplied wall kit) and a wrought-iron leaf (supplied Halloween pack, Fence_Metal_04) hinged at the
	# west pillar, a chain of real links and the horror-kit padlock. The leaf swings open after the chain is cut.
	var PK := preload("res://scripts/world/prop_kit.gd")
	var g := Node3D.new()
	for x in [-1.62, 1.62]:
		var pil: Node3D = PK.piece("res://assets/interior/geometry/pillarBrick.glb", ["pillarBrick"], 2.9)
		pil.scale = Vector3(0.62, 1.0, 0.62)
		pil.position = Vector3(x, 0, 0)
		g.add_child(pil)
	var leaf := Node3D.new()
	leaf.name = "GateLeaf"
	leaf.position = Vector3(-1.375, 0, 0)
	g.add_child(leaf)
	var iron: Node3D = PK.piece("res://assets/environment/halloween/halloween.fbx", ["Fence_Metal_04"], 2.75, true)
	iron.position = Vector3(1.375, 0.05, 0)
	iron.scale = Vector3(1.0, 0.95, 1.0)
	leaf.add_child(iron)
	if iron.get_child_count() == 0 or (iron.get_child(0) as Node3D).get_child_count() == 0:
		# pack missing: plain bars so the gate still reads
		var bars := Color(0.12, 0.12, 0.13)
		for k in 7:
			_prop_box(leaf, Vector3(0.06, 2.1, 0.06), Vector3(0.2 + k * 0.4, 1.1, 0), bars, 0.6)
	# chain: a short run of real links wrapped round the leaf's free end, and the padlock hanging from it
	gate_chain_mesh = Node3D.new()
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.32, 0.31, 0.3)
	steel.metallic = 0.85
	steel.roughness = 0.45
	for k in 9:
		var link := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.018
		tm.outer_radius = 0.034
		tm.rings = 8
		tm.ring_segments = 6
		link.mesh = tm
		link.material_override = steel
		link.position = Vector3(2.62 + (k % 3) * 0.05, 1.32 - k * 0.055, 0.06 * (1 if k % 2 == 0 else -1))
		link.rotation_degrees = Vector3(90 if k % 2 == 0 else 0, 0, 90)
		gate_chain_mesh.add_child(link)
	var EI := preload("res://scripts/systems/escape_items.gd")
	var raw := EI._from_scene(EI.KIT, ["Lock_Body-V2_0", "Lock_Bar-V2_0"], "")
	if raw != null:
		var lock := EI._normalise(raw, 0.11)
		lock.position = Vector3(2.68, 0.8, 0.09)
		gate_chain_mesh.add_child(lock)
	leaf.add_child(gate_chain_mesh)
	# a dim, failing bulb over the gate: the way out has to be seen from across the yard
	var bulb := OmniLight3D.new()
	bulb.name = "GateBulb"
	bulb.light_color = Color(1.0, 0.78, 0.5)
	bulb.light_energy = 0.9
	bulb.omni_range = 7.0
	bulb.position = Vector3(1.62, 3.2, 0.4)
	g.add_child(bulb)
	return g


## Solid collider that closes the colony-gate gap in the front perimeter wall until the chain is cut.
var gate_block: StaticBody3D = null
var cellar_lid_body: StaticBody3D = null
var cellar_pit_mesh: MeshInstance3D = null
var _gate_exit_done: bool = false

func _static_box(parent: Node, size: Vector3, pos: Vector3, nm: String = "") -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	if nm != "":
		sb.name = nm
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	sb.add_child(cs)
	parent.add_child(sb)
	sb.position = pos
	return sb


## The parked SUV (house.tscn "CarModel", the exterior suv.glb from the PSX car pack) had no collision.
func _build_car_collision() -> void:
	var car := get_parent().get_node_or_null("CarModel") as Node3D if get_parent() else null
	if car == null:
		return
	var box := AABB()
	var first := true
	for mi in car.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var wb: AABB = m.global_transform * m.mesh.get_aabb()
		box = wb if first else box.merge(wb)
		first = false
	if first or box.size.x < 0.5:
		return
	var sb := _static_box(get_parent(), box.size * Vector3(0.95, 1.0, 0.95), box.get_center(), "ParkedCarCollision")
	sb.global_position = box.get_center()


func _build_gate_collision() -> void:
	gate_block = _static_box(self, Vector3(3.0, 2.6, 0.2), Vector3(2.04, 1.7, 6.50), "ColonyGateBlock")


func _build_cellar_environment() -> void:
	# The cellar under the back garden: an open stone stairwell down to a padlocked wooden door and a brick room, built from the
	# supplied PSX retro interior pack (scripts/world/cellar_world.gd). Same footprint as the old box cellar.
	cellar_world = (load("res://scripts/world/cellar_world.gd") as GDScript).new() as Node3D
	add_child(cellar_world)
	cellar_world.call("build")
	cellar_lid_body = null
	cellar_pit_mesh = null
	# the yard ground is part of the house model: cut its opening once the scene (and the static batcher) has settled
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		if is_instance_valid(cellar_world):
			cellar_world.call("cut_ground_hole", get_parent()))
	get_tree().create_timer(4.0).timeout.connect(func() -> void:
		if is_instance_valid(cellar_world):
			cellar_world.call("cut_ground_hole", get_parent()))


## Real surface textures (Abandoned House pack: brick wall, concrete floor, old planks) on the cellar boxes, triplanar so they never
## stretch on any face; tinted dark and damp. Walls get bricks, floors/ceiling concrete, benches/crates/steps wood.
func _texture_cellar(root: Node3D) -> void:
	var cache := {}
	for n in root.get_children():
		var mi := n as MeshInstance3D
		if mi == null or not (mi.mesh is BoxMesh):
			continue
		var sz: Vector3 = (mi.mesh as BoxMesh).size
		var tex_path := ""
		var tint := Color(0.55, 0.5, 0.47)
		var tscale := 0.55
		if sz.y >= 2.9:
			tex_path = "res://assets/environment/cellar/Ladrillos.jpg"
			tint = Color(0.5, 0.42, 0.4)
		elif sz.y <= 0.11 and sz.x >= 1.9:
			tex_path = "res://assets/environment/cellar/Piso2.jpg"
			tint = Color(0.42, 0.4, 0.38)
		elif mi.material_override is StandardMaterial3D and (mi.material_override as StandardMaterial3D).albedo_color.r > 0.19:
			tex_path = "res://assets/environment/cellar/Madera4.jpg"
			tint = Color(0.62, 0.5, 0.42)
			tscale = 0.9
		if tex_path == "" or not ResourceLoader.exists(tex_path):
			continue
		if not cache.has(tex_path):
			var m := StandardMaterial3D.new()
			m.albedo_texture = load(tex_path) as Texture2D
			m.albedo_color = tint
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3(tscale, tscale, tscale)
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			m.roughness = 0.9
			cache[tex_path] = m
		mi.material_override = cache[tex_path]


func _create_cellar_hatch_mesh() -> Node3D:
	var h := Node3D.new()
	_prop_box(h, Vector3(2.0, 0.12, 1.6), Vector3(0, 0.06, 0), Color(0.07, 0.06, 0.05))
	var door := Node3D.new()
	door.name = "HatchLid"
	door.position = Vector3(-0.9, 0.14, 0)
	_prop_box(door, Vector3(1.8, 0.1, 1.4), Vector3(0.9, 0.05, 0), Color(0.22, 0.14, 0.08))
	_prop_box(door, Vector3(0.2, 0.14, 0.1), Vector3(1.6, 0.12, 0), Color(0.55, 0.45, 0.15), 0.8)
	h.add_child(door)
	return h


func _create_flashlight_mesh() -> Node3D:
	# the supplied PSX flashlight model (TheUncle_Assets/23_PSX Style FlashLights), lying on the nightstand; same model the hand holds
	var root_fl := Node3D.new()
	root_fl.name = "FlashlightPickupMesh"
	var path := "res://assets/player/flashlight/FlashLight_001.glb"
	if ResourceLoader.exists(path):
		var m := (load(path) as PackedScene).instantiate() as Node3D
		root_fl.add_child(m)
		m.rotation_degrees = Vector3(0, 90, 0)
		return root_fl
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.035
	cyl.bottom_radius = 0.028
	cyl.height = 0.22
	mi.mesh = cyl
	mi.rotation_degrees = Vector3(0, 0, 90.0)
	root_fl.add_child(mi)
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

	# C.3: PRESET_CENTER on a zero-size VBox put the block right/below centre; a full-rect CenterContainer centres it.
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end_screen.add_child(cc)
	var center := VBoxContainer.new()
	center.custom_minimum_size = Vector2(520, 0)
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 14)
	cc.add_child(center)

	var title := Label.new()
	title.text = I18N.t("THE UNCLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(0.96, 0.78, 0.38))
	I18N.style_text(title,I18N.ui_lang(),36)
	center.add_child(title)

	var sub := Label.new()
	_end_sub = sub
	sub.text = I18N.t("ENDING A — THE ONE WHO LEFT")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.92, 0.92, 0.90))
	I18N.style_text(sub,I18N.ui_lang(),16)
	center.add_child(sub)

	var desc := Label.new()
	_end_desc = desc
	desc.text = I18N.t("You survived. Nobody is waiting for you any more.")
	# This is panel prose, so use the compact UI Urdu face rather than the
	# tall spoken-subtitle Nastaliq metrics on short landscape screens.
	I18N.style_text(desc, I18N.ui_lang(), 14)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_color_override("font_color", Color(0.78, 0.80, 0.82))
	center.add_child(desc)

	var btn := Button.new()
	btn.text = I18N.t("PLAY AGAIN / MAIN MENU")
	btn.add_theme_font_size_override("font_size", 14)
	I18N.style_text(btn,I18N.ui_lang(),14)
	btn.pressed.connect(func():
		preload("res://scripts/ui/loading_screen.gd").go(get_tree(), "res://scenes/ui/main_menu.tscn")
	)
	center.add_child(btn)

# ----- Blackout: the hall figure ("seen once, gone") -------------------------------------------------------------------------
# Stepping out of the bedroom to check on Chacha, he is standing at the far end of the dark upstairs hall. Hold the torch on
# him for a moment and the torch dies for half a second; when it comes back he is gone. No sting: silence and one breath.
const HALL_FIGURE_POS := Vector3(5.45, 3.97, -8.75)   # in front of the door at the end of the hall
var _hall_fig := 0          # 0 not yet, 1 standing there, 2 done
var _hall_fig_t := 0.0
var _hall_fig_seen := 0.0

func _tick_hall_figure(delta: float) -> void:
	if _hall_fig == 2 or player == null or uncle_actor == null or current_stage != StoryStage.CHECK_UNCLE_ROOM:
		return
	var pos := player.global_position
	if _hall_fig == 0:
		if pos.y > 3.5 and pos.z < -5.3 and pos.z > -7.5 and not uncle_actor.visible:
			_hall_fig = 1
			_hall_fig_t = 0.0
			_hall_fig_seen = 0.0
			_uncle_is_seated = false
			_uncle_pose_hold = false
			_reset_uncle_skeletal_pose()
			_play_uncle_anim("guest_idle", 0.0)
			if _uncle_anim:
				_uncle_anim.pause()
			var fp := HALL_FIGURE_POS
			fp.y = _floor_y_at(fp.x, fp.z, fp.y + 1.0, fp.y)
			# facing the player (south, +Z): the rig faces +X at yaw 0
			uncle_actor.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-90.0)), fp)
			uncle_actor.visible = true
		return
	_hall_fig_t += delta
	var cam := player.get_node_or_null("Head/Camera3D") as Node3D
	var lit := bool(player.get("flashlight_on"))
	if cam != null:
		var to := (uncle_actor.global_position + Vector3(0, 1.4, 0)) - cam.global_position
		if lit and to.length() < 7.0 and (-cam.global_transform.basis.z).dot(to.normalized()) > 0.93:
			_hall_fig_seen += delta
	if _hall_fig_seen > 0.55:
		_hall_fig = 2
		_hall_figure_vanish()
	elif _hall_fig_t > 9.0 or pos.z < -8.0:
		_hall_fig = 2
		uncle_actor.visible = false   # never caught in the beam: he is simply not there any more


func _hall_figure_vanish() -> void:
	_silence_before_reveal(1.4)
	var tw := create_tween()
	tw.tween_property(player, "torch_scale", 0.15, 0.05)
	tw.tween_property(player, "torch_scale", 1.0, 0.05)
	tw.tween_property(player, "torch_scale", 0.0, 0.04)
	tw.tween_callback(func() -> void: uncle_actor.visible = false)
	tw.tween_interval(0.45)
	tw.tween_property(player, "torch_scale", 0.4, 0.05)
	tw.tween_property(player, "torch_scale", 0.0, 0.05)
	tw.tween_property(player, "torch_scale", 1.0, 0.12)
	get_tree().create_timer(1.1).timeout.connect(func() -> void:
		if is_instance_valid(player):
			show_subtitle("Arham", "...Chacha?", 2.0))


# ----- Calm middle: someone walks overhead, then he is on the stairs ("seen once, gone") --------------------------------------
# Taking the leftovers: slow steps cross the ceiling above the kitchen toward the stairs (he is supposed to be asleep).
# After the police leave and the door is locked, the player goes back to the microwave with their back to the stairs. Turn round:
# Chacha is standing on the third step behind the banister, watching. Hold the look and the dining lights buzz out for a
# moment; when they come back the stairs are empty. Never seen -> he is quietly back in bed.
const STAIRS_WATCH_POS := Vector3(3.8, 0.0, -6.75)
var _stairs_w := 0           # 0 waiting, 1 standing there, 2 done
var _stairs_w_t := 0.0
var _stairs_w_seen := 0.0
var _stairs_w_lock_t := -1.0
var _stairs_w_lights: Array = []

func _overhead_steps() -> void:
	if current_stage > StoryStage.OVEN_COOKING or not is_inside_tree():
		return
	var stream := load("res://assets/audio/footstep_wood.tres") as AudioStream
	if stream == null:
		return
	var sp := AudioStreamPlayer3D.new()
	sp.name = "OverheadSteps"
	sp.stream = stream
	sp.unit_size = 4.0
	sp.volume_db = -4.0
	sp.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	get_parent().add_child(sp)
	var a := Vector3(7.2, 3.5, -11.6)
	var b := Vector3(5.2, 3.5, -7.4)
	for i in 7:
		if not is_instance_valid(sp):
			return
		sp.global_position = a.lerp(b, float(i) / 6.0)
		sp.pitch_scale = randf_range(0.82, 0.92)
		sp.play()
		await get_tree().create_timer(0.85 + (0.5 if i == 3 else 0.0), false).timeout   # a stop halfway: he listens
	if is_instance_valid(sp):
		sp.queue_free()
	if current_stage <= StoryStage.OVEN_COOKING:
		show_subtitle("Arham", "...Chacha's up?", 2.2)


func _tick_stairs_watcher(delta: float) -> void:
	if _stairs_w == 2 or player == null or uncle_actor == null:
		return
	var cam := player.get_node_or_null("Head/Camera3D") as Node3D
	if cam == null:
		return
	var spot := STAIRS_WATCH_POS
	if _stairs_w == 0:
		if current_stage != StoryStage.DOOR_LOCKED or _stairs_w_lock_t < 0.0 or _game_time - _stairs_w_lock_t < 4.0:
			return
		var pos := player.global_position
		if pos.x < 7.4 or pos.z > -9.4 or pos.y > 2.0:
			return
		spot.y = _floor_y_at(spot.x, spot.z, 2.6, 1.0)
		var to0 := (spot + Vector3(0, 1.5, 0)) - cam.global_position
		if (-cam.global_transform.basis.z).dot(to0.normalized()) > 0.2:
			return   # only while his spot is behind the player
		_stairs_w = 1
		_stairs_w_t = 0.0
		_stairs_w_seen = 0.0
		_uncle_is_seated = false
		_uncle_pose_cur = {}
		_uncle_pose_hold = false
		_reset_uncle_skeletal_pose()
		_play_uncle_anim("guest_idle", 0.0)
		if _uncle_anim:
			_uncle_anim.pause()
		_uncle_snap_ground = false
		uncle_actor.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(_yaw_for_dir(Vector3(8.2, 0, -10.6) - spot))), spot)
		uncle_actor.visible = true
		return
	_stairs_w_t += delta
	if current_stage != StoryStage.DOOR_LOCKED:
		_stairs_watcher_end(false)
		return
	var head := uncle_actor.global_position + Vector3(0, 1.55, 0)
	var to := head - cam.global_position
	if to.length() < 14.0 and (-cam.global_transform.basis.z).dot(to.normalized()) > 0.95:
		var r := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, head, 1, [player.get_rid()]))
		if r.is_empty() or (r.position as Vector3).distance_to(head) < 0.8:
			_stairs_w_seen += delta
	if _stairs_w_seen > 0.5:
		_stairs_watcher_end(true)
	elif _stairs_w_t > 30.0:
		_stairs_watcher_end(false)


func _stairs_watcher_end(seen: bool) -> void:
	_stairs_w = 2
	if not seen:
		_uncle_place_in_bed()
		return
	_silence_before_reveal(1.6)
	_stairs_w_lights.clear()
	var root := get_parent()
	for n in root.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if l is DirectionalLight3D or not l.visible or player.is_ancestor_of(l):
			continue
		if l.global_position.distance_to(Vector3(6.5, 2.0, -8.0)) < 7.5:
			_stairs_w_lights.append(l)
	var lights_set := func(on: bool) -> void:
		for l in _stairs_w_lights:
			if is_instance_valid(l):
				(l as Light3D).visible = on
	var tw := create_tween()
	tw.tween_callback(lights_set.bind(false))
	tw.tween_interval(0.06)
	tw.tween_callback(lights_set.bind(true))
	tw.tween_interval(0.08)
	tw.tween_callback(lights_set.bind(false))
	tw.tween_callback(func() -> void:
		var am := get_node_or_null("/root/Audio")
		if am != null:
			am.call("play_sfx_by_id", "metal_ring", -16.0, 0.5))
	tw.tween_interval(0.12)
	tw.tween_callback(_uncle_place_in_bed)
	tw.tween_interval(0.5)
	tw.tween_callback(lights_set.bind(true))
	get_tree().create_timer(1.6).timeout.connect(func() -> void:
		if is_instance_valid(player):
			show_subtitle("Arham", "...He was watching me.", 2.4))
