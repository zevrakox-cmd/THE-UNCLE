extends Node3D
class_name StoryQuestDirector

const PoliceReport := preload("res://scripts/ui/police_report.gd")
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
	print("[LoadPart] t=%d story director _ready" % Time.get_ticks_msec())
	# graphics options (shadow quality, AA, render scale, brightness...) apply to the freshly loaded level too
	# [Enter House stutter] after the time-sliced static batch grouping (it changes materials; it ran after it before)
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		await _until_house_grouped()
		if is_inside_tree():
			(load("res://scripts/systems/graphics_settings.gd") as GDScript).call("apply_all", get_tree()))
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("story_director")

	_reposition_dining_vase()
	_setup_audio()
	_build_narrative_hud()
	_setup_scene_lighting()
	_spawn_uncle_nadeem()
	# [Enter House freeze] the house props used to be built in this one _ready, all inside the single frame after the
	# scene switch (the loading screen froze for seconds). They are built one step per frame now, under the loading
	# screen, which waits for "setup_done" before it lifts; the order is unchanged and the story starts after them.
	add_to_group("load_pending")
	_staged_setup.call_deferred()


func _staged_setup() -> void:
	# [P0-01] the table dressing and its settling pass, and the two halves of the milestone props, are separate steps
	# (28 ms and 18 ms in one frame each); same order
	var steps: Array[Callable] = [_dress_dining_table, _settle_dining_table, _build_interactive_triggers,
		_build_milestones_2_to_4_interactables, _setup_milestones_2_to_4_props, _setup_milestones_2_to_4_props_2,
		_add_story_notes]
	# the house collision is time-sliced over the first frames now: the props (and their floor rays) come after it, as before
	await preload("res://scripts/systems/house_collision_builder.gd").until_built(get_parent())
	if not is_inside_tree():
		return
	for step in steps:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		step.call()
	# [Enter House stutter] the settings pass and the story start each get a frame of their own (together with the last
	# prop step they were one ~60 ms frame); "setup_done" still comes right after the story start, before anyone reads it
	await get_tree().process_frame
	if not is_inside_tree():
		return
	# the staged props may arrive after the 0.5 s graphics pass in _ready: give them the player's settings too
	await _until_house_grouped()
	if not is_inside_tree():
		return
	(load("res://scripts/systems/graphics_settings.gd") as GDScript).call("apply_all", get_tree())
	await get_tree().process_frame
	if not is_inside_tree():
		return
	# Start Scene 2: Porch Approach
	_restore_or_start()
	set_meta("setup_done", true)
	remove_from_group("load_pending")


func _add_story_notes() -> void:
	var notes := preload("res://scripts/lore/authored_notes.gd").new()
	notes.name = "StoryNotes"
	add_child(notes)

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
			Game.show_message(I18N.t("This save could not be restored."), 4.0)
		if _fade_rect != null:
			create_tween().tween_property(_fade_rect, "color:a", 0.0, 0.5)
		var global_fade := Game.get("_flash") as ColorRect
		if global_fade != null:
			global_fade.color.a = 0.0
	else:
		Game.show_message(I18N.t("Older save: starting at arrival. Previous save retained."), 5.0)

# Progress requests survive unsafe moments; only the checkpoint policy authorises a save.
const CAPTIVE_AUTOSAVE_SECONDS: float = 60.0
var _checkpoint_dirty: bool = false
var _checkpoint_elapsed: float = 0.0

func request_story_checkpoint() -> void:
	_checkpoint_dirty = true

func _tick_story_checkpoint(delta: float) -> void:
	if "qa-no-autosave" in OS.get_cmdline_user_args() or get_tree().paused:
		return
	_checkpoint_elapsed += delta
	if int(current_stage) != _checkpoint_stage:
		_checkpoint_stage = int(current_stage)
		_checkpoint_stable_seconds = 0.0
		_checkpoint_dirty = true
	var captive_due: bool = int(current_stage) == 26 and _checkpoint_elapsed >= CAPTIVE_AUTOSAVE_SECONDS
	if _checkpoint_saved_stage == _checkpoint_stage and not _checkpoint_dirty and not captive_due:
		return
	var checkpoint: Script = preload("res://scripts/systems/story_checkpoint.gd")
	if not checkpoint.can_save(self):
		_checkpoint_stable_seconds = 0.0
		return
	_checkpoint_stable_seconds += delta
	# Coalesce nearby pickups; give a newly entered stage its existing three-second settle.
	var settle: float = 0.4 if _checkpoint_saved_stage == _checkpoint_stage else 3.0
	if _checkpoint_stable_seconds >= settle:
		if preload("res://scripts/systems/save_manager.gd").auto_save():
			_checkpoint_saved_stage = _checkpoint_stage
			_checkpoint_dirty = false
			_checkpoint_elapsed = 0.0
			_checkpoint_stable_seconds = 0.0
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
				# a pool of warm light under each lamp that falls off into the corners - not the flat white wash the
				# white hall walls gave at 0.55 with a soft falloff (17 Nov review)
				lamp.light_color = Color(1.0, 0.76, 0.5)
				lamp.light_energy = 0.4
				lamp.omni_range = 4.6
				lamp.omni_attenuation = 1.7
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
	Engine.set_meta("blackout_active", false)   # an Engine meta outlives the scene: a new game starts with the power on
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
	if file_path.is_empty():
		# A corrected line awaiting its recording is intentionally caption-only.
		var caption: Array = I18N.sub_text(speaker, text)
		_show_subtitle_raw(String(caption[0]), String(caption[1]), duration + 0.3)
		return duration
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
	var is_wh: bool = false
	if is_instance_valid(player) and bool(player.get("hidden_in_spot")):
		var wh_path: String = file_path.get_basename() + "_whisper.ogg"
		if ResourceLoader.exists(wh_path):
			file_path = wh_path
			is_wh = true
	var mp3_path := file_path.get_basename() + ".mp3"
	if not is_wh and ResourceLoader.exists(mp3_path):
		stream = load(mp3_path) as AudioStream
		file_path = mp3_path
	elif ResourceLoader.exists(file_path):
		stream = load(file_path) as AudioStream
	var real_len := duration
	if speaker == "TV Anchor" and is_instance_valid(_bedroom_tv_audio):
		_bedroom_tv_audio.stop()
	if stream:
		_tv_bulletin_playing = speaker == "TV Anchor"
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
	if speaker == "TV Anchor":
		_ensure_tv_fx().call("speak_for", seconds)
	_speech_serial += 1
	var serial := _speech_serial
	var transformed_face: Node = guest_stalker.get("face") if is_instance_valid(guest_stalker) else null
	# Facial playback is independent of the seated body's authored pose.
	for face in [_uncle_face, transformed_face, officer_actor.get("face") if is_instance_valid(officer_actor) else null]:
		if is_instance_valid(face):
			face.set("speaking", false)
	var active_face: Node = null
	# facial expression follows the scene: warm at the door and the first dinner lines, stern when he turns cold
	var expression_stem: String = stem.trim_suffix("_n2").trim_suffix("_v3")
	var expr := "soft" if expression_stem in FACE_SOFT else ("stern" if expression_stem in FACE_STERN else "neutral")
	if speaker.begins_with("Sub-Inspector") and officer_actor != null:
		officer_actor.call("set_expression", expr)
		active_face = officer_actor.get("face")
	elif (speaker.begins_with("Chachu") or speaker.begins_with("Uncle")) and is_instance_valid(transformed_face) and current_stage >= StoryStage.STEALTH_SURVIVAL:
		active_face = transformed_face
		active_face.set("expression", "stern")
	elif (speaker.begins_with("Chachu") or speaker.begins_with("Uncle")) and _uncle_face != null:
		_uncle_face.set("expression", expr)
		active_face = _uncle_face
	if is_instance_valid(active_face):
		active_face.call("begin_speech", _audio_dialogue, voice_path)
	var who: Node = null
	if speaker.begins_with("Sub-Inspector") and officer_actor != null:
		who = officer_actor
	elif (speaker.begins_with("Chachu") or speaker.begins_with("Uncle")) and _uncle_acting != null:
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
	# [20 Nov] skippable: the SKIP button / Enter ends this line at once (the scene goes on to the next one)
	_say_busy = true
	var my := _skip_serial
	var left := length + gap
	while left > 0.0 and _skip_serial == my and is_inside_tree():
		await get_tree().process_frame
		if not get_tree().paused:
			left -= get_process_delta_time()
	_say_busy = false


## Conversations can be skipped a line at a time (tester, 20 Nov): the SKIP button beside the subtitles (a tap on
## phones), or Enter on a keyboard. Stops the voice, drops queued lines, and the waiting _say goes straight on.
var _skip_serial := 0
var _say_busy := false
var _skip_btn: Button = null

func skip_line() -> void:
	if not _say_busy and (_audio_dialogue == null or not _audio_dialogue.playing):
		return
	_skip_serial += 1
	_voice_queue.clear()
	if _audio_dialogue != null and _audio_dialogue.playing:
		_audio_dialogue.stop()
	if _subtitle_text != null:
		_subtitle_text.text = ""
	if _subtitle_speaker != null:
		_subtitle_speaker.text = ""


func _build_skip_button() -> void:
	var UIk := preload("res://scripts/ui/chilla_ui.gd")
	var phone := bool((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("is_mobile"))
	_skip_btn = UIk.button(I18N.t("SKIP") + "  ▸" if phone else I18N.t("Enter  SKIP") + "  ▸", 18 if phone else 15, false)
	_skip_btn.name = "SkipLine"
	_skip_btn.focus_mode = Control.FOCUS_NONE
	_skip_btn.custom_minimum_size = Vector2(132, 52) if phone else Vector2(0, 30)
	_skip_btn.modulate.a = 0.95
	_skip_btn.add_theme_color_override("font_color", UIk.BONE)
	_skip_btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_skip_btn.add_theme_constant_override("outline_size", 4)
	_skip_btn.visible = false
	_skip_btn.pressed.connect(skip_line)
	_skip_btn.add_to_group("touch_ui_block")
	_ui.add_child(_skip_btn)


func _tick_skip_button() -> void:
	if _skip_btn == null or _subtitle_container == null:
		return
	var on := (_say_busy or (_audio_dialogue != null and _audio_dialogue.playing)) and _subtitle_container.visible 			and _subtitle_text != null and _subtitle_text.text != "" and not get_tree().paused
	_skip_btn.visible = on
	if on:
		var r := _subtitle_container.get_global_rect()
		var vp := get_viewport().get_visible_rect().size
		_skip_btn.position = Vector2(minf(r.end.x + 12.0, vp.x - _skip_btn.size.x - 12.0), r.position.y + (r.size.y - _skip_btn.size.y) * 0.5)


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
	Audio.stop_humming()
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

	set_objective("Knock on Chachu's door.")

	if uncle_actor:
		_reset_uncle_skeletal_pose()
		# developer, 16 Nov: he is upstairs when Noor knocks and comes down to open the door (the turn landing of the
		# stairs, out of sight from the porch); _porch_greeting_sequence walks him down
		uncle_actor.global_position = UNCLE_STAIR_TOP
		uncle_actor.rotation_degrees = Vector3(0, 0.0, 0)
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
	_play_voice_line("res://assets/audio/voice/v2_porch_noor_knock.wav", "Noor", "Chachu? It's Noor.", 2.2)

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


const UNCLE_STAIR_TOP := Vector3(1.45, 2.295, -6.65)     # the turn landing (house_collision_builder StairLanding_Turn)
const UNCLE_STAIR_FOOT := Vector3(4.75, 0.6114, -6.65)   # the foot of flight 1, ground floor
const UNCLE_DOOR_SPOT := Vector3(2.04, 0.0, -2.20)        # just inside the front door

func _porch_greeting_sequence() -> void:
	await get_tree().create_timer(1.2).timeout
	_play_voice_line("res://assets/audio/voice/uncle_knock_response.wav", "Chachu Nadeem", "Coming... just a second, beta. Don't stand out there.", 3.2)
	await _uncle_come_downstairs()
	_play_latch_click_sfx()
	_door_is_open = true
	if front_door and front_door.has_method("open"):
		front_door.call("open")
	await get_tree().create_timer(0.6).timeout
	await _face_the_doorway()
	_talk_cam_on(_uncle_head_pos)
	_uncle_act_gesture("nod")
	await _say("res://assets/audio/voice/uncle_door_greeting_n2.wav", "Chachu Nadeem", "Noor, you came! Masha'Allah, just like your father. Come inside, beta, don't stand in the rain.", 5.5)
	await _say("res://assets/audio/voice/aarav_door_reply.wav", "Noor", "Sorry I'm so late, Chachu. The roads were flooded, and every street in this rain looks the same.", 4.5)
	_talk_cam_off()
	# If the player already walked in (foyer trigger advanced the stage) the Uncle is already leading
	# them to dinner; do not rewind the stage or start a second walk.
	if current_stage == StoryStage.PORCH_KNOCK:
		_uncle_step_aside()
		set_objective("Follow Chachu inside.")
		current_stage = StoryStage.ENTER_HOUSE
	_play_voice_line("res://assets/audio/voice/uncle_dinner_ready.wav", "Chachu Nadeem", "Leave your shoes by the mat, beta. Dinner's on the table. Cooked for two... I always cook for two.", 5.0)


## [20 Nov] the greeting camera turns to his face in the doorway; from the side of the porch that line ran through the wall
## and the view settled on bricks. If it is blocked, Noor first steps in front of the door (the spot Farhan knocks from).
func _face_the_doorway() -> void:
	if player == null or uncle_actor == null:
		return
	var cam := player.get_node_or_null("Head/Camera3D") as Node3D
	var eye := cam.global_position if cam != null else player.global_position + Vector3(0, 1.6, 0)
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(eye, _uncle_head_pos(), 1)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	var spot := Vector3(2.04, player.global_position.y, 0.55)
	var flat := Vector2(player.global_position.x - spot.x, player.global_position.z - spot.z).length()
	if hit.is_empty() or (hit.position as Vector3).distance_to(_uncle_head_pos()) < 0.4:
		if flat < 2.5:
			return   # he can already see Chachu
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3(0, 2.5, 0), spot - Vector3(0, 2.0, 0), 1))
	if not down.is_empty():
		spot.y = (down.position as Vector3).y + 0.05
	player.set("velocity", Vector3.ZERO)
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(player, "global_position", spot, clampf(flat / 2.2, 0.35, 1.2))
	await tw.finished


## Down flight 1 (heavy, unhurried, the old stairs creaking), then across the hall to the door.
func _uncle_come_downstairs() -> void:
	if uncle_actor == null:
		return
	if uncle_actor.global_position.distance_to(UNCLE_STAIR_TOP) > 1.5:
		return   # restored mid-scene: he is wherever the checkpoint put him
	if ResourceLoader.exists("res://assets/audio/sfx/house/stairs_creak_down.ogg"):
		_play_sfx_file("res://assets/audio/sfx/house/stairs_creak_down.ogg", -9.0)
	else:
		_play_foyer_footsteps()
		get_tree().create_timer(1.9).timeout.connect(_play_foyer_footsteps)
	await _uncle_walk_wait([UNCLE_STAIR_FOOT], 0.0)
	var voiced := I18N.voice_path("res://assets/audio/voice/uncle_stairs_coming.wav")
	if ResourceLoader.exists(voiced) and voiced.contains("uncle_stairs_coming"):
		_play_voice_line("res://assets/audio/voice/uncle_stairs_coming.wav", "Chachu Nadeem", "Coming, coming... these stairs are older than you, beta.", 3.4)
	var route: Array = _plan_walk_path(Vector3(UNCLE_STAIR_FOOT.x, UNCLE_STAIR_FOOT.y, UNCLE_STAIR_FOOT.z), UNCLE_DOOR_SPOT)
	await _uncle_walk_wait(route, -90.0)   # face the door / porch (+Z)
	_play_uncle_anim("guest_idle", 0.25)


func _uncle_step_aside() -> void:
	if uncle_actor:
		# Step back along the hall's east wall, then turn back toward the door to welcome Noor. [21 Nov] past the door's
		# swing: at (3.1, -2.9) he stood behind the opened door and "I always cook for two" came from a man you could not
		# see (measured from the porch in the running game: (2.6, -3.6) is in view, Noor passes him at arm's length)
		_uncle_walk_path([Vector3(2.6, 0.0, -3.6)], _yaw_for_dir(Vector3(-0.4, 0.0, 1.0)), func() -> void:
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
var _uncle_walk_tw: Tween = null

## Waypoints from `a` to `b` along the house's navigation mesh (corridors and doorways). No mesh or no path: the
## direct line (as before).
func _house_path(a: Vector3, b: Vector3) -> Array:
	var w := get_world_3d() if is_inside_tree() and get_world_3d() != null else null
	if w == null:
		return [b]
	var map := w.navigation_map
	if not map.is_valid() or NavigationServer3D.map_get_iteration_id(map) == 0 or NavigationServer3D.map_get_regions(map).is_empty():
		return _grid_path(a, b)
	var raw := NavigationServer3D.map_get_path(map, a, b, true)
	if raw.size() < 2:
		return [b]
	# y = 0: same-floor points, the walk snaps him to the real floor (y > 0 means a stair segment to _uncle_walk_path)
	var out: Array = []
	for i in range(1, raw.size()):
		out.append(Vector3(raw[i].x, 0.0, raw[i].z))
	if Vector2(raw[raw.size() - 1].x - b.x, raw[raw.size() - 1].z - b.z).length() > 0.3:
		out.append(Vector3(b.x, 0.0, b.z))
	print("[STORY] uncle path %d points: %s" % [out.size(), str(out)])
	return out


## No navigation mesh in the house: a grid walk instead. Each 0.3 m cell between `a` and `b` (plus 4 m around) is
## tested at hip and chest height against the house's walls and furniture (the doors don't count - they open), then
## A* finds the way round. Returns same-floor waypoints (y = 0), corners only.
func _grid_path(a: Vector3, b: Vector3) -> Array:
	var space := get_world_3d().direct_space_state
	const CELL := 0.3
	var lo := Vector2(minf(a.x, b.x) - 4.0, minf(a.z, b.z) - 4.0)
	var hi := Vector2(maxf(a.x, b.x) + 4.0, maxf(a.z, b.z) + 4.0)
	var dims := Vector2i(int(ceil((hi.x - lo.x) / CELL)), int(ceil((hi.y - lo.y) / CELL)))
	var excl: Array[RID] = []
	for d in get_tree().get_nodes_in_group("door"):
		for co in (d as Node).find_children("*", "CollisionObject3D", true, false):
			excl.append((co as CollisionObject3D).get_rid())
		if d is CollisionObject3D:
			excl.append((d as CollisionObject3D).get_rid())
	for body in [player, uncle_actor]:
		if body is CollisionObject3D:
			excl.append((body as CollisionObject3D).get_rid())
	var box := BoxShape3D.new()
	box.size = Vector3(CELL * 0.9, 0.7, CELL * 0.9)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = 1
	q.exclude = excl
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, dims)
	grid.cell_size = Vector2(CELL, CELL)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var floor_y := a.y
	for x in dims.x:
		for z in dims.y:
			q.transform = Transform3D(Basis(), Vector3(lo.x + (x + 0.5) * CELL, floor_y + 0.95, lo.y + (z + 0.5) * CELL))
			if not space.intersect_shape(q, 1).is_empty():
				grid.set_point_solid(Vector2i(x, z), true)
	var ca := Vector2i(clampi(int((a.x - lo.x) / CELL), 0, dims.x - 1), clampi(int((a.z - lo.y) / CELL), 0, dims.y - 1))
	var cb := Vector2i(clampi(int((b.x - lo.x) / CELL), 0, dims.x - 1), clampi(int((b.z - lo.y) / CELL), 0, dims.y - 1))
	# standing against furniture (a bed, a dresser): start / end from the nearest free cell
	for pair in [[ca, "a"], [cb, "b"]]:
		var c0: Vector2i = pair[0]
		if not grid.is_point_solid(c0):
			continue
		var best := c0
		var found := false
		for r in range(1, 8):
			for dx in range(-r, r + 1):
				for dz in range(-r, r + 1):
					var c := c0 + Vector2i(dx, dz)
					if absi(dx) != r and absi(dz) != r:
						continue
					if grid.is_in_boundsv(c) and not grid.is_point_solid(c):
						best = c
						found = true
						break
				if found:
					break
			if found:
				break
		if pair[1] == "a":
			ca = best
		else:
			cb = best
	var cells := grid.get_id_path(ca, cb)
	if cells.size() < 2:
		print("[STORY] uncle grid path: none, walking direct (%s -> %s, grid %s)" % [str(ca), str(cb), str(dims)])
		if OS.is_debug_build():
			for z in dims.y:
				var row := ""
				for x in dims.x:
					var c := Vector2i(x, z)
					row += "A" if c == ca else ("B" if c == cb else ("#" if grid.is_point_solid(c) else "."))
				print("[GRID] ", row)
			var hits := {}
			for x in range(0, dims.x, 3):
				for z in range(0, dims.y, 3):
					q.transform = Transform3D(Basis(), Vector3(lo.x + (x + 0.5) * CELL, floor_y + 0.95, lo.y + (z + 0.5) * CELL))
					for h in space.intersect_shape(q, 4):
						var col: Object = h.get("collider")
						if col is Node:
							hits[(col as Node).name] = int(hits.get((col as Node).name, 0)) + 1
			print("[GRID] blockers: ", hits)
		return [Vector3(b.x, 0.0, b.z)]
	var out: Array = []
	var prev_dir := Vector2i.ZERO
	for i in range(1, cells.size()):
		var dir := cells[i] - cells[i - 1]
		if dir != prev_dir and i > 1:
			var c := cells[i - 1]
			out.append(Vector3(lo.x + (c.x + 0.5) * CELL, 0.0, lo.y + (c.y + 0.5) * CELL))
		prev_dir = dir
	out.append(Vector3(b.x, 0.0, b.z))
	print("[STORY] uncle grid path %d corners: %s" % [out.size(), str(out)])
	return out


## The house doors a walk from `start` along `path` (same-floor points) passes through (within 0.9 m of a segment).
func _doors_on_path(start: Vector3, path: Array) -> Array:
	var out: Array = []
	var pts: Array = [Vector2(start.x, start.z)]
	for p in path:
		pts.append(Vector2((p as Vector3).x, (p as Vector3).z))
	for d in get_tree().get_nodes_in_group("door"):
		var dn := d as Node3D
		if dn == null or not dn.has_method("open") or absf(dn.global_position.y - start.y) > 2.5 or dn.is_in_group("front_door"):
			continue
		var dp := Vector2(dn.global_position.x, dn.global_position.z)
		for i in range(pts.size() - 1):
			if Geometry2D.get_closest_point_to_segment(dp, pts[i], pts[i + 1]).distance_to(dp) < 0.9:
				out.append(dn)
				break
	return out


func _yaw_for_dir(d: Vector3) -> float:
	return rad_to_deg(atan2(-d.z, d.x))

## Walk the Uncle along XZ waypoints (floor height comes from real collision), then turn to final_yaw.
func _uncle_walk_path(points: Array, final_yaw: float, on_done: Callable = Callable()) -> void:
	if uncle_actor == null:
		if on_done.is_valid():
			on_done.call_deferred()   # [20 Nov audit] an awaiting _uncle_walk_wait must not hang forever
		return
	if _uncle_walk_tw != null and _uncle_walk_tw.is_valid():
		_uncle_walk_tw.kill()
	_uncle_wake_pose()
	_uncle_snap_ground = true
	_play_uncle_anim("walk", 0.2)
	var tw := create_tween()
	_uncle_walk_tw = tw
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
			if _uncle_anim:
				_uncle_anim.speed_scale = 0.72 if explicit_y else 1.0   # the legs slow with him on the stairs
			if explicit_y:
				from_y[0] = uncle_actor.global_position.y
		)
		# stairs: slower, and a small dip at each tread (one ~0.2 m step per beat) instead of one straight slide
		var stair_steps: int = maxi(1, roundi(absf(target.y - uncle_actor.global_position.y) / 0.2)) if explicit_y else 0
		tw.tween_method(func(w: float) -> void:
			var q := from_xz.lerp(to_xz, w)
			uncle_actor.global_position.x = q.x
			uncle_actor.global_position.z = q.y
			if explicit_y:
				var bob := 0.035 * (1.0 - absf(cos(w * float(stair_steps) * PI)))
				uncle_actor.global_position.y = lerpf(float(from_y[0]), to_y, w) - bob
		, 0.0, 1.0, dist / (UNCLE_WALK_SPEED * (0.7 if explicit_y else 1.0)))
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
	if _uncle_skeleton != null and not _uncle_skeleton.has_node("PoseFade"):
		PoseFade.install(_uncle_skeleton)   # records his final pose so a released pose can melt away
	for a in [uncle_actor, officer_actor]:
		if a != null and is_instance_valid(a):
			var b := _ensure_actor_collider(a)
			# (not during the doorway greeting: he stands in the door frame until he steps aside)
			b.collision_layer = 16 if (a.is_visible_in_tree() and current_stage >= StoryStage.ENTER_HOUSE and not a.has_meta("walk_through")) else 0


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
	_apply_uncle_seated_pose(DINNER_BASE)


func _uncle_act_gesture(gesture: String) -> void:
	if uncle_actor == null:
		return
	if _uncle_is_seated and _uncle_skeleton:
		var target: Dictionary = DINNER_BASE.duplicate()
		var hold := 0.5
		if gesture == "nod":
			target["head_x"] = DINNER_BASE["head_x"] + 14.0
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
				_apply_uncle_seated_pose(_lerp_pose(DINNER_BASE, target, w))
		, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_SINE)
		tw.tween_interval(hold)
		tw.tween_method(func(w: float) -> void:
			if _uncle_is_seated:
				_apply_uncle_seated_pose(_lerp_pose(target, DINNER_BASE, w))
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
	_play_uncle_motif(false)
	set_objective("Eat.")

	_dinner_sequence()


func _dinner_sequence() -> void:
	await get_tree().create_timer(1.0).timeout
	_talk_cam_on(_uncle_head_pos, 58.0)
	_play_cutlery_sfx()
	_uncle_act_gesture("nod")
	await _say("res://assets/audio/voice/uncle_dinner_line1.wav", "Chachu Nadeem", "Eat, beta, eat. Look how thin you've gotten. Your mother called on Sunday—sounded worn out. She worries too much.", 6.2)
	_talk_cam_off()
	await _await_bite(0)          # the player eats: a bite between every exchange (and the talk breathes)
	_talk_cam_on(_uncle_head_pos, 58.0)
	await _say("res://assets/audio/voice/aarav_dinner_line1.wav", "Noor", "She's okay, Chachu. Just busy at home. Sends her salam.", 3.0, 0.5)
	_play_cutlery_sfx()
	_uncle_act_gesture("serve")
	await _say("res://assets/audio/voice/uncle_dinner_line2.wav", "Chachu Nadeem", "Good, good. The mutton's from downstairs, the cold room. Dadi's recipe. Nothing goes to waste in this house.", 6.6)
	_talk_cam_off()
	await _await_bite(1)
	_talk_cam_on(_uncle_head_pos, 58.0)
	# the window's payoff (100x plan, item 1): only when Noor really saw the man in the gable window on arrival.
	# Caption-only until the voice is recorded (empty path).
	if bool(Engine.get_meta("saw_window_figure", false)):
		await _say("", "Noor", "Chachu... when the car pulled in, were you upstairs? Someone was standing at the window.", 3.6, 0.6)
		await _say("", "Chachu Nadeem", "Upstairs? No, beta. I was in the kitchen all evening.", 3.4, 0.9)
	_uncle_act_gesture("nod")
	await _say("res://assets/audio/voice/uncle_dinner_line3.wav", "Chachu Nadeem", "Gulgasht is quiet at night. No one looks into anyone else's business. No one asks questions. People should stay where they belong.", 5.7)
	_talk_cam_off()
	await _await_bite(2)
	_talk_cam_on(_uncle_head_pos, 58.0)
	await _say("res://assets/audio/voice/uncle_dinner_finish.wav", "Chachu Nadeem", "Take your time. Go up when you're done. Your room's ready. You'll sleep deep tonight.", 5.4, 0.2)
	_talk_cam_off()
	_conclude_dinner_scene()


## Eating at dinner: "Take a bite" on Noor's plate; each bite takes a third of the food, a spoon clink, the head dips
## to the plate and back. Waits up to 14 s (then Chachu's look is enough of a prompt - the bite happens anyway).
var _bite_done := false

func _await_bite(i: int) -> void:
	var portion: Node3D = null
	var best := INF
	for n in get_parent().find_children("ServedDinner*", "Node3D", true, false):
		var d := (n as Node3D).global_position.distance_to(Vector3(8.2, 1.5, -6.89))
		if d < best and not String(n.name).ends_with("Chachu"):
			best = d
			portion = n as Node3D
	if portion == null:
		await get_tree().create_timer(1.2).timeout
		return
	_bite_done = false
	var ia: Node = _create_interactable("DinnerBite", portion.global_position + Vector3(0, 0.06, 0), Vector3(0.5, 0.3, 0.5), "Take a bite", func() -> void: _bite_done = true)
	ia.remove_meta("enabled_at")
	ia.set_meta("hand_reach", true)
	var t := 0.0
	while not _bite_done and t < 14.0:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	if is_instance_valid(ia):
		ia.queue_free()
	# the bite: head dips to the plate, a spoon clink, the portion gets smaller
	if player != null and "_pitch" in player:   # the controller owns the head pitch: dip it through its own value
		var p0: float = float(player.get("_pitch"))
		var tw := create_tween()
		tw.tween_property(player, "_pitch", p0 - deg_to_rad(10.0), 0.35).set_trans(Tween.TRANS_SINE)
		tw.tween_property(player, "_pitch", p0, 0.6).set_trans(Tween.TRANS_SINE).set_delay(0.5)
	_play_cutlery_sfx()
	var left := 1.0 - float(i + 1) / 3.0
	var shrink := create_tween()
	shrink.tween_property(portion, "scale", Vector3(maxf(left, 0.08), maxf(left, 0.25), maxf(left, 0.08)), 0.5)
	if i == 2:
		show_subtitle("Noor", "...It's good, Chachu.", 1.8)
	await get_tree().create_timer(1.4).timeout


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
	show_subtitle("Noor", "Thank you, Chachu.", 2.5)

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
		l.light_energy = 1.1
		l.omni_range = 5.5
		l.omni_attenuation = 1.3
		l.shadow_enabled = false
		l.set_meta("atm_tamed", true)   # balanced for both renderers already (atmosphere.gd must not dim it again)
		get_parent().add_child(l)
		l.global_position = Vector3(8.4, 1.9, -2.23)
		# the picture changes: the glow on the walls and ceiling breathes and flickers with it
		var tick := Timer.new()
		tick.wait_time = 0.15
		tick.autostart = true
		l.add_child(tick)
		tick.timeout.connect(func() -> void:
			tick.wait_time = randf_range(0.08, 0.35)
			l.light_energy = 1.1 * randf_range(0.75, 1.2)
			l.light_color = Color(0.55, 0.7, 1.0).lerp(Color(0.9, 0.85, 0.8), randf() * 0.35))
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
	if not uncle_actor.has_meta("sleep_tex"):   # Argon: in bed without his boots (the wake pose puts them back)
		uncle_actor.set_meta("sleep_tex", true)
		preload("res://scripts/characters/character_appearance.gd").apply(uncle_actor, "res://assets/characters/uncle/uncle_sleep.png")
	var q1 := Quaternion(Basis(Vector3(0, 0, 1), -PI * 0.5) * Basis(Vector3.UP, PI))   # face up, head toward +X
	uncle_actor.global_transform = Transform3D(Basis(q1), UNCLE_BED_LIE)
	_uncle_blanket_on()
	# asleep, not a standing idle laid flat: a hand on the belly, knees a little up, slow breaths (scripts/characters/sleep_pose.gd)
	if _uncle_skeleton != null and _uncle_skeleton.get_node_or_null("SleepPose") == null:
		var sp: SkeletonModifier3D = (load("res://scripts/characters/sleep_pose.gd") as GDScript).new()
		sp.name = "SleepPose"
		sp.set("hand_on_belly", "Right")
		sp.set("head_turn_deg", -14.0)
		sp.set("breath_period", 5.2)
		_uncle_skeleton.add_child(sp)


## Argon's razai (a quilted Pakistani blanket, 1.92 m, head end +X like him) over Chachu in bed. A child of him, so it
## goes when he is hidden (the blackout: his bed is empty and cold) and is thrown off when he gets up.
func _uncle_blanket_on() -> void:
	const PATH := "res://assets/props/bedding/blanket_draped.glb"
	if uncle_actor == null or uncle_actor.get_node_or_null("Razai") != null or not ResourceLoader.exists(PATH):
		return
	var b := (load(PATH) as PackedScene).instantiate() as Node3D
	b.name = "Razai"
	uncle_actor.add_child(b)
	# [20 Nov] from his body, not a ray: the bed's collision box tops out at 5.05, 30 cm over the mattress, and the razai
	# floated there. Lying, his hips sit at the root height (4.68); the razai's top (0.237 m over its pivot) lands just
	# over his belly and its edges hang to the mattress.
	var mid := Vector3(UNCLE_BED_LIE.x + 0.55, UNCLE_BED_LIE.y, UNCLE_BED_LIE.z)   # feet to chest (his head is at +X)
	var top: float = UNCLE_BED_LIE.y + 0.15 - 0.237
	b.global_transform = Transform3D(Basis.IDENTITY, Vector3(mid.x, top, mid.z))   # the import already runs along X, his length (the old quarter turn laid it across him)
	for mi in b.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _uncle_wake_pose() -> void:
	if is_instance_valid(uncle_actor) and uncle_actor.get_node_or_null("Razai") != null:
		var rz := uncle_actor.get_node("Razai")
		rz.name = "RazaiGone"   # renamed first: a new one may be laid this same frame
		rz.queue_free()   # he throws the razai off when he gets up
	if is_instance_valid(uncle_actor) and uncle_actor.has_meta("sleep_tex"):   # boots back on when he gets up
		uncle_actor.remove_meta("sleep_tex")
		preload("res://scripts/characters/character_appearance.gd").apply(uncle_actor, "res://assets/characters/Uncle_Nadeem_baked.png")
	if _uncle_skeleton != null:
		var sp := _uncle_skeleton.get_node_or_null("SleepPose")
		if sp != null:
			sp.queue_free()
			_uncle_skeleton.remove_child(sp)


## The TV evening: he waits standing by the sofa with the news on, tells you to sit, and only lowers himself onto the sofa
## after you have sat down (no cut to him already seated). At bedtime he gets up properly before the cut upstairs.
const PLAYER_SOFA_SEAT := Vector3(7.15, 0.6114, -4.0)
const PLAYER_SOFA_STAND := Vector3(7.15, 0.6114, -3.15)
var sofa_interactable: StaticBody3D = null
var _player_on_sofa := false

## Developer, 16 Nov: no blackout after dinner. He gets up from the table, walks round to the sofa (a collision-planned
## route), picks the remote off the arm, sits, switches the news on, pats the cushion beside him and calls Noor over.
## On the sofa he turns to Noor when he talks (not to the TV), and Noor can ask him a few things.
func _tv_sequence() -> void:
	if uncle_actor == null:
		return
	var y := uncle_actor.global_position.y
	var near_sofa := Vector2(uncle_actor.global_position.x - SOFA_STAND_SPOT.x, uncle_actor.global_position.z - SOFA_STAND_SPOT.z).length() < 2.5
	if near_sofa:
		# a Continue in the middle of the evening: he is already by the sofa (no walk back round the dinner table)
		_uncle_wait_by_sofa()
		await _uncle_sit_on_sofa(true)
		_turn_on_tv_screen()
	else:
		var back := Vector3(UNCLE_SEAT_ROOT.x, y, UNCLE_SEAT_ROOT.z + 1.0)   # step out sideways first: straight back runs through the chair
		var route: Array = [back]
		route.append_array(_plan_walk_path(back, REMOTE_SPOT))
		await _uncle_walk_wait(route, -90.0)
		await _uncle_take_remote()
		var r2: Array = _plan_walk_path(Vector3(REMOTE_SPOT.x, y, REMOTE_SPOT.z), SOFA_STAND_SPOT)
		await _uncle_walk_wait(r2, -90.0)
		await _uncle_sit_on_sofa(true)
		await _uncle_press_remote(_turn_on_tv_screen)
	# the pat: he leans toward the empty cushion on his right (Noor's seat) and pats it twice
	_sofa_turn_to_noor(true)
	await _uncle_pat_cushion()
	set_objective("Sit on the sofa.")
	_player_on_sofa = false
	if sofa_interactable == null:
		sofa_interactable = _create_interactable("SofaInteractable", PLAYER_SOFA_SEAT + Vector3(0, 0.5, 0), Vector3(1.1, 1.0, 1.0), "Sit on the Sofa", _on_player_sit_sofa)
	else:
		sofa_interactable.call("set_enabled", true)
	await _say("res://assets/audio/voice/uncle_sofa_pat.wav", "Chachu Nadeem", "Come, beta. Sit here. News is starting.", 3.6, 0.2)
	var waited := 0.0
	while not _player_on_sofa and is_inside_tree():
		await get_tree().create_timer(0.5).timeout
		waited += 0.5
		if is_equal_approx(waited, 14.0) or is_equal_approx(waited, 40.0):
			_uncle_pat_cushion()
			show_subtitle("Chachu Nadeem", "Noor. Come sit with me.", 2.6)
	await get_tree().create_timer(0.6).timeout
	set_objective("")
	_talk_cam_on(_uncle_head_pos, 56.0)
	await _say("res://assets/audio/voice/uncle_tv_line1.wav", "Chachu Nadeem", "Sit, beta. Let's see what chaos the world's in today.", 4.0, 0.2)
	_talk_cam_off()
	_sofa_turn_to_noor(false)
	await _say("res://assets/audio/voice/tv_news_bulletin_n2.wav", "TV Anchor", "Police have asked residents of Gulgasht Colony, Multan to lock their doors after dark. Two people have been missing since Tuesday. Anyone with information should contact the nearest police station.", 9.5, 0.5)
	_sofa_turn_to_noor(true)
	_talk_cam_on(_uncle_head_pos, 56.0)
	await _say("res://assets/audio/voice/uncle_tv_react.wav", "Chachu Nadeem", "Missing. People vanish everywhere. Wander off without a word. They turn up... or they don't.", 6.2, 0.3)
	_talk_cam_off()
	await _sofa_conversation()
	_talk_cam_on(_uncle_head_pos, 56.0)
	_play_voice_line("res://assets/audio/voice/uncle_bedtime_n2.wav", "Chachu Nadeem", "Heading up now, Noor. These old knees... Bolt the front door before you sleep. Hear any creaks tonight—it's just old wood settling.", 7.2)
	await get_tree().create_timer(4.2).timeout
	_talk_cam_off()
	await _uncle_press_remote(_turn_off_living_tv)
	await _uncle_stand_from_sofa()
	_play_uncle_anim("guest_idle", 0.4)
	var wait_cap := 0.0
	while _audio_dialogue != null and _audio_dialogue.playing and is_inside_tree() and wait_cap < 8.0:
		await get_tree().create_timer(0.2).timeout
		wait_cap += 0.2
	await get_tree().create_timer(0.35).timeout
	_player_leave_sofa()
	_advance_to_bedtime()


## Seated on the sofa, he turns his shoulders and head to Noor (on his right, at -X) or back to the TV.
func _sofa_turn_to_noor(on: bool) -> void:
	if uncle_actor == null or not _uncle_is_seated:
		return
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(uncle_actor, "rotation_degrees:y", SOFA_SEAT_YAW - 42.0 if on else SOFA_SEAT_YAW, 0.8)
	var base: Dictionary = _uncle_pose_cur if not _uncle_pose_cur.is_empty() else SEATED_BASE
	var look := base.duplicate()
	look["head_y"] = -46.0 if on else 0.0
	look["head_x"] = -2.0
	_uncle_pose_to(look, 0.8)


## Two pats on the cushion beside him: lean right, the hand down onto the seat, up, down, back.
func _uncle_pat_cushion() -> void:
	if uncle_actor == null or not _uncle_is_seated:
		return
	var base: Dictionary = (_uncle_pose_cur if not _uncle_pose_cur.is_empty() else SEATED_BASE).duplicate()
	var reach := base.duplicate()
	reach["r_arm_x"] = -8.0
	reach["r_arm_z"] = 38.0
	reach["r_fore_x"] = -18.0
	reach["spine_x"] = 9.0
	reach["head_y"] = -40.0
	await _uncle_pose_to(reach, 0.55)
	var up := reach.duplicate()
	up["r_fore_x"] = -40.0
	for k in 2:
		await _uncle_pose_to(up, 0.16)
		await _uncle_pose_to(reach, 0.14)
		_play_sfx_file("res://assets/audio/sfx/house/sofa_pat.ogg", -8.0)
	await _uncle_pose_to(base, 0.5)


## A short talk on the sofa: up to three questions, or "just watch the news". Waits 14 s at most for each pick.
const SOFA_TALK := [
	["aarav_sofa_q_alone", "Do you live here all by yourself now, Chachu?", "uncle_sofa_a_alone", "Alone? No, beta. This house is never empty."],
	["aarav_sofa_q_dadi", "Chachu, do you still have Dadi's photo album?", "uncle_sofa_a_dadi", "Upstairs. Everything stays where it belongs. Nothing ever leaves this house."],
	["aarav_sofa_q_missing", "Heard on the car radio earlier... people have gone missing around here?", "uncle_sofa_a_missing", "The news always blows things out of proportion. Watch—let's see what they say."],
]

func _sofa_conversation() -> void:
	var left: Array = SOFA_TALK.duplicate()
	while not left.is_empty() and is_inside_tree():
		var pick: int = await _sofa_choice(left)
		if pick < 0:
			return
		var q: Array = left[pick]
		left.remove_at(pick)
		await _say("res://assets/audio/voice/%s.wav" % String(q[0]), "Noor", String(q[1]), 3.0, 0.2)
		_sofa_turn_to_noor(true)
		_talk_cam_on(_uncle_head_pos, 56.0)
		await _say("res://assets/audio/voice/%s.wav" % String(q[2]), "Chachu Nadeem", String(q[3]), 3.6, 0.4)
		_talk_cam_off()


signal _sofa_picked(i: int, tok: int)
var _sofa_tok := 0


## A one-shot sound from a file, when it exists (new sounds arrive from Hydrogen).
func _play_sfx_file(path: String, db: float) -> void:
	if not ResourceLoader.exists(path):
		return
	_audio_sfx.stream = load(path) as AudioStream
	_audio_sfx.volume_db = db
	_audio_sfx.play()

## The question buttons (bottom of the screen, the game keeps running): returns the index, or -1 for "watch the news" / no pick.
func _sofa_choice(opts: Array) -> int:
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	var prev_mouse := Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BEGIN
	col.offset_bottom = -150.0
	col.add_theme_constant_override("separation", 8)
	layer.add_child(col)
	var dp: float = preload("res://scripts/ui/mobile_controls.gd").dp_scale(get_viewport().get_visible_rect().size)
	var UIk := preload("res://scripts/ui/chilla_ui.gd")
	_sofa_tok += 1
	var tok := _sofa_tok
	var first: Button = null
	for i in opts.size() + 1:
		var txt := String((opts[i] as Array)[1]) if i < opts.size() else "(Just watch the news)"
		var b: Button = UIk.button(txt, int(17.0 * dp), false)
		b.custom_minimum_size = Vector2(minf(640.0 * dp, get_viewport().get_visible_rect().size.x - 32.0), maxf(48.0, 44.0 * dp))
		var idx := i if i < opts.size() else -1
		b.pressed.connect(func() -> void: _sofa_picked.emit(idx, tok))
		col.add_child(b)
		if first == null:
			first = b
	if first != null:
		first.grab_focus.call_deferred()
	var wait := 1.0 if not OS.get_cmdline_user_args().is_empty() else 14.0
	var timer := get_tree().create_timer(wait)
	timer.timeout.connect(func() -> void: _sofa_picked.emit(-1, tok))
	var got := -1
	while is_inside_tree():
		var res: Array = await _sofa_picked
		if int(res[1]) == tok:
			got = int(res[0])
			break
	layer.queue_free()
	Input.mouse_mode = prev_mouse
	return got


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


var _tv_bulletin_playing := false
var _bedroom_tv_audio: AudioStreamPlayer3D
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
	if _living_tv_on:
		_turn_off_living_tv()
	if _tv_bulletin_playing and _audio_dialogue.playing:
		_audio_dialogue.stop()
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
	if _living_tv_on:
		return
	if _tv_bulletin_playing and _audio_dialogue.playing:
		return
	if not is_instance_valid(_bedroom_tv_audio):
		_bedroom_tv_audio = AudioStreamPlayer3D.new()
		_bedroom_tv_audio.name = "BedroomTVSound"
		_bedroom_tv_audio.stream = RecordedSFX.stream("tv_static_loop")
		_bedroom_tv_audio.bus = "Ambient"
		_bedroom_tv_audio.unit_size = 4.0
		_bedroom_tv_audio.max_distance = 13.0
		add_child(_bedroom_tv_audio)
		_bedroom_tv_audio.global_position = Vector3(7.3, 5.3, -1.54)
	_bedroom_tv_audio.volume_db = -26.0
	_bedroom_tv_audio.pitch_scale = 1.0
	if not _bedroom_tv_audio.playing and _bedroom_tv_audio.stream != null:
		_bedroom_tv_audio.play()


func _bedroom_tv_static() -> void:
	var tv := _bedroom_tv()
	if is_instance_valid(_bedroom_tv_audio) and _bedroom_tv_audio.playing:
		_bedroom_tv_audio.volume_db = -2.0   # the signal drops: static, loud
		_bedroom_tv_audio.pitch_scale = 1.15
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
	if is_instance_valid(_bedroom_tv_audio):
		_bedroom_tv_audio.stop()
	var l := get_parent().get_node_or_null("BedroomTVLight")
	if l != null:
		l.queue_free()


func _turn_on_tv_screen() -> void:
	if _bedroom_tv_active:
		_bedroom_tv_dead()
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
const UNCLE_BED_LIE := Vector3(5.70, 4.68, -11.84)   # feet end; the headboard is at +X, so he lies with his head toward +X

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
		_clear_dinner_table()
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
	_play_voice_line("res://assets/audio/voice/aarav_hungry_v3.wav", "Noor", "Half past eleven. Barely touched that meat—tasted weirdly sweet. I'll grab something from the fridge and sleep.", 4.8)
	set_objective("Find something to eat in the kitchen.")

	if fridge_interactable and fridge_interactable.has_method("set_enabled"):
		fridge_interactable.set_meta("story_fridge", true)
		fridge_interactable.set_meta("ambient", false)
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
	appliances.call("apply_state", fridge_door_open, 0 if micro_state >= MEAL_EATEN else micro_state, food_container_mesh)
	if _has_food_container and not _food_heated and micro_state <= 1:
		_hold_food(true)
	_micro_refresh()


## One prompt: short cut, the leftovers are in your hands, the fridge is shut again.
# ---- the fridge as a place to look (Resident Evil style): open it any time, its light comes on, the things inside
# can be examined - a few lines from Noor each. The story's "Take Leftovers" moment takes the same interactable over.
const FRIDGE_LOOKS := [
	["res://assets/interior/props/pot.glb", Vector3(-0.13, -0.29, -0.18), 0.55, "A steel pot. Salan, with a skin of fat on top. Still smells of cloves."],
	["res://assets/interior/props/cup.glb", Vector3(-0.13, 0.135, 0.22), 0.8, "Milk. It went sour days ago. He never throws anything away."],
	["res://assets/interior/props/box2.glb", Vector3(-0.13, 0.135, -0.16), 0.32, "A steel tiffin box, wrapped in a plastic bag. A name scratched on the lid... 'Bilal'."],
	["res://assets/interior/props/plate2.glb", Vector3(-0.13, 0.515, 0.0), 0.75, "A plate with a cloth over it. I don't want to know."],
]
var _fridge_looks: Array[Node] = []
var _freezer_ia: Node = null
const FOOD_HOLD_POS := Vector3(0.17, -0.27, -0.5)   # the bowl in Noor's hands, low in front of him


## The leftovers in Noor's hands (developer, 16 Nov: "take them from the fridge in hand"): the bowl rides with the camera.
func _hold_food(on: bool) -> void:
	if food_container_mesh == null or player == null:
		return
	var cam := player.get_node_or_null("Head/Camera3D") as Node3D
	if cam == null:
		return
	if not on:
		if food_container_mesh.get_parent() == cam:
			var g0 := food_container_mesh.global_transform
			cam.remove_child(food_container_mesh)
			add_child(food_container_mesh)
			food_container_mesh.global_transform = g0
		return
	var g := food_container_mesh.global_transform
	if food_container_mesh.get_parent() != null:
		food_container_mesh.get_parent().remove_child(food_container_mesh)
	cam.add_child(food_container_mesh)
	food_container_mesh.global_transform = g
	food_container_mesh.visible = true
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(food_container_mesh, "position", FOOD_HOLD_POS, 0.55)
	tw.tween_property(food_container_mesh, "rotation", Vector3(deg_to_rad(12.0), 0.0, 0.0), 0.55)

func _fridge_ambient() -> void:
	if fridge_interactable == null or current_stage >= StoryStage.GAME_COMPLETED:
		return
	_ensure_appliances()
	if appliances == null:
		return
	var inside := appliances.get_node_or_null("FridgeInterior") as Node3D
	if inside != null and _fridge_looks.is_empty():
		for e in FRIDGE_LOOKS:
			var ps := load(String(e[0])) as PackedScene
			if ps == null:
				continue
			var item := ps.instantiate() as Node3D
			inside.add_child(item)
			item.position = e[1]
			item.scale = Vector3.ONE * float(e[2])
			var line: String = e[3]
			var ia: Node = _create_interactable("FridgeLook", inside.global_transform * (e[1] as Vector3) + Vector3(0, 0.08, 0), Vector3(0.28, 0.22, 0.28), "Examine", func() -> void:
				show_subtitle("Noor", line, 4.0))
			ia.remove_meta("enabled_at")
			ia.set_meta("hand_reach", true)
			ia.call("set_enabled", false)
			_fridge_looks.append(ia)
	if _freezer_ia == null and appliances.get("freezer_door") != null:
		_freezer_ia = _create_interactable("FreezerInteractable", Vector3(8.5, 2.42, -9.24), Vector3(0.3, 0.5, 0.8), "Open the Freezer", func() -> void:
			var open := not bool(appliances.get("freezer_open"))
			appliances.call("set_freezer", open)
			_freezer_ia.set_meta("prompt", "Close the Freezer" if open else "Open the Freezer"))
		_freezer_ia.remove_meta("enabled_at")
		_freezer_ia.set_meta("ambient", true)
		_freezer_ia.call("set_enabled", true)
	if fridge_interactable.has_meta("story_fridge"):
		return
	fridge_interactable.set_meta("prompt", "Close the Fridge" if fridge_door_open else "Open the Fridge")
	fridge_interactable.set_meta("ambient", true)
	fridge_interactable.set_meta("callback", func() -> void:
		fridge_door_open = not fridge_door_open
		appliances.call("set_fridge", fridge_door_open, true)
		for ia in _fridge_looks:
			if is_instance_valid(ia):
				ia.call("set_enabled", fridge_door_open)
		fridge_interactable.set_meta("prompt", "Close the Fridge" if fridge_door_open else "Open the Fridge"))
	fridge_interactable.call("set_enabled", true)


func _on_fridge_take_leftovers() -> void:
	get_tree().create_timer(2.2, false).timeout.connect(_overhead_steps)
	if fridge_interactable and fridge_interactable.has_method("set_enabled"):
		fridge_interactable.call("set_enabled", false)
	_ensure_appliances()
	_play_latch_click_sfx()
	# the fridge opens and you SEE the bowl of leftovers on the shelf - then (a cut) it is in your hands
	if food_container_mesh == null:
		food_container_mesh = _create_food_container_mesh()
		add_child(food_container_mesh)
	var inside := appliances.get_node_or_null("FridgeInterior") as Node3D if appliances != null else null
	if inside != null:
		food_container_mesh.global_position = inside.global_transform * Vector3(-0.13, -0.27, 0.12)
		food_container_mesh.visible = true
		appliances.call("set_fridge", true, true)
		fridge_door_open = true
		await get_tree().create_timer(1.0).timeout
	_has_food_container = true
	if food_container_mesh == null:
		food_container_mesh = _create_food_container_mesh()
		add_child(food_container_mesh)
	_play_cutlery_sfx()
	_hold_food(true)
	await get_tree().create_timer(0.7).timeout
	if appliances != null:
		appliances.call("set_fridge", false, true)
	fridge_door_open = false
	await get_tree().create_timer(0.5).timeout
	_play_door_shut_sfx()
	show_subtitle("Noor", "Cold dal and rice. It'll do.", 2.8)
	for ia in _fridge_looks:
		if is_instance_valid(ia):
			ia.call("set_enabled", false)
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
		0: return "Open the Microwave"
		1: return "Put the Leftovers In" if _has_food_container and not _food_heated else "Close the Microwave"
		2: return "Close the Microwave"
		3: return "Start the Microwave"
		5: return "Open the Microwave"
		6: return "Take the Heated Food"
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
	if before == 6 and not _food_heated:
		# the hot bowl comes out into Noor's hands, then the choice
		micro_state = int(appliances.call("interact_microwave", false))
		_hold_food(true)
		_play_cutlery_sfx()
		await get_tree().create_timer(0.6).timeout
		_on_oven_retrieve()
		_micro_refresh()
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
	# he comes by patrol car: it drives up Briar Lane with the bar flashing, stops at the kerb, he gets out
	officer_actor.visible = false
	if _police_car == null or not is_instance_valid(_police_car):
		_police_car = (load("res://scripts/world/police_car.gd") as GDScript).new() as Node3D
		get_parent().add_child(_police_car)
		show_subtitle("Noor", "Headlights... and red and blue. Police?", 3.0)
		await _police_car.call("drive_in", POLICE_CAR_FROM, POLICE_CAR_STOP, 7.5)
		await get_tree().create_timer(0.8).timeout
		_police_car.call("door_open")
		await get_tree().create_timer(0.7).timeout
	var out_at: Vector3 = _police_car.call("driver_point")
	officer_actor.visible = true
	officer_actor.global_position = Vector3(out_at.x, 0.40, out_at.z)
	officer_actor.rotation_degrees = Vector3(0, _yaw_for_dir(Vector3(2.04, 0.40, 6.0) - out_at), 0)
	officer_actor.call("play", "walk", 0.1)
	var path := [Vector3(2.04, 0.40, 6.0), Vector3(2.04, 0.40, 2.3), Vector3(2.04, 0.75, 1.4), Vector3(2.04, 0.74, -0.45)]
	var tw := create_tween()
	var prev: Vector3 = officer_actor.global_position
	for p in path:
		var dur: float = maxf(0.4, Vector2(p.x - prev.x, p.z - prev.z).length() / 1.45)
		tw.tween_property(officer_actor, "global_position", p, dur)
		prev = p
	tw.tween_callback(func() -> void:
		officer_actor.call("play", "idle", 0.3)
		_play_police_knock_sfx()
		# the knock is the Act 2 scare: the house goes quiet around it and Noor only speaks after a beat (pacing research 6)
		_silence_before_reveal(4.0)
		get_tree().create_timer(2.4).timeout.connect(func() -> void:
			if current_stage == StoryStage.POLICE_ENCOUNTER:
				show_subtitle("Noor", "Police at the door... at this hour?", 3.0))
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


## Farhan's patrol car: in along Briar Lane (in front of the house), stopping at the kerb by the path.
const POLICE_CAR_FROM := Vector3(-48.0, 0.32, 13.2)
const POLICE_CAR_STOP := Vector3(1.0, 0.32, 13.2)
var _police_car: Node3D = null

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
	await _say("res://assets/audio/voice/police_farhan_greet.wav", "Sub-Inspector Farhan Ali", "Assalam-o-Alaikum. Sub-Inspector Farhan Ali, Colony Patrol. Sorry to bother you this late.", 5.0)
	await _say("res://assets/audio/voice/police_farhan_ask.wav", "Sub-Inspector Farhan Ali", "We're checking the houses around Gulgasht Colony. Have you seen anyone or anything unusual tonight?", 6.2)
	await _say("res://assets/audio/voice/aarav_police_reply.wav", "Noor", "No, sir. Just drove in tonight. Staying at my Chachu Nadeem's.", 4.2)
	await _say("res://assets/audio/voice/police_farhan_warn.wav", "Sub-Inspector Farhan Ali", "Nadeem. Right. Is he inside with you right now? ...Never mind. Keep every door deadbolted. If anything feels off, call the police station directly. Not your uncle. Call us.", 6.8)
	await _say("res://assets/audio/voice/aarav_police_thanks.wav", "Noor", "Okay. Thank you, sir.", 2.2)
	await _say("res://assets/audio/voice/police_farhan_farewell.wav", "Sub-Inspector Farhan Ali", "Bolt the door, son. Now.", 2.0, 0.2)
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
		if _police_car != null and is_instance_valid(_police_car):
			# back to his patrol car: in, door shut, and it pulls away down Briar Lane
			var at: Vector3 = _police_car.call("driver_point")
			tw.tween_property(officer_actor, "global_position", Vector3(at.x, 0.40, at.z), 5.0)
			tw.tween_callback(func() -> void:
				officer_actor.visible = false
				officer_actor.call("play", "idle", 0.0)
				if is_instance_valid(_police_car):
					_police_car.call("drive_away"))
		else:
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
		front_door.set("enabled", false)
	if deadbolt_interactable and deadbolt_interactable.has_method("set_enabled"):
		deadbolt_interactable.call("set_enabled", false)

	if front_door and front_door.has_method("close"):
		front_door.call("close")
	_play_door_shut_sfx()
	get_tree().create_timer(0.4).timeout.connect(_play_deadbolt_lock_sfx)
	get_tree().create_timer(1.6).timeout.connect(func() -> void:
		show_subtitle("Noor", "'Is he inside with you right now?' ...Why would he ask that?", 4.0))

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


# These states are outside KitchenAppliances' 0..6 range and already serialized by StoryCheckpoint.
const MEAL_EATEN: int = 10
const MEAL_REFUSED: int = 11
var _food_choice: MealChoicePanel = null
var _food_previous_mouse: int = Input.MOUSE_MODE_CAPTURED
var _food_previous_pause: bool = false
var _food_previous_lock: bool = false

# Adapter for the existing modal Back protocol, shared with the number-wheel lock.
class MealChoicePanel extends CanvasLayer:
	var _ui: Node = null
	var cancel_choice: Callable
	func _ready() -> void:
		_ui = self
		process_mode = Node.PROCESS_MODE_ALWAYS
		add_to_group("back_overlay")
	func _close_lock_ui() -> void:
		cancel_choice.call()
	func _input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			_close_lock_ui()
			get_viewport().set_input_as_handled()

func _on_oven_retrieve() -> void:
	if _food_heated or is_instance_valid(_food_choice):
		return
	if oven_retrieve_interactable != null:
		oven_retrieve_interactable.call("set_enabled", false)
	if oven_interactable != null:
		oven_interactable.call("set_enabled", false)
	_play_latch_click_sfx()
	_food_previous_mouse = Input.mouse_mode
	_food_previous_pause = get_tree().paused
	_food_previous_lock = bool(player.get("cine_lock"))
	player.set("cine_lock", true)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_food_choice = MealChoicePanel.new()
	_food_choice.layer = 130
	_food_choice.cancel_choice = _cancel_food_choice
	add_child(_food_choice)
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Color(0.015, 0.01, 0.01, 0.93)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_food_choice.add_child(backdrop)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_food_choice.add_child(center)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	center.add_child(column)
	var dp: float = preload("res://scripts/ui/mobile_controls.gd").dp_scale(get_viewport().get_visible_rect().size)
	var question: Label = Label.new()
	question.text = I18N.t("The food is warm. The warning is still on your phone.")
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.custom_minimum_size.x = minf(620.0 * dp, get_viewport().get_visible_rect().size.x * 0.78)
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	I18N.style_text(question, I18N.ui_lang(), int(18.0 * dp))
	column.add_child(question)
	for eaten: bool in [true, false]:
		var choice: Button = preload("res://scripts/ui/chilla_ui.gd").button("Eat the leftovers" if eaten else "Leave the food untouched", int(18.0 * dp), false)
		choice.custom_minimum_size.y = maxf(56.0, 52.0 * dp)
		choice.pressed.connect(_choose_food.bind(eaten))
		column.add_child(choice)
		if eaten:
			choice.grab_focus.call_deferred()

func _dismiss_food_choice() -> void:
	if is_instance_valid(_food_choice):
		_food_choice.remove_from_group("back_overlay")
		_food_choice.queue_free()
	_food_choice = null
	get_tree().paused = _food_previous_pause
	Input.mouse_mode = _food_previous_mouse as Input.MouseMode
	if is_instance_valid(player):
		player.set("cine_lock", _food_previous_lock)

func _cancel_food_choice() -> void:
	_dismiss_food_choice()
	# Back leaves a cooked bowl to inspect again; it never silently chooses for the player.
	micro_state = 5
	if appliances != null:
		appliances.call("apply_state", false, 5, food_container_mesh)
	_micro_refresh()

func _choose_food(eaten: bool) -> void:
	if not is_instance_valid(_food_choice):
		return
	_dismiss_food_choice()
	_food_heated = true
	_has_food_container = false
	micro_state = MEAL_EATEN if eaten else MEAL_REFUSED
	current_stage = StoryStage.OVEN_RETRIEVED
	if food_container_mesh != null:
		food_container_mesh.visible = false
	if eaten:
		_say("res://assets/audio/voice/noor_meal_eat.ogg", "Noor", "Just a few mouthfuls. Then bed.", 2.8)
	else:
		_say("res://assets/audio/voice/noor_meal_refuse.ogg", "Noor", "No. I'm not eating this.", 2.2)
	if fridge_interactable != null and fridge_interactable.has_meta("story_fridge"):   # the kitchen chores are over: an ordinary fridge again
		fridge_interactable.remove_meta("story_fridge")
		_fridge_ambient()
	set_objective("Go up to bed.")
	request_story_checkpoint()



# =============================================================================
# SCENE 7 & 8: UPSTAIRS STARTLE & SLEEP
# =============================================================================
func try_bedroom_startle(door_body: Node3D) -> bool:
	if current_stage != StoryStage.OVEN_RETRIEVED or _startle_triggered or player == null or player.global_position.y < 3.6:
		return false
	var leaf: MeshInstance3D = door_body.get_parent() as MeshInstance3D
	if leaf == null or leaf.mesh == null:
		return false
	var center: Vector3 = leaf.to_global(leaf.mesh.get_aabb().get_center())
	if center.y < 3.5 or center.z < -6.0 or player.global_position.distance_to(center) > 3.0:
		return false
	# The bedroom handle resists; the reveal happens behind Noor, never on the stairs.
	_play_latch_click_sfx()
	_trigger_upstairs_startle()
	return true

func _trigger_upstairs_startle() -> void:
	if _startle_triggered or current_stage != StoryStage.OVEN_RETRIEVED:
		return
	_startle_triggered = true
	current_stage = StoryStage.UPSTAIRS_STARTLE

	# Chilla's-Art style: he is suddenly RIGHT THERE in front of Noor in the dark hallway - a sting, the view snaps onto
	# his face (a tight zoom), a beat of silence, then he speaks as if nothing happened.
	if uncle_actor:
		var cam := player.get_node_or_null("Head/Camera3D") as Camera3D if player != null else null
		var spot := Vector3(5.5, 4.06, -9.5)
		if cam != null:
			var fwd := -cam.global_basis.z
			fwd.y = 0.0
			fwd = fwd.normalized() if fwd.length() > 0.05 else Vector3.FORWARD
			# in front if there is room; else beside or behind (the view snaps round to him) - never through a door
			var side := Vector3(-fwd.z, 0, fwd.x)
			var space := cam.get_world_3d().direct_space_state
			var chosen := Vector3.ZERO
			for dirv in [-fwd, side, -side, fwd]:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + (dirv as Vector3) * 1.7, 1 | 16))
				if hit.is_empty():
					chosen = dirv
					break
			if chosen == Vector3.ZERO:
				chosen = fwd
			spot = Vector3(player.global_position.x, player.global_position.y, player.global_position.z) + chosen * 1.1
		_uncle_is_seated = false
		_uncle_pose_cur = {}
		_uncle_pose_hold = false
		_reset_uncle_skeletal_pose(false)   # he appears out of nowhere: no blend from where he was
		uncle_actor.global_position = spot
		uncle_actor.rotation_degrees = Vector3(0, _yaw_for_dir(player.global_position - spot) if player != null else 45.0, 0)
		uncle_actor.visible = true
		_play_uncle_anim("guest_idle", 0.0)
	_play_door_shut_sfx()
	JumpScareFX.sting(self, 0.9)
	JumpScareFX.flash(self, Color(0.35, 0.025, 0.02), 0.045)
	JumpScareFX.shake(player, 0.06, 0.35)
	_talk_cam_on(_uncle_head_pos, 28.0)          # the face, close
	get_tree().create_timer(1.1).timeout.connect(func() -> void:
		_talk_cam_on(_uncle_head_pos, 50.0))     # breathe back out a little
	await get_tree().create_timer(1.4).timeout
	_play_voice_line("res://assets/audio/voice/aarav_hallway_startle_v3.wav", "Noor", "Chachu?! God, you scared me—I thought you were asleep.", 3.2)

	get_tree().create_timer(3.6).timeout.connect(func() -> void:
		_play_voice_line("res://assets/audio/voice/uncle_hallway_reply_n2.wav", "Chachu Nadeem", "I don't sleep much. The house creaks when the rain comes in... when it's hungry. Go to bed, Noor. Stop wandering around in the dark.", 6.4)

		get_tree().create_timer(6.8).timeout.connect(func() -> void:
			_talk_cam_off()
			if uncle_actor:
				# He walks the hall and through his own doorway (the navigation path, never through a wall - developer,
				# 17 Nov), his door shuts behind him, and he is asleep in the proper sleeping pose, not tipped over flat.
				var path := _house_path(uncle_actor.global_position, UNCLE_BED_EDGE)
				var doors := _doors_on_path(uncle_actor.global_position, path)
				for d in doors:
					d.call("open")   # his hand on the handle: the door swings, he never walks through a closed leaf
				# he never shoves Noor along the hall (a body standing in his way was pushed into his room and shut in
				# there - full run 23): no collision while he walks, back on when he is in bed
				uncle_actor.set_meta("walk_through", true)   # _sync_actor_colliders keeps his capsule off
				_uncle_walk_path(path, _yaw_for_dir(UNCLE_BED_EDGE - uncle_actor.global_position), func() -> void:
					if is_instance_valid(uncle_actor):
						uncle_actor.remove_meta("walk_through")
					# his own door only, and only with Noor outside it: never shut her into a room
					var noor_near := player != null and Vector2(player.global_position.x - UNCLE_BED_EDGE.x, player.global_position.z - UNCLE_BED_EDGE.z).length() < 4.0
					for d in doors:
						if is_instance_valid(d) and bool(d.get("is_open")) and not noor_near \
								and (d as Node3D).global_position.distance_to(UNCLE_BED_EDGE) < 4.0:
							d.call("close")
					_play_door_shut_sfx()
					_uncle_place_in_bed())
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
	var phone_ui := get_parent().get_node_or_null("PhoneUI")
	if phone_ui != null:   # no phone while Noor sleeps (PhoneStory hands it back on waking)
		if bool(phone_ui.call("is_open")):
			phone_ui.call("close_phone")
		phone_ui.set("available", false)
		phone_ui.set_meta("asleep_lock", true)

	# Get into bed, drift off, overhead shot of the sleeper (scripts/fx/sleep_sequence.gd); the blackout follows and the same node wakes Arham.
	_sleep_seq = (load("res://scripts/fx/sleep_sequence.gd") as GDScript).new()
	add_child(_sleep_seq)
	if player != null and _fade_rect != null:
		await _sleep_seq.call("play", player, _fade_rect, Callable(self, "_bedroom_tv_on"), func(t: String) -> void: show_subtitle("Noor", t, 3.2))
	else:
		await get_tree().create_timer(2.5).timeout
	# Build the captive house now, while the screen is dark between sleep and the blackout: on a phone this is seconds of
	# work, and doing it when the cellar door opened froze the game mid-play.
	_ensure_captive()
	_start_blackout_sequence()
	var woke_phone := get_parent().get_node_or_null("PhoneUI")
	if woke_phone != null and woke_phone.has_meta("asleep_lock"):   # awake again (3:07): the phone is back
		woke_phone.remove_meta("asleep_lock")
		woke_phone.set("available", true)


var _sleep_seq: Node = null

var _blackout_hidden_lights: Array[Light3D] = []

## Switch off every house lamp (not the player's flashlight, not the faint directional moonlight) and
## leave a very dim cool glow by the bed so the flashlight on the bedside table is findable.
func _seal_front_door() -> void:
	if not is_instance_valid(front_door):
		var doors: Array[Node] = get_tree().get_nodes_in_group("front_door")
		if not doors.is_empty():
			front_door = doors[0]
	if is_instance_valid(front_door):
		front_door.call("lock_for_blackout")
		front_door.set("enabled", false)

func _set_house_lights_for_blackout() -> void:
	# [21 Nov] read by the ambience (the blackout bed), the player (scared breathing) and the moon (atmosphere.gd), but
	# never set: none of them ever reacted to the blackout
	Engine.set_meta("blackout_active", true)
	# [21 Nov] the footsteps that walk behind her in the dark (scripts/systems/follower_steps.gd)
	if get_parent() != null and get_parent().get_node_or_null("FollowerSteps") == null:
		get_parent().add_child((load("res://scripts/systems/follower_steps.gd") as GDScript).new())
	_add_blackout_set_pieces()
	_seal_front_door()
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


func _add_blackout_set_pieces() -> void:
	for beat in [
		["WardrobeHum", "wardrobe_hum"],
		["WarmDinner", "warm_dinner"],
		["TorchPhotos", "torch_photos"],
		["NightCall", "night_call"],
		["LongHideScare", "long_hide_scare"],
	]:
		if has_node(beat[0]):
			continue
		var script := load("res://scripts/systems/%s.gd" % beat[1]) as GDScript
		var node: Node = script.new()
		node.name = beat[0]
		add_child(node)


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
	# the storm (storm.gd) has rained all evening: the blackout is its peak - a downpour, a strike right overhead
	if bool(Engine.get_meta("storm_active", false)):
		Engine.set_meta("storm_intensity", 1.0)
		for n in get_tree().root.find_children("Storm", "Node3D", true, false):
			n.call("refresh_mix")
			n.call("_strike", true)
		return
	if _rain != null or player == null:
		return
	_rain = (load("res://scripts/fx/rain_sheets.gd") as GDScript).new() as Node3D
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
				_play_voice_line("res://assets/audio/voice/aarav_blackout_wake.wav", "Noor", "Power's out. Pitch black... My torch—I left it on the bedside table.", 4.8),
				Callable(self, "_bedroom_tv_static"), Callable(self, "_bedroom_tv_dead"))
			_sleep_seq.queue_free()
			_sleep_seq = null
		else:
			if _fade_rect:
				create_tween().tween_property(_fade_rect, "color:a", 0.0, 2.0)
			if player and player.has_method("set_seated"):
				player.call("set_seated", false)
			_play_voice_line("res://assets/audio/voice/aarav_blackout_wake.wav", "Noor", "Power's out. Pitch black... My torch—I left it on the bedside table.", 4.8)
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

	_play_voice_line("res://assets/audio/voice/aarav_flashlight_found.wav", "Noor", "Got it. Okay... okay.", 2.0)
	set_objective("Try the light switch.")

	if light_switch_interactable and light_switch_interactable.has_method("set_enabled"):
		light_switch_interactable.set_meta("prompt", _light_switch_prompt())
		light_switch_interactable.call("set_enabled", true)
	if window_look_interactable and window_look_interactable.has_method("set_enabled"):
		window_look_interactable.call("set_enabled", true)
	# developer, 16 Nov: he is really out there, at the gate, from now on - seen only by walking up to the window and
	# looking out (the line plays then, not from across the room)
	_window_watch = true
	_window_figure_on()


var _window_watch := false

## The window beat fires when Noor stands at the bedroom window and looks at the figure (or presses E there).
func _tick_window_watch() -> void:
	if not _window_watch or window_looked or player == null:
		return
	var p := player.global_position
	if p.y < 3.6 or Vector2(p.x - 5.44, p.z + 0.35).length() > 2.0:
		return
	var cam := player.get_node_or_null("Head/Camera3D") as Node3D
	if cam == null:
		return
	var to := (WINDOW_FIGURE_POS + Vector3(0, 1.4, 0)) - cam.global_position
	if (-cam.global_transform.basis.z).dot(to.normalized()) > 0.9:
		_on_interact_window_look()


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
	# on the wall above the switch, level, 2.2 m up (wall-mounted tube lights, as in Pakistani homes) - not askew on the
	# sloping attic ceiling. Falls back to the ceiling when there is no wall there.
	var wall_q := PhysicsRayQueryParameters3D.create(Vector3(4.2, 6.1, -3.6), Vector3(4.2, 6.1, -5.6))
	wall_q.collision_mask = 1
	wall_q.hit_back_faces = true
	var wall_hit := player.get_world_3d().direct_space_state.intersect_ray(wall_q)
	if not wall_hit.is_empty():
		var wn := wall_hit["normal"] as Vector3
		if wn.z < 0.0:
			wn = -wn
		# level on the wall (developer, 16 Nov: it hung askew): only the wall's horizontal facing counts
		wn.y = 0.0
		wn = wn.normalized() if wn.length() > 0.2 else Vector3(0, 0, 1)
		# 0.35 m toward the corner: centred on the switch it ran past the end of this short wall, over the doorway
		_tube_fx.call("setup", (wall_hit["position"] as Vector3) + wn * 0.025 + Vector3(-0.35, 0, 0), LIGHT_SWITCH_POS, 4.06, wn, wn)
	else:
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
		show_subtitle("Noor", "Nothing. The power is out. I need my torch first.", 3.0)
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
	_play_voice_line("res://assets/audio/voice/aarav_light_switch_dead.wav", "Noor", "Nothing. Whole colony's power must be out.", 3.5)
	if not window_looked:
		set_objective("Look outside.")


## The bedroom window (Window_frame_011) is centred at x 5.44 and faces +Z; the figure stands centred outside it.
const WINDOW_FIGURE_POS := Vector3(5.6, 0.45, 9.8)
const WINDOW_LOOK_POS := Vector3(5.6, 1.45, 9.8)

## Reference rule: near-silence just before a reveal. Ambient/music drop; voice and SFX stay.
func _silence_before_reveal(hold: float) -> void:
	var audio_mgr := get_node_or_null("/root/Audio")
	if audio_mgr != null and audio_mgr.has_method("silence_window"):
		audio_mgr.call("silence_window", hold)


func _on_interact_window_look() -> void:
	if window_looked:
		return
	window_looked = true
	_window_watch = false
	_silence_before_reveal(2.4)
	# a thin static rising under the silence, cut dead as the lightning shows him (Silent Hill's radio warning, pacing
	# research 8)
	var hiss := AudioStreamPlayer.new()
	hiss.stream = RecordedSFX.stream("tv_static_loop")
	hiss.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	hiss.volume_db = -40.0
	add_child(hiss)
	if hiss.stream != null:
		hiss.play()
		var ht := create_tween()
		ht.tween_property(hiss, "volume_db", -17.0, 1.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		ht.tween_callback(hiss.stop)
		ht.tween_callback(hiss.queue_free)
	else:
		hiss.queue_free()
	# Camera: swing to the window, dip flashlight glare so the wet glass clears, hold through lightning, then return control.
	if player != null:
		create_tween().tween_property(player, "torch_scale", 0.18, 0.25)
		get_tree().create_timer(5.0).timeout.connect(func() -> void:
			if is_instance_valid(player):
				create_tween().tween_property(player, "torch_scale", 1.0, 0.35))
	_talk_cam_on(func() -> Vector3: return WINDOW_LOOK_POS, 44.0)
	get_tree().create_timer(5.2).timeout.connect(_talk_cam_off)
	if window_look_interactable and window_look_interactable.has_method("set_enabled"):
		window_look_interactable.call("set_enabled", false)

	# He is out there: the real Uncle model at the gate, still, lit by one cold street light, for the whole look. Lightning once.
	# When the camera comes back he is gone, and his bed upstairs is empty.
	_window_figure_on()
	get_tree().create_timer(1.6).timeout.connect(_trigger_lightning_flash)
	get_tree().create_timer(2.4).timeout.connect(func() -> void:
		_play_voice_line("res://assets/audio/voice/aarav_window_look.wav", "Noor", "Wait—someone's at the gate. In the rain. Just standing there... staring at the house.", 3.5))
	get_tree().create_timer(5.4).timeout.connect(_window_figure_off)
	current_stage = StoryStage.CHECK_UNCLE_ROOM
	set_objective("Find the cellar key - Chachu's room.")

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
		_window_lamp.light_color = Color(0.72, 0.80, 0.96)
		_window_lamp.light_energy = 5.5
		_window_lamp.omni_range = 10.0
		_window_lamp.shadow_enabled = false
		get_parent().add_child(_window_lamp)
	_window_lamp.global_position = pos + Vector3(0.6, 2.8, 0.9)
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

	_play_voice_line("res://assets/audio/voice/aarav_uncle_room_empty.wav", "Noor", "Chachu? ...Nobody here. Bed's ice cold. Doesn't look like anyone's slept in it all night.", 3.5)
	get_tree().create_timer(4.2).timeout.connect(func() -> void: show_subtitle("Noor", "Even his slippers by the bed are untouched and dusty.", 3.4))

	set_objective("Find the cellar key - Chachu's room.")
	if has_cellar_key:
		get_tree().create_timer(2.5, false).timeout.connect(_trigger_downstairs_crash)


var _last_downstairs := Vector3.INF
var _upstairs_nag_at := -100000


func _trigger_downstairs_crash() -> void:
	if not has_cellar_key or current_stage != StoryStage.CHECK_UNCLE_ROOM:
		return
	current_stage = StoryStage.DOWNSTAIRS_CRASH
	_play_sfx_file("res://assets/audio/sfx/glass_break.tres", -3.0)
	_play_door_shut_sfx()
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

	_play_voice_line("res://assets/audio/voice/aarav_crash_react.wav", "Noor", "What was that? Downstairs... something heavy crashed.", 2.2)
	set_objective("Downstairs. The front door.")

	if chained_door_interactable and chained_door_interactable.has_method("set_enabled"):
		chained_door_interactable.call("set_enabled", true)


func _on_interact_chained_door() -> void:
	current_stage = StoryStage.FRONT_DOOR_CHAINED
	_play_firm_knock_sfx()
	_play_deadbolt_lock_sfx()

	if chained_door_interactable and chained_door_interactable.has_method("set_enabled"):
		chained_door_interactable.call("set_enabled", false)

	_play_voice_line("res://assets/audio/voice/aarav_front_door_chained.wav", "Noor", "Chained... from the outside. Chachu locked me in...", 3.8)
	set_objective("Another way out. The kitchen window.")

	if kitchen_window_interactable and kitchen_window_interactable.has_method("set_enabled"):
		kitchen_window_interactable.call("set_enabled", true)


var _kitchen_latch_attempts: int = 0
var _latch_node: Node3D = null
var _kitchen_leaf: Node3D = null

## The kitchen window's latch, visible: a small rusted lock-bar on the frame that rattles on each try and snaps off on
## the third; the window leaf (the house model's own glass nearest the latch) then swings open.
func _latch_visual(attempt: int) -> void:
	const AT := Vector3(6.80, 1.18, -12.32)
	if _latch_node == null or not is_instance_valid(_latch_node):
		var items := load("res://scripts/systems/escape_items.gd") as GDScript
		var raw: Node3D = items.call("_from_scene", items.get("KIT"), ["Lock_Bar-V2_0"], "") if items != null else null
		_latch_node = items.call("_normalise", raw if raw != null else Node3D.new(), 0.11) if items != null else Node3D.new()
		add_child(_latch_node)
		_latch_node.global_position = AT
		_latch_node.rotation = Vector3(0.0, 0.0, deg_to_rad(90.0))
		# the window leaf: the nearest window / glass mesh of the house model
		var best := 1.4
		var model := get_parent().get_node_or_null("HouseModel")
		if model != null:
			for n in model.find_children("*", "MeshInstance3D", true, false):
				var mi := n as MeshInstance3D
				var nm := String(mi.name).to_lower()
				if mi.mesh == null or not (nm.contains("window") or nm.contains("glass")):
					continue
				var c: Vector3 = mi.global_transform * mi.mesh.get_aabb().get_center()
				if c.distance_to(AT) < best:
					best = c.distance_to(AT)
					_kitchen_leaf = mi
	var shake := create_tween()
	for k in 4:
		shake.tween_property(_latch_node, "rotation:z", deg_to_rad(90.0 + (14.0 if k % 2 == 0 else -14.0) * (1.0 + attempt * 0.5)), 0.05)
	shake.tween_property(_latch_node, "rotation:z", deg_to_rad(90.0), 0.06)
	if player != null:
		JumpScareFX.shake(player, 0.012 * attempt, 0.2)
	if attempt >= 3:
		# it gives: the bar snaps and drops to the floor, the window swings outward
		var drop := create_tween()
		drop.tween_property(_latch_node, "global_position", AT + Vector3(0.05, -0.53, 0.12), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		drop.parallel().tween_property(_latch_node, "rotation:x", 2.6, 0.35)
		if _kitchen_leaf != null and is_instance_valid(_kitchen_leaf):
			var base_rot := _kitchen_leaf.rotation
			create_tween().tween_property(_kitchen_leaf, "rotation:x", base_rot.x - deg_to_rad(55.0), 0.8).set_trans(Tween.TRANS_SINE).set_delay(0.2)

func _on_interact_kitchen_window() -> void:
	if current_stage != StoryStage.FRONT_DOOR_CHAINED:
		return
	# developer, 16 Nov: it is not locked - it slides open on the first try (no forcing a loose latch three times)
	_kitchen_latch_attempts = 3
	_play_latch_click_sfx()
	# Open the real patio leaf before crossing its threshold.
	for candidate: Node in get_tree().get_nodes_in_group("door"):
		if bool(candidate.get("is_sliding")) and not bool(candidate.get("is_open")):
			candidate.call("toggle")
	current_stage = StoryStage.KITCHEN_WINDOW_ESCAPE
	_play_latch_click_sfx()
	_play_door_shut_sfx()

	if kitchen_window_interactable and kitchen_window_interactable.has_method("set_enabled"):
		kitchen_window_interactable.call("set_enabled", false)

	_play_voice_line("res://assets/audio/voice/aarav_kitchen_slide.wav", "Noor", "It's sliding open. Quiet now... not a sound.", 3.2)   # Hydrogen: aarav_kitchen_slide

	# Noor steps through the slid-open door and down into the garden (it is a door: no climb over a sill)
	if player:
		var previous_lock: bool = bool(player.get("cine_lock"))
		player.set("cine_lock", true)
		var floor_y: float = player.global_position.y
		var tw := create_tween()
		# face the opening while the leaf slides (the view turns to the garden, not a slide sideways through the counter)
		var yaw_to: float = player.rotation.y + wrapf(atan2(0.0, 1.0) - player.rotation.y, -PI, PI)   # -Z: out to the garden
		tw.tween_property(player, "rotation:y", yaw_to, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(player, "global_position", Vector3(6.75, floor_y, -12.05), 0.7).set_trans(Tween.TRANS_SINE)
		tw.tween_property(player, "global_position", Vector3(6.7, floor_y, -13.15), 0.9).set_trans(Tween.TRANS_SINE)
		tw.tween_property(player, "global_position", Vector3(6.2, 0.45, -14.50), 0.7).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void:
			if is_instance_valid(player):
				player.set("cine_lock", previous_lock))

	get_tree().create_timer(2.2).timeout.connect(func() -> void:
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
		if not _first_threat_presence:   # the first threat adds no dialogue
			get_tree().create_timer(0.9).timeout.connect(func() -> void: show_subtitle("Noor", "...He was right there.", 2.6))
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
	GoreFX.footprints(root, Vector3(6.75, 4.0, -10.85), Vector3(6.0, 4.0, -9.25), 4)
	var above_headboard := Vector3(7.25, 5.38, -11.85)
	var wall := GoreFX._ray(get_world_3d().direct_space_state, above_headboard, above_headboard + Vector3.RIGHT * 2.6)
	if not wall.is_empty():
		var stain := GoreFX.wall_splat(root, wall["position"], wall["normal"], 0.72, 31)
		if stain != null:
			stain.set_meta("story_gore", "bedroom_wall")
	# kitchen: out through the back door
	GoreFX.drag_trail(root, Vector3(7.2, 0.7, -12.0), Vector3(5.8, 0.7, -13.4))
	GoreFX.footprints(root, Vector3(7.25, 0.7, -11.55), Vector3(6.55, 0.7, -12.72), 4)
	# cellar: the landing in front of the door, under the chair, the wall behind the bench, a hand on the door frame
	# (developer, 16 Nov: the blood must be there and readable as you come down - fresh, not the dark dried tint)
	GoreFX.floor_splat(root, Vector3(5.0, -2.3, -23.55), 0.55, 5, true)
	GoreFX.floor_splat(root, Vector3(5.2, -2.3, -23.1), 0.45, 11, true)
	GoreFX.floor_splat(root, Vector3(6.5, -2.3, -24.4), 0.7, 9, true)
	GoreFX.floor_splat(root, Vector3(4.4, -2.3, -25.0), 0.4, 14, true)
	GoreFX.handprint(root, Vector3(4.02, -1.55, -22.6), Vector3(1, 0, 0))   # a hand on the stairwell wall on the way down
	GoreFX.wall_streak(root, Vector3(4.02, -1.5, -22.9), Vector3(1, 0, 0), 0.08, 0.9, 31)
	GoreFX.drag_trail(root, Vector3(5.0, -2.3, -23.6), Vector3(5.1, -2.3, -24.3), 0.0, 0.35)
	GoreFX.wall_splat(root, Vector3(5.6, -1.25, -25.95), Vector3(0, 0, 1), 0.55, 22)
	GoreFX.wall_streak(root, Vector3(5.6, -1.2, -25.95), Vector3(0, 0, 1), 0.1, 1.2, 22)
	GoreFX.handprint(root, Vector3(4.3, -1.25, -23.32), Vector3(0, 0, -1))
	# [21 Nov] developer: "more gore variety". Aftermath, never the act (docs/research/HORROR_RESEARCH_2026-11-21.md):
	# where the real Nadeem lay - a wide dark pool that dried at the edges, an older stain beside it (days, not one
	# night), the smear where he was pulled to the stairs, and a hand that slid down the wall beside the bench.
	GoreFX.floor_splat(root, Vector3(5.9, -2.3, -24.75), 1.25, 3, false)
	GoreFX.floor_splat(root, Vector3(6.35, -2.3, -24.05), 0.85, 17, false)
	GoreFX.drag_trail(root, Vector3(5.75, -2.3, -24.55), Vector3(4.6, -2.3, -23.25), 0.0, 0.28)
	# (on the open wall above the left end of the bench: at x 6.6 the shelving hid it and the bench hid the lower print)
	# (a splat caps the streak: the handprint texture read as a red flower up close, the streak's top edge as a cut)
	GoreFX.wall_streak(root, Vector3(4.55, -0.6, -25.95), Vector3(0, 0, 1), 0.1, 0.62, 41)
	GoreFX.wall_splat(root, Vector3(4.55, -0.56, -25.95), Vector3(0, 0, 1), 0.26, 23)
	get_tree().create_timer(2.5).timeout.connect(func() -> void:
		_play_voice_line("res://assets/audio/voice/aarav_blood_trail.wav", "Noor", "That's blood. Someone was dragged right through here... out to the garden.", 5.0))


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
		show_subtitle("Noor", "Under the bed. Don't breathe..." if float(spot.get("eye_height")) < 0.5 else "Holding breath inside the closet...", 2.5)
		if ia:
			ia.set_meta("prompt", "Exit Closet")
	elif ia:
		ia.set_meta("prompt", "Hide in Closet")


var _catch_active: bool = false
## Where the player / Guest reappear after a catch (the captive chapter moves them to the abandoned house).
var respawn_point: Vector3 = Vector3(5.30, 3.99, -4.30)
var respawn_guest_point: Vector3 = Vector3(-2.00, 0.40, -8.00)
const GUEST_SPAWN := Vector3(-2.00, 0.40, -8.00)   # garage, far from the stair base / checkpoint route (the old spawn sat against the stair base)

## Called by the Guest AI when its own catch resolves (Game.on_player_caught does not exist).
func on_guest_caught() -> void:
	# [P0-09] one catch path from UPSTAIRS_STARTLE (13) on (guest_ai.gd routes every catch from stage 13 here)
	if current_stage < StoryStage.UPSTAIRS_STARTLE or is_hiding:
		return
	_trigger_uncle_catch_jumpscare()


func _trigger_uncle_catch_jumpscare() -> void:
	if String(Game.get("selected_difficulty")) == "practice":
		return
	# C.3: this fired every frame while the Guest stayed within 1.8 m (39 triggers in one catch).
	if _catch_active or game_ended or _escape_committed:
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
		# he lunges from where he really is, along his own line to Noor (developer, 16 Nov: he clipped through walls -
		# the lunge used to aim at a point in front of the camera, inside the wall when Noor faced one)
		var to_pl := cam.global_position - g.global_position
		to_pl.y = 0.0
		var fwd := -to_pl.normalized() if to_pl.length() > 0.1 else -cam.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
		var reach := 0.62
		var wall := cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + fwd * 0.95, 1))
		if not wall.is_empty():
			reach = clampf(cam.global_position.distance_to(wall.position as Vector3) - 0.3, 0.25, 0.62)
		var lunge_to := Vector3(cam.global_position.x, g.global_position.y, cam.global_position.z) + fwd * reach
		var face_dir := cam.global_position - lunge_to
		face_dir.y = 0.0
		var lt := create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		lt.tween_property(g, "global_position", lunge_to, 0.2)
		g.rotation.y = atan2(-face_dir.x, -face_dir.z)   # the hunter body faces -Z (guest_ai convention)
		face_light = OmniLight3D.new()
		face_light.light_color = Color(1.0, 0.78, 0.55)
		face_light.light_energy = 0.75   # 1.6 burned his shirt to white
		face_light.omni_range = 1.4
		face_light.shadow_enabled = true
		add_child(face_light)
		face_light.global_position = lunge_to + Vector3(0, 0.55, 0) + face_dir.normalized() * 0.3   # from below: the face is lit up from his chest
		# the monster skin (the doppelganger shows through) for the lunge only; the grab clip, not the IK reach that
		# stretched his arms into a melted shape (playtest 16 Nov)
		for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			var keep: Array = []
			for si in (mi.mesh.get_surface_count() if mi.mesh != null else 0):
				keep.append(mi.get_surface_override_material(si))
			mi.set_meta("pre_scare_overrides", keep)
		preload("res://scripts/characters/character_appearance.gd").apply(g, "res://assets/characters/Uncle_Nadeem_monster_v2.png")   # Argon, 16 Nov: the real monster face (the old "monster" texture was his normal face)
		if g.has_method("_play_clip_direct"):
			g.call("_play_clip_direct", &"grab", false)
	if player != null and player.has_method("cine_follow") and g != null:
		player.call("cine_follow", func() -> Vector3:
			return g.global_position + Vector3(0, 1.58, 0) if is_instance_valid(g) else Vector3.ZERO, 50.0, 22.0)
	await get_tree().create_timer(0.16).timeout
	JumpScareFX.sting(self, 1.0)
	JumpScareFX.flash(self, Color(0.55, 0.02, 0.02), 0.05)
	JumpScareFX.shake(player, 0.09, 0.45)
	GoreFX.screen_splatter(self, 1.6)
	if Audio != null and Audio.has_method("play_sfx"):
		Audio.play_sfx(RecordedSFX.stream("gore_knife_stab"), -5.0)
		# a second, lower layer under the sting: a metal shriek (the burst felt thin - playtest 16 Nov)
		var shriek := "res://assets/audio/real/horror/metal_sting_%d.ogg" % (randi() % 5)
		if ResourceLoader.exists(shriek):
			Audio.play_sfx(load(shriek) as AudioStream, -3.0)
	# the camera punches in on his face and rolls a little; the light on it stutters like a dying torch
	if cam != null:
		var fov0 := cam.fov
		var ct := create_tween().set_parallel(true)
		ct.tween_property(cam, "fov", fov0 - 14.0, 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		ct.tween_property(cam, "rotation:z", deg_to_rad(randf_range(-6.0, 6.0)), 0.12)
		ct.chain().tween_interval(0.7)
		ct.chain().tween_property(cam, "fov", fov0, 0.01)
		ct.chain().tween_property(cam, "rotation:z", 0.0, 0.01)
	if face_light != null:
		var fl := create_tween()
		for k in 7:
			fl.tween_property(face_light, "light_energy", randf_range(0.05, 1.1), randf_range(0.04, 0.1))
	await get_tree().create_timer(0.8).timeout
	if _fade_rect:
		_fade_rect.color = Color(0, 0, 0, 1.0)   # hard cut
	if face_light != null:
		face_light.queue_free()
	_play_voice_line("res://assets/audio/voice/uncle_catch_whisper.wav", "Chachu Nadeem", "Where did you think you were going, beta? Nobody's coming for you. Family stays.", 3.2)
	if g != null and is_instance_valid(g):
		g.set_physics_process(true)
		var hb2 := g.get_node_or_null("HunterBody")
		if hb2 != null:
			hb2.call("release")
		for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			if mi.has_meta("pre_scare_overrides"):
				var keep: Array = mi.get_meta("pre_scare_overrides")
				for si in keep.size():
					mi.set_surface_override_material(si, keep[si] as Material)
				mi.remove_meta("pre_scare_overrides")
	if player != null and player.has_method("cine_release"):
		player.call("cine_release")
	if current_stage == StoryStage.CAPTIVE_ESCAPE:
		_captive_catches += 1
		if _captive_catches >= captive_nights():
			# [20 Nov bug hunt] _catch_active stays set through the wait: cleared here, the Guest's 4 s catch recovery
			# ran out in the black and caught the player a second time (jumpscare replayed, an extra catch counted)
			# [20 Nov] the whisper plays out over the black first (the ending's music silence cut it off mid-line)
			var waited := 0.0
			while waited < 6.0 and ((_audio_dialogue != null and _audio_dialogue.playing) or waited < 3.4):
				await get_tree().create_timer(0.1).timeout
				waited += 0.1
			await get_tree().create_timer(0.6).timeout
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
		# [20 Nov audit] leave the hiding place properly (its `inside`, the player's hidden flag, the veil)
		for spot in get_tree().get_nodes_in_group("hiding_spot"):
			if bool(spot.get("inside")) and spot.has_method("exit_hide"):
				spot.call("exit_hide")
		player.set("hidden_in_spot", false)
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
	show_subtitle("Noor", "Again. Quieter this time.", 3.0)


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
	has_cellar_key = true
	_play_latch_click_sfx()

	if cellar_key_world_mesh:
		cellar_key_world_mesh.visible = false
	if cellar_key_interactable and cellar_key_interactable.has_method("set_enabled"):
		cellar_key_interactable.call("set_enabled", false)

	_play_voice_line("res://assets/audio/voice/aarav_cellar_key_v3.wav", "Noor", "A brass key. Tag says 'Cellar'.", 3.8)
	set_objective("The cellar. In the garden, behind the house.")
	if current_stage == StoryStage.CHECK_UNCLE_ROOM and uncle_room_checked:
		get_tree().create_timer(2.5, false).timeout.connect(_trigger_downstairs_crash)


func _on_interact_cellar_door() -> void:
	if not has_cellar_key:
		_play_deadbolt_lock_sfx()
		show_subtitle("Noor", "Padlocked. A small brass lock... newer than the door.", 3.0)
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
	_play_voice_line("res://assets/audio/voice/aarav_cellar_open.wav", "Noor", "Lock's open. It's freezing down here... smells like iron.", 3.8)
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
var _cellar_audio: Node3D


func _get_cellar_audio() -> Node3D:
	if not is_instance_valid(_cellar_audio):
		_cellar_audio = (load("res://scripts/audio/cellar_tension.gd") as GDScript).new()
		_cellar_audio.name = "CellarTension"
		add_child(_cellar_audio)
	return _cellar_audio


func _tick_cellar_audio(pos: Vector3) -> void:
	if current_stage < StoryStage.STEALTH_SURVIVAL or current_stage > StoryStage.CELLAR_EXPLORATION:
		if is_instance_valid(_cellar_audio):
			_cellar_audio.call("release")
		return
	if is_instance_valid(_cellar_audio) or (absf(pos.x - 5.0) < 3.0 and pos.z < -19.0 and pos.z > -26.0):
		_get_cellar_audio().call("update_position", pos)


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
		if _belongings_out == 1:
			var school_id: MeshInstance3D = cellar_world.get_node_or_null("Belonging_id_card_boy") as MeshInstance3D
			if school_id != null:
				school_id.material_override = _bilal_school_id_material()
				school_id.set_meta("story_identity", "bilal_17")
		# dry paper / card handled in the box; the first one is the stiff cardboard flap (lower, heavier)
		Audio.call("play_sfx_by_id", "fabric_paper", -12.0 if _belongings_out == 0 else -16.0, 0.72 if _belongings_out == 0 else randf_range(0.95, 1.12))
		_belongings_out += 1


func _cellar_trap() -> void:
	if _cellar_trap_started:
		return
	_cellar_trap_started = true
	_get_cellar_audio().call("begin_box")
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
	await _say("res://assets/audio/voice/aarav_box_1_v3.wav", "Noor", "Shoes. A school ID... Bilal Ahmed. Seventeen.", 3.6, 0.6)
	_take_out_belonging()
	await _say("res://assets/audio/voice/aarav_box_2_n2.wav", "Noor", "A woman's bangle. A bus pass... Gulgasht Colony. These belonged to people here.", 3.8, 0.6)
	_take_out_belonging()
	await _say("res://assets/audio/voice/aarav_box_3.wav", "Noor", "And at the bottom... is that me? From Ammi's album...", 3.8, 0.2)
	_play_uncle_motif(true)
	if player != null and player.has_method("cine_release"):
		player.call("cine_release")
	# The bed rises under the last pause; a wooden creak draws attention back to the stairs.
	_cellar_audio.call("lean_in")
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
		_cellar_audio.call("release")
		# no captive house on this build: the old ending route (colony gate) still works
		if player != null and player.has_method("set_seated"):
			player.call("set_seated", false)
		set_objective("The colony gate is chained. Find something to cut it.")
		if bolt_cutters_interactable != null:
			bolt_cutters_interactable.call("set_enabled", true)   # the cutters on the bench: this fallback must stay finishable


func _on_pickup_shotgun(restoring := false) -> void:
	if has_shotgun or player == null:
		return
	has_shotgun = true
	if is_instance_valid(gun_system):
		return # Captive Continue already equipped it; the checkpoint restores ammo next.
	_play_latch_click_sfx()
	if shotgun_world_mesh:
		shotgun_world_mesh.visible = false
	shotgun_interactable.call("set_enabled", false)
	gun_system = (load("res://scripts/player/gun_system.gd") as GDScript).new()
	gun_system.name = "GunSystem"
	player.add_child(gun_system)
	gun_system.call("setup", player)
	if restoring:
		return   # [20 Nov bug hunt] a Continue: equip it, no pickup line, keep the saved objective
	_play_voice_line("res://assets/audio/voice/aarav_shotgun_found.wav", "Noor", "His shotgun. Just two shells left. Won't stop him for good... might buy me time.", 6.0)
	set_objective("Shotgun: [2] raise / lower, Left Click fires. Two shells. He will get back up.")


func _on_pickup_bolt_cutters() -> void:
	current_stage = StoryStage.BOLT_CUTTERS_FOUND
	has_bolt_cutters = true
	_play_latch_click_sfx()

	if bolt_cutters_world_mesh:
		bolt_cutters_world_mesh.visible = false
	if bolt_cutters_interactable and bolt_cutters_interactable.has_method("set_enabled"):
		bolt_cutters_interactable.call("set_enabled", false)

	_play_voice_line("res://assets/audio/voice/aarav_cutters_found.wav", "Noor", "Bolt cutters. Heavy steel. These'll cut right through the gate chain.", 3.8)
	# C.5 captive chapter: instead of walking to the colony gate, a new door appears in the cellar wall.
	# [20 Nov bug hunt] the cellar entry already built the captive chapter (_ensure_captive): a second one here
	# built a second abandoned house on top of the first (orphaned, its colliders still live)
	_ensure_captive()
	if captive != null and is_instance_valid(captive):
		captive.call("begin_door_appears")
		return
	set_objective("The colony gate is chained. Run to it and cut the chain.")

	if gate_escape_interactable and gate_escape_interactable.has_method("set_enabled"):
		gate_escape_interactable.call("set_enabled", true)


func _on_interact_gate_escape() -> void:
	if not has_bolt_cutters:
		_play_deadbolt_lock_sfx()
		show_subtitle("Noor", "The colony gate is chained shut. I need heavy bolt cutters to break through.", 3.0)
		return

	current_stage = StoryStage.ESCAPE_GATE_UNLOCKED
	if gate_escape_interactable and gate_escape_interactable.has_method("set_enabled"):
		gate_escape_interactable.call("set_enabled", false)

	if gate_chain_mesh:
		gate_chain_mesh.visible = false
	# Snapping chains SFX
	_play_firm_knock_sfx()
	_play_deadbolt_lock_sfx()
	_play_voice_line("res://assets/audio/voice/aarav_escape_success.wav", "Noor", "Gate's open. Run—don't look back!", 3.0)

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
var _escape_committed: bool = false

## [P1-15] The first telegraphed threat. Before the bedroom-handle scare (stage 12) the cold open can run past five
## minutes with no threat at all. At FIRST_THREAT_AT_S of game time a creak sounds behind the player and Uncle Nadeem is
## seen standing still a few metres ahead, off the line of travel: in view, never on the route. He is gone the moment the
## player looks back at him, or after FIRST_THREAT_HOLD_S if nobody looks. It changes no stage, starts no chase, makes no
## catch, adds no dialogue and flashes nothing: the story order is untouched.
const FIRST_THREAT_AT_S := 240.0
## Latest the telegraph may fire. After this it ignores menus and cinematics, but it still waits while Uncle is seated or
## walking a scripted route, so a scene is never broken by him being moved. It does not need a player to be the clock.
const FIRST_THREAT_DEADLINE_S := 290.0
## Seconds he stays in view when nobody looks at him.
const FIRST_THREAT_HOLD_S := 7.0
const FIRST_THREAT_RETRY_S := 0.25
var _first_threat_done: bool = false
var _first_threat_shown_at: float = -1.0   # game time the presence really appeared; -1 until then
var _first_threat_next_try: float = 0.0
var _first_threat_pos: Vector3 = Vector3.ZERO
var _first_threat_presence: bool = false   # the presence watch is the first threat: it stays silent (no Noor line)

func _tick_first_threat() -> void:
	if _first_threat_done:
		return
	if _first_threat_shown_at >= 0.0:
		_tick_first_threat_hold()
		return
	if _game_time < FIRST_THREAT_AT_S:
		return
	if current_stage >= StoryStage.OVEN_RETRIEVED:
		_first_threat_done = true   # the story has reached its own scares; nothing to add
		return
	# the deadline is read before any player check, so it holds whether or not a player exists yet
	var late: bool = _game_time >= FIRST_THREAT_DEADLINE_S
	if not late and (player == null or not is_instance_valid(player) or Game.is_ui_open() or bool(player.get("cine_lock"))):
		return   # wait for a free moment; the deadline makes sure it still fires by 300 s
	if _game_time < _first_threat_next_try:
		return
	_first_threat_next_try = _game_time + FIRST_THREAT_RETRY_S
	if not _first_threat_show(late):
		return   # not ready (no floor, Uncle busy, presence taken): retry shortly; never mark it done before it showed
	_first_threat_shown_at = _game_time
	# the creak behind the player: the sound comes from where the player is not looking
	var behind: Vector3 = _first_threat_pos
	if player != null and is_instance_valid(player):
		behind = player.global_position + player.global_transform.basis.z * 6.0
	if Audio != null and Audio.has_method("play_creak"):
		Audio.play_creak(behind, 0.8)
	print("[Director] first threat presence at %.0fs (Uncle seen, stage %d)" % [_game_time, int(current_stage)])


## Places Uncle at a spot in view and starts the presence watch. Returns false, and changes nothing, when he is not ready.
func _first_threat_show(late: bool) -> bool:
	if uncle_actor == null or not is_instance_valid(uncle_actor) or _presence_active:
		return false
	if _uncle_is_seated or _uncle_pose_hold or (_uncle_walk_tw != null and _uncle_walk_tw.is_valid()):
		return false   # a scripted scene owns him right now
	var spot: Vector3 = _first_threat_spot(late)
	if spot == Vector3.INF:
		return false
	var face_to: Vector3 = spot + Vector3.BACK
	if player != null and is_instance_valid(player):
		face_to = player.global_position   # he stands facing the player, so his face is what is seen
	_first_threat_pos = spot
	_first_threat_presence = true
	_presence_watch(spot, face_to)
	if not (uncle_actor.visible and _presence_active):
		_first_threat_presence = false
		return false
	if A11y.reduce_flashing and _presence_light != null:
		# Reduce Flashing: no pop. The backlight comes up slowly instead of switching on.
		_presence_light.light_energy = 0.0
		var tw := create_tween()
		tw.tween_property(_presence_light, "light_energy", 2.2, 1.5)
	return true


## A floor spot a few metres ahead of the player, 18-28 degrees off the line of travel: on screen, but not dead ahead on
## the route. It needs a clear line of sight from the player's head. When `late` and nothing is clear, the first candidate
## is used anyway, so the deadline still lands. Without a player, the uncle's own position is the fallback.
func _first_threat_spot(late: bool) -> Vector3:
	if player == null or not is_instance_valid(player):
		return uncle_actor.global_position if uncle_actor != null else Vector3.INF
	var here: Vector3 = player.global_position
	var fwd := -player.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		return Vector3.INF
	fwd = fwd.normalized()
	var space := player.get_world_3d().direct_space_state
	var first := Vector3.INF
	for ang in [28.0, -28.0, 18.0, -18.0]:
		var dir := fwd.rotated(Vector3.UP, deg_to_rad(ang))
		var spot := here + dir * 6.5
		spot.y = _floor_y_at(spot.x, spot.z, here.y, -INF)
		if spot.y == -INF:
			continue   # no floor under this spot (stairs, ledge): never stand him in the air; try the next angle
		if first == Vector3.INF:
			first = spot
		var q := PhysicsRayQueryParameters3D.create(here + Vector3(0, 1.5, 0), spot + Vector3(0, 1.3, 0), 1)
		q.exclude = [player.get_rid()]
		if space.intersect_ray(q).is_empty():
			return spot
	return first if late else Vector3.INF


## Ends the first threat: he was looked away from (the presence watch already sent him off), or he was held the full time
## with nobody looking, and then he is simply not there any more.
func _tick_first_threat_hold() -> void:
	if not _presence_active:
		_first_threat_finish()
		return
	if _game_time - _first_threat_shown_at < FIRST_THREAT_HOLD_S:
		return
	_presence_active = false
	if uncle_actor != null:
		uncle_actor.visible = false
	if _presence_light != null:
		_presence_light.visible = false
	if _uncle_anim:
		_uncle_anim.play()
	_first_threat_finish()


func _first_threat_finish() -> void:
	_first_threat_done = true
	_first_threat_presence = false


## Granny-style strikes in the captive house: each catch costs a night. Normal 5, Hard 4, Nightmare 3, Practice/Easy 6.
func captive_nights() -> int:
	var g := get_node_or_null("/root/Game")
	var d := String(g.get("selected_difficulty")) if g != null else "normal"
	return {"practice": 0, "easy": 6, "normal": 5, "hard": 4, "nightmare": 3}.get(d, 5)
const ENDING_A_LINES := [
	"You left the gate open and ran straight into the dark forest.",
	"At first light, a milk van pulled over for you on the main road.",
	"From the thana, Farhan called your mother. She had been sitting by her phone all night.",
	"You led the police back to Dadi's old house. The gate was already chained again.",
	"Upstairs, someone had already pinned a fourth space in the row of Polaroids.",
]
const ENDING_DOOR_LINES := [
	"You slipped out the side door and kept the house behind you.",
	"Thorns tore at your clothes in the dark. You followed a drainage nullah until you hit tarmac.",
	"Farhan found you at dawn, barefoot and shivering, beside a culvert bridge.",
	"The police searched Dadi's old house. The side door was nailed shut from the inside.",
	"Beneath the boards, there were fresh nail marks. Right at the height of your hands.",
]
const ENDING_CAR_LINES := [
	"He reached the gate as the engine caught. You never lifted your foot off the accelerator.",
	"You drove out of the forest on a wobbly wheel and a dying battery.",
	"Farhan met you at the petrol pump. Your mother picked up on the first ring.",
	"By the time police reached Dadi's old house, the garage was empty.",
	"On your back seat, under shattered glass, lay a photograph of you asleep.",
]
const ENDING_B_LINES := [
	"He wasn't angry. He washed your face. He set a second plate.",
	"Morning light reached the treetops. It never reached your room.",
	"Your mother kept calling. Inside Dadi's old house, Chachu turned your phone face down.",
]
## The fourth way out (the captive house): your phone, Sub-Inspector Farhan, the police at the gate.
const ENDING_POLICE_LINES := [
	"Police sirens wound up the forest road at 4:40 AM.",
	"Sub-Inspector Farhan found you by the gate, your dead phone still clutched in your hand.",
	"They searched until noon. Upstairs, they found the Polaroids. Four pins. Three faces.",
	"Chachu was never found.",
	"Sometimes, at 3:07 AM, your phone still buzzes. From a number that doesn't exist.",
]
## The five ways out, in gallery order (A, C, D, E, B). The end screen below reads these same titles.
const ENDING_TITLES := {
	"gate": "ENDING A — THE OPEN GATE",
	"door": "ENDING C — THROUGH THE TREES",
	"car": "ENDING D — NO LOOKING BACK",
	"police": "ENDING E — THE LAST BAR",
	"caught": "ENDING B — FAMILY STAYS",
}
const ENDING_GALLERY := ["gate", "door", "car", "police", "caught"]

static func ending_title(route: String) -> String:
	return String(ENDING_TITLES.get(route, ENDING_TITLES["gate"]))

## The first epilogue sentence, for the ending-gallery card.
static func ending_first_line(route: String) -> String:
	match route:
		"door": return String(ENDING_DOOR_LINES[0])
		"car": return String(ENDING_CAR_LINES[0])
		"police": return String(ENDING_POLICE_LINES[0])
		"caught": return String(ENDING_B_LINES[0])
		_: return String(ENDING_A_LINES[0])

var _ending_lines: Array = ENDING_A_LINES


## Caught three times in the other house: he keeps you.
var _ending_title: String = "ENDING A — THE OPEN GATE"
var _ending_description: String = "You reached the road. The house is still there."

var _ending_route := ""

func select_escape_ending(route_id: String) -> void:
	_ending_route = route_id
	match route_id:
		"door":
			_ending_lines = ENDING_DOOR_LINES
			_ending_title = String(ENDING_TITLES["door"])
			_ending_description = "You left without giving him a sound to follow."
		"car":
			_ending_lines = ENDING_CAR_LINES
			_ending_title = String(ENDING_TITLES["car"])
			_ending_description = "You took your car back. Something came with it."
		"police":
			_ending_lines = ENDING_POLICE_LINES.duplicate()
			if _captive_catches > 0:
				_ending_lines[2] = "They searched the house until noon. Upstairs, they found the Polaroids. Four pins. Four faces. One was yours."
			_ending_title = String(ENDING_TITLES["police"])
			_ending_description = "Farhan reached you. Chachu is still missing."
		"caught":
			_ending_lines = ENDING_B_LINES
			_ending_title = String(ENDING_TITLES["caught"])
			_ending_description = "You stayed."
		_:
			_ending_lines = ENDING_A_LINES
			_ending_title = String(ENDING_TITLES["gate"])
			_ending_description = "You reached the road. The house is still there."
	if _end_sub != null:
		_end_sub.text = I18N.t(_ending_title)
	if _end_desc != null:
		_end_desc.text = I18N.t(_ending_description)

func _trigger_bad_ending() -> void:
	select_escape_ending("caught")
	_trigger_game_completion_ending()



## Hydrogen's original ending themes (assets/audio/music/endings, 64-72 s, each fades out to silence), one per route:
## a = the gate, b = the side door, c = the car, d = the police, e = caught. Plays once under the end screen.
const ENDING_THEMES := {"gate": "a", "door": "b", "car": "c", "police": "d", "caught": "e"}

var _motif_warm_played: bool = false
var _motif_broken_played: bool = false

func _play_uncle_motif(broken: bool) -> void:
	if broken and _motif_broken_played:
		return
	if not broken and _motif_warm_played:
		return
	var path: String = "res://assets/audio/music/motif_uncle_broken.ogg" if broken else "res://assets/audio/music/motif_uncle_warm.ogg"
	if not ResourceLoader.exists(path):
		return
	var st: AudioStream = (load(path) as AudioStream)
	if st == null:
		return
	st = st.duplicate() as AudioStream
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = false
	if broken:
		_motif_broken_played = true
	else:
		_motif_warm_played = true
	var p := AudioStreamPlayer.new()
	p.name = "UncleMotifBroken" if broken else "UncleMotifWarm"
	p.stream = st
	p.bus = &"Music" if AudioServer.get_bus_index("Music") >= 0 else &"Master"
	p.volume_db = -14.0 if broken else -18.0
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	print("[MOTIF] playing=%s" % path.get_file())

func _play_ending_theme() -> void:
	var path := "res://assets/audio/music/endings/ending_%s.ogg" % String(ENDING_THEMES.get(_ending_route, "a"))
	if not ResourceLoader.exists(path):
		return
	var st := (load(path) as AudioStream).duplicate() as AudioStream
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = false
	var m := AudioStreamPlayer.new()
	m.name = "EndingTheme"
	m.stream = st
	m.bus = &"Music" if AudioServer.get_bus_index("Music") >= 0 else &"Master"
	m.volume_db = -30.0
	m.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(m)
	m.play()
	create_tween().tween_property(m, "volume_db", -3.0, 3.0)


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
	# The epilogue is the last thing the player reads: set like the credits (IM Fell, bone on black, film grain and a
	# vignette), each line typing out under a thin blood rule - not a plain caption (developer, 17 Nov).
	var UIK := preload("res://scripts/ui/chilla_ui.gd")
	layer.add_child(MadeInPakistan.grain())
	layer.add_child(MadeInPakistan.vignette())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 22)
	center.add_child(stack)
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(minf(820.0, get_viewport().get_visible_rect().size.x - 64.0), 0)
	l.add_theme_font_size_override("font_size", 30)
	l.add_theme_color_override("font_color", UIK.BONE)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("line_spacing", 6)
	if I18N.ui_lang() == "ur":
		I18N.style_text(l, "ur", 30, true)
	else:
		var ff := UIK.font(UIK.FONT_TITLE)
		if ff != null:
			l.add_theme_font_override("font", ff)
	stack.add_child(l)
	var rule := ColorRect.new()
	rule.color = Color(UIK.BLOOD_HI, 0.55)
	rule.custom_minimum_size = Vector2(90, 1)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(rule)
	var audio_mgr := get_node_or_null("/root/Audio")
	if audio_mgr != null and audio_mgr.has_method("silence_window"):
		audio_mgr.call("silence_window", 3.0)
	await get_tree().create_timer(1.2).timeout
	for line in lines:
		l.text = I18N.t(String(line))
		l.modulate.a = 0.0
		var hold := clampf(String(line).length() * 0.07, 3.0, 6.5)
		Typewriter.reveal(l, hold + 0.9, "")
		var tw := create_tween()
		tw.tween_property(l, "modulate:a", 1.0, 0.5)
		tw.tween_interval(hold)
		tw.tween_property(l, "modulate:a", 0.0, 0.7)
		await tw.finished
		await get_tree().create_timer(0.5).timeout
	await get_tree().create_timer(0.8).timeout
	layer.queue_free()


func _trigger_game_completion_ending() -> void:
	if game_ended:
		return   # one ending only (the car, the door, the gate and the police can never stack)
	A11y.record_ending(_ending_route if ENDING_TITLES.has(_ending_route) else "gate")
	current_stage = StoryStage.GAME_COMPLETED
	game_ended = true
	print("[STORY] ENDING: %s" % _ending_title)

	# C.3 post-ending behaviour: stop the Guest, freeze the player, release the mouse so the button works.
	if guest_stalker != null and is_instance_valid(guest_stalker):
		guest_stalker.set_physics_process(false)
		guest_stalker.set_process(false)
	# 100x plan, item 4: after an escape (gate / side door / car) the night's text, then the morning after - Noor back at
	# Briar Lane with Farhan (scripts/cinematics/dawn_epilogue.gd) - then the case file
	var dawn: Node = null
	if _ending_route in ["", "gate", "door", "car"] and player != null:
		dawn = (load("res://scripts/cinematics/dawn_epilogue.gd") as GDScript).new()
		add_child(dawn)
		if _obj_container != null: _obj_container.hide()
		if _subtitle_container != null: _subtitle_container.hide()
		await _play_epilogue(_ending_lines)
		await dawn.run(self)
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
	var hold_black: CanvasLayer = null
	if dawn == null:
		# [20 Nov] black stays up between the last line and the case file (the 3D scene flashed behind the paper)
		hold_black = CanvasLayer.new()
		hold_black.layer = 105
		var hb := ColorRect.new()
		hb.color = Color.BLACK
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hold_black.add_child(hb)
		add_child(hold_black)
		await _play_epilogue(_ending_lines)
	# the case file: the real Nadeem was dead before Noor arrived (the doppelganger reveal, developer 16 Nov)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await PoliceReport.present(self)
	if dawn != null and is_instance_valid(dawn):
		dawn.queue_free()   # its black held the screen until the case file was up
	if hold_black != null and is_instance_valid(hold_black):
		hold_black.queue_free()
	# a held silence after the last line of the case file, before the end screen and its music (pacing research 16)
	_silence_before_reveal(2.6)
	await get_tree().create_timer(2.4).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_play_ending_theme()
	# the credits: "A game by ABDUL MUEED LASHARY", Made in Pakistan, every licence credit (scripts/ui/end_credits.gd)
	await EndCredits.present(self)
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
var _hud_was_blocked: bool = false

func _process(delta: float) -> void:
	_tick_skip_button()
	_tick_uncle_near_fade()
	# [20 Nov] the fade rect is a full-screen blended quad: at alpha 0 it still cost the phone a screen of blending
	if _fade_rect != null:
		_fade_rect.visible = _fade_rect.color.a > 0.002
	# [bug hunt 18 Nov] cinematics hide the HUD like a paused/UI screen: the objective container had no cine term
	# and the interact prompt kept following the cinema camera (fixed at the source in player_controller.gd).
	var cine: bool = player != null and bool(player.get("cine_lock"))
	var hud_blocked: bool = get_tree().paused or Game.is_ui_open() or cine
	if hud_blocked != _hud_was_blocked:
		_hud_was_blocked = hud_blocked
		_layout_hud.call_deferred()
		if cine:   # one-shot measurement log: was the HUD actually visible when the cinematic took over?
			var pn: Variant = Game.get("_prompt")
			var pv: bool = pn is Control and (pn as Control).visible
			var ov: bool = _obj_container != null and _obj_container.visible
			if pv or ov:
				print("[CINE-HUD] cinematic HUD hidden: objective=%s prompt=%s" % [str(ov), str(pv)])
	_presence_tick(delta)
	_tick_hall_figure(delta)
	_tick_stairs_watcher(delta)
	_tick_window_watch()
	# fallback for the bedroom-door scare: the door may already stand open - then he appears as Noor walks in (never
	# leave the bed unreachable)
	if current_stage == StoryStage.OVEN_RETRIEVED and not _startle_triggered and player != null and player.global_position.y > 3.6 			and Vector2(player.global_position.x - 4.7, player.global_position.z + 1.6).length() < 2.6:
		_trigger_upstairs_startle()
	# [P0-01] the ambience beds start (~20 ms: a dozen looping streams) in the director's first frame, the one after the
	# switch that the loading screen keeps free of start-up work (load_slice.gd quiet_next_frame), not in the next one
	# with that work; the same player node (the director's own reference is set a few lines below on that first frame)
	var beds_player: Node3D = player if player != null else (get_parent().get_node_or_null("Player") as Node3D if get_parent() != null else null)
	if _beds != null and _beds.get("player") == null and beds_player != null:
		_beds.call("setup", beds_player)
	_tick_story_checkpoint(delta)
	if _uncle_acting != null and uncle_actor != null:
		_uncle_acting.set("enabled", not _uncle_is_seated and not _uncle_pose_hold and uncle_actor.visible)
	_update_carried_remote()
	_game_time += delta
	_tick_first_threat()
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
			_sub_tween.tween_callback(_layout_hud)

	if _obj_timer > 0.0:
		_obj_timer -= delta
		if _obj_timer <= 0.0:
			_dim_objective()   # stays readable at all times (no Tab needed); a new objective / Tab brings it back to full strength

	if player == null:
		player = get_parent().get_node_or_null("Player") as CharacterBody3D

	if player == null:
		return

	var pos: Vector3 = player.global_position
	_tick_cellar_audio(pos)

	# Foyer entry check
	if current_stage == StoryStage.ENTER_HOUSE or (current_stage == StoryStage.PORCH_KNOCK and _door_is_open):
		if pos.z < -1.8 and pos.x > 1.0 and pos.x < 4.2:
			_on_player_entered_foyer()

	# The upstairs startle is armed by the bedroom door interaction, not stair proximity.

	# Before dinner and the evening with Chachu, the upstairs is not yours yet (playtest 16 Nov: going up skipped the
	# meal and broke the flow). Half-way up the stairs you are turned back to where you last stood downstairs.
	if current_stage >= StoryStage.ENTER_HOUSE and current_stage <= StoryStage.TV_EVENING and pos.x > -2.5 and pos.x < 13.5 and pos.z > -17.0 and pos.z < 5.0:
		if pos.y < 1.4:
			_last_downstairs = pos
		elif pos.y > 2.2 and _last_downstairs != Vector3.INF:
			player.global_position = _last_downstairs
			player.velocity = Vector3.ZERO
			if Time.get_ticks_msec() - _upstairs_nag_at > 6000:
				_upstairs_nag_at = Time.get_ticks_msec()
				show_subtitle("Chachu Nadeem", "Not up there yet, beta. Food first. Your room can wait.", 3.2)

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
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER) 			and _skip_btn != null and _skip_btn.visible:
		skip_line()
		get_viewport().set_input_as_handled()
		return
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
		# his walk in the story scenes too: the bad right leg (scripts/characters/uncle_gait.gd; only over walk clips)
		if _uncle_skeleton != null and not _uncle_skeleton.has_node("UncleGait"):
			var gait: SkeletonModifier3D = (load("res://scripts/characters/uncle_gait.gd") as GDScript).new()
			gait.name = "UncleGait"
			gait.set("anim", _uncle_anim)
			_uncle_skeleton.add_child(gait)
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
	if _uncle_anim and clip != "walk":
		_uncle_anim.speed_scale = 1.0
	if _uncle_anim and _uncle_anim.has_animation(clip):
		if _uncle_anim.current_animation != clip or not _uncle_anim.is_playing():
			_uncle_anim.play(clip, blend)


# ----- Seated pose (world-space authored, so it does not depend on Mixamo's local bone axes) -----
# MEASURED: at yaw 0 the Nadeem rig faces +X (hip L-R vector lies on Z, left hip at -Z).
# Angles are degrees about ACTOR-space axes. Pitch axis = -Z (so negative angle swings a
# down-pointing limb FORWARD and a positive angle leans the torso FORWARD), roll axis = +X.
const UNCLE_SEAT_ROOT := Vector3(6.30, 0.6114, -6.888)   # his chair moved 18 cm back (house_model_setup); he sits 6 cm further from the table
const SEATED_BASE := {
	"hips_back": 0.0,
	"thigh_x": -90.0, "thigh_spread": 4.0,
	"shin_x": 94.0,
	"spine_x": 5.0, "spine1_x": 4.0, "spine2_x": 2.0,
	"neck_x": -3.0, "head_x": -4.0, "head_y": 0.0,
	"l_arm_x": -14.0, "l_arm_z": -12.0, "l_fore_x": -62.0,
	"r_arm_x": -14.0, "r_arm_z": 12.0, "r_fore_x": -62.0,
}

## Dinner uses the same seated legs, with relaxed elbows and hands above the
## measured 1.53m tabletop. The sofa keeps its separate lap/remote arm pose.
const DINNER_BASE: Dictionary = {
	"hips_back": 0.0,
	"thigh_x": -90.0, "thigh_spread": 4.0, "shin_x": 94.0,
	"spine_x": 3.0, "spine1_x": 2.0, "spine2_x": 1.0,
	"neck_x": -2.0, "head_x": -3.0, "head_y": 0.0,
	"l_arm_x": -44.0, "l_arm_z": -8.0, "l_fore_x": -78.0,   # forearms forward onto the tabletop (were under its edge)
	"r_arm_x": -44.0, "r_arm_z": 8.0, "r_fore_x": -78.0,
	"table_hands": 1.0,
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
	if float(p.get("table_hands", 0.0)) > 0.5:
		preload("res://scripts/characters/dinner_pose.gd").hands(sk, uncle_actor)


func _reset_uncle_skeletal_pose(fade: bool = true) -> void:
	if not _uncle_skeleton:
		return
	# the held pose melts into the next clip over 0.4 s (it used to snap through the rest pose: arms out, hands jumping)
	if fade and is_instance_valid(uncle_actor) and uncle_actor.is_visible_in_tree():
		PoseFade.begin(_uncle_skeleton, 0.4)
	_uncle_wake_pose()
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
	preload("res://scripts/props/dinner_serving.gd").apply(get_parent(), table_dressing, false)
	_table_settle_pending = true


## [P0-01] the second half of _dress_dining_table (dinner_serving.apply's settle pass), a frame later.
var _table_settle_pending := false


func _settle_dining_table() -> void:
	if not _table_settle_pending:
		return
	_table_settle_pending = false
	var hm := get_parent().get_node_or_null("HouseModel") if get_parent() != null else null
	if hm != null and is_instance_valid(table_dressing):
		preload("res://scripts/props/dinner_serving.gd").settle_tableware(hm, table_dressing)

func _clear_dinner_table() -> void:
	if is_instance_valid(table_dressing):
		table_dressing.hide()
	var model := get_parent().get_node_or_null("HouseModel")
	if model == null:
		return
	for i in range(1, 4):
		var dish := model.find_child("Dish_%03d" % i, true, false) as Node3D
		if dish != null:
			dish.hide()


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
	_fridge_ambient.call_deferred()   # until the story needs it, the fridge simply opens and closes (and you can look inside)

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
			# [P0-01] its set-up (buses, stems, night audio: ~10 ms) was a deferred call in the scene's first frame; it
			# runs a few frames later under the loading screen, and the director starts processing then (as it did
			# from the frame after its set-up before)
			ad.set_process(false)
			_setup_audio_director_later(ad)
	# one-time performance pass once the house, the batcher and the cellar have settled (scripts/systems/perf_tuner.gd)
	# [21 Nov load time] 0.8 s (was 2.5): still behind the loading screen, which now holds 1.4 s instead of 3.2
	get_tree().create_timer(0.8).timeout.connect(_late_passes)


func _setup_audio_director_later(ad: Node) -> void:
	var tree := get_tree()
	await tree.process_frame
	await tree.process_frame
	await preload("res://scripts/systems/load_slice.gd").step(tree)
	if is_instance_valid(ad) and ad.is_inside_tree():
		ad.call("setup", self)
		ad.set_process(true)


## The 0.8 s set dressing / lighting / performance passes. [Enter House stutter] one frame each (they were one ~60-110 ms
## frame together), same order.
func _late_passes() -> void:
	# they ran after the static batcher had grouped the house (it reads every mesh's shadow flag, which the tuner
	# changes) and before it swapped the meshes for its batches (which the tuner would then see instead): the batcher is
	# time-sliced now, so wait for its grouping, and its commit waits for "static_batch_hold" to go (below). They also
	# came after the rest of the start-up (props, the intro, the petrol station, which the tuner covers too): those are
	# spread over frames now as well, so wait until nothing is "load_pending".
	await _until_house_grouped()
	var n := 0
	while is_inside_tree() and _start_up_pending() and n < 900:
		await get_tree().process_frame
		n += 1
	if not is_inside_tree() or get_parent() == null:
		_release_batch_hold()
		return
	var t0 := Time.get_ticks_msec()
	print("[Dress] set: ", (load("res://scripts/world/set_dressing.gd") as GDScript).call("apply", get_parent()))
	# chilla layer (P2-04 art, P2-05 mechanic): diyas, knotted threads, taweez; snuff/cut dulls the Uncle's senses
	# in that room. Both stage their own work over frames and are idempotent.
	(load("res://scripts/world/chilla_dressing.gd") as GDScript).call("attach", get_parent())
	(load("res://scripts/systems/chilla_mechanic.gd") as GDScript).call("attach_to_house", get_parent())
	var t1 := Time.get_ticks_msec()
	await get_tree().process_frame
	if not is_inside_tree() or get_parent() == null:
		_release_batch_hold()
		return
	var t2 := Time.get_ticks_msec()
	print("[Light] pass: ", (load("res://scripts/systems/lighting_pass.gd") as GDScript).call("apply", get_parent()))
	var t3 := Time.get_ticks_msec()
	await get_tree().process_frame
	if not is_inside_tree() or get_parent() == null:
		_release_batch_hold()
		return
	var t4 := Time.get_ticks_msec()
	# [P0-01] the occluder, the lights and the props each get a frame (the props sliced): ~20-45 ms in one frame before
	var tuned: Dictionary = await (load("res://scripts/systems/perf_tuner.gd") as GDScript).call("apply_sliced", get_parent(), get_tree())
	print("[Perf] tuner: ", tuned)
	print("[Timing] dressing %d ms, lighting %d ms, perf tuner+occluder %d ms over frames" % [t1 - t0, t3 - t2, Time.get_ticks_msec() - t4])
	_release_batch_hold()


## [P0-01] anything still building the start-up (group "load_pending"), except work that only keeps the loading screen up
## (meta "pending_cover_only": the storm's first kerb scan), so these passes keep their old place in the start-up
func _start_up_pending() -> bool:
	for p in get_tree().get_nodes_in_group("load_pending"):
		if not p.has_meta("pending_cover_only"):
			return true
	return false


## [Enter House stutter] see _late_passes / static_geometry_batcher.until_grouped.
func _until_house_grouped() -> void:
	var hm := get_parent().get_node_or_null("HouseModel") if get_parent() != null else null
	await preload("res://scripts/systems/static_geometry_batcher.gd").until_grouped(hm)


func _release_batch_hold() -> void:
	var hm := get_parent().get_node_or_null("HouseModel") if get_parent() != null else null
	if hm != null and is_instance_valid(hm) and hm.has_meta("static_batch_hold"):
		hm.remove_meta("static_batch_hold")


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
	# one pair of steps per body: a plain ActorFootsteps or the Guest's own GuestFootsteps already there wins
	if actor == null or actor.get_node_or_null("ActorFootsteps") != null or actor.get_node_or_null("GuestFootsteps") != null:
		return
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
	# [20 Nov playthrough review] white text vanished on the white foyer walls and lamp-lit spots: a wide, soft dark halo
	# behind the glyphs (a thick, translucent shadow) - the readable-on-anything look of shipped games, still no card
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_outline_size", maxi(outline * 3, 9))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)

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

	# Subtitles: bottom-anchored, text only (20 Nov: the dark card behind them annoyed players; the text keeps its outline)
	var sub_panel := PanelContainer.new()
	sub_panel.name = "SubtitleContainer"
	sub_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_panel.modulate.a = 0.0
	var sub_sb := StyleBoxFlat.new()
	sub_sb.bg_color = Color(0, 0, 0, 0)
	sub_sb.corner_radius_top_left = 2   # the game's UI is square-cut (chilla_ui.gd); a hint of softening only
	sub_sb.corner_radius_top_right = 2
	sub_sb.corner_radius_bottom_left = 2
	sub_sb.corner_radius_bottom_right = 2
	sub_sb.content_margin_left = 18
	sub_sb.content_margin_right = 18
	sub_sb.content_margin_top = 8
	sub_sb.content_margin_bottom = 8
	sub_panel.add_theme_stylebox_override("panel", sub_sb)
	_subtitle_container = sub_panel

	var sub := VBoxContainer.new()
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.alignment = BoxContainer.ALIGNMENT_END
	sub.add_theme_constant_override("separation", 2)
	sub_panel.add_child(sub)

	_subtitle_speaker = Label.new()
	_subtitle_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_speaker.add_theme_color_override("font_color", Color(0.92, 0.20, 0.18))
	_outline(_subtitle_speaker, 13, 3)   # [20 Nov review] the name was too small / dark to read on dark scenes
	sub.add_child(_subtitle_speaker)

	_subtitle_text = Label.new()
	_subtitle_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_text.add_theme_color_override("font_color", Color(0.96, 0.96, 0.93))
	_outline(_subtitle_text, 15, 5)   # no card behind it: a heavier edge keeps it readable on the white walls
	sub.add_child(_subtitle_text)
	_ui.add_child(sub_panel)
	_build_skip_button()

	# Fullscreen fade rect for bedtime eyelid closure
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fade_rect)

	get_viewport().size_changed.connect(_layout_hud)
	A11y.settings_changed.connect(_layout_hud)
	_layout_hud()


## Responsive layout: margins/width/font scale with the viewport (tested 1280x720 and smaller).
func _layout_hud() -> void:
	if not is_inside_tree() or get_viewport() == null:
		return
	if _obj_container == null or _subtitle_container == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var touch: Node = get_tree().get_first_node_in_group("touch_controls")
	var scale_h: float = preload("res://scripts/ui/mobile_controls.gd").dp_scale(vp, touch != null and bool(touch.get_meta("qa_touch", false)))
	scale_h *= [1.0, 1.25, 1.5][clampi(int(A11y.subtitle_size), 0, 2)]
	var margin_x := clampf(vp.x * 0.04, 16.0, 56.0)
	if touch != null:
		margin_x += 56.0 * scale_h   # the touch pause button owns the top-left corner
	# Objective block
	var obj_w := clampf(vp.x * 0.36, 220.0, 560.0)
	_obj_container.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_obj_container.position = Vector2(margin_x, clampf(vp.y * 0.04, 14.0, 40.0))
	_obj_label.custom_minimum_size = Vector2(obj_w, 0.0)
	_obj_header.custom_minimum_size = Vector2(obj_w, 0.0)
	I18N.style_text(_obj_label, I18N.ui_lang(), int(round(14.0 * scale_h)), false)
	I18N.style_text(_obj_header, I18N.ui_lang(), int(round(11.0 * scale_h)), false)
	_obj_container.reset_size()
	# Subtitle block: full width minus margins, capped for readability, anchored to the bottom.
	var caption_dp: float = scale_h / [1.0, 1.25, 1.5][clampi(int(A11y.subtitle_size), 0, 2)]
	var sub_w: float = minf(vp.x - margin_x * 2.0, 1000.0 * (caption_dp if touch != null else 1.0))
	# Let long captions use the safe width, then measure actual visible touch targets below.
	var bottom_margin: float = clampf(vp.y * 0.07, 28.0, 90.0)
	if touch != null:
		bottom_margin = 145.0 * scale_h / [1.0, 1.25, 1.5][clampi(int(A11y.subtitle_size), 0, 2)]
	_subtitle_container.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_subtitle_text.custom_minimum_size = Vector2(sub_w, 0.0)
	_subtitle_speaker.custom_minimum_size = Vector2(sub_w, 0.0)
	I18N.style_text(_subtitle_text, I18N.sub_lang(), int(round(16.0 * scale_h)), true)
	I18N.style_text(_subtitle_speaker, I18N.sub_lang(), int(round(12.0 * scale_h)), true)
	if touch != null and I18N.sub_lang() == "ur":
		# Compact Urdu UI face keeps its I18N 1.25 size factor, with less vertical leading on phones.
		_subtitle_text.add_theme_font_override("font", I18N.font_for("ur", false))
		_subtitle_speaker.add_theme_font_override("font", I18N.font_for("ur", false))
	_subtitle_speaker.visible = true
	_subtitle_container.reset_size()
	var caption_left: float = maxf(margin_x, (vp.x - _subtitle_container.size.x) * 0.5)
	var caption_bottom: float = vp.y - bottom_margin
	if touch != null and bool(touch.get("visible")):
		var dp: float = scale_h / [1.0, 1.25, 1.5][clampi(int(A11y.subtitle_size), 0, 2)]
		var targets: Array = (touch.get("_buttons") as Dictionary).values()
		targets.append(touch.get("_stick_bg"))
		for target: Variant in targets:
			if not is_instance_valid(target) or not target is Control or not (target as Control).visible:
				continue
			var bounds: Rect2 = (target as Control).get_global_rect()
			if bounds.end.x > caption_left and bounds.position.x < caption_left + sub_w:
				caption_bottom = minf(caption_bottom, bounds.position.y - 8.0 * dp)
	if touch != null and bool(touch.get("visible")) and _subtitle_container.size.y > caption_bottom - 8.0:
		# Preserve the selected body size; the speaker header yields first on a crowded phone.
		_subtitle_speaker.visible = false
		_subtitle_container.reset_size()
	_subtitle_container.position = Vector2(caption_left, maxf(8.0, caption_bottom - _subtitle_container.size.y))
	# When a large phone caption needs the objective's corner, give the dialogue a clear reading area.
	if not game_ended:
		_subtitle_container.visible = not get_tree().paused and not Game.is_ui_open() and I18N.sub_lang() != "off" and (_subtitle_timer > 0.0 or _subtitle_container.modulate.a > 0.01)
		_obj_container.visible = not get_tree().paused and not Game.is_ui_open() and not (player != null and bool(player.get("cine_lock"))) and not (touch != null and _subtitle_timer > 0.0 and _obj_container.get_global_rect().intersects(_subtitle_container.get_global_rect()))


func set_objective(text: String) -> void:
	_objective_source = text
	if text == "":
		_hide_objective(0.4)
		return
	text = I18N.t(text)   # written language (English source strings are translated; already-translated text passes through)
	if _obj_label:
		I18N.style_text(_obj_label, I18N.ui_lang(), 14)
		_obj_label.text = text
		_layout_hud.call_deferred()
	if not _objective_history.has(text):
		_objective_history.append(text)
		_objective_cue()
	_show_objective(9.0)   # long enough to read twice on a phone; the marker keeps pointing after it fades


## A new objective: a short pencil-on-paper scratch (its own sound - nothing else in the game uses it) and a pulse.
func _objective_cue() -> void:
	var path := "res://assets/audio/real/foley/paper_move.ogg"
	if ResourceLoader.exists(path):
		var p := AudioStreamPlayer.new()
		p.stream = load(path)
		p.volume_db = -17.0
		p.pitch_scale = 1.15
		p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		add_child(p)
		p.play()
		var tw := create_tween()
		tw.tween_interval(0.45)
		tw.tween_property(p, "volume_db", -60.0, 0.2)
		tw.tween_callback(p.queue_free)
	if _obj_container != null:
		_obj_container.pivot_offset = _obj_container.size * 0.5
		var pt := create_tween()
		pt.tween_property(_obj_container, "scale", Vector2(1.04, 1.04), 0.12)
		pt.tween_property(_obj_container, "scale", Vector2.ONE, 0.25)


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
	_obj_tween.tween_property(_obj_container, "modulate:a", 0.5, 1.2)   # quieter screen; still readable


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
		Typewriter.reveal(_subtitle_text, duration, speaker)   # the words type out (the voice itself when voices are off)
	_layout_hud.call_deferred()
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

	window_look_interactable = _create_interactable("WindowLookInteractable", Vector3(5.44, 5.10, -0.35), Vector3(1.4, 1.2, 0.5), "Look Outside Front Window", func():
		_on_interact_window_look()
	)
	window_look_interactable.call("set_enabled", false)

	uncle_room_interactable = _create_interactable("UncleRoomInteractable", Vector3(6.42, 4.06, -11.84), Vector3(2.0, 2.0, 2.0), "Check Chachu's Room", func():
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

	kitchen_window_interactable = _create_interactable("KitchenWindowInteractable", Vector3(6.80, 1.40, -12.40), Vector3(1.2, 1.2, 0.8), "Slide the Door Open", func():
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
	# sit it ON the side table (a ray down from just above), not floating / sunk in it
	# (it waited for the player, which does not exist yet at this point, so the key stayed at y 4.20 inside the desk:
	# "Pick up Brass Cellar Key" with no key to see - playtest 16 Nov. The house colliders need a physics frame or two.)
	(func() -> void:
		for _i in 3:
			await get_tree().physics_frame
		if not is_instance_valid(cellar_key_world_mesh):
			return
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(7.20, 5.0, -10.50), Vector3(7.20, 3.9, -10.50), 1))
		if not hit.is_empty():
			cellar_key_world_mesh.global_position = (hit["position"] as Vector3) + Vector3(0, 0.004, 0)
			if cellar_key_interactable != null:
				cellar_key_interactable.global_position = cellar_key_world_mesh.global_position + Vector3(0, 0.15, 0)).call_deferred()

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


## [P0-01] the second half of _setup_milestones_2_to_4_props, a frame later (staged set-up).
func _setup_milestones_2_to_4_props_2() -> void:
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
	storm_lightning_light.visible = false
	storm_lightning_light.light_color = Color(0.85, 0.90, 1.0)
	add_child(storm_lightning_light)

	# Build Alpha Ending Screen UI
	_build_alpha_ending_screen()


## [20 Nov] a directional light left visible at energy 0 still costs a whole lighting pass every frame (37% of the
## phone GPU time in the house with the storm light + the moon): visible only while it flashes.
func _set_lightning(e: float) -> void:
	storm_lightning_light.light_energy = e
	storm_lightning_light.visible = e > 0.001


func _trigger_lightning_flash() -> void:
	if storm_lightning_light:
		_play_audio_tone(80.0, 0.4, 0.9)
		if A11y.reduce_flashing:
			_set_lightning(0.0)
			return
		_set_lightning(1.6)   # [21 Nov] softer (was 2.4)
		get_tree().create_timer(0.12).timeout.connect(func():
			_set_lightning(0.0)
			get_tree().create_timer(0.08).timeout.connect(func():
				_set_lightning(0.0 if A11y.reduce_flashing else 1.2)
				get_tree().create_timer(0.14).timeout.connect(func():
					_set_lightning(0.0)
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
	_build_cold_room_freezer()
	cellar_lid_body = null
	cellar_pit_mesh = null
	# the yard ground is part of the house model: cut its opening immediately so static batching excludes it, plus deferred fallback
	if is_instance_valid(cellar_world):
		cellar_world.call("cut_ground_hole", get_parent())
	for t in [1.0, 5.0]:
		get_tree().create_timer(t).timeout.connect(func() -> void:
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
	# the real brass key model (supplied horror kit) on a paper tag, big enough to spot in the torch beam, with a glint
	var root_k := Node3D.new()
	root_k.name = "CellarKeyMesh"
	var items := load("res://scripts/systems/escape_items.gd") as GDScript
	var key: Node3D = null
	var brass := "res://assets/props/padlocks_keys/key_brass.glb"   # Argon's CC0 brass key (16 Nov)
	if items != null and ResourceLoader.exists(brass):
		key = items.call("_normalise", (load(brass) as PackedScene).instantiate(), 0.11)
	elif items != null:
		key = items.call("make_model", "key_basement", self)
	if key != null:
		root_k.add_child(key)
		key.scale *= 1.4
		key.rotation = Vector3(0.0, 0.6, 0.0)
	var glint := OmniLight3D.new()
	glint.light_color = Color(1.0, 0.85, 0.5)
	glint.light_energy = 0.35
	glint.omni_range = 0.7
	glint.shadow_enabled = false
	glint.set_meta("atm_tamed", true)
	root_k.add_child(glint)
	glint.position = Vector3(0, 0.12, 0)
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
	sub.text = I18N.t(_ending_title)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.92, 0.92, 0.90))
	I18N.style_text(sub,I18N.ui_lang(),16)
	center.add_child(sub)

	var desc := Label.new()
	_end_desc = desc
	desc.text = I18N.t(_ending_description)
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
const HALL_FIGURE_ENABLED := false
var _hall_fig := 0          # 0 not yet, 1 standing there, 2 done
var _hall_fig_t := 0.0
var _hall_fig_seen := 0.0

func _tick_hall_figure(delta: float) -> void:
	# developer, 16 Nov: "entering Chachu's room, his model suddenly appears and vanishes - remove that". The hall figure is
	# off; he is seen only at the gate from the window.
	if HALL_FIGURE_ENABLED == false:
		return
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
		# never caught in the beam: if he is still on screen he goes the same way (torch stutter), never a plain blink-out
		var on_screen := false
		if cam != null:
			var to2 := (uncle_actor.global_position + Vector3(0, 1.4, 0)) - cam.global_position
			on_screen = to2.length() < 14.0 and (-cam.global_transform.basis.z).dot(to2.normalized()) > 0.55
		if on_screen:
			_hall_figure_vanish()
		else:
			uncle_actor.visible = false


func _hall_figure_vanish() -> void:
	_silence_before_reveal(1.4)
	JumpScareFX.sting(self, 0.45)   # it reads as a scare, not as a rendering glitch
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
			show_subtitle("Noor", "...Chachu?", 2.0))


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
		show_subtitle("Noor", "...Chachu's up?", 2.2)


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
			show_subtitle("Noor", "...He was watching me.", 2.4))


func _build_cold_room_freezer() -> void:
	var freezer: Node3D = Node3D.new()
	freezer.name = "ColdRoomFreezer"
	add_child(freezer)
	freezer.position = Vector3(2.9, -2.4, -24.0)
	_prop_box(freezer, Vector3(1.35, 0.80, 0.64), Vector3(0, 0.40, 0), Color(0.46, 0.48, 0.44), 0.18)
	_prop_box(freezer, Vector3(1.39, 0.07, 0.68), Vector3(0, 0.835, 0), Color(0.61, 0.62, 0.55), 0.12)
	_prop_box(freezer, Vector3(1.3, 0.025, 0.04), Vector3(0, 0.79, 0.34), Color(0.11, 0.10, 0.08))
	_prop_box(freezer, Vector3(0.24, 0.04, 0.06), Vector3(0.26, 0.88, 0.28), Color(0.10, 0.11, 0.10), 0.5)
	# A solid padlock body and steel shackle secure the lid; no extra collectible key.
	_prop_box(freezer, Vector3(0.09, 0.12, 0.035), Vector3(0.26, 0.73, 0.37), Color(0.30, 0.22, 0.09), 0.7)
	var shackle: MeshInstance3D = MeshInstance3D.new()
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.025
	ring.outer_radius = 0.037
	ring.rings = 8
	ring.ring_segments = 6
	shackle.mesh = ring
	shackle.position = Vector3(0.26, 0.80, 0.36)
	shackle.rotation.x = PI * 0.5
	freezer.add_child(shackle)
	var body: StaticBody3D = StaticBody3D.new()
	var collision: CollisionShape3D = CollisionShape3D.new()
	var bounds: BoxShape3D = BoxShape3D.new()
	bounds.size = Vector3(1.35, 0.87, 0.64)
	collision.shape = bounds
	collision.position.y = 0.435
	body.add_child(collision)
	freezer.add_child(body)
	var label: Label3D = Label3D.new()
	label.text = I18N.t("COLD ROOM")
	label.font = I18N.font_for(I18N.ui_lang())
	label.font_size = 26
	label.pixel_size = 0.0025
	label.modulate = Color(0.13, 0.08, 0.06)
	label.outline_size = 0
	label.position = Vector3(-0.20, 0.44, 0.326)
	freezer.add_child(label)
	var inspect: Node = _create_interactable("InspectColdRoomFreezer", Vector3(2.9, -1.8, -23.6), Vector3(1.2, 0.65, 0.3), "Inspect the padlocked freezer", func() -> void:
		_say("res://assets/audio/voice/noor_freezer_discovery.ogg", "Noor", "A padlock on the freezer. 'Mutton from the cold room'... Don't open it. Just leave.", 5.0))
	inspect.remove_meta("enabled_at")


var _bilal_school_id_view: SubViewport = null

func _bilal_school_id_material() -> StandardMaterial3D:
	# The supplied laminated card names a different boy. Compose the canonical ID at runtime;
	# the shared source artwork stays untouched and the lifted card's existing animation remains.
	if not is_instance_valid(_bilal_school_id_view):
		_bilal_school_id_view = SubViewport.new()
		_bilal_school_id_view.name = "BilalSchoolID"
		_bilal_school_id_view.size = Vector2i(512, 320)
		_bilal_school_id_view.disable_3d = true
		_bilal_school_id_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(_bilal_school_id_view)
		var paper: ColorRect = ColorRect.new()
		paper.color = Color(0.76, 0.75, 0.66)
		paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_bilal_school_id_view.add_child(paper)
		var band: ColorRect = ColorRect.new()
		band.color = Color(0.06, 0.16, 0.18)
		band.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		band.offset_bottom = 68.0
		_bilal_school_id_view.add_child(band)
		var heading: Label = Label.new()
		heading.text = I18N.t("GULSHAN PUBLIC HIGH SCHOOL")
		heading.position = Vector2(12, 8)
		heading.size = Vector2(488, 52)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		I18N.style_text(heading, I18N.ui_lang(), 25)
		_bilal_school_id_view.add_child(heading)
		var photograph: TextureRect = TextureRect.new()
		var portrait: AtlasTexture = AtlasTexture.new()
		portrait.atlas = load("res://assets/story_art/polaroid_bilal.png") as Texture2D
		portrait.region = Rect2(154, 40, 220, 290)
		photograph.texture = portrait
		photograph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photograph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		photograph.position = Vector2(16, 88)
		photograph.size = Vector2(145, 190)
		_bilal_school_id_view.add_child(photograph)
		var details: VBoxContainer = VBoxContainer.new()
		details.position = Vector2(181, 84)
		details.size = Vector2(308, 205)
		details.add_theme_constant_override("separation", 8)
		_bilal_school_id_view.add_child(details)
		for field: String in ["STUDENT ID", "BILAL AHMED", "Age: 17", "Schoolboy / evening delivery rider"]:
			var label: Label = Label.new()
			label.text = I18N.t(field)
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.custom_minimum_size.x = 308.0
			label.add_theme_color_override("font_color", Color(0.04, 0.09, 0.10))
			I18N.style_text(label, I18N.ui_lang(), 27 if field == "BILAL AHMED" else 21)
			details.add_child(label)
	var laminate: StandardMaterial3D = StandardMaterial3D.new()
	laminate.albedo_texture = _bilal_school_id_view.get_texture()
	laminate.albedo_color = Color(0.86, 0.82, 0.78)
	laminate.roughness = 0.45
	laminate.cull_mode = BaseMaterial3D.CULL_DISABLED
	laminate.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return laminate


## [21 Nov] the camera clipped through the back of Chachu's head when the player stood in his path (the foyer walk-in).
## Inside 0.38 m of his body (a vertical capsule, shin to crown) he fades out; anything further is untouched (the stair
## startle, the scares and every conversation are further than that). Only writes when the value changes.
var _uncle_meshes: Array = []
var _uncle_fade := 0.0

func _tick_uncle_near_fade() -> void:
	if uncle_actor == null or not is_instance_valid(uncle_actor) or not uncle_actor.is_visible_in_tree() or player == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var base := uncle_actor.global_position
	var c := cam.global_position
	var y := clampf(c.y, base.y + 0.3, base.y + 1.75)
	var d := Vector2(c.x - base.x, c.z - base.z).length() if absf(c.y - y) < 0.001 else Vector3(c.x - base.x, c.y - y, c.z - base.z).length()
	var want := 1.0 - smoothstep(0.32, 0.52, d)   # 0.52: the foyer walk-past filled the screen with his ear and neck seam
	if absf(want - _uncle_fade) < 0.02:
		return
	_uncle_fade = want
	if _uncle_meshes.is_empty():
		_uncle_meshes = uncle_actor.find_children("*", "GeometryInstance3D", true, false)
	for gi in _uncle_meshes:
		if is_instance_valid(gi):
			(gi as GeometryInstance3D).transparency = want
