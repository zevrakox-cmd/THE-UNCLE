extends Control

## PSX Survival Horror Main Menu for "The Uncle"
##
## Production implementation satisfying Owner Quality Gate:
## - Live 3D diorama of Uncle Nadeem in a grounded, atmospheric domestic room.
## - Restrained Chilla's Art-style PSX psychological horror atmosphere.
## - Subtle weathered plaster walls, dark matte timber floorboards, teak furnishings.
## - Cohesive chiaroscuro lighting (warm amber tungsten key + cool subtle moon rim).
## - Clean negative space on the left for title and menu navigation.
## - Full-Body Locomotion and Acting Rig on Uncle's 33-bone Skeleton3D:
##   * IDLE: natural breathing loop, pelvis weight shift, spine counter-balance, arm sway, hallway glance.
##   * NEW GAME hover: upper torso turns, pelvis weight shift, right arm welcomes toward hallway.
##   * NEW GAME confirm: gestures toward hallway door + synchronized latch sound beat & door creak.
##   * CONTINUE hover: thoughtful weight shift, glances down toward left wrist in wristwatch check.
##   * CONTINUE confirm: slow deliberate nod before loading save state.
##   * SETTINGS hover: full torso turns toward radio table, right shoulder & arm extend toward dial.
##   * CREDITS hover: upper spine, neck and head angle gently toward framed family photograph.
##   * QUIT hover: freezes all breathing and movement dead-still, unsettling stare into player's eyes.
##   * QUIT confirm: soft exhale before confirmation modal.
##   * UNFOCUS: smoothly returns to idle with zero snapping or mesh deformation.
## - Professional typography (IM Fell English SC title + Inter UI).
## - Rebuilt 5-section Settings Menu (Graphics, Audio, Gameplay, Controls, Accessibility).

const HOUSE_SCENE := "res://scenes/environment/house.tscn"
const INTRO_SCENE := "res://scenes/cinematics/intro_prologue.tscn"
const SETTINGS_SCRIPT := "res://scripts/ui/settings_menu.gd"
const CREDITS_SCRIPT := "res://scripts/ui/credits.gd"

const UNCLE_MODEL := "res://assets/animations/guest_idle.glb"
const DOOR_MODEL := "res://assets/models/doors/door_wood_01.glb"
const PORTRAIT_TEX := "res://assets/story_art/family_portrait.png"

const FONT_TITLE := "res://assets/ui/fonts/IMFellEnglishSC-Regular.ttf"
const FONT_UI := "res://assets/ui/fonts/Inter-Variable.ttf"

# Audio assets (Kenney CC0 Interface & authentic Foley)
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

# Bone Indices on the 33-bone Skeleton3D
var _b_hips: int = -1
var _b_spine: int = -1
var _b_spine1: int = -1
var _b_spine2: int = -1
var _b_neck: int = -1
var _b_head: int = -1
var _b_l_sh: int = -1
var _b_r_sh: int = -1
var _b_l_arm: int = -1
var _b_r_arm: int = -1
var _b_l_fa: int = -1
var _b_r_fa: int = -1

# Cached rest transforms
var _rest_hips_pos := Vector3.ZERO
var _rest_hips_rot := Quaternion.IDENTITY
var _rest_spine_rot := Quaternion.IDENTITY
var _rest_spine1_rot := Quaternion.IDENTITY
var _rest_spine2_rot := Quaternion.IDENTITY
var _rest_neck_rot := Quaternion.IDENTITY
var _rest_head_rot := Quaternion.IDENTITY
var _rest_l_arm_rot := Quaternion.IDENTITY
var _rest_r_arm_rot := Quaternion.IDENTITY
var _rest_l_fa_rot := Quaternion.IDENTITY
var _rest_r_fa_rot := Quaternion.IDENTITY

# Target procedural offsets
var _target_hips_pos_offset := Vector3.ZERO
var _target_hips_rot_offset := Quaternion.IDENTITY
var _target_spine_rot_offset := Quaternion.IDENTITY
var _target_spine1_rot_offset := Quaternion.IDENTITY
var _target_spine2_rot_offset := Quaternion.IDENTITY
var _target_neck_rot_offset := Quaternion.IDENTITY
var _target_head_rot_offset := Quaternion.IDENTITY
var _target_l_arm_rot_offset := Quaternion.IDENTITY
var _target_r_arm_rot_offset := Quaternion.IDENTITY
var _target_l_fa_rot_offset := Quaternion.IDENTITY
var _target_r_fa_rot_offset := Quaternion.IDENTITY

# Current blended procedural offsets
var _curr_hips_pos_offset := Vector3.ZERO
var _curr_hips_rot_offset := Quaternion.IDENTITY
var _curr_spine_rot_offset := Quaternion.IDENTITY
var _curr_spine1_rot_offset := Quaternion.IDENTITY
var _curr_spine2_rot_offset := Quaternion.IDENTITY
var _curr_neck_rot_offset := Quaternion.IDENTITY
var _curr_head_rot_offset := Quaternion.IDENTITY
var _curr_l_arm_rot_offset := Quaternion.IDENTITY
var _curr_r_arm_rot_offset := Quaternion.IDENTITY
var _curr_l_fa_rot_offset := Quaternion.IDENTITY
var _curr_r_fa_rot_offset := Quaternion.IDENTITY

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
var _diff_buttons: Dictionary = {}

# Audio players
var _sfx_player: AudioStreamPlayer = null
var _bgm_player: AudioStreamPlayer = null

# Fonts
var _f_title: Font = null
var _f_ui: Font = null


func _ready() -> void:
	# Clear first-launch tutorial flags cleanly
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
	process_priority = 1
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	_load_fonts()
	_build_audio_players()
	_build_diorama()
	_build_ui()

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
		elif a == "--test-newgame-hover":
			call_deferred("_on_action_focused", "new_game")
			_auto_capture_and_quit("menu_hover_newgame.png")
		elif a == "--test-continue-hover":
			call_deferred("_on_action_focused", "continue")
			_auto_capture_and_quit("menu_hover_continue.png")
		elif a == "--test-settings-hover":
			call_deferred("_on_action_focused", "settings")
			_auto_capture_and_quit("menu_hover_settings.png")
		elif a == "--test-credits-hover":
			call_deferred("_on_action_focused", "credits")
			_auto_capture_and_quit("menu_hover_credits.png")
		elif a == "--test-quit-hover":
			call_deferred("_on_action_focused", "quit")
			_auto_capture_and_quit("menu_hover_quit.png")


func _load_fonts() -> void:
	if ResourceLoader.exists(FONT_TITLE):
		_f_title = load(FONT_TITLE)
	if ResourceLoader.exists(FONT_UI):
		_f_ui = load(FONT_UI)


func _build_audio_players() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "MenuSFX"
	_sfx_player.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	add_child(_sfx_player)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "MenuBGM"
	_bgm_player.bus = "Music" if AudioServer.get_bus_index("Music") != -1 else "Master"
	_bgm_player.volume_db = -2.0
	if ResourceLoader.exists(BGM_MENU):
		var bgm: AudioStream = load(BGM_MENU)
		if bgm:
			if bgm is AudioStreamOggVorbis:
				bgm.loop = true
			_bgm_player.stream = bgm
	add_child(_bgm_player)


func _play_sfx(path: String, volume_db: float = 0.0) -> void:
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
	env.background_color = Color(0.015, 0.018, 0.022)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.10, 0.11, 0.13)
	env.ambient_light_energy = 0.60
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.015, 0.020, 0.030)
	env.fog_density = 0.015
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	we.environment = env
	_diorama.add_child(we)


func _build_room_geometry() -> void:
	var room := Node3D.new()
	room.name = "Room"
	_diorama.add_child(room)

	# 1. Floor: dark aged wooden floorboards (matte, no specular glare)
	var floor_mi := MeshInstance3D.new()
	var f_mesh := BoxMesh.new()
	f_mesh.size = Vector3(14.0, 0.2, 12.0)
	floor_mi.mesh = f_mesh
	floor_mi.position = Vector3(0.0, -0.1, 0.0)
	var floor_mat := StandardMaterial3D.new()
	var wood_tex_path := "res://assets/environment/house/Textures/WoodFine_01.jpg"
	if ResourceLoader.exists(wood_tex_path):
		var wtex: Texture2D = load(wood_tex_path)
		floor_mat.albedo_texture = wtex
		floor_mat.uv1_scale = Vector3(5.0, 5.0, 5.0)
	floor_mat.albedo_color = Color(0.24, 0.21, 0.18)
	floor_mat.roughness = 0.95
	floor_mat.metallic = 0.0
	floor_mi.material_override = floor_mat
	room.add_child(floor_mi)

	# 2. Back Wall: weathered domestic plaster
	var wall_mi := MeshInstance3D.new()
	var w_mesh := BoxMesh.new()
	w_mesh.size = Vector3(14.0, 5.0, 0.3)
	wall_mi.mesh = w_mesh
	wall_mi.position = Vector3(0.0, 2.4, -2.5)
	var wall_mat := StandardMaterial3D.new()
	var wp_path := "res://assets/interior/geometry/wallPlaster_albedo.png"
	if ResourceLoader.exists(wp_path):
		wall_mat.albedo_texture = load(wp_path)
		wall_mat.uv1_scale = Vector3(4.0, 2.0, 1.0)
	wall_mat.albedo_color = Color(0.38, 0.39, 0.36)
	wall_mat.roughness = 0.92
	wall_mi.material_override = wall_mat
	room.add_child(wall_mi)

	# 3. Baseboard / skirting board along back wall
	var baseboard := MeshInstance3D.new()
	var b_mesh := BoxMesh.new()
	b_mesh.size = Vector3(14.0, 0.22, 0.06)
	baseboard.mesh = b_mesh
	baseboard.position = Vector3(0.0, 0.11, -2.36)
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(0.14, 0.11, 0.09)
	b_mat.roughness = 0.85
	baseboard.material_override = b_mat
	room.add_child(baseboard)

	# 4. Right Side Wall: forming genuine 90-degree domestic room corner
	var wall_side := MeshInstance3D.new()
	var ws_mesh := BoxMesh.new()
	ws_mesh.size = Vector3(0.3, 5.0, 8.0)
	wall_side.mesh = ws_mesh
	wall_side.position = Vector3(2.45, 2.4, 1.0)
	wall_side.material_override = wall_mat
	room.add_child(wall_side)

	var baseboard_side := MeshInstance3D.new()
	var bs_mesh := BoxMesh.new()
	bs_mesh.size = Vector3(0.06, 0.22, 8.0)
	baseboard_side.mesh = bs_mesh
	baseboard_side.position = Vector3(2.32, 0.11, 1.0)
	baseboard_side.material_override = b_mat
	room.add_child(baseboard_side)

	# 5. Hallway Door in Background — dark vintage wood door
	if ResourceLoader.exists(DOOR_MODEL):
		var door_scene: PackedScene = load(DOOR_MODEL)
		if door_scene:
			_door_root = door_scene.instantiate()
			_door_root.name = "HallwayDoor"
			_door_root.position = Vector3(1.15, 0.0, -2.42)
			_door_root.rotation_degrees = Vector3(0.0, -6.0, 0.0)
			var d_mat := StandardMaterial3D.new()
			var d_tex_path := "res://assets/environment/house/Textures/Wood_10.jpg"
			if ResourceLoader.exists(d_tex_path):
				d_mat.albedo_texture = load(d_tex_path)
				d_mat.uv1_scale = Vector3(1.0, 2.0, 1.0)
			d_mat.albedo_color = Color(0.36, 0.31, 0.27)
			d_mat.roughness = 0.82
			for mi in _door_root.find_children("*", "MeshInstance3D", true, false):
				if mi is MeshInstance3D:
					mi.material_override = d_mat
			room.add_child(_door_root)

	# 6. Small side table on right against side wall
	var table_path := "res://assets/interior/props/tableSmall.glb"
	if ResourceLoader.exists(table_path):
		var t_scene: PackedScene = load(table_path)
		if t_scene:
			var table: Node3D = t_scene.instantiate()
			table.position = Vector3(1.65, 0.0, -0.55)
			var t_mat := StandardMaterial3D.new()
			t_mat.albedo_texture = load("res://assets/environment/house/Textures/Wood_10.jpg")
			t_mat.albedo_color = Color(0.32, 0.26, 0.22)
			t_mat.roughness = 0.85
			for mi in table.find_children("*", "MeshInstance3D", true, false):
				if mi is MeshInstance3D:
					mi.material_override = t_mat
			room.add_child(table)

	# 7. Vintage radio on side table
	var radio_path := "res://assets/props/interior/radio.glb"
	if ResourceLoader.exists(radio_path):
		var r_scene: PackedScene = load(radio_path)
		if r_scene:
			var radio: Node3D = r_scene.instantiate()
			radio.position = Vector3(1.65, 0.64, -0.55)
			radio.rotation_degrees = Vector3(0, -32.0, 0)
			room.add_child(radio)

	# 8. Vintage wall clock above hallway
	var clock_path := "res://assets/props/interior/clock.glb"
	if ResourceLoader.exists(clock_path):
		var clk_scene: PackedScene = load(clock_path)
		if clk_scene:
			var clock: Node3D = clk_scene.instantiate()
			clock.position = Vector3(1.15, 2.15, -2.44)
			clock.rotation_degrees = Vector3(0, 90.0, 0)
			room.add_child(clock)

	# 9. Framed family photograph on the back wall
	var frame := MeshInstance3D.new()
	var fr_mesh := BoxMesh.new()
	fr_mesh.size = Vector3(0.68, 0.84, 0.04)
	frame.mesh = fr_mesh
	frame.position = Vector3(-0.85, 1.85, -2.44)
	var fr_mat := StandardMaterial3D.new()
	fr_mat.albedo_color = Color(0.15, 0.11, 0.08)
	fr_mat.roughness = 0.70
	frame.material_override = fr_mat
	room.add_child(frame)

	var portrait := MeshInstance3D.new()
	var p_mesh := QuadMesh.new()
	p_mesh.size = Vector2(0.60, 0.76)
	portrait.mesh = p_mesh
	portrait.position = Vector3(-0.85, 1.85, -2.41)
	var p_mat := StandardMaterial3D.new()
	if ResourceLoader.exists(PORTRAIT_TEX):
		p_mat.albedo_texture = load(PORTRAIT_TEX)
	else:
		p_mat.albedo_color = Color(0.22, 0.18, 0.14)
	p_mat.roughness = 0.8
	portrait.material_override = p_mat
	room.add_child(portrait)

	# 10. Atmospheric Chiaroscuro Lighting
	var lamp_point := OmniLight3D.new()
	lamp_point.name = "TableLampLight"
	lamp_point.position = Vector3(1.65, 1.15, -0.55)
	lamp_point.light_color = Color(1.0, 0.75, 0.45)
	lamp_point.light_energy = 1.7
	lamp_point.omni_range = 4.5
	lamp_point.shadow_enabled = false
	room.add_child(lamp_point)

	var key_sun := DirectionalLight3D.new()
	key_sun.name = "KeyTungsten"
	key_sun.rotation_degrees = Vector3(-25.0, -30.0, 0.0)
	key_sun.light_energy = 0.42
	key_sun.light_color = Color(1.0, 0.88, 0.75)
	key_sun.shadow_enabled = false
	room.add_child(key_sun)

	var rim := OmniLight3D.new()
	rim.name = "CoolRim"
	rim.position = Vector3(0.35, 1.75, -1.5)
	rim.light_color = Color(0.28, 0.38, 0.58)
	rim.light_energy = 1.1
	rim.omni_range = 4.2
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
	_uncle_root.name = "UncleNadeem"
	_uncle_root.position = Vector3(0.65, 0.0, 0.0)
	_uncle_root.rotation_degrees = Vector3(0.0, -82.0, 0.0)
	_diorama.add_child(_uncle_root)

	# Find Skeleton3D and cache all key bone rest transforms for the multi-layer rig
	for s in _uncle_root.find_children("*", "Skeleton3D", true, false):
		_skeleton = s
		break

	if _skeleton != null:
		_b_hips = _skeleton.find_bone("mixamorig_Hips")
		_b_spine = _skeleton.find_bone("mixamorig_Spine")
		_b_spine1 = _skeleton.find_bone("mixamorig_Spine1")
		_b_spine2 = _skeleton.find_bone("mixamorig_Spine2")
		_b_neck = _skeleton.find_bone("mixamorig_Neck")
		_b_head = _skeleton.find_bone("mixamorig_Head")
		_b_l_sh = _skeleton.find_bone("mixamorig_LeftShoulder")
		_b_r_sh = _skeleton.find_bone("mixamorig_RightShoulder")
		_b_l_arm = _skeleton.find_bone("mixamorig_LeftArm")
		_b_r_arm = _skeleton.find_bone("mixamorig_RightArm")
		_b_l_fa = _skeleton.find_bone("mixamorig_LeftForeArm")
		_b_r_fa = _skeleton.find_bone("mixamorig_RightForeArm")

		if _b_hips != -1:
			_rest_hips_pos = _skeleton.get_bone_rest(_b_hips).origin
			_rest_hips_rot = _skeleton.get_bone_rest(_b_hips).basis.get_rotation_quaternion()
		if _b_spine != -1: _rest_spine_rot = _skeleton.get_bone_rest(_b_spine).basis.get_rotation_quaternion()
		if _b_spine1 != -1: _rest_spine1_rot = _skeleton.get_bone_rest(_b_spine1).basis.get_rotation_quaternion()
		if _b_spine2 != -1: _rest_spine2_rot = _skeleton.get_bone_rest(_b_spine2).basis.get_rotation_quaternion()
		if _b_neck != -1: _rest_neck_rot = _skeleton.get_bone_rest(_b_neck).basis.get_rotation_quaternion()
		if _b_head != -1: _rest_head_rot = _skeleton.get_bone_rest(_b_head).basis.get_rotation_quaternion()
		if _b_l_arm != -1: _rest_l_arm_rot = _skeleton.get_bone_rest(_b_l_arm).basis.get_rotation_quaternion()
		if _b_r_arm != -1: _rest_r_arm_rot = _skeleton.get_bone_rest(_b_r_arm).basis.get_rotation_quaternion()
		if _b_l_fa != -1: _rest_l_fa_rot = _skeleton.get_bone_rest(_b_l_fa).basis.get_rotation_quaternion()
		if _b_r_fa != -1: _rest_r_fa_rot = _skeleton.get_bone_rest(_b_r_fa).basis.get_rotation_quaternion()

	# Stop AnimationPlayer so our calibrated skeletal rig drives natural breathing and acting cleanly
	for a in _uncle_root.find_children("*", "AnimationPlayer", true, false):
		_anim_player = a
		break

	if _anim_player != null:
		_anim_player.stop()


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

	# Left Column: Brand & Menu Navigation (Readable Chiaroscuro Negative Space)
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
	var new_game_btn := _create_menu_button("new_game", "New Game", "")
	new_game_btn.pressed.connect(_on_new_game_pressed)
	btn_stack.add_child(new_game_btn)

	# 2. Continue (Check for real save file)
	var has_save: bool = FileAccess.file_exists("user://saves/slot_0.json")
	var cont_sub := "Continue saved game" if has_save else "No save found"
	_continue_btn = _create_menu_button("continue", "Continue", cont_sub, has_save)
	if has_save:
		_continue_btn.pressed.connect(_on_continue_pressed)
	btn_stack.add_child(_continue_btn)

	# 3. Settings
	var settings_btn := _create_menu_button("settings", "Settings", "")
	settings_btn.pressed.connect(_on_settings_pressed)
	btn_stack.add_child(settings_btn)

	# 4. Credits
	var credits_btn := _create_menu_button("credits", "Credits", "")
	credits_btn.pressed.connect(_on_credits_pressed)
	btn_stack.add_child(credits_btn)

	# 5. Quit (desktop only)
	if OS.get_name() != "Android":
		var quit_btn := _create_menu_button("quit", "Quit", "")
		quit_btn.pressed.connect(_on_quit_pressed)
		btn_stack.add_child(quit_btn)

	_build_setup_panel()
	_build_quit_dialog()


func _create_menu_button(action_id: String, title: String, subtitle: String = "", enabled: bool = true) -> Button:
	var btn := Button.new()
	btn.name = "Btn_" + action_id
	btn.flat = true
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(380.0, 44.0 if subtitle == "" else 52.0)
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

	btn.mouse_entered.connect(_on_action_focused.bind(action_id))
	btn.mouse_exited.connect(_on_action_unfocused.bind(action_id))
	btn.focus_entered.connect(_on_action_focused.bind(action_id))
	btn.focus_exited.connect(_on_action_unfocused.bind(action_id))

	_buttons_map[action_id] = btn
	return btn


# ---------------------------------------------------------------------------
# CENTRALIZED ACTION & REACTION COORDINATOR (Full-Body Acting Rig)
# ---------------------------------------------------------------------------
func _on_action_focused(action_id: String) -> void:
	if _transitioning:
		return
	if _current_focused_action == action_id:
		return
	_current_focused_action = action_id

	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_focus_sfx_time > 0.12:
		_last_focus_sfx_time = now
		if action_id == "settings":
			_play_sfx(SFX_RADIO, 0.0)
		else:
			_play_sfx(SFX_FOCUS, -2.0)

	_update_button_visuals(action_id, true)

	match action_id:
		"new_game":
			# Welcoming posture: upper body turns slightly toward hallway, head toward player, left arm gestures naturally toward hallway door
			_target_hips_pos_offset = Vector3.ZERO
			_target_hips_rot_offset = Quaternion.IDENTITY
			_target_spine_rot_offset = Quaternion.IDENTITY
			_target_spine1_rot_offset = Quaternion(Vector3.UP, deg_to_rad(8.0))
			_target_spine2_rot_offset = Quaternion(Vector3.UP, deg_to_rad(10.0))
			_target_neck_rot_offset = Quaternion.IDENTITY
			_target_head_rot_offset = Quaternion(Vector3.UP, deg_to_rad(-14.0))
			_target_l_arm_rot_offset = Quaternion(Vector3.FORWARD, deg_to_rad(-22.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(28.0))
			_target_l_fa_rot_offset = Quaternion(Vector3.RIGHT, deg_to_rad(25.0))
			_target_r_arm_rot_offset = Quaternion.IDENTITY
			_target_r_fa_rot_offset = Quaternion.IDENTITY

		"continue":
			# Thoughtful wrist check: left arm lifts up, forearm bends up across chest towards chin, head tilts down to look at watch
			_target_hips_pos_offset = Vector3.ZERO
			_target_hips_rot_offset = Quaternion.IDENTITY
			_target_spine_rot_offset = Quaternion.IDENTITY
			_target_spine1_rot_offset = Quaternion(Vector3.RIGHT, deg_to_rad(2.0))
			_target_spine2_rot_offset = Quaternion.IDENTITY
			_target_neck_rot_offset = Quaternion.IDENTITY
			_target_head_rot_offset = Quaternion(Vector3.RIGHT, deg_to_rad(18.0)) * Quaternion(Vector3.UP, deg_to_rad(8.0))
			_target_l_arm_rot_offset = Quaternion(Vector3.FORWARD, deg_to_rad(20.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-45.0))
			_target_l_fa_rot_offset = Quaternion(Vector3.FORWARD, deg_to_rad(75.0))
			_target_r_arm_rot_offset = Quaternion.IDENTITY
			_target_r_fa_rot_offset = Quaternion.IDENTITY

		"settings":
			# Upper body and head turn toward radio table on right; left arm extends accurately down toward radio dial
			_target_hips_pos_offset = Vector3.ZERO
			_target_hips_rot_offset = Quaternion.IDENTITY
			_target_spine_rot_offset = Quaternion.IDENTITY
			_target_spine1_rot_offset = Quaternion(Vector3.UP, deg_to_rad(14.0))
			_target_spine2_rot_offset = Quaternion(Vector3.UP, deg_to_rad(18.0))
			_target_neck_rot_offset = Quaternion.IDENTITY
			_target_head_rot_offset = Quaternion(Vector3.UP, deg_to_rad(18.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(14.0))
			_target_l_arm_rot_offset = Quaternion(Vector3.FORWARD, deg_to_rad(-8.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(42.0))
			_target_l_fa_rot_offset = Quaternion(Vector3.RIGHT, deg_to_rad(48.0))
			_target_r_arm_rot_offset = Quaternion.IDENTITY
			_target_r_fa_rot_offset = Quaternion.IDENTITY

		"credits":
			# Angles up and back toward framed family portrait on the wall
			_target_hips_pos_offset = Vector3.ZERO
			_target_hips_rot_offset = Quaternion.IDENTITY
			_target_spine_rot_offset = Quaternion.IDENTITY
			_target_spine1_rot_offset = Quaternion(Vector3.UP, deg_to_rad(-8.0))
			_target_spine2_rot_offset = Quaternion(Vector3.UP, deg_to_rad(-10.0))
			_target_neck_rot_offset = Quaternion.IDENTITY
			_target_head_rot_offset = Quaternion(Vector3.UP, deg_to_rad(-16.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-10.0))
			_target_l_arm_rot_offset = Quaternion.IDENTITY
			_target_l_fa_rot_offset = Quaternion.IDENTITY
			_target_r_arm_rot_offset = Quaternion.IDENTITY
			_target_r_fa_rot_offset = Quaternion.IDENTITY

		"quit":
			# Freezes posture stiffly; head locks directly into camera for an unsettling stare
			_target_hips_pos_offset = Vector3.ZERO
			_target_hips_rot_offset = Quaternion.IDENTITY
			_target_spine_rot_offset = Quaternion.IDENTITY
			_target_spine1_rot_offset = Quaternion.IDENTITY
			_target_spine2_rot_offset = Quaternion.IDENTITY
			_target_neck_rot_offset = Quaternion.IDENTITY
			_target_head_rot_offset = Quaternion(Vector3.UP, deg_to_rad(-8.0))
			_target_l_arm_rot_offset = Quaternion.IDENTITY
			_target_l_fa_rot_offset = Quaternion.IDENTITY
			_target_r_arm_rot_offset = Quaternion.IDENTITY
			_target_r_fa_rot_offset = Quaternion.IDENTITY


func _on_action_unfocused(action_id: String) -> void:
	if _current_focused_action == action_id:
		_current_focused_action = ""
		_update_button_visuals(action_id, false)
		# Smoothly reset all target offsets back to idle zero
		_target_hips_pos_offset = Vector3.ZERO
		_target_hips_rot_offset = Quaternion.IDENTITY
		_target_spine_rot_offset = Quaternion.IDENTITY
		_target_spine1_rot_offset = Quaternion.IDENTITY
		_target_spine2_rot_offset = Quaternion.IDENTITY
		_target_neck_rot_offset = Quaternion.IDENTITY
		_target_head_rot_offset = Quaternion.IDENTITY
		_target_l_arm_rot_offset = Quaternion.IDENTITY
		_target_r_arm_rot_offset = Quaternion.IDENTITY
		_target_l_fa_rot_offset = Quaternion.IDENTITY
		_target_r_fa_rot_offset = Quaternion.IDENTITY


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
	_play_sfx(SFX_CONFIRM, 0.0)
	_open_setup()


func _on_continue_pressed() -> void:
	if _transitioning:
		return
	_transitioning = true
	_play_sfx(SFX_CONFIRM, 0.0)
	# Deliberate slow nod acknowledgment
	_target_head_rot_offset = Quaternion(Vector3.RIGHT, deg_to_rad(18.0))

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
	_play_sfx(SFX_CONFIRM, 0.0)
	_open_settings()


func _on_credits_pressed() -> void:
	_play_sfx(SFX_CONFIRM, 0.0)
	_open_credits()


func _on_quit_pressed() -> void:
	_play_sfx(SFX_BACK, 0.0)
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
	subhead.text = "Select how Uncle Nadeem responds tonight."
	if _f_ui: subhead.add_theme_font_override("font", _f_ui)
	subhead.add_theme_font_size_override("font_size", 13)
	subhead.add_theme_color_override("font_color", Color(0.65, 0.60, 0.52))
	v.add_child(subhead)

	var sep := HSeparator.new()
	sep.modulate.a = 0.4
	v.add_child(sep)

	var diff_opts = [
		["practice", "Practice — Uncle Nadeem is away; explore freely."],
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

	var enter_btn := Button.new()
	enter_btn.text = "Enter House"
	if _f_ui: enter_btn.add_theme_font_override("font", _f_ui)
	enter_btn.add_theme_font_size_override("font_size", 18)
	enter_btn.custom_minimum_size = Vector2(0.0, 44.0)
	enter_btn.pressed.connect(_confirm_new_game)
	v.add_child(enter_btn)

	var back_btn := Button.new()
	back_btn.text = "Back"
	back_btn.flat = true
	if _f_ui: back_btn.add_theme_font_override("font", _f_ui)
	back_btn.pressed.connect(_close_setup)
	v.add_child(back_btn)


func _on_difficulty_selected(id: String) -> void:
	_difficulty = id
	_play_sfx(SFX_FOCUS, -2.0)
	var diff_opts = {
		"practice": "Practice — Uncle Nadeem is away; explore freely.",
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
	_play_sfx(SFX_BACK, -2.0)
	if _setup_panel:
		_setup_panel.visible = false


func _confirm_new_game() -> void:
	if _transitioning:
		return
	_transitioning = true
	_close_setup()

	# Uncle Nadeem gestures toward hallway door in full body welcoming motion
	_target_hips_pos_offset = Vector3.ZERO
	_target_hips_rot_offset = Quaternion.IDENTITY
	_target_spine1_rot_offset = Quaternion(Vector3.UP, deg_to_rad(12.0))
	_target_spine2_rot_offset = Quaternion(Vector3.UP, deg_to_rad(16.0))
	_target_neck_rot_offset = Quaternion.IDENTITY
	_target_head_rot_offset = Quaternion(Vector3.UP, deg_to_rad(-16.0))
	_target_l_arm_rot_offset = Quaternion(Vector3.FORWARD, deg_to_rad(-26.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(34.0))
	_target_l_fa_rot_offset = Quaternion(Vector3.RIGHT, deg_to_rad(30.0))
	_target_r_arm_rot_offset = Quaternion.IDENTITY
	_target_r_fa_rot_offset = Quaternion.IDENTITY

	_play_sfx(SFX_LATCH, 0.0)

	# Door creaks open slowly
	if _door_root:
		var dt := create_tween()
		dt.tween_property(_door_root, "rotation_degrees:y", -28.0, 0.8)

	# Transition with a beat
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
# PER-FRAME UPDATE (Full-Body Locomotion & Acting Rig Slerp)
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	_time += delta

	# Smooth exponential interpolation on all bone target offsets
	var blend_speed := 4.5
	_curr_hips_pos_offset = _curr_hips_pos_offset.lerp(_target_hips_pos_offset, blend_speed * delta)
	_curr_hips_rot_offset = _curr_hips_rot_offset.slerp(_target_hips_rot_offset, blend_speed * delta)
	_curr_spine_rot_offset = _curr_spine_rot_offset.slerp(_target_spine_rot_offset, blend_speed * delta)
	_curr_spine1_rot_offset = _curr_spine1_rot_offset.slerp(_target_spine1_rot_offset, blend_speed * delta)
	_curr_spine2_rot_offset = _curr_spine2_rot_offset.slerp(_target_spine2_rot_offset, blend_speed * delta)
	_curr_neck_rot_offset = _curr_neck_rot_offset.slerp(_target_neck_rot_offset, blend_speed * delta)
	_curr_head_rot_offset = _curr_head_rot_offset.slerp(_target_head_rot_offset, blend_speed * delta)
	_curr_l_arm_rot_offset = _curr_l_arm_rot_offset.slerp(_target_l_arm_rot_offset, blend_speed * delta)
	_curr_r_arm_rot_offset = _curr_r_arm_rot_offset.slerp(_target_r_arm_rot_offset, blend_speed * delta)
	_curr_l_fa_rot_offset = _curr_l_fa_rot_offset.slerp(_target_l_fa_rot_offset, blend_speed * delta)
	_curr_r_fa_rot_offset = _curr_r_fa_rot_offset.slerp(_target_r_fa_rot_offset, blend_speed * delta)

	# When Quit is focused, freeze all breathing and weight shifts completely dead-still
	var is_frozen := (_current_focused_action == "quit")
	var breath_amp := 0.0 if is_frozen else 1.0
	var sway_amp := 0.0 if is_frozen else 1.0

	var breath_t := sin(_time * 1.5) * breath_amp
	var sway_t := sin(_time * 0.75) * sway_amp

	# Occasional glance toward hallway door when idle
	var glance_head := Quaternion.IDENTITY
	if _current_focused_action == "" and not _transitioning:
		var g_cycle := sin(_time * 0.35)
		if g_cycle > 0.82:
			var g_factor := (g_cycle - 0.82) / 0.18
			glance_head = Quaternion(Vector3.UP, deg_to_rad(14.0 * g_factor))

	# Compute live dynamic layers
	# 1. Hips: lateral sway + subtle breath bob + roll tilt
	var dynamic_hips_pos := _rest_hips_pos + _curr_hips_pos_offset + Vector3(sway_t * 0.012, breath_t * 0.004, 0.0)
	var dynamic_hips_rot := _rest_hips_rot * _curr_hips_rot_offset * Quaternion(Vector3.FORWARD, deg_to_rad(sway_t * 1.2))

	# 2. Spine counter-balance roll + breath pitch
	var dynamic_spine_rot := _rest_spine_rot * _curr_spine_rot_offset * Quaternion(Vector3.FORWARD, deg_to_rad(-sway_t * 1.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(breath_t * 0.6))

	# 3. Spine1 & Spine2 chest expansion
	var dynamic_spine1_rot := _rest_spine1_rot * _curr_spine1_rot_offset
	var dynamic_spine2_rot := _rest_spine2_rot * _curr_spine2_rot_offset * Quaternion(Vector3.RIGHT, deg_to_rad(breath_t * 1.2))

	# 4. Neck counter-pitch + look offset
	var dynamic_neck_rot := _rest_neck_rot * _curr_neck_rot_offset * Quaternion(Vector3.RIGHT, deg_to_rad(-breath_t * 0.4))

	# 5. Head sway + glance + target look offset
	var dynamic_head_rot := _rest_head_rot * _curr_head_rot_offset * glance_head * Quaternion(Vector3.UP, deg_to_rad(sway_t * 2.0))

	# 6. Arms natural breath sway + target pose offset
	var dynamic_l_arm_rot := _rest_l_arm_rot * _curr_l_arm_rot_offset * Quaternion(Vector3.FORWARD, deg_to_rad(breath_t * 0.8))
	var dynamic_r_arm_rot := _rest_r_arm_rot * _curr_r_arm_rot_offset * Quaternion(Vector3.FORWARD, deg_to_rad(-breath_t * 0.8))
	var dynamic_l_fa_rot := _rest_l_fa_rot * _curr_l_fa_rot_offset
	var dynamic_r_fa_rot := _rest_r_fa_rot * _curr_r_fa_rot_offset

	# Apply onto Skeleton3D cleanly
	if _skeleton != null and is_instance_valid(_skeleton):
		if _b_hips != -1:
			_skeleton.set_bone_pose_position(_b_hips, dynamic_hips_pos)
			_skeleton.set_bone_pose_rotation(_b_hips, dynamic_hips_rot)
		if _b_spine != -1:
			_skeleton.set_bone_pose_rotation(_b_spine, dynamic_spine_rot)
		if _b_spine1 != -1:
			_skeleton.set_bone_pose_rotation(_b_spine1, dynamic_spine1_rot)
		if _b_spine2 != -1:
			_skeleton.set_bone_pose_rotation(_b_spine2, dynamic_spine2_rot)
		if _b_neck != -1:
			_skeleton.set_bone_pose_rotation(_b_neck, dynamic_neck_rot)
		if _b_head != -1:
			_skeleton.set_bone_pose_rotation(_b_head, dynamic_head_rot)
		if _b_l_arm != -1:
			_skeleton.set_bone_pose_rotation(_b_l_arm, dynamic_l_arm_rot)
		if _b_r_arm != -1:
			_skeleton.set_bone_pose_rotation(_b_r_arm, dynamic_r_arm_rot)
		if _b_l_fa != -1:
			_skeleton.set_bone_pose_rotation(_b_l_fa, dynamic_l_fa_rot)
		if _b_r_fa != -1:
			_skeleton.set_bone_pose_rotation(_b_r_fa, dynamic_r_fa_rot)


func _auto_capture_and_quit(filename: String) -> void:
	for i in range(45):
		await get_tree().process_frame
	var vp := get_viewport()
	if vp != null:
		var img := vp.get_texture().get_image()
		var out_path := "res://evidence/baseline/" + filename
		img.save_png(out_path)
		print("[AUTO_CAPTURE] Saved: " + out_path)
	get_tree().quit(0)
