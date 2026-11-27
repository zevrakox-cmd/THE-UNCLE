extends SubViewportContainer
## Main-menu background: the ACTUAL house (House.fbx, same model/materials as the game) rendered live in its own 3D world.
## A planted camera watches the dining room at night; the chandelier flickers rarely (never when "reduce flashing" is on) and
## once in a while Uncle Nadeem stands motionless in the dark hallway for a few seconds, then is gone. No story, AI, physics or save code runs here.
## `ok` is false if the house could not be loaded, so the caller can fall back to the flat art.

const HOUSE := "res://assets/environment/house/Models/House.fbx"
const SETUP := "res://scripts/systems/house_model_setup.gd"
const UNCLE := "res://assets/animations/guest_idle.glb"
const OFFICER := "res://scripts/characters/officer_actor.gd"

var ok: bool = false
var _vp: SubViewport
var _cam: Camera3D
var _chandelier: OmniLight3D
var _uncle: Node3D
var _t: float = 0.0
var _flicker_t: float = 6.0
var _uncle_t: float = 22.0
var _uncle_left: float = 0.0
var _base_energy: float = 0.82

# Tripod shot, with only a small optical change of aim: never interpolate through the house walls.
const CAM_A := Vector3(5.3, 1.45, -3.7)
const LOOK_A := Vector3(7.3, 1.25, -7.4)
const LOOK_B := Vector3(7.0, 1.3, -7.6)
const UNCLE_POS := Vector3(3.0, 0.68, -9.4)


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   # full-rect anchors already follow the parent's size
	if not ResourceLoader.exists(HOUSE):
		return
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	_vp.handle_input_locally = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	# Desktop diorama only; mobile retains the separately authored lightweight still.
	# Leave the viewport at native resolution; no nearest-neighbour pixelation on room edges.
	_vp.scaling_3d_scale = 1.0
	add_child(_vp)
	var house := (load(HOUSE) as PackedScene).instantiate() as Node3D
	house.name = "HouseModel"
	house.set_meta("title_diorama_only", true)
	if ResourceLoader.exists(SETUP):
		house.set_script(load(SETUP))   # same materials / glass / TV-screen fixes and static batching as the game
	_vp.add_child(house)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.014, 0.022)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.2, 0.19, 0.22)
	env.ambient_light_energy = 0.16
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.02, 0.025, 0.04)
	env.fog_density = 0.055
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	# warm chandelier over the dining table + a pale moon wash through the windows
	_chandelier = OmniLight3D.new()
	_chandelier.position = Vector3(7.57, 2.45, -6.81)
	_chandelier.light_color = Color(1.0, 0.76, 0.5)
	_chandelier.light_energy = _base_energy
	_chandelier.omni_range = 7.5
	_chandelier.shadow_enabled = true
	_vp.add_child(_chandelier)
	var kitchen := OmniLight3D.new()
	kitchen.position = Vector3(6.9, 2.4, -11.0)
	kitchen.light_color = Color(1.0, 0.8, 0.6)
	kitchen.light_energy = 0.35
	kitchen.omni_range = 5.5
	_vp.add_child(kitchen)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.5, 0.6, 0.9)
	moon.light_energy = 0.12
	moon.rotation_degrees = Vector3(-50, 120, 0)
	moon.shadow_enabled = false
	_vp.add_child(moon)
	_cam = Camera3D.new()
	_cam.fov = 58.0
	_cam.position = CAM_A
	_vp.add_child(_cam)
	_cam.look_at(LOOK_A)
	_cam.current = true
	_build_uncle()
	ok = true


func _build_uncle() -> void:
	if not ResourceLoader.exists(UNCLE):
		return
	_uncle = (load(UNCLE) as PackedScene).instantiate() as Node3D
	_vp.add_child(_uncle)
	var ap := _uncle.find_children("*", "AnimationPlayer", true, false)
	if not ap.is_empty() and ResourceLoader.exists(OFFICER):
		var player := ap[0] as AnimationPlayer
		var stand: Animation = (load(OFFICER) as GDScript).call("stand_clip", "Armature/Skeleton3D", true)
		if stand != null:
			var lib := player.get_animation_library("")
			if not lib.has_animation("stand"):
				lib.add_animation("stand", stand)
			player.play("stand")
		var tex := "res://assets/characters/Uncle_Nadeem_baked.png"
		if ResourceLoader.exists(tex) and ResourceLoader.exists("res://scripts/characters/character_appearance.gd"):
			(load("res://scripts/characters/character_appearance.gd") as GDScript).call("apply", _uncle, tex)
	_uncle.position = UNCLE_POS
	_uncle.rotation_degrees = Vector3(0, -35, 0)
	_uncle.visible = false


func _process(delta: float) -> void:
	if not ok or _cam == null:
		return
	_t += delta
	# Locked tripod: this cannot cross geometry as a cycle advances. Very small pan only.
	var k := (0.5 - 0.5 * cos(_t * 0.07)) * 0.35
	# a held breath: a few centimetres of slow, uneven sway at the look target (the tripod itself does not move)
	var sway := Vector3(sin(_t * 0.31) + 0.5 * sin(_t * 0.73), 0.6 * sin(_t * 0.23 + 1.3), 0.0) * 0.025
	_cam.look_at(LOOK_A.lerp(LOOK_B, k) + (Vector3.ZERO if _reduce_flashing() else sway))
	var calm := _reduce_flashing()
	# rare chandelier flicker
	_flicker_t -= delta
	if _flicker_t <= 0.0 and not calm:
		_flicker_t = randf_range(7.0, 18.0)
		var tw := create_tween()
		for v in [0.35, 1.0, 0.55, 1.0, 0.2, 1.0]:
			tw.tween_property(_chandelier, "light_energy", _base_energy * v, 0.05)
	else:
		_chandelier.light_energy = lerpf(_chandelier.light_energy, _base_energy + sin(_t * 0.9) * 0.03, 0.1)
	# Uncle appears in the hall for a few seconds
	if _uncle != null:
		if _uncle_left > 0.0:
			_uncle_left -= delta
			if _uncle_left <= 0.0:
				_uncle.visible = false
		else:
			_uncle_t -= delta
			if _uncle_t <= 0.0:
				_uncle_t = randf_range(30.0, 55.0)
				_uncle_left = 3.2
				_uncle.visible = true


func _reduce_flashing() -> bool:
	var a := get_node_or_null("/root/A11y")
	return a != null and bool(a.get("reduce_flashing"))
