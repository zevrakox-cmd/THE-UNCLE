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
	if not is_front_door:
		return
	_has_entered_house = true
	locked = true
	if is_open:
		toggle()
	Game.show_message("The front door has been locked from the outside.", 3.5)

func interact() -> void:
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

Ravi stands on the porch, young, wiping his hands on a dish towel. He waves, like you were only ever late for dinner.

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
	if not is_open:
		toggle()

func close() -> void:
	if is_open:
		toggle()

func toggle() -> void:
	is_open = not is_open
	var target_ratio: float = 1.0 if is_open else 0.0
	
	if is_front_door and not is_open:
		prompt = "Front Door"
	else:
		prompt = "Close Door" if is_open else "Open Door"
	
	if is_open:
		set_block_solid(false)
		solid = false
	
	_play_door_audio(is_open)
	Game.emit_noise(global_position, 0.6 if is_open else 0.8)
	
	if _swing_tween and _swing_tween.is_valid():
		_swing_tween.kill()
	
	_swing_tween = create_tween()
	_swing_tween.tween_method(_set_open_ratio, _open_ratio, target_ratio, swing_speed)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	
	if not is_open:
		_swing_tween.tween_callback(func() -> void:
			set_block_solid(true)
			solid = true
		)

func _set_open_ratio(r: float) -> void:
	_open_ratio = r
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

func _play_door_audio(opening: bool) -> void:
	var audio_mgr: Node = get_tree().root.get_node_or_null("Audio")
	if audio_mgr:
		if opening and audio_mgr.has_method("play_creak"):
			audio_mgr.call("play_creak", global_position)
		elif not opening and audio_mgr.has_method("play_door_shut"):
			audio_mgr.call("play_door_shut")
		elif audio_mgr.has_method("play_sfx_3d_by_id"):
			var sfx_name: String = "door_creak" if opening else "door_slam"
			audio_mgr.call("play_sfx_3d_by_id", sfx_name, global_position)
