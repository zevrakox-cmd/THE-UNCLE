class_name HouseDoor
extends Interactable

## HouseDoor
## Controls a real door mesh from House.fbx (Door, Door_008, Door_009, Door_001, etc.).
## Provides realistic hinge swing opening animations (never sliding!), authentic audio,
## and a synchronized collision shape that frees the doorway when open.
## For the Front Door, handles both the initial entrance and the full escape puzzle sequence.

@export var door_mesh_path: NodePath
@export var is_open: bool = false
@export var locked: bool = false
@export var lock_message: String = "It's locked tight."
@export var required_key_id: String = ""
@export var open_angle_deg: float = 95.0
@export var swing_speed: float = 0.55
@export var is_front_door: bool = false
@export var door_name: String = "Door"
@export var is_sliding: bool = false
@export var slide_offset: Vector3 = Vector3.ZERO

# Front Door escape puzzle state
@export var door_code: String = "2513"
var _has_entered_house: bool = false
var _blackout_sealed: bool = false
const I18N := preload("res://scripts/systems/i18n.gd")
var _chain_cut: bool = false
var _landline_done: bool = false
var _door_opened_loop: bool = false
var _chain_cinematic: Node = null

var _door_mesh: Node3D = null
var _closed_basis: Basis
var _closed_pos: Vector3 = Vector3.ZERO
var _swing_tween: Tween = null
var _open_ratio: float = 0.0

func _ready() -> void:
	super._ready()
	add_to_group("door")
	if is_front_door:
		add_to_group("front_door")
	
	solid = not is_open
	set_block_solid(not is_open)
	
	if door_mesh_path != NodePath(""):
		_door_mesh = get_node_or_null(door_mesh_path) as Node3D
	elif get_parent() is MeshInstance3D:
		_door_mesh = get_parent() as Node3D
	
	if _door_mesh != null:
		_closed_basis = _door_mesh.transform.basis
		_closed_pos = _door_mesh.transform.origin
		if is_open:
			_open_ratio = 1.0
			if is_sliding:
				_door_mesh.transform.origin = _closed_pos + slide_offset
			else:
				_door_mesh.transform.basis = _closed_basis.rotated(Vector3.UP, deg_to_rad(open_angle_deg))

func get_prompt() -> String:
	if _blackout_sealed:
		return "Front Door (Chained Shut)"
	if is_front_door:
		if not _has_entered_house:
			var sqd := get_tree().current_scene.get_node_or_null("StoryQuestDirector")
			if sqd != null and sqd.get("current_stage") == 0:
				return "Knock on Front Door"
			return "Close Front Door" if is_open else "Open Front Door"
		if _landline_done:
			return "Go Home"
		if _door_opened_loop:
			return "Step Through"
		if not _chain_cut:
			if is_instance_valid(Game) and Game.has_item("cutters"):
				return "Cut Chain (Cutters)"
			return "Front Door (Chained Shut)"
		return "Enter Keypad Code"
	
	if locked:
		if required_key_id != "" and is_instance_valid(Game) and Game.has_item(required_key_id):
			return "Unlock Door"
		return "Locked Door"
	
	return "Close Door" if is_open else "Open Door"

func setup(mesh: Node3D, angle_deg: float, p_is_front: bool = false, p_locked: bool = false, p_key_id: String = "", p_is_sliding: bool = false, p_slide_offset: Vector3 = Vector3.ZERO) -> void:
	_door_mesh = mesh
	open_angle_deg = angle_deg
	is_front_door = p_is_front
	locked = p_locked
	required_key_id = p_key_id
	is_sliding = p_is_sliding
	slide_offset = p_slide_offset
	if is_front_door:
		add_to_group("front_door")
		prompt = "Front Door"
	else:
		prompt = "Open Door"
	if _door_mesh != null:
		_closed_basis = _door_mesh.transform.basis
		_closed_pos = _door_mesh.transform.origin

func _process(_delta: float) -> void:
	pass

func lock_for_blackout() -> void:
	if not is_front_door or _blackout_sealed:
		return
	_blackout_sealed = true
	_has_entered_house = true
	locked = true
	if _swing_tween != null and _swing_tween.is_valid():
		_swing_tween.kill()
	is_open = false
	_set_open_ratio(0.0)
	set_block_solid(true)
	solid = true


func interact() -> void:
	if not is_front_door:
		var director: Node = get_tree().current_scene.find_child("StoryQuestDirector", true, false)
		if director != null and director.has_method("try_bedroom_startle") and bool(director.call("try_bedroom_startle", self)):
			return
	if _blackout_sealed:
		Game.show_message(I18N.t("The chain is on the other side. Find another way out."), 3.0)
		_rattle_animation()
		return
	if is_front_door and not _has_entered_house:
		var sqd := get_tree().current_scene.get_node_or_null("StoryQuestDirector")
		if sqd != null and sqd.has_method("interact_front_door_knock"):
			if sqd.get("current_stage") == 0: # PORCH_APPROACH
				sqd.call("interact_front_door_knock")
				return

	if is_front_door and _has_entered_house:
		_interact_front_door_escape()
		return
	
	if locked:
		if required_key_id != "" and is_instance_valid(Game) and Game.has_item(required_key_id):
			locked = false
			Game.show_message("Unlocked with %s." % required_key_id, 2.5)
			toggle()
			return
		Game.show_message(lock_message, 2.5)
		Game.flash_screen(Color(0.55, 0.4, 0.35), 0.10, 0.18)
		Game.emit_noise(global_position, 0.4)
		_rattle_animation()
		return
	
	toggle()

func _interact_front_door_escape() -> void:
	if _landline_done:
		_ending_d()
		return

	if _door_opened_loop:
		if Game.has_item("house_key"):
			enabled = false
			Game.show_ending("YOU ESCAPED — THE FRONT DOOR", "With the chain cut, the alarm disarmed, and the old brass deadbolt turned, the front door finally gives way.\n\nCold monsoon rain hits your face as you sprint down the porch steps into the empty street.\n\nBehind you, Uncle Nadeem stands motionless in the doorway, watching you vanish into the fog.")
			return
		Game.show_message("The keypad is disarmed, but the deadbolt needs the Small Brass Key.", 3.0)
		return

	if Game.has_item("cutters") and not _chain_cut:
		_chain_cut = true
		Game.show_message("You cut the chain. A keypad blinks awake, out of power for years.", 3.5)
		Game.emit_noise(global_position, 1.0)
		prompt = "Enter Code"
		if _chain_cinematic == null:
			var ChainBreakCinematic := load("res://scripts/visual/chain_break_cinematic.gd")
			if ChainBreakCinematic:
				_chain_cinematic = ChainBreakCinematic.new()
				_chain_cinematic.name = "ChainBreakCinematic"
				get_tree().current_scene.add_child(_chain_cinematic)
		if _chain_cinematic != null:
			_chain_cinematic.call("play", self, self)
		return

	if not _chain_cut:
		Game.show_message("Chained shut from the inside. You'd need heavy wire cutters.", 2.5)
		_rattle_animation()
		return

	Game.open_keypad("ALARM KEYPAD — 4 DIGITS", door_code, _on_code_accepted)

func _on_code_accepted() -> void:
	_door_opened_loop = true
	prompt = "Step Through"
	Game.open_note("THE FRONT DOOR", """The chain falls. The keypad accepts the code with a soft, patient beep.

The door swings open.

There is no street.

There is the entry hall. Behind you. Dimmer than before.

The same hallway. The same coats on the rack. Your school jacket is gone from its hook.

Somewhere upstairs, the humming starts — and for the first time, it sounds glad.

You were never locked in.

You came home.""")
	Game.emit_noise(global_position, 1.0)

func _ending_d() -> void:
	var seq: Node = null
	if is_instance_valid(Game):
		seq = Game.get("_ending_sequences")
	if seq and seq.has_method("play_ending_d"):
		seq.play_ending_d()
	Game.open_note("THE FRONT DOOR", """The handle turns. It was never locked.

Morning light — real light, the only light — spills in from the porch.

Outside, the neighborhood is wrong in the kindest way: it is 1998, and it is sunny. The mailboxes are red. The trees are young.

Nadeem stands on the porch, young, wiping his hands on a dish towel. He waves, like you were only ever late for dinner.

"There you are," he says. "Dinner's getting cold."

You can walk to him.

The door doesn't close behind you.""")
	Game.queue_ending("D", "THE FORGIVENESS")
	prompt = "Go Home"

func set_door_code(code: String) -> void:
	door_code = code

func soft_unlock() -> void:
	_chain_cut = true
	prompt = "Enter Code"

func on_landline_completed() -> void:
	_landline_done = true
	_chain_cut = true
	enabled = true

func open() -> void:
	if _blackout_sealed:
		return
	if not is_open:
		toggle()

func close() -> void:
	if is_open:
		toggle()

func toggle() -> void:
	if _blackout_sealed:
		return
	is_open = not is_open
	var target_ratio: float = 1.0 if is_open else 0.0
	
	if is_front_door and not is_open:
		prompt = "Front Door"
	else:
		prompt = "Close Door" if is_open else "Open Door"
	
	if is_open:
		set_block_solid(false)
		solid = false
	
	_play_door_audio(is_open, swing_speed)
	Game.emit_noise(global_position, 0.6 if is_open else 0.8)
	
	if _swing_tween and _swing_tween.is_valid():
		_swing_tween.kill()
	
	_swing_tween = create_tween()
	_swing_tween.tween_method(_set_open_ratio, _open_ratio, target_ratio, swing_speed)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	
	_swing_tween.tween_callback(_on_swing_finished.bind(is_open))
	if not is_open:
		_swing_tween.tween_callback(func() -> void:
			set_block_solid(true)
			solid = true
		)

## Developer, 16 Nov: "doors go very dark when they open". Swung 90 degrees the leaf faces away from the room's lights
## and gets only the (very low) ambient: a near-black slab. A small self-fill from its own texture, rising with the swing,
## keeps the open leaf readable as wood (closed it is lit as before).
const OPEN_FILL := 0.25
var _fill_mats: Array[Material] = []
var _fill_ready := false

func _ensure_fill() -> void:
	if _fill_ready or _door_mesh == null:
		return
	_fill_ready = true
	var meshes: Array = _door_mesh.find_children("*", "MeshInstance3D", true, false)
	if _door_mesh is MeshInstance3D:
		meshes.append(_door_mesh)
	for n in meshes:
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if mi.material_override != null:
			var o := _fill_copy(mi.material_override)
			if o != null:
				mi.material_override = o
			continue
		for s in mi.mesh.get_surface_count():
			var c := _fill_copy(mi.get_active_material(s))
			if c != null:
				mi.set_surface_override_material(s, c)


func _fill_copy(m: Material) -> Material:
	if m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.resource_path.contains("psx_"):
		var d := (m as ShaderMaterial).duplicate() as ShaderMaterial
		var tex = d.get_shader_parameter("albedo_tex")
		if tex is Texture2D:
			d.set_shader_parameter("emission_tex", tex)
			d.set_shader_parameter("has_emission_tex", true)
		var col = d.get_shader_parameter("albedo_color")
		d.set_shader_parameter("emission_color", Color(col.r, col.g, col.b) if col is Color else Color.WHITE)
		d.set_shader_parameter("emission_energy", 0.0)
		_fill_mats.append(d)
		return d
	if m is StandardMaterial3D and not (m as StandardMaterial3D).resource_name.to_lower().contains("glass"):
		var b := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
		b.emission_enabled = true
		b.emission = b.albedo_color
		b.emission_texture = b.albedo_texture
		# [21 Nov] MULTIPLY: the default ADD emits colour + texture (white + wood), so the open front door glowed as a pure
		# white slab (measured: 0.25 fill took it from 0.19 to 0.93 brightness). Multiply = a fill from the texture itself.
		b.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		b.emission_energy_multiplier = 0.0
		_fill_mats.append(b)
		return b
	return null


func _set_fill(r: float) -> void:
	_ensure_fill()
	for m in _fill_mats:
		if m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("emission_energy", OPEN_FILL * r)
		elif m is StandardMaterial3D:
			(m as StandardMaterial3D).emission_energy_multiplier = OPEN_FILL * r


func _set_open_ratio(r: float) -> void:
	_open_ratio = r
	if not is_sliding:
		_set_fill(clampf(r, 0.0, 1.0))
	if _door_mesh != null:
		if is_sliding:
			_door_mesh.transform.origin = _closed_pos + slide_offset * _open_ratio
		else:
			var current_angle: float = deg_to_rad(open_angle_deg) * _open_ratio
			_door_mesh.transform.basis = _closed_basis.rotated(Vector3.UP, current_angle)

func _rattle_animation() -> void:
	if _door_mesh == null:
		return
	if _swing_tween and _swing_tween.is_valid():
		_swing_tween.kill()
	var rattle_deg: float = 2.5
	_swing_tween = create_tween()
	_swing_tween.tween_method(func(a: float):
		_door_mesh.transform.basis = _closed_basis.rotated(Vector3.UP, deg_to_rad(a))
	, 0.0, rattle_deg, 0.08)
	_swing_tween.tween_method(func(a: float):
		_door_mesh.transform.basis = _closed_basis.rotated(Vector3.UP, deg_to_rad(a))
	, rattle_deg, -rattle_deg * 0.6, 0.08)
	_swing_tween.tween_method(func(a: float):
		_door_mesh.transform.basis = _closed_basis.rotated(Vector3.UP, deg_to_rad(a))
	, -rattle_deg * 0.6, 0.0, 0.08)

## Door audio, synced to the swing (recorded CC0: Liminal Games creaks, Kenney Impact Sounds latch/thud).
## Open: latch click now, a creak that lasts exactly as long as the swing. Close: soft creak during the swing, the
## thud when the door actually meets the frame (_on_swing_finished). Positional, at the door.
const CREAK_OPEN := [5, 6, 7, 11, 12]          # the short creak takes
const CREAK_DIR := "res://assets/audio/sfx/doors/door_creak_%02d.ogg"
const LATCH := "res://assets/audio/sfx/impacts/impactWood_light_00%d.ogg"
const THUD := "res://assets/audio/sfx/impacts/impactWood_heavy_00%d.ogg"
const AudioMix := preload("res://scripts/audio/audio_mix.gd")
var _door_player: AudioStreamPlayer3D = null
var _door_fade: Tween = null
var _last_creak_take := -1
var _last_latch_take := -1
var _last_thud_take := -1


func _different_take(count: int, previous: int) -> int:
	var index := randi() % count
	if count > 1 and index == previous:
		index = (index + 1 + randi() % (count - 1)) % count
	return index

func _door_audio() -> AudioStreamPlayer3D:
	if _door_player == null:
		_door_player = AudioStreamPlayer3D.new()
		_door_player.name = "DoorAudio"
		_door_player.bus = "SFX"
		_door_player.unit_size = 3.0
		_door_player.max_distance = 22.0
		add_child(_door_player)
	return _door_player


func _one_shot(path: String, db: float, pitch: float = 1.0) -> void:
	if not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer3D.new()
	p.bus = "SFX"
	p.stream = load(path)
	p.volume_db = db
	p.pitch_scale = pitch
	p.unit_size = 3.0
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func _play_door_audio(opening: bool, swing: float = 0.8) -> void:
	_last_creak_take = _different_take(CREAK_OPEN.size(), _last_creak_take)
	var creak := CREAK_DIR % CREAK_OPEN[_last_creak_take]
	if not ResourceLoader.exists(creak):
		_legacy_door_audio(opening)
		return
	if opening:
		_last_latch_take = _different_take(5, _last_latch_take)
		_one_shot(LATCH % _last_latch_take, AudioMix.db("doors.latch", -14.0), randf_range(0.95, 1.05))
	var pl := _door_audio()
	if _door_fade != null and _door_fade.is_valid():
		_door_fade.kill()
	pl.stream = load(creak)
	pl.pitch_scale = randf_range(0.95, 1.05)
	pl.volume_db = AudioMix.db("doors.creak_open", -11.0) if opening else AudioMix.db("doors.creak_close", -18.0)
	pl.play(0.0)
	# the creak lives exactly as long as the swing, then fades in 0.2 s
	_door_fade = create_tween()
	_door_fade.tween_interval(maxf(swing - 0.15, 0.1))
	_door_fade.tween_property(pl, "volume_db", -60.0, 0.2)
	_door_fade.tween_callback(pl.stop)


func _on_swing_finished(opened: bool) -> void:
	if not opened:
		_last_thud_take = _different_take(5, _last_thud_take)
		_one_shot(THUD % _last_thud_take, AudioMix.db("doors.thud", -9.0), randf_range(0.95, 1.05))


func _legacy_door_audio(opening: bool) -> void:
	var audio_mgr: Node = get_tree().root.get_node_or_null("Audio")
	if audio_mgr:
		if opening and audio_mgr.has_method("play_creak"):
			audio_mgr.call("play_creak", global_position)
		elif not opening and audio_mgr.has_method("play_door_shut"):
			audio_mgr.call("play_door_shut")
