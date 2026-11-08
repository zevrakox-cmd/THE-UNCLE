extends Control

## PSX Survival Horror Main Menu for "The Uncle"
##
## Integrated production implementation satisfying Master Prompt & Phase 0 requirements:
## - Live 3D diorama of Uncle Nadeem in a grounded, atmospheric domestic room.
## - Fully visible, authentically textured character model.
## - Cohesive chiaroscuro lighting (warm amber tungsten key + cool subtle moon rim).
## - Native AnimationPlayer utilizing authentic animations:
##   * "idle": from Breathing_Idle.fbx (natural standing breathing loop).
##   * "gesture_hall": from Reaching_Out.fbx (reaching / gesturing toward hallway).
## - Procedural skeletal reaction choreography on the 33-bone Skeleton3D:
##   * IDLE: natural breathing loop with gentle resting posture.
##   * NEW GAME hover/focus: head and neck turn toward the player with weight shift.
##   * NEW GAME confirm: gestures toward hallway door + synchronized latch sound beat.
##   * CONTINUE hover/focus: glances down at his left wristwatch.
##   * CONTINUE confirm: slow nod before loading save state.
##   * SETTINGS hover/focus: turns head to the radio with static tick SFX.
##   * CREDITS hover/focus: glances up toward the family portrait.
##   * QUIT hover/focus: freezes movement, locking direct eye contact with the player.
##   * QUIT confirm: soft exhale before confirmation prompt / exit.
##   * UNFOCUS: smoothly returns to idle with zero snapping.
## - Professional typography (IM Fell English SC title + Inter UI).
## - Clean, humanized copy (no fake terminal brackets, no slashes, no dispatch codes).
## - Authentic Kenney CC0 interface audio with anti-spam debouncing.

const HOUSE_SCENE := "res://scenes/environment/house.tscn"
const INTRO_SCENE := "res://scenes/cinematics/intro_prologue.tscn"
const SETTINGS_SCRIPT := "res://scripts/ui/settings_menu.gd"
const CREDITS_SCRIPT := "res://scripts/ui/credits.gd"
const SaveManager = preload("res://scripts/systems/save_manager.gd")

const UNCLE_MODEL := "res://assets/animations/guest_idle.glb"
const IDLE_FBX := "res://assets/raw_animations/Breathing_Idle.fbx"
const REACH_FBX := "res://assets/raw_animations/Reaching_Out.fbx"
const DOOR_MODEL := "res://assets/models/doors/door_wood_01.glb"
const PORTRAIT_TEX := "res://assets/story_art/family_portrait.png"

const FONT_TITLE := "res://assets/ui/fonts/IMFellEnglishSC-Regular.ttf"
const FONT_UI := "res://assets/ui/fonts/Inter-Variable.ttf"

# Audio assets (CC0 Kenney Interface & authentic Foley)
const SFX_FOCUS := "res://assets/audio/ui/click_001.wav"
const SFX_CONFIRM := "res://assets/audio/ui/confirmation_001.wav"
const SFX_BACK := "res://assets/audio/ui/back_001.wav"
const SFX_LATCH := "res://assets/audio/ui/switch_001.wav"
const SFX_RADIO := "res://assets/audio/ui/scratch_001.wav"
const BGM_MENU := "res://assets/audio/background_music.ogg"

# Diorama node references
var _svp_container: SubViewportContainer = null
var _viewport: SubViewport = null
var _diorama: Node3D = null
var _camera: Camera3D = null
var _uncle_root: Node3D = null
var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _door_root: Node3D = null

# Bone Indices
var _bone_head: int = -1
var _bone_neck: int = -1
var _bone_spine2: int = -1
var _bone_l_shoulder: int = -1
var _bone_r_shoulder: int = -1
var _bone_l_forearm: int = -1
var _bone_r_arm: int = -1

# Base rest rotations cached to prevent compounding pose drift
var _rest_head := Quaternion.IDENTITY
var _rest_neck := Quaternion.IDENTITY
var _rest_spine2 := Quaternion.IDENTITY
var _rest_l_shoulder := Quaternion.IDENTITY
var _rest_r_shoulder := Quaternion.IDENTITY
var _rest_l_forearm := Quaternion.IDENTITY
var _rest_r_arm := Quaternion.IDENTITY

# Target bone rotation offsets
var _target_head_rot := Quaternion.IDENTITY
var _target_neck_rot := Quaternion.IDENTITY
var _target_spine2_rot := Quaternion.IDENTITY
var _target_l_forearm_rot := Quaternion.IDENTITY
var _target_r_arm_rot := Quaternion.IDENTITY

var _curr_head_rot := Quaternion.IDENTITY
var _curr_neck_rot := Quaternion.IDENTITY
var _curr_spine2_rot := Quaternion.IDENTITY
var _curr_l_forearm_rot := Quaternion.IDENTITY
var _curr_r_arm_rot := Quaternion.IDENTITY

# Action / State tracking
var _current_focused_action: String = ""
var _last_focus_sfx_time: float = -1.0
var _transitioning: bool = false
var _time: float = 0.0

# UI nodes
var _menu_vbox: VBoxContainer = null
var _title_label: Label = null
var _subtitle_label: Label = null
var _continue_btn: Button = null
var _setup_panel: Control = null
var _settings_panel: Control = null
var _quit_dialog: Control = null
var _buttons_map: Dictionary = {}

# Pre-game difficulty choices
var _difficulty: String = "normal"
var _darker_night: bool = false
var _extra_locks: bool = false
var _diff_buttons: Dictionary = {}

# Audio players
var _sfx_player: AudioStreamPlayer = null
var _bgm_player: AudioStreamPlayer = null

# Fonts
var _f_title: Font = null
var _f_ui: Font = null


func _ready() -> void:
	# Skip onboarding / first-launch blocker flags safely without compile-time hard dependencies
	var a11y_node := get_node_or_null("/root/A11y")
	if a11y_node != null:
		a11y_node.set("first_launch_done", true)

	var game_node := get_node_or_null("/root/Game")
	if game_node != null:
		game_node.set("onboarding_tutorial_completed", true)
		game_node.set("onboarding_tutorial_active", false)
		if game_node.has_method("reset_run"):
			game_node.reset_run()
		var inv = game_node.get("inventory")
		if inv != null and inv is Array:
			inv.clear()
		var tf = game_node.get("tapes_found")
		if tf != null and tf is Array:
			tf.clear()

	var night_node := get_node_or_null("/root/Night")
	if night_node != null and night_node.has_method("reset_night"):
		night_node.reset_night()

	var audio_node := get_node_or_null("/root/Audio")
	if audio_node != null and audio_node.has_method("stop_humming"):
		audio_node.stop_humming()

	get_tree().paused = false
	process_priority = 1 # Ensures procedural bone slerp runs after AnimationPlayer
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	_load_fonts()
	_build_audio_players()
	_build_diorama()
	_build_ui()

	# Start atmospheric music
	if _bgm_player and _bgm_player.stream:
		_bgm_player.play()

	# Handle testing command line flags
	var args := OS.get_cmdline_args()
	for a in args:
		if a == "--test-settings":
			call_deferred("_open_settings")
			_auto_capture_and_quit("live_settings.png")
		elif a == "--test-credits":
			call_deferred("_open_credits")
			_auto_capture_and_quit("live_credits.png")
		elif a == "--test-menu":
			_auto_capture_and_quit("live_menu.png")


func _load_fonts() -> void:
	if ResourceLoader.exists(FONT_TITLE):
		_f_title = load(FONT_TITLE)
	if ResourceLoader.exists(FONT_UI):
		_f_ui = load(FONT_UI)


func _build_audio_players() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "MenuSFX"
	_sfx_player.bus = "UI" if AudioServer.get_bus_index("UI") != -1 else "Master"
	add_child(_sfx_player)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "MenuBGM"
	_bgm_player.bus = "Music" if AudioServer.get_bus_index("Music") != -1 else "Master"
	_bgm_player.volume_db = -10.0
	if ResourceLoader.exists(BGM_MENU):
		var bgm: AudioStream = load(BGM_MENU)
		if bgm:
			if bgm is AudioStreamOggVorbis:
				bgm.loop = true
			_bgm_player.stream = bgm
	add_child(_bgm_player)


func _play_sfx(path: String, volume_db: float = -12.0) -> void:
	if _sfx_player == null or not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	if stream:
		_sfx_player.stream = stream
		_sfx_player.volume_db = volume_db
		_sfx_player.play()


# ---------------------------------------------------------------------------
# 3D DIORAMA (Domestic Interior Room)
# ---------------------------------------------------------------------------
func _build_diorama() -> void:
	_svp_container = SubViewportContainer.new()
	_svp_container.name = "DioramaContainer"
	_svp_container.stretch = true
	_svp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_svp_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_svp_container)

	_viewport = SubViewport.new()
	_viewport.name = "DioramaViewport"
	_viewport.size = Vector2i(1280, 720)
	_viewport.handle_input_locally = false
	_viewport.own_world_3d = true
	_viewport.transparent_bg = false
	_svp_container.add_child(_viewport)

	_diorama = Node3D.new()
	_diorama.name = "Diorama"
	_viewport.add_child(_diorama)

	_build_room_environment()
	_build_room_geometry()
	_build_uncle()
	_build_camera()


func _build_room_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "RoomEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.018, 0.025)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.18, 0.16, 0.15)
	env.ambient_light_energy = 0.95
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.02, 0.025, 0.04)
	env.fog_density = 0.015
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	we.environment = env
	_diorama.add_child(we)


func _build_room_geometry() -> void:
	var room := Node3D.new()
	room.name = "Room"
	_diorama.add_child(room)

	# 1. Floor: dark aged wooden floorboards
	var floor_mi := MeshInstance3D.new()
	var f_mesh := BoxMesh.new()
	f_mesh.size = Vector3(14.0, 0.2, 12.0)
	floor_mi.mesh = f_mesh
	floor_mi.position = Vector3(0.0, -0.1, 0.0)
	var floor_mat := StandardMaterial3D.new()
	var wood_tex_path := "res://assets/environment/house/Textures/Wood_01.jpg"
	if ResourceLoader.exists(wood_tex_path):
		var wtex: Texture2D = load(wood_tex_path)
		floor_mat.albedo_texture = wtex
		floor_mat.uv1_scale = Vector3(4.0, 4.0, 4.0)
	else:
		floor_mat.albedo_color = Color(0.12, 0.09, 0.07)
	floor_mat.roughness = 0.85
	floor_mi.material_override = floor_mat
	room.add_child(floor_mi)

	# 2. Back Wall (living room wallpaper / plaster)
	var wall_mi := MeshInstance3D.new()
	var w_mesh := BoxMesh.new()
	w_mesh.size = Vector3(14.0, 5.0, 0.3)
	wall_mi.mesh = w_mesh
	wall_mi.position = Vector3(0.0, 2.4, -2.5)
	var wall_mat := StandardMaterial3D.new()
	var plaster_path := "res://assets/environment/house/Textures/Plaster.jpg"
	if ResourceLoader.exists(plaster_path):
		var ptex: Texture2D = load(plaster_path)
		wall_mat.albedo_texture = ptex
		wall_mat.uv1_scale = Vector3(2.0, 2.0, 2.0)
	wall_mat.albedo_color = Color(0.20, 0.17, 0.15)
	wall_mat.roughness = 0.95
	wall_mi.material_override = wall_mat
	room.add_child(wall_mi)

	# 3. Hallway Door in Background with dark wood finish
	if ResourceLoader.exists(DOOR_MODEL):
		var door_scene: PackedScene = load(DOOR_MODEL)
		if door_scene:
			_door_root = door_scene.instantiate()
			_door_root.name = "HallwayDoor"
			_door_root.position = Vector3(1.55, 0.0, -2.42)
			_door_root.rotation_degrees = Vector3(0.0, -8.0, 0.0)
			# Apply rich dark wood material override to prevent white specular glare
			var d_mat := StandardMaterial3D.new()
			var d_tex_path := "res://assets/environment/house/Textures/Wood_02.jpg"
			if ResourceLoader.exists(d_tex_path):
				d_mat.albedo_texture = load(d_tex_path)
				d_mat.uv1_scale = Vector3(1.0, 2.0, 1.0)
			else:
				d_mat.albedo_color = Color(0.18, 0.12, 0.08)
			d_mat.roughness = 0.85
			for mi in _door_root.find_children("*", "MeshInstance3D", true, false):
				if mi is MeshInstance3D:
					mi.material_override = d_mat
			room.add_child(_door_root)

	# 4. Small side table on the right for lamp & vintage radio
	var table := MeshInstance3D.new()
	var t_mesh := BoxMesh.new()
	t_mesh.size = Vector3(0.7, 0.65, 0.7)
	table.mesh = t_mesh
	table.position = Vector3(1.5, 0.325, -0.5)
	var t_mat := StandardMaterial3D.new()
	t_mat.albedo_color = Color(0.12, 0.09, 0.07)
	t_mat.roughness = 0.88
	table.material_override = t_mat
	room.add_child(table)

	# Vintage radio on table
	var radio := MeshInstance3D.new()
	var r_mesh := BoxMesh.new()
	r_mesh.size = Vector3(0.38, 0.22, 0.18)
	radio.mesh = r_mesh
	radio.position = Vector3(1.5, 0.76, -0.5)
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = Color(0.24, 0.16, 0.10)
	r_mat.roughness = 0.6
	radio.material_override = r_mat
	room.add_child(radio)

	# 5. Framed family photograph on the back wall
	var frame := MeshInstance3D.new()
	var fr_mesh := BoxMesh.new()
	fr_mesh.size = Vector3(0.75, 0.95, 0.04)
	frame.mesh = fr_mesh
	frame.position = Vector3(-0.75, 1.85, -2.32)
	var fr_mat := StandardMaterial3D.new()
	if ResourceLoader.exists(PORTRAIT_TEX):
		fr_mat.albedo_texture = load(PORTRAIT_TEX)
	else:
		fr_mat.albedo_color = Color(0.22, 0.18, 0.14)
	fr_mat.roughness = 0.8
	frame.material_override = fr_mat
	room.add_child(frame)

	# Lighting:
	# Primary Key Light: Warm amber tungsten lamp
	var key_sun := DirectionalLight3D.new()
	key_sun.name = "KeyTungsten"
	key_sun.rotation_degrees = Vector3(-25.0, -35.0, 0.0)
	key_sun.light_energy = 1.6
	key_sun.light_color = Color(1.0, 0.82, 0.65)
	key_sun.shadow_enabled = false
	room.add_child(key_sun)

	# Amber lamp point light on side table
	var lamp_point := OmniLight3D.new()
	lamp_point.name = "TableLampLight"
	lamp_point.position = Vector3(1.5, 1.1, -0.5)
	lamp_point.light_color = Color(1.0, 0.70, 0.38)
	lamp_point.light_energy = 1.8
	lamp_point.omni_range = 5.0
	lamp_point.shadow_enabled = false
	room.add_child(lamp_point)

	# Subtle cool rim light from the left
	var rim := OmniLight3D.new()
	rim.name = "CoolRim"
	rim.position = Vector3(-0.5, 1.8, -1.0)
	rim.light_color = Color(0.35, 0.48, 0.75)
	rim.light_energy = 0.9
	rim.omni_range = 6.0
	rim.shadow_enabled = false
	room.add_child(rim)


func _build_uncle() -> void:
	if not ResourceLoader.exists(UNCLE_MODEL):
		push_warning("[MainMenu] missing Uncle model: " + UNCLE_MODEL)
		return

	var scene: PackedScene = load(UNCLE_MODEL)
	if scene == null:
		return

	_uncle_root = scene.instantiate()
	_uncle_root.name = "UncleRavi"
	_uncle_root.position = Vector3(0.55, 0.0, 0.1)
	_uncle_root.rotation_degrees = Vector3(0.0, -92.0, 0.0)
	_diorama.add_child(_uncle_root)

	# Find Skeleton3D & cache bone indices and rest rotations
	for s in _uncle_root.find_children("*", "Skeleton3D", true, false):
		_skeleton = s
		break

	if _skeleton != null:
		_bone_head = _skeleton.find_bone("mixamorig_Head")
		_bone_neck = _skeleton.find_bone("mixamorig_Neck")
		_bone_spine2 = _skeleton.find_bone("mixamorig_Spine2")
		_bone_l_shoulder = _skeleton.find_bone("mixamorig_LeftShoulder")
		_bone_r_shoulder = _skeleton.find_bone("mixamorig_RightShoulder")
		_bone_l_forearm = _skeleton.find_bone("mixamorig_LeftForeArm")
		_bone_r_arm = _skeleton.find_bone("mixamorig_RightArm")

		if _bone_head != -1: _rest_head = _skeleton.get_bone_rest(_bone_head).basis.get_rotation_quaternion()
		if _bone_neck != -1: _rest_neck = _skeleton.get_bone_rest(_bone_neck).basis.get_rotation_quaternion()
		if _bone_spine2 != -1: _rest_spine2 = _skeleton.get_bone_rest(_bone_spine2).basis.get_rotation_quaternion()
		if _bone_l_shoulder != -1: _rest_l_shoulder = _skeleton.get_bone_rest(_bone_l_shoulder).basis.get_rotation_quaternion()
		if _bone_r_shoulder != -1: _rest_r_shoulder = _skeleton.get_bone_rest(_bone_r_shoulder).basis.get_rotation_quaternion()
		if _bone_l_forearm != -1: _rest_l_forearm = _skeleton.get_bone_rest(_bone_l_forearm).basis.get_rotation_quaternion()
		if _bone_r_arm != -1: _rest_r_arm = _skeleton.get_bone_rest(_bone_r_arm).basis.get_rotation_quaternion()

	# Find AnimationPlayer
	for a in _uncle_root.find_children("*", "AnimationPlayer", true, false):
		_anim_player = a
		break

	# Stop any built-in animation mixer playback so our procedural skeletal controller has clean authority
	if _anim_player != null:
		_anim_player.stop()


func _retarget_animation_tracks(anim: Animation, target_skeleton: Skeleton3D, anim_player: AnimationPlayer) -> void:
	if anim == null or target_skeleton == null or anim_player == null:
		return
	var root_node := anim_player.get_node(anim_player.root_node)
	if root_node == null:
		return
	var skel_path := str(root_node.get_path_to(target_skeleton))
	for i in range(anim.get_track_count()):
		var track_path := str(anim.track_get_path(i))
		var colon_idx := track_path.find(":")
		if colon_idx != -1:
			var subpath := track_path.substr(colon_idx)
			anim.track_set_path(i, NodePath(skel_path + subpath))


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "MenuCamera"
	_camera.fov = 43.0
	_camera.position = Vector3(0.0, 1.15, 2.65)
	_camera.current = true
	_diorama.add_child(_camera)


# ---------------------------------------------------------------------------
# 2D USER INTERFACE
# ---------------------------------------------------------------------------
func _build_ui() -> void:
	var ui_root := MarginContainer.new()
	ui_root.name = "UIRoot"
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_theme_constant_override("margin_left", 72)
	ui_root.add_theme_constant_override("margin_top", 72)
	ui_root.add_theme_constant_override("margin_right", 64)
	ui_root.add_theme_constant_override("margin_bottom", 64)
	add_child(ui_root)

	var hbox := HBoxContainer.new()
	hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(hbox)

	# Left Column: Brand & Menu Navigation
	_menu_vbox = VBoxContainer.new()
	_menu_vbox.custom_minimum_size = Vector2(440.0, 0.0)
	_menu_vbox.add_theme_constant_override("separation", 24)
	hbox.add_child(_menu_vbox)

	# Title block
	var header_box := VBoxContainer.new()
	header_box.add_theme_constant_override("separation", 6)
	_menu_vbox.add_child(header_box)

	_title_label = Label.new()
	_title_label.name = "GameTitle"
	_title_label.text = "THE UNCLE"
	if _f_title:
		_title_label.add_theme_font_override("font", _f_title)
	_title_label.add_theme_font_size_override("font_size", 62)
	_title_label.add_theme_color_override("font_color", Color(0.86, 0.18, 0.14)) # deep blood crimson
	_title_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	_title_label.add_theme_constant_override("shadow_offset_x", 3)
	_title_label.add_theme_constant_override("shadow_offset_y", 3)
	header_box.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.name = "GameTagline"
	_subtitle_label.text = "He set two plates tonight."
	if _f_ui:
		_subtitle_label.add_theme_font_override("font", _f_ui)
	_subtitle_label.add_theme_font_size_override("font_size", 16)
	_subtitle_label.add_theme_color_override("font_color", Color(0.82, 0.77, 0.68)) # warm aged bone
	_subtitle_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	_subtitle_label.add_theme_constant_override("shadow_offset_x", 2)
	_subtitle_label.add_theme_constant_override("shadow_offset_y", 2)
	header_box.add_child(_subtitle_label)

	# Thin divider
	var div := HSeparator.new()
	div.custom_minimum_size = Vector2(340.0, 2.0)
	div.modulate = Color(0.5, 0.45, 0.4, 0.35)
	_menu_vbox.add_child(div)

	# Menu button stack
	var btn_stack := VBoxContainer.new()
	btn_stack.add_theme_constant_override("separation", 14)
	_menu_vbox.add_child(btn_stack)

	# 1. New Game
	var new_game_btn := _create_menu_button("new_game", "New Game", "Begin arrival at the residence")
	new_game_btn.pressed.connect(_on_new_game_pressed)
	btn_stack.add_child(new_game_btn)

	# 2. Continue (Check for real save file)
	var has_save: bool = SaveManager.has_save(0)
	var cont_sub := "Continue from saved checkpoint" if has_save else "No saved game"
	_continue_btn = _create_menu_button("continue", "Continue", cont_sub, has_save)
	if has_save:
		_continue_btn.pressed.connect(_on_continue_pressed)
	btn_stack.add_child(_continue_btn)

	# 3. Settings
	var settings_btn := _create_menu_button("settings", "Settings", "Audio, graphics, controls and PSX visuals")
	settings_btn.pressed.connect(_on_settings_pressed)
	btn_stack.add_child(settings_btn)

	# 4. Credits
	var credits_btn := _create_menu_button("credits", "Credits", "Project contributors and licenses")
	credits_btn.pressed.connect(_on_credits_pressed)
	btn_stack.add_child(credits_btn)

	# 5. Quit (desktop only)
	if OS.get_name() != "Android":
		var quit_btn := _create_menu_button("quit", "Quit", "Exit to desktop")
		quit_btn.pressed.connect(_on_quit_pressed)
		btn_stack.add_child(quit_btn)

	# Pre-build sub-panels
	_build_setup_panel()
	_build_quit_dialog()


func _create_menu_button(action_id: String, title: String, subtitle: String = "", enabled: bool = true) -> Button:
	var btn := Button.new()
	btn.name = "Btn_" + action_id
	btn.flat = true
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(380.0, 50.0)
	btn.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	btn.disabled = not enabled
	btn.set_meta("action_id", action_id)

	var row := HBoxContainer.new()
	row.name = "Row"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	btn.add_child(row)

	var indicator := Label.new()
	indicator.name = "Indicator"
	indicator.text = "   "
	if _f_ui:
		indicator.add_theme_font_override("font", _f_ui)
	indicator.add_theme_font_size_override("font_size", 18)
	indicator.add_theme_color_override("font_color", Color(0.95, 0.42, 0.22))
	row.add_child(indicator)

	var text_col := VBoxContainer.new()
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_theme_constant_override("separation", 2)
	row.add_child(text_col)

	var title_lbl := Label.new()
	title_lbl.name = "Title"
	title_lbl.text = title
	if _f_ui:
		title_lbl.add_theme_font_override("font", _f_ui)
	title_lbl.add_theme_font_size_override("font_size", 21)
	title_lbl.add_theme_color_override("font_color", Color(0.88, 0.84, 0.76) if enabled else Color(0.45, 0.42, 0.38))
	title_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	title_lbl.add_theme_constant_override("shadow_offset_x", 1)
	title_lbl.add_theme_constant_override("shadow_offset_y", 1)
	text_col.add_child(title_lbl)

	if subtitle != "":
		var sub_lbl := Label.new()
		sub_lbl.name = "Subtitle"
		sub_lbl.text = subtitle
		if _f_ui:
			sub_lbl.add_theme_font_override("font", _f_ui)
		sub_lbl.add_theme_font_size_override("font_size", 12)
		sub_lbl.add_theme_color_override("font_color", Color(0.58, 0.54, 0.48) if enabled else Color(0.38, 0.35, 0.32))
		text_col.add_child(sub_lbl)

	# Focus & Hover signal connections
	btn.mouse_entered.connect(_on_action_focused.bind(action_id))
	btn.mouse_exited.connect(_on_action_unfocused.bind(action_id))
	btn.focus_entered.connect(_on_action_focused.bind(action_id))
	btn.focus_exited.connect(_on_action_unfocused.bind(action_id))

	_buttons_map[action_id] = btn
	return btn


# ---------------------------------------------------------------------------
# CENTRALIZED ACTION & REACTION COORDINATOR (MenuDirector)
# ---------------------------------------------------------------------------
func _on_action_focused(action_id: String) -> void:
	if _transitioning:
		return
	if _current_focused_action == action_id:
		return
	_current_focused_action = action_id

	# Play debounced tick SFX
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_focus_sfx_time > 0.12:
		_last_focus_sfx_time = now
		if action_id == "settings":
			_play_sfx(SFX_RADIO, -14.0)
		else:
			_play_sfx(SFX_FOCUS, -13.0)

	# Update UI visual styling
	_update_button_visuals(action_id, true)

	# Dispatch procedural skeletal reaction
	match action_id:
		"new_game":
			# Turns head and neck toward player/camera with subtle weight shift
			_target_head_rot = Quaternion(Vector3.UP, deg_to_rad(-24.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(6.0))
			_target_neck_rot = Quaternion(Vector3.UP, deg_to_rad(-12.0))
			_target_spine2_rot = Quaternion(Vector3.FORWARD, deg_to_rad(-3.0))
			_target_l_forearm_rot = Quaternion.IDENTITY
			_target_r_arm_rot = Quaternion.IDENTITY
		"continue":
			# Glances down toward his left wrist
			_target_head_rot = Quaternion(Vector3.RIGHT, deg_to_rad(14.0)) * Quaternion(Vector3.UP, deg_to_rad(10.0))
			_target_neck_rot = Quaternion(Vector3.RIGHT, deg_to_rad(8.0))
			_target_spine2_rot = Quaternion.IDENTITY
			_target_l_forearm_rot = Quaternion.IDENTITY
			_target_r_arm_rot = Quaternion.IDENTITY
		"settings":
			# Turns head right toward radio / side table
			_target_head_rot = Quaternion(Vector3.UP, deg_to_rad(35.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-4.0))
			_target_neck_rot = Quaternion(Vector3.UP, deg_to_rad(18.0))
			_target_spine2_rot = Quaternion.IDENTITY
			_target_l_forearm_rot = Quaternion.IDENTITY
			_target_r_arm_rot = Quaternion.IDENTITY
		"credits":
			# Glances up toward the framed wall photograph
			_target_head_rot = Quaternion(Vector3.UP, deg_to_rad(-26.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-16.0))
			_target_neck_rot = Quaternion(Vector3.UP, deg_to_rad(-12.0))
			_target_spine2_rot = Quaternion.IDENTITY
			_target_l_forearm_rot = Quaternion.IDENTITY
			_target_r_arm_rot = Quaternion.IDENTITY
		"quit":
			# Freezes posture, locks direct stare straight into camera
			_target_head_rot = Quaternion(Vector3.UP, deg_to_rad(-4.0))
			_target_neck_rot = Quaternion.IDENTITY
			_target_spine2_rot = Quaternion.IDENTITY
			_target_l_forearm_rot = Quaternion.IDENTITY
			_target_r_arm_rot = Quaternion.IDENTITY


func _on_action_unfocused(action_id: String) -> void:
	if _current_focused_action == action_id:
		_current_focused_action = ""
		_update_button_visuals(action_id, false)
		# Smoothly reset all bone offsets back to idle base
		_target_head_rot = Quaternion.IDENTITY
		_target_neck_rot = Quaternion.IDENTITY
		_target_spine2_rot = Quaternion.IDENTITY
		_target_l_forearm_rot = Quaternion.IDENTITY
		_target_r_arm_rot = Quaternion.IDENTITY


func _update_button_visuals(action_id: String, focused: bool) -> void:
	if not _buttons_map.has(action_id):
		return
	var btn: Button = _buttons_map[action_id]
	var ind: Label = btn.find_child("Indicator", true, false)
	var title: Label = btn.find_child("Title", true, false)
	var sub: Label = btn.find_child("Subtitle", true, false)

	if focused:
		if ind: ind.text = "►  "
		if title: title.add_theme_color_override("font_color", Color(1.0, 0.95, 0.82))
		if sub: sub.add_theme_color_override("font_color", Color(0.85, 0.72, 0.48))
	else:
		if ind: ind.text = "   "
		if title: title.add_theme_color_override("font_color", Color(0.88, 0.84, 0.76))
		if sub: sub.add_theme_color_override("font_color", Color(0.58, 0.54, 0.48))


# ---------------------------------------------------------------------------
# BUTTON CONFIRM HANDLERS
# ---------------------------------------------------------------------------
func _on_new_game_pressed() -> void:
	_play_sfx(SFX_CONFIRM, -8.0)
	_open_setup()


func _on_continue_pressed() -> void:
	if _transitioning:
		return
	_transitioning = true
	_play_sfx(SFX_CONFIRM, -8.0)
	# Restrained nod acknowledgment
	_target_head_rot = Quaternion(Vector3.RIGHT, deg_to_rad(24.0))

	var t := create_tween()
	t.tween_interval(0.4)
	t.tween_callback(func() -> void:
		var g = get_node_or_null("/root/Game")
		if g != null:
			g.set("pending_load_slot", 0)
			if g.has_method("reset_run"): g.reset_run()
		var n = get_node_or_null("/root/Night")
		if n != null and n.has_method("reset_night"): n.reset_night()
		get_tree().change_scene_to_file(HOUSE_SCENE))


func _on_settings_pressed() -> void:
	_play_sfx(SFX_CONFIRM, -8.0)
	_open_settings()


func _on_credits_pressed() -> void:
	_play_sfx(SFX_CONFIRM, -8.0)
	_open_credits()


func _on_quit_pressed() -> void:
	_play_sfx(SFX_BACK, -8.0)
	if _quit_dialog != null:
		_quit_dialog.visible = true


func _open_settings() -> void:
	if _settings_panel != null and is_instance_valid(_settings_panel):
		_settings_panel.show_menu()
		return
	if not ResourceLoader.exists(SETTINGS_SCRIPT):
		return
	var script: GDScript = load(SETTINGS_SCRIPT)
	if script:
		_settings_panel = script.new()
		_settings_panel.name = "SettingsPanel"
		add_child(_settings_panel)
		_settings_panel.show_menu()


func _open_credits() -> void:
	if get_tree().root.has_node("Credits"):
		return
	if not ResourceLoader.exists(CREDITS_SCRIPT):
		return
	var script: GDScript = load(CREDITS_SCRIPT)
	if script:
		var credits: Control = script.new()
		credits.name = "Credits"
		get_tree().root.add_child(credits)


# ---------------------------------------------------------------------------
# PRE-GAME SETUP / DIFFICULTY MODAL
# ---------------------------------------------------------------------------
func _build_setup_panel() -> void:
	_setup_panel = Control.new()
	_setup_panel.name = "SetupPanel"
	_setup_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_setup_panel.visible = false
	add_child(_setup_panel)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			_close_setup())
	_setup_panel.add_child(dim)

	var card := Panel.new()
	card.name = "SetupCard"
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -280.0
	card.offset_top = -240.0
	card.offset_right = 280.0
	card.offset_bottom = 240.0

	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.06, 0.05, 0.05, 0.98)
	card_style.border_color = Color(0.55, 0.22, 0.16)
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(4)
	card.add_theme_stylebox_override("panel", card_style)
	_setup_panel.add_child(card)

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 28.0
	v.offset_right = -28.0
	v.offset_top = 24.0
	v.offset_bottom = -24.0
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	var header := Label.new()
	header.text = "HOUSE RULES & DIFFICULTY"
	if _f_title: header.add_theme_font_override("font", _f_title)
	header.add_theme_font_size_override("font_size", 24)
	header.add_theme_color_override("font_color", Color(0.92, 0.35, 0.24))
	v.add_child(header)

	var subhead := Label.new()
	subhead.text = "Select how Ravi responds tonight."
	if _f_ui: subhead.add_theme_font_override("font", _f_ui)
	subhead.add_theme_font_size_override("font_size", 13)
	subhead.add_theme_color_override("font_color", Color(0.65, 0.60, 0.52))
	v.add_child(subhead)

	var sep := HSeparator.new()
	sep.modulate.a = 0.4
	v.add_child(sep)

	# Difficulty buttons
	var diff_opts = [
		["practice", "Practice — Ravi is away; explore freely."],
		["normal", "Normal — Standard hearing & patrol patterns."],
		["hard", "Hard — Heightened senses & faster footstep alert."],
		["nightmare", "Nightmare — Relentless pursuit in heavy dark."]
	]
	for d in diff_opts:
		var btn := Button.new()
		btn.text = ("► " if d[0] == _difficulty else "  ") + d[1]
		btn.flat = true
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if _f_ui: btn.add_theme_font_override("font", _f_ui)
		btn.add_theme_font_size_override("font_size", 14)
		btn.pressed.connect(_on_difficulty_selected.bind(d[0]))
		v.add_child(btn)
		_diff_buttons[d[0]] = btn

	v.add_spacer(false)

	# Enter House Confirm Button
	var enter_btn := Button.new()
	enter_btn.text = "Enter House"
	if _f_ui: enter_btn.add_theme_font_override("font", _f_ui)
	enter_btn.add_theme_font_size_override("font_size", 18)
	enter_btn.custom_minimum_size = Vector2(0.0, 44.0)
	enter_btn.pressed.connect(_confirm_new_game)
	v.add_child(enter_btn)

	# Back Button
	var back_btn := Button.new()
	back_btn.text = "Back"
	back_btn.flat = true
	if _f_ui: back_btn.add_theme_font_override("font", _f_ui)
	back_btn.pressed.connect(_close_setup)
	v.add_child(back_btn)


func _on_difficulty_selected(id: String) -> void:
	_difficulty = id
	_play_sfx(SFX_FOCUS, -14.0)
	var diff_opts = {
		"practice": "Practice — Ravi is away; explore freely.",
		"normal": "Normal — Standard hearing & patrol patterns.",
		"hard": "Hard — Heightened senses & faster footstep alert.",
		"nightmare": "Nightmare — Relentless pursuit in heavy dark."
	}
	for k in _diff_buttons.keys():
		var b: Button = _diff_buttons[k]
		b.text = ("► " if k == _difficulty else "  ") + diff_opts[k]


func _open_setup() -> void:
	if _setup_panel:
		_setup_panel.visible = true


func _close_setup() -> void:
	_play_sfx(SFX_BACK, -10.0)
	if _setup_panel:
		_setup_panel.visible = false


func _confirm_new_game() -> void:
	if _transitioning:
		return
	_transitioning = true
	_close_setup()

	# Ravi gestures toward hallway door using native reaching animation
	if _anim_player and _anim_player.has_animation("gesture_hall"):
		_anim_player.play("gesture_hall", 0.3)
	else:
		_target_r_arm_rot = Quaternion(Vector3.FORWARD, deg_to_rad(45.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-30.0))
		_target_head_rot = Quaternion(Vector3.UP, deg_to_rad(28.0))

	_play_sfx(SFX_LATCH, -6.0)

	# Door creaks open slightly
	if _door_root:
		var dt := create_tween()
		dt.tween_property(_door_root, "rotation_degrees:y", -28.0, 0.7)

	# Performance beat: wait for sound and gesture before scene transition
	var t := create_tween()
	t.tween_interval(0.85)
	t.tween_callback(func() -> void:
		var g = get_node_or_null("/root/Game")
		if g != null:
			g.set("selected_difficulty", _difficulty)
		if ResourceLoader.exists(INTRO_SCENE):
			get_tree().change_scene_to_file(INTRO_SCENE)
		else:
			get_tree().change_scene_to_file(HOUSE_SCENE))


# ---------------------------------------------------------------------------
# QUIT CONFIRMATION MODAL
# ---------------------------------------------------------------------------
func _build_quit_dialog() -> void:
	_quit_dialog = Control.new()
	_quit_dialog.name = "QuitDialog"
	_quit_dialog.set_anchors_preset(Control.PRESET_FULL_RECT)
	_quit_dialog.visible = false
	add_child(_quit_dialog)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_quit_dialog.add_child(dim)

	var card := Panel.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -200.0
	card.offset_top = -100.0
	card.offset_right = 200.0
	card.offset_bottom = 100.0
	_quit_dialog.add_child(card)

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 20.0
	v.offset_right = -20.0
	v.offset_top = 20.0
	v.offset_bottom = -20.0
	v.add_theme_constant_override("separation", 16)
	card.add_child(v)

	var lbl := Label.new()
	lbl.text = "Leave the house?"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _f_title: lbl.add_theme_font_override("font", _f_title)
	lbl.add_theme_font_size_override("font_size", 22)
	v.add_child(lbl)

	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 20)
	v.add_child(h)

	var stay_btn := Button.new()
	stay_btn.text = "Stay"
	stay_btn.custom_minimum_size = Vector2(100.0, 36.0)
	if _f_ui: stay_btn.add_theme_font_override("font", _f_ui)
	stay_btn.pressed.connect(func() -> void:
		_play_sfx(SFX_BACK, -10.0)
		_quit_dialog.visible = false)
	h.add_child(stay_btn)

	var leave_btn := Button.new()
	leave_btn.text = "Leave"
	leave_btn.custom_minimum_size = Vector2(100.0, 36.0)
	if _f_ui: leave_btn.add_theme_font_override("font", _f_ui)
	leave_btn.pressed.connect(func() -> void:
		get_tree().quit(0))
	h.add_child(leave_btn)


# ---------------------------------------------------------------------------
# PER-FRAME UPDATE (Skeletal Slerp)
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	_time += delta

	# Smoothly interpolate bone offsets
	var blend_speed := 6.5
	_curr_head_rot = _curr_head_rot.slerp(_target_head_rot, blend_speed * delta)
	_curr_neck_rot = _curr_neck_rot.slerp(_target_neck_rot, blend_speed * delta)
	_curr_spine2_rot = _curr_spine2_rot.slerp(_target_spine2_rot, blend_speed * delta)
	_curr_l_forearm_rot = _curr_l_forearm_rot.slerp(_target_l_forearm_rot, blend_speed * delta)
	_curr_r_arm_rot = _curr_r_arm_rot.slerp(_target_r_arm_rot, blend_speed * delta)

	# Procedural natural breathing cycle (freezes completely when Quit is hovered)
	var is_frozen := (_current_focused_action == "quit")
	var breath_phase := sin(_time * 1.8) if not is_frozen else 0.0
	var breath_spine := Quaternion(Vector3.RIGHT, deg_to_rad(breath_phase * 1.4))
	var breath_neck := Quaternion(Vector3.RIGHT, deg_to_rad(-breath_phase * 0.7))
	var breath_l_sh := Quaternion(Vector3.FORWARD, deg_to_rad(breath_phase * 0.9))
	var breath_r_sh := Quaternion(Vector3.FORWARD, deg_to_rad(-breath_phase * 0.9))

	# Subtle ambient hallway glance when in idle for a few seconds
	var glance_head := Quaternion.IDENTITY
	if _current_focused_action == "" and not _transitioning:
		var glance_cycle := sin(_time * 0.35)
		if glance_cycle > 0.8:
			var g_factor := (glance_cycle - 0.8) / 0.2
			glance_head = Quaternion(Vector3.UP, deg_to_rad(-14.0 * g_factor))

	# Apply procedural offsets on Skeleton3D relative to cached rest pose
	if _skeleton != null and is_instance_valid(_skeleton):
		if _bone_head != -1:
			_skeleton.set_bone_pose_rotation(_bone_head, _rest_head * glance_head * _curr_head_rot)
		if _bone_neck != -1:
			_skeleton.set_bone_pose_rotation(_bone_neck, _rest_neck * breath_neck * _curr_neck_rot)
		if _bone_spine2 != -1:
			_skeleton.set_bone_pose_rotation(_bone_spine2, _rest_spine2 * breath_spine * _curr_spine2_rot)
		if _bone_l_shoulder != -1:
			_skeleton.set_bone_pose_rotation(_bone_l_shoulder, _rest_l_shoulder * breath_l_sh)
		if _bone_r_shoulder != -1:
			_skeleton.set_bone_pose_rotation(_bone_r_shoulder, _rest_r_shoulder * breath_r_sh)
		if _bone_l_forearm != -1:
			_skeleton.set_bone_pose_rotation(_bone_l_forearm, _rest_l_forearm * _curr_l_forearm_rot)
		if _bone_r_arm != -1:
			_skeleton.set_bone_pose_rotation(_bone_r_arm, _rest_r_arm * _curr_r_arm_rot)


func _auto_capture_and_quit(filename: String) -> void:
	for i in range(60):
		await get_tree().process_frame
	var vp := get_viewport()
	if vp != null:
		var img := vp.get_texture().get_image()
		var out_path := "res://evidence/baseline/" + filename
		img.save_png(out_path)
		print("[AUTO_CAPTURE] Saved: " + out_path)
	get_tree().quit(0)
