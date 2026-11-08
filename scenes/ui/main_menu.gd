extends Control

## Granny-style (DVloper) 3D night main menu for "The Uncle".
##
## A live SubViewport diorama — the real House.fbx plus Uncle_Ravi.fbx in
## chiaroscuro — sits behind a clean, left-aligned horror UI. PLAY opens the
## pre-game difficulty/modifier panel; START NIGHT fades to black, plays the
## dread stinger, flashes "NIGHT 1", and threads the house scene load.
##
## All first-launch / onboarding blockers are skipped in _ready() so the player
## boots straight into this screen.

const HOUSE_SCENE := "res://scenes/environment/house.tscn"
const INTRO_SCENE := "res://scenes/cinematics/intro_prologue.tscn"
const SETTINGS_SCRIPT := "res://scripts/ui/settings_menu.gd"
const CREDITS_SCRIPT := "res://scripts/ui/credits.gd"
const SaveManager = preload("res://scripts/systems/save_manager.gd")

const HOUSE_MODEL := "res://assets/environment/house/Models/House.fbx"
const UNCLE_MODEL := "res://assets/animations/guest_idle.glb"

# --- Tunables (kept at the top so the diorama can be re-framed quickly) -------
const CAMERA_FOV := 46.0
const HOUSE_TARGET_WIDTH := 14.0
const HOUSE_CENTER_Z := -8.5
const HOUSE_FLOOR_Y := -1.65
const UNCLE_TARGET_HEIGHT := 1.82
const UNCLE_POS := Vector3(0.55, -1.42, -1.65)
const UNCLE_YAW_DEG := -162.0

# --- Diorama nodes -----------------------------------------------------------
var _svp_container: SubViewportContainer = null
var _viewport: SubViewport = null
var _diorama: Node3D = null
var _camera: Camera3D = null
var _uncle_root: Node3D = null
var _moon_light: OmniLight3D = null
var _porch_light: OmniLight3D = null
var _porch_energy: float = 2.6
var _eye_glows: Array[OmniLight3D] = []

# --- Idle / twitch bookkeeping ----------------------------------------------
var _time: float = 0.0
var _twitch_timer: float = 0.0
var _twitch_z: float = 0.0
var _eye_pulse: float = 0.0
var _thud_player: AudioStreamPlayer = null
var _thud_stream: AudioStreamWAV = null

# --- Interactive Shift at Midnight & Parallax -------------------------------
var _cam_base_pos := Vector3(0.0, 0.12, 0.0)
var _cam_target_offset := Vector3.ZERO
var _cam_target_rot := Vector3.ZERO
var _hovered_btn: Button = null
var _vhs_timestamp: Label = null
var _vhs_rec_dot: Label = null
var _vhs_timer: float = 0.0
var _vhs_sec: int = 14

# --- 2D UI -------------------------------------------------------------------
var _menu_column: VBoxContainer = null
var _title: Label = null
var _subtitle: Label = null
var _continue_btn: Button = null
var _setup_panel: Control = null
var _difficulty: String = "normal"
var _darker_night: bool = false
var _extra_locks: bool = false
var _difficulty_buttons: Dictionary = {}
var _settings_panel: Control = null
var _transitioning: bool = false

# Root-level cover used for the "NIGHT 1" card + threaded house load. Added to
# the tree root so it survives the scene swap and hides the blocking load.
var _cover: CanvasLayer = null
var _cover_bg: ColorRect = null
var _cover_bar_fill: ColorRect = null
var _cover_bar_bg: ColorRect = null


func _ready() -> void:
	# Skip first-launch and the 3-step onboarding tutorial entirely.
	if A11y != null:
		A11y.first_launch_done = true
	Game.onboarding_tutorial_completed = true
	Game.onboarding_tutorial_active = false

	# Reset per-run state exactly like the old menu did.
	Game.reset_run()
	Night.reset_night()
	# A fresh run starts with empty hands — the held-item HUD reflects this.
	Game.inventory.clear()
	Game.tapes_found.clear()
	Audio.stop_humming()
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	A11y.apply_audio()

	_build_diorama()
	_build_ui()

	var args := OS.get_cmdline_args()
	for a in args:
		if a == "--test-settings":
			call_deferred("_open_settings")
			_auto_capture_and_quit("live_settings_cctv_terminal.png")
		elif a == "--test-credits":
			call_deferred("_open_credits")
			_auto_capture_and_quit("live_credits_incident_dossier.png")
		elif a == "--test-menu":
			_auto_capture_and_quit("live_shift_at_midnight_menu.png")


# ---------------------------------------------------------------------------
# LIVE 3D DIORAMA
# ---------------------------------------------------------------------------
func _build_diorama() -> void:
	# Full-screen container rendering the SubViewport. IGNORE so every mouse
	# event falls through to the UI buttons stacked above it.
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

	_build_night_environment()
	_build_house()
	_build_uncle()
	_build_camera()

	_build_thud_audio()


func _build_night_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "NightEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.015, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.15, 0.17, 0.26)
	env.ambient_light_energy = 1.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.03, 0.04, 0.08)
	env.fog_density = 0.022
	env.fog_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.3
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	we.environment = env
	_diorama.add_child(we)

	# Cold moonlight so the house facade reads as a house, not a void.
	var moon := DirectionalLight3D.new()
	moon.name = "Moonlight"
	moon.light_color = Color(0.42, 0.52, 0.78)
	moon.light_energy = 0.65
	moon.rotation_degrees = Vector3(-55.0, 30.0, 0.0)
	moon.shadow_enabled = false
	_diorama.add_child(moon)


func _build_house() -> void:
	var house_root := Node3D.new()
	house_root.name = "HouseBackdrop"
	_diorama.add_child(house_root)

	# Ground yard plane
	var ground := MeshInstance3D.new()
	var gbm := BoxMesh.new()
	gbm.size = Vector3(36.0, 0.2, 24.0)
	ground.mesh = gbm
	ground.position = Vector3(0.0, HOUSE_FLOOR_Y - 0.1, -6.0)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.04, 0.05, 0.04)
	gmat.roughness = 0.98
	ground.material_override = gmat
	house_root.add_child(ground)

	# Main 2-story dark house facade (plaster/brick texture)
	var wall_mat := StandardMaterial3D.new()
	var plaster_tex: Texture2D = load("res://assets/environment/house/Textures/Plaster.jpg")
	if plaster_tex:
		wall_mat.albedo_texture = plaster_tex
		wall_mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
		wall_mat.uv1_triplanar = true
	wall_mat.albedo_color = Color(0.22, 0.19, 0.17)
	wall_mat.roughness = 0.92

	var facade := MeshInstance3D.new()
	var fbm := BoxMesh.new()
	fbm.size = Vector3(14.0, 6.2, 0.4)
	facade.mesh = fbm
	facade.position = Vector3(-0.6, HOUSE_FLOOR_Y + 3.1, HOUSE_CENTER_Z)
	facade.material_override = wall_mat
	house_root.add_child(facade)

	# Dark roof overhang + porch overhang
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.07, 0.06, 0.06)
	roof_mat.roughness = 0.95
	var porch_roof := MeshInstance3D.new()
	var prm := BoxMesh.new()
	prm.size = Vector3(14.4, 0.22, 2.2)
	porch_roof.mesh = prm
	porch_roof.position = Vector3(-0.6, HOUSE_FLOOR_Y + 2.75, HOUSE_CENTER_Z + 1.0)
	porch_roof.material_override = roof_mat
	house_root.add_child(porch_roof)

	# Porch pillars
	for px in [-5.2, -1.8, 2.2, 5.2]:
		var pillar := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.18, 2.75, 0.18)
		pillar.mesh = pm
		pillar.position = Vector3(px, HOUSE_FLOOR_Y + 1.375, HOUSE_CENTER_Z + 1.9)
		pillar.material_override = wall_mat
		house_root.add_child(pillar)

	# Real 3D Dark Wooden Front Door (latest door_wood_01.glb with fallback)
	var door_path := "res://assets/models/doors/door_wood_01.glb"
	if not ResourceLoader.exists(door_path):
		door_path = "res://assets/interior/geometry/doorWood2.glb"
	var door_packed := load(door_path) as PackedScene
	if door_packed:
		var door_inst := door_packed.instantiate() as Node3D
		house_root.add_child(door_inst)
		var dbox := _global_aabb(door_inst)
		var ds := 2.2 / maxf(0.1, dbox.size.y)
		door_inst.scale = Vector3.ONE * ds
		door_inst.position = Vector3(-0.4, HOUSE_FLOOR_Y, HOUSE_CENTER_Z + 0.24)

	# Real 3D Windows (WindowWood.glb fitted to 1.2m height) with dim amber interior glow
	var win_packed := load("res://assets/interior/geometry/WindowWood.glb") as PackedScene
	var win_positions := [
		Vector3(3.0, HOUSE_FLOOR_Y + 1.35, HOUSE_CENTER_Z + 0.24),
		Vector3(-0.4, HOUSE_FLOOR_Y + 4.0, HOUSE_CENTER_Z + 0.24),
		Vector3(3.0, HOUSE_FLOOR_Y + 4.0, HOUSE_CENTER_Z + 0.24),
	]
	for wp in win_positions:
		if win_packed:
			var win_inst := win_packed.instantiate() as Node3D
			house_root.add_child(win_inst)
			var wbox := _global_aabb(win_inst)
			var ws := 1.25 / maxf(0.1, wbox.size.y)
			win_inst.scale = Vector3.ONE * ws
			win_inst.position = wp
		var wlight := OmniLight3D.new()
		wlight.light_color = Color(1.0, 0.55, 0.20)
		wlight.light_energy = 0.65
		wlight.omni_range = 3.2
		wlight.position = wp + Vector3(0.0, 0.0, 0.35)
		house_root.add_child(wlight)


func _build_uncle() -> void:
	var scene: PackedScene = load(UNCLE_MODEL) as PackedScene
	if scene == null:
		push_warning("[MainMenu] could not load " + UNCLE_MODEL)
		return
	_uncle_root = scene.instantiate() as Node3D
	_uncle_root.name = "UncleRavi"
	_diorama.add_child(_uncle_root)

	# Charcoal skin material — never untextured white clay.
	_apply_charcoal_material(_uncle_root)

	# Fit to a human height, plant feet at UNCLE_POS, centre x/z, slight turn.
	var box := _global_aabb(_uncle_root)
	var size := box.size
	var s := 1.0
	if size.y > 0.001:
		s = UNCLE_TARGET_HEIGHT / size.y
	_uncle_root.scale = Vector3.ONE * s
	var center := box.get_center()
	_uncle_root.position = Vector3(
		UNCLE_POS.x - center.x * s,
		UNCLE_POS.y - box.position.y * s,
		UNCLE_POS.z - center.z * s
	)
	_uncle_root.rotation.y = deg_to_rad(UNCLE_YAW_DEG)

	_build_uncle_lights(box, s)
	for ap in _uncle_root.find_children("*", "AnimationPlayer", true, false):
		if ap is AnimationPlayer:
			var list: PackedStringArray = ap.get_animation_list()
			if not list.is_empty():
				var a: Animation = ap.get_animation(list[0])
				if a != null:
					a.loop_mode = Animation.LOOP_LINEAR
				ap.play(list[0])
			break


func _apply_charcoal_material(root: Node) -> void:
	var tex_path := "res://assets/characters/Character_01.png"
	var tex: Texture2D = null
	if ResourceLoader.exists(tex_path):
		tex = load(tex_path) as Texture2D
	_apply_uncle_texture_recursive(root, tex)

func _apply_uncle_texture_recursive(node: Node, tex: Texture2D) -> void:
	for c in node.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			var mat := StandardMaterial3D.new()
			if tex != null:
				mat.albedo_texture = tex
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			else:
				mat.albedo_color = Color(0.18, 0.16, 0.16)
			mat.roughness = 0.88
			mat.metallic = 0.05
			mi.material_override = mat
		if c is Node3D:
			_apply_uncle_texture_recursive(c, tex)


func _build_uncle_lights(box: AABB, s: float) -> void:
	# Cold moonlight rim — behind/side of the figure so the far edge catches
	# a thin blue edge and separates him from the dark.
	_moon_light = OmniLight3D.new()
	_moon_light.name = "MoonRimLight"
	_moon_light.light_color = Color(0.35, 0.45, 0.75)
	_moon_light.light_energy = 1.5
	_moon_light.omni_range = 7.0
	_moon_light.shadow_enabled = false
	_moon_light.position = UNCLE_POS + Vector3(1.6, 0.4, -1.6)
	_diorama.add_child(_moon_light)

	# Warm amber porch light — above-left so one half of his face falls into
	# deep black shadow (Granny chiaroscuro).
	_porch_light = OmniLight3D.new()
	_porch_light.name = "PorchLight"
	_porch_light.light_color = Color(1.0, 0.55, 0.22)
	_porch_light.light_energy = _porch_energy
	_porch_light.omni_range = 7.5
	_porch_light.shadow_enabled = true
	_porch_light.position = UNCLE_POS + Vector3(-2.2, 2.6, 0.4)
	_diorama.add_child(_porch_light)

	# Weak warm front fill so his silhouette reads against the dark house
	# while the porch key + blue rim still carve out the chiaroscuro.
	var fill := OmniLight3D.new()
	fill.name = "FaceFill"
	fill.light_color = Color(0.95, 0.72, 0.5)
	fill.light_energy = 0.6
	fill.omni_range = 4.0
	fill.shadow_enabled = false
	fill.position = UNCLE_POS + Vector3(0.5, 0.5, 1.6)
	_diorama.add_child(fill)

	# Faint red/amber eye-catch glows at head height. They pulse when the
	# porch light flickers out on a twitch.
	# Eye glows are children of the (scaled) uncle root, so their local Y is in
	# the uncle's unscaled space — use the raw AABB top, not the scaled one.
	var head_y := (box.position.y + box.size.y) * 0.94
	for dx in [-0.07, 0.07]:
		var eye := OmniLight3D.new()
		eye.name = "EyeGlow"
		eye.light_color = Color(0.9, 0.24, 0.12)
		eye.light_energy = 0.25
		eye.omni_range = 0.55
		eye.shadow_enabled = false
		eye.position = Vector3(dx, head_y, -0.09)
		_uncle_root.add_child(eye)
		_eye_glows.append(eye)


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "MenuCamera"
	_camera.fov = CAMERA_FOV
	_camera.current = true
	_camera.position = Vector3(0.0, 0.12, 0.0)
	_camera.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	_diorama.add_child(_camera)


func _build_thud_audio() -> void:
	_thud_stream = _build_thud_stream()
	_thud_player = AudioStreamPlayer.new()
	_thud_player.name = "TwitchThud"
	_thud_player.stream = _thud_stream
	_thud_player.volume_db = -14.0
	add_child(_thud_player)


func _build_thud_stream() -> AudioStreamWAV:
	var sr := 22050
	var dur := 0.28
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 18.0)
		var s: float = sin(t * 55.0 * TAU) * 0.6 * env
		s += sin(t * 82.0 * TAU) * 0.25 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.loop_mode = AudioStreamWAV.LOOP_DISABLED
	a.data = data
	return a


func _global_aabb(root: Node) -> AABB:
	var found := false
	var box := AABB()
	for c in root.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if mi.mesh != null:
				var ab := mi.global_transform * mi.get_aabb()
				if ab.size != Vector3.ZERO:
					if found:
						box = box.merge(ab)
					else:
						box = ab
						found = true
		if c is Node3D:
			var ab := _global_aabb(c)
			if ab.size != Vector3.ZERO:
				if found:
					box = box.merge(ab)
				else:
					box = ab
					found = true
	return box


# ---------------------------------------------------------------------------
# 2D UI
# ---------------------------------------------------------------------------
func _build_ui() -> void:
	# Title — stark, blood-crimson, deep black drop shadow, top-left.
	_title = Label.new()
	_title.text = "THE UNCLE"
	_title.add_theme_font_size_override("font_size", 64)
	_title.add_theme_color_override("font_color", Color(0.82, 0.12, 0.10))
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	_title.add_theme_constant_override("shadow_offset_x", 4)
	_title.add_theme_constant_override("shadow_offset_y", 4)
	_title.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_title.offset_left = 64.0
	_title.offset_top = 44.0
	_title.offset_right = 720.0
	_title.offset_bottom = 124.0
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)

	_subtitle = Label.new()
	_subtitle.text = "HE SET TWO PLATES TONIGHT"
	_subtitle.add_theme_font_size_override("font_size", 18)
	_subtitle.add_theme_color_override("font_color", Color(0.78, 0.72, 0.6))
	_subtitle.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_subtitle.add_theme_constant_override("shadow_offset_x", 2)
	_subtitle.add_theme_constant_override("shadow_offset_y", 2)
	_subtitle.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_subtitle.offset_left = 66.0
	_subtitle.offset_top = 132.0
	_subtitle.offset_right = 720.0
	_subtitle.offset_bottom = 158.0
	_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_subtitle)

	# Left column of menu buttons.
	_menu_column = VBoxContainer.new()
	_menu_column.name = "MenuColumn"
	_menu_column.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_menu_column.offset_left = 64.0
	_menu_column.offset_top = 196.0
	_menu_column.offset_right = 420.0
	_menu_column.offset_bottom = 620.0
	_menu_column.add_theme_constant_override("separation", 10)
	add_child(_menu_column)

	var play := _make_menu_entry("01", "START SHIFT", "02:00 AM • ARRIVAL AT RESIDENCE")
	play.pressed.connect(_open_setup)
	_menu_column.add_child(play)

	var has_save: bool = SaveManager.has_save(0)
	var continue_sub: String = "CHECKPOINT • " + _night_number() if has_save else "[ NO CASSETTE INSERTED ]"
	_continue_btn = _make_menu_entry("📼", "RESUME TAPE", continue_sub, has_save)
	if has_save:
		_continue_btn.pressed.connect(_on_continue)
	_menu_column.add_child(_continue_btn)

	var settings := _make_menu_entry("02", "SYSTEM SETUP", "CRT • VCR • AUDIO • CONTROLS")
	settings.pressed.connect(_open_settings)
	_menu_column.add_child(settings)

	var credits := _make_menu_entry("03", "INCIDENT DOSSIER", "CASE FILE #1998-11 • POLICE ARCHIVE")
	credits.pressed.connect(_open_credits)
	_menu_column.add_child(credits)

	if OS.get_name() != "Android":
		var quit := _make_menu_entry("04", "CLOCK OUT", "TERMINATE SURVEILLANCE FEED")
		quit.pressed.connect(func() -> void: get_tree().quit())
		_menu_column.add_child(quit)

	_build_setup_panel()
	_build_vhs_hud()

func _build_vhs_hud() -> void:
	var vhs_panel := VBoxContainer.new()
	vhs_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	vhs_panel.offset_left = -340.0
	vhs_panel.offset_top = 28.0
	vhs_panel.offset_right = -36.0
	vhs_panel.offset_bottom = 120.0
	vhs_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vhs_panel)

	var rec_row := HBoxContainer.new()
	rec_row.alignment = BoxContainer.ALIGNMENT_END
	rec_row.add_theme_constant_override("separation", 6)
	vhs_panel.add_child(rec_row)

	_vhs_rec_dot = Label.new()
	_vhs_rec_dot.text = "●"
	_vhs_rec_dot.add_theme_font_size_override("font_size", 16)
	_vhs_rec_dot.add_theme_color_override("font_color", Color(0.95, 0.15, 0.12))
	rec_row.add_child(_vhs_rec_dot)

	var rec_text := Label.new()
	rec_text.text = "REC  [SP]"
	rec_text.add_theme_font_size_override("font_size", 14)
	rec_text.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85, 0.9))
	rec_row.add_child(rec_text)

	_vhs_timestamp = Label.new()
	_vhs_timestamp.text = "02:13:14 AM • NOV 07 1998"
	_vhs_timestamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_vhs_timestamp.add_theme_font_size_override("font_size", 15)
	_vhs_timestamp.add_theme_color_override("font_color", Color(0.88, 0.82, 0.55))
	_vhs_timestamp.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_vhs_timestamp.add_theme_constant_override("shadow_offset_x", 1)
	_vhs_timestamp.add_theme_constant_override("shadow_offset_y", 1)
	vhs_panel.add_child(_vhs_timestamp)

	var shift_sub := Label.new()
	shift_sub.text = "SHIFT: MIDNIGHT  |  CAM: PORCH_01"
	shift_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	shift_sub.add_theme_font_size_override("font_size", 12)
	shift_sub.add_theme_color_override("font_color", Color(0.55, 0.52, 0.48))
	vhs_panel.add_child(shift_sub)


func _make_menu_entry(tag: String, title: String, subtitle: String = "", enabled: bool = true) -> Button:
	var b := Button.new()
	b.flat = true
	b.custom_minimum_size = Vector2(380.0, 58.0)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.pivot_offset = Vector2(0.0, 29.0)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	b.disabled = not enabled
	b.set_meta("menu_tag", tag)

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	b.add_child(row)

	var tag_lbl := Label.new()
	tag_lbl.name = "Tag"
	tag_lbl.text = "[ %s ]" % tag
	tag_lbl.add_theme_font_size_override("font_size", 16)
	tag_lbl.add_theme_color_override("font_color", Color(0.85, 0.45, 0.25) if enabled else Color(0.4, 0.38, 0.35))
	row.add_child(tag_lbl)

	var text_col := VBoxContainer.new()
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_theme_constant_override("separation", 2)
	row.add_child(text_col)

	var title_lbl := Label.new()
	title_lbl.name = "Title"
	title_lbl.text = title
	title_lbl.add_theme_font_size_override("font_size", 22)
	title_lbl.add_theme_color_override("font_color", Color(0.88, 0.84, 0.74) if enabled else Color(0.45, 0.42, 0.4))
	text_col.add_child(title_lbl)

	if not subtitle.is_empty():
		var sub_lbl := Label.new()
		sub_lbl.name = "Subtitle"
		sub_lbl.text = subtitle
		sub_lbl.add_theme_font_size_override("font_size", 12)
		sub_lbl.add_theme_color_override("font_color", Color(0.55, 0.52, 0.46) if enabled else Color(0.35, 0.33, 0.32))
		text_col.add_child(sub_lbl)

	if enabled:
		b.mouse_entered.connect(_on_btn_hover.bind(b, true))
		b.mouse_exited.connect(_on_btn_hover.bind(b, false))
	return b


func _on_btn_hover(b: Button, hovering: bool) -> void:
	if not is_instance_valid(b):
		return
	var tag: String = str(b.get_meta("menu_tag", ""))
	var tag_lbl := b.find_child("Tag", true, false) as Label
	var title_lbl := b.find_child("Title", true, false) as Label
	var sub_lbl := b.find_child("Subtitle", true, false) as Label

	if hovering:
		_hovered_btn = b
		_eye_pulse = 0.85
		if tag_lbl != null:
			tag_lbl.text = "► [ %s ]" % tag
			tag_lbl.add_theme_color_override("font_color", Color(1.0, 0.32, 0.22))
		if title_lbl != null:
			title_lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.88))
		if sub_lbl != null:
			sub_lbl.add_theme_color_override("font_color", Color(0.88, 0.75, 0.45))
		if _porch_light != null and is_instance_valid(_porch_light):
			var tw := create_tween()
			tw.tween_property(_porch_light, "light_energy", _porch_energy * 0.65, 0.05)
			tw.tween_property(_porch_light, "light_energy", _porch_energy, 0.1)
		if Audio != null and Audio.has_method("play_creak"):
			Audio.play_creak(Vector3.ZERO, 0.95)
	else:
		if _hovered_btn == b:
			_hovered_btn = null
		if tag_lbl != null:
			tag_lbl.text = "[ %s ]" % tag
			tag_lbl.add_theme_color_override("font_color", Color(0.85, 0.45, 0.25))
		if title_lbl != null:
			title_lbl.add_theme_color_override("font_color", Color(0.88, 0.84, 0.74))
		if sub_lbl != null:
			sub_lbl.add_theme_color_override("font_color", Color(0.55, 0.52, 0.46))

	var target := 1.04 if hovering else 1.0
	var t := create_tween()
	t.set_trans(Tween.TRANS_QUAD)
	t.set_ease(Tween.EASE_OUT)
	t.tween_property(b, "scale", Vector2(target, target), 0.12)


# ---------------------------------------------------------------------------
# PRE-GAME SETUP (difficulty + modifiers)
# ---------------------------------------------------------------------------
func _build_setup_panel() -> void:
	_setup_panel = Control.new()
	_setup_panel.name = "SetupPanel"
	_setup_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_setup_panel.visible = false
	_setup_panel.modulate.a = 0.0
	add_child(_setup_panel)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.85)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			_close_setup())
	_setup_panel.add_child(dim)

	# Right-of-centre dispatch terminal card
	var card := Panel.new()
	card.name = "SetupCard"
	card.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	card.offset_left = -590.0
	card.offset_top = -320.0
	card.offset_right = -44.0
	card.offset_bottom = 320.0
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.03, 0.035, 0.045, 0.98)
	card_style.border_color = Color(0.72, 0.25, 0.18)
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(3)
	card.add_theme_stylebox_override("panel", card_style)
	_setup_panel.add_child(card)

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 26.0
	v.offset_right = -26.0
	v.offset_top = 20.0
	v.offset_bottom = -20.0
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)

	var term_title := Label.new()
	term_title.text = "■ NIGHT SHIFT DISPATCH // ORDER #98-1107 ■"
	term_title.add_theme_font_size_override("font_size", 16)
	term_title.add_theme_color_override("font_color", Color(0.88, 0.48, 0.26))
	v.add_child(term_title)

	var sub_loc := Label.new()
	sub_loc.text = "TARGET: 1404 ELM RIDGE RD  |  OCCUPANT: UNCLE RAVI"
	sub_loc.add_theme_font_size_override("font_size", 12)
	sub_loc.add_theme_color_override("font_color", Color(0.55, 0.52, 0.48))
	v.add_child(sub_loc)

	var sep1 := HSeparator.new()
	sep1.modulate.a = 0.3
	v.add_child(sep1)

	var head := _setup_header("PATROL PROTOCOL (DIFFICULTY)")
	v.add_child(head)

	for entry in [
		["practice", "[ SHIFT A ] ROUTINE CHECK", "Uncle Ravi is off-site — explore freely."],
		["normal", "[ SHIFT B ] MIDNIGHT PATROL", "Standard speed and auditory perception."],
		["hard", "[ SHIFT C ] HIGH ALERT", "Faster footsteps, sensitive floorboards."],
		["nightmare", "[ SHIFT D ] RED PROTOCOL", "Pitch black, relentless predatory stalk."],
	]:
		var id: String = entry[0]
		var btn := _make_difficulty_button(entry[1], entry[2])
		btn.pressed.connect(_on_difficulty_pressed.bind(id))
		_difficulty_buttons[id] = btn
		v.add_child(btn)

	v.add_child(_setup_header("SURVEILLANCE PROTOCOLS (MODIFIERS)"))

	var darker := _make_toggle_button("BLACKOUT PROTOCOL (Total power outage)", _darker_night)
	darker.pressed.connect(func() -> void:
		_darker_night = not _darker_night
		_style_toggle(darker, _darker_night))
	_style_toggle(darker, _darker_night)
	v.add_child(darker)

	var locks := _make_toggle_button("REINFORCED HASPS (Additional chained doors)", _extra_locks)
	locks.pressed.connect(func() -> void:
		_extra_locks = not _extra_locks
		_style_toggle(locks, _extra_locks))
	_style_toggle(locks, _extra_locks)
	v.add_child(locks)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spacer)

	var start := Button.new()
	start.text = "[ 📼 CLOCK IN — BEGIN SHIFT ]"
	start.flat = true
	start.custom_minimum_size = Vector2(0.0, 52.0)
	start.add_theme_font_size_override("font_size", 22)
	start.add_theme_color_override("font_color", Color(0.95, 0.25, 0.18))
	start.add_theme_color_override("font_hover_color", Color(1.0, 0.45, 0.35))
	start.add_theme_color_override("font_pressed_color", Color(0.7, 0.12, 0.08))
	start.focus_mode = Control.FOCUS_NONE
	start.pressed.connect(_start_night)
	v.add_child(start)

	var back := Button.new()
	back.text = "[ ABORT / RETURN TO FEED ]"
	back.flat = true
	back.custom_minimum_size = Vector2(0.0, 36.0)
	back.add_theme_font_size_override("font_size", 14)
	back.add_theme_color_override("font_color", Color(0.6, 0.55, 0.5))
	back.add_theme_color_override("font_hover_color", Color(0.85, 0.8, 0.72))
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(_close_setup)
	v.add_child(back)

	_refresh_difficulty_buttons()


func _setup_header(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(0.5, 0.45, 0.4))
	return l


func _make_difficulty_button(label: String, desc: String) -> Button:
	var b := Button.new()
	b.text = label + "  —  " + desc
	b.flat = true
	b.custom_minimum_size = Vector2(0.0, 44.0)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 18)
	b.focus_mode = Control.FOCUS_NONE
	return b


func _make_toggle_button(label: String, _on: bool) -> Button:
	var b := Button.new()
	b.text = label
	b.flat = true
	b.custom_minimum_size = Vector2(0.0, 40.0)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 18)
	b.focus_mode = Control.FOCUS_NONE
	return b


func _on_difficulty_pressed(id: String) -> void:
	_difficulty = id
	_refresh_difficulty_buttons()


func _refresh_difficulty_buttons() -> void:
	for id in _difficulty_buttons.keys():
		var b: Button = _difficulty_buttons[id]
		if String(id) == _difficulty:
			b.add_theme_color_override("font_color", Color(0.95, 0.82, 0.4))
			b.text = _difficulty_prefix(String(id), true)
		else:
			b.add_theme_color_override("font_color", Color(0.62, 0.57, 0.5))
			b.text = _difficulty_prefix(String(id), false)


func _difficulty_prefix(id: String, selected: bool) -> String:
	var mark := "► " if selected else "  "
	var tag := ""
	var desc := ""
	match id:
		"practice":
			tag = "[ SHIFT A ] ROUTINE CHECK"
			desc = " — Uncle Ravi off-site (Practice)"
		"normal":
			tag = "[ SHIFT B ] MIDNIGHT PATROL"
			desc = " — Standard hearing (Normal)"
		"hard":
			tag = "[ SHIFT C ] HIGH ALERT"
			desc = " — Faster footsteps (Hard)"
		"nightmare":
			tag = "[ SHIFT D ] RED PROTOCOL"
			desc = " — Relentless stalk (Nightmare)"
	return mark + tag + desc


func _style_toggle(b: Button, on: bool) -> void:
	if on:
		b.text = b.text if b.text.begins_with("[X]") else "[X] " + b.text
		b.add_theme_color_override("font_color", Color(0.95, 0.82, 0.4))
	else:
		b.text = b.text.trim_prefix("[X] ")
		b.add_theme_color_override("font_color", Color(0.62, 0.57, 0.5))


func _open_setup() -> void:
	if _setup_panel == null or _transitioning:
		return
	_setup_panel.visible = true
	_refresh_difficulty_buttons()
	var t := create_tween()
	t.tween_property(_setup_panel, "modulate:a", 1.0, 0.2)


func _close_setup() -> void:
	if _setup_panel == null:
		return
	var t := create_tween()
	t.tween_property(_setup_panel, "modulate:a", 0.0, 0.18)
	t.tween_callback(func() -> void:
		if _setup_panel != null:
			_setup_panel.visible = false)


# ---------------------------------------------------------------------------
# BUTTON ACTIONS
# ---------------------------------------------------------------------------
func _on_continue() -> void:
	Game.pending_load_slot = 0
	Game.reset_run()
	Night.reset_night()
	get_tree().change_scene_to_file(HOUSE_SCENE)


func _open_settings() -> void:
	if _settings_panel != null and is_instance_valid(_settings_panel):
		_settings_panel.show_menu()
		return
	var script: GDScript = load(SETTINGS_SCRIPT)
	if script == null:
		return
	_settings_panel = script.new()
	_settings_panel.name = "SettingsPanel"
	add_child(_settings_panel)
	_settings_panel.show_menu()


func _open_credits() -> void:
	if get_tree().root.has_node("Credits"):
		return
	var script: GDScript = load(CREDITS_SCRIPT)
	if script == null:
		return
	var credits: Control = script.new()
	credits.name = "Credits"
	get_tree().root.add_child(credits)
	var args := OS.get_cmdline_args()
	if not args.has("--test-credits"):
		queue_free()


func _start_night() -> void:
	if _transitioning:
		return
	_transitioning = true
	Game.selected_difficulty = _difficulty
	Game.darker_night = _darker_night
	Game.extra_locks = _extra_locks
	_close_setup()

	# If this is Night 1 (new run), play the Granny-style in-engine prologue cutscene
	if _night_number() == "NIGHT 1" and ResourceLoader.exists(INTRO_SCENE):
		get_tree().change_scene_to_file(INTRO_SCENE)
		return

	# Root-level cover so "NIGHT 1" + the load hold across the scene swap.
	_cover = CanvasLayer.new()
	_cover.name = "NightTransitionCover"
	_cover.layer = 300
	get_tree().root.add_child(_cover)

	_cover_bg = ColorRect.new()
	_cover_bg.color = Color(0.0, 0.0, 0.0, 0.0)
	_cover_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.add_child(_cover_bg)

	var night_label := _night_number()
	var title := Label.new()
	title.text = night_label
	title.add_theme_font_size_override("font_size", 96)
	title.add_theme_color_override("font_color", Color(0.9, 0.86, 0.78))
	title.add_theme_color_override("font_shadow_color", Color(0.05, 0.0, 0.0))
	title.add_theme_constant_override("shadow_offset_x", 5)
	title.add_theme_constant_override("shadow_offset_y", 5)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER)
	title.offset_left = -400.0
	title.offset_right = 400.0
	title.offset_top = -60.0
	title.offset_bottom = 60.0
	title.modulate.a = 0.0
	_cover.add_child(title)

	var sub := Label.new()
	sub.text = "HE SET TWO PLATES TONIGHT"
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color(0.45, 0.4, 0.35))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.set_anchors_preset(Control.PRESET_CENTER)
	sub.offset_left = -400.0
	sub.offset_right = 400.0
	sub.offset_top = 70.0
	sub.offset_bottom = 100.0
	sub.modulate.a = 0.0
	_cover.add_child(sub)

	# Hidden loading bar, revealed once the threaded load begins.
	_cover_bar_bg = ColorRect.new()
	_cover_bar_bg.color = Color(1, 1, 1, 0.0)
	_cover_bar_bg.set_anchors_preset(Control.PRESET_CENTER)
	_cover_bar_bg.offset_left = -170.0
	_cover_bar_bg.offset_right = 170.0
	_cover_bar_bg.offset_top = 130.0
	_cover_bar_bg.offset_bottom = 136.0
	_cover_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.add_child(_cover_bar_bg)
	_cover_bar_fill = ColorRect.new()
	_cover_bar_fill.color = Color(0.85, 0.8, 0.7, 0.9)
	_cover_bar_fill.size = Vector2(0.0, 6.0)
	_cover_bar_bg.add_child(_cover_bar_fill)

	var t := create_tween()
	t.tween_property(_cover_bg, "color:a", 1.0, 0.6)
	t.tween_callback(func() -> void:
		if Audio != null:
			Audio.play_stinger())
	t.tween_property(title, "modulate:a", 1.0, 0.5)
	t.tween_property(sub, "modulate:a", 1.0, 0.5)
	t.tween_interval(2.2)
	t.tween_callback(_begin_house_load)


func _night_number() -> String:
	if NGPlus != null and NGPlus.has_method("get_run_label"):
		return String(NGPlus.get_run_label())
	return "NIGHT 1"


func _begin_house_load() -> void:
	if _cover_bar_bg != null:
		_cover_bar_bg.color.a = 0.08
	await RenderingServer.frame_post_draw
	ResourceLoader.load_threaded_request(HOUSE_SCENE)
	while true:
		var progress: Array = []
		var status := ResourceLoader.load_threaded_get_status(HOUSE_SCENE, progress)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			break
		if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			get_tree().change_scene_to_file(HOUSE_SCENE)
			_free_cover()
			return
		if _cover_bar_fill != null:
			var frac := 0.0
			if progress.size() > 0:
				var sum := 0.0
				for v in progress:
					sum += float(v)
				frac = clampf(sum / float(progress.size()), 0.0, 1.0)
			_cover_bar_fill.size = Vector2(340.0 * frac, 6.0)
		await get_tree().process_frame
	var packed: PackedScene = ResourceLoader.load_threaded_get(HOUSE_SCENE)
	var tree := get_tree()
	var cover := _cover
	tree.change_scene_to_packed(packed)
	tree.create_timer(0.4).timeout.connect(func() -> void:
		if cover != null and is_instance_valid(cover):
			cover.queue_free())


func _free_cover() -> void:
	if _cover != null and is_instance_valid(_cover):
		_cover.queue_free()
	_cover = null
	_cover_bg = null
	_cover_bar_fill = null
	_cover_bar_bg = null


# ---------------------------------------------------------------------------
# IDLE / TWITCH ANIMATION
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	_time += delta

	# 1. Update VHS timestamp & blinking record dot
	_vhs_timer += delta
	if _vhs_timer >= 1.0:
		_vhs_timer -= 1.0
		_vhs_sec += 1
		if _vhs_sec >= 60:
			_vhs_sec = 0
		if _vhs_timestamp != null:
			_vhs_timestamp.text = "02:13:%02d AM • NOV 07 1998" % _vhs_sec
		if _vhs_rec_dot != null:
			_vhs_rec_dot.visible = not _vhs_rec_dot.visible

	# 2. Interactive Mouse Parallax (Shift at Midnight Camera Sway)
	var vp := get_viewport()
	if vp != null:
		var vp_size := get_viewport_rect().size
		var m_pos := vp.get_mouse_position()
		var norm_x: float = clampf((m_pos.x / maxf(vp_size.x, 1.0)) - 0.5, -0.5, 0.5)
		var norm_y: float = clampf((m_pos.y / maxf(vp_size.y, 1.0)) - 0.5, -0.5, 0.5)
		_cam_target_offset = Vector3(norm_x * 0.38, -norm_y * 0.22, 0.0)
		_cam_target_rot = Vector3(-norm_y * 3.5, -norm_x * 6.5, 0.0)

	if _camera != null and is_instance_valid(_camera):
		var breathe_x := sin(_time * 0.15) * 0.03
		var breathe_y := sin(_time * 0.5) * 0.02
		_camera.position = _camera.position.lerp(_cam_base_pos + _cam_target_offset + Vector3(breathe_x, breathe_y, 0.0), 4.5 * delta)
		var target_rot_deg := _cam_target_rot + Vector3(sin(_time * 0.3) * 0.5, sin(_time * 0.2) * 0.8, 0.0)
		_camera.rotation_degrees = _camera.rotation_degrees.lerp(target_rot_deg, 4.0 * delta)
		_camera.fov = CAMERA_FOV + sin(_time * 0.4) * 0.5

	# 3. Uncle Ravi Idle & Interactive Tracking
	if _uncle_root != null and is_instance_valid(_uncle_root):
		var uncle_breathe := sin(_time * 1.1) * 0.015
		_uncle_root.rotation.x = uncle_breathe
		_uncle_root.rotation.z = sin(_time * 0.7) * 0.012 + _twitch_z
		var target_yaw := deg_to_rad(UNCLE_YAW_DEG)
		if _hovered_btn != null:
			target_yaw += deg_to_rad(7.0)
		_uncle_root.rotation.y = lerp_angle(_uncle_root.rotation.y, target_yaw, 3.5 * delta)

	# 4. Decay twitch
	if _twitch_z != 0.0:
		_twitch_z = lerpf(_twitch_z, 0.0, 14.0 * delta)
		if absf(_twitch_z) < 0.002:
			_twitch_z = 0.0

	# 5. Decay eye pulse
	if _eye_pulse > 0.0:
		_eye_pulse = maxf(0.0, _eye_pulse - delta * 3.0)
		for eye in _eye_glows:
			if is_instance_valid(eye):
				eye.light_energy = 0.25 + 0.65 * _eye_pulse

	# 6. Schedule sudden twitch
	_twitch_timer -= delta
	if _twitch_timer <= 0.0 and not _transitioning:
		_do_twitch()
		_twitch_timer = randf_range(3.5, 6.0)


func _do_twitch() -> void:
	if _uncle_root == null or not is_instance_valid(_uncle_root):
		return
	_twitch_z = (1.0 if randf() < 0.5 else -1.0) * 0.16
	_eye_pulse = 1.0
	if _porch_light != null and is_instance_valid(_porch_light):
		var t := create_tween()
		t.tween_property(_porch_light, "light_energy", 0.1, 0.04)
		t.tween_property(_porch_light, "light_energy", _porch_energy, 0.12)
	if _thud_player != null:
		_thud_player.play()


func _exit_tree() -> void:
	if typeof(Audio) != TYPE_NIL and Audio != null and Audio.has_method("stop_music"):
		Audio.call("stop_music", 0.4)


func _auto_capture_and_quit(filename: String) -> void:
	for i in range(80):
		await get_tree().process_frame
	var vp := get_viewport()
	if vp != null:
		var img := vp.get_texture().get_image()
		var out_path := "C:/Users/error/.gemini/antigravity/brain/1c2ce6e8-dd51-40e7-9082-5b120d255961/" + filename
		img.save_png(out_path)
		print("[AUTO_CAPTURE] Saved: " + out_path)
	get_tree().quit(0)
