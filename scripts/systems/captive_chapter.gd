extends Node
## CaptiveChapter (Granny-style): after the cellar a new door appears in the wall; behind it the Uncle grabs the player from
## behind and hits them with a crowbar. The player wakes up locked in the abandoned house (a different plot, far away) with the
## Uncle patrolling. Escape: find the three things the gate needs - bolt cutters, padlock key, winch lever - then use the gate.
## Items, gate, Guest start and hiding spots are placed on cells that a flood-fill proved reachable (no softlocks by layout).

const AbandonedHouse := preload("res://scripts/systems/abandoned_house.gd")
const JumpScareFX := preload("res://scripts/fx/jumpscare_fx.gd")
const GoreFX := preload("res://scripts/fx/gore_fx.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
const HOUSE_OFFSET := Vector3(400.0, 0.0, 0.0)   # far east of the colony; the plot's own coordinates keep their layout

var sqd: Node = null
var house: Node3D = null
var door_ia: StaticBody3D = null
var door_panel: Node3D = null
var gate_ia: StaticBody3D = null
var gate_prop: Node3D = null
var gate_pos: Vector3 = Vector3.ZERO
var spawn_pos: Vector3 = Vector3.ZERO
var guest_start: Vector3 = Vector3.ZERO
var items: Dictionary = {}        # id -> {"ia": StaticBody3D, "mesh": Node3D, "have": bool}
var used: Dictionary = {}         # id -> bool (applied to the gate)
var hide_spots: Array[Node3D] = []
var active: bool = false
var gate_open: bool = false
var gate_outward := Vector3.FORWARD
var gate_exit_point := Vector3.ZERO
var _gate_ready := false
var _gate_entered_from_inside := false
var _scare_t: float = 45.0
var _ending_done: bool = false
var _restore_data: Dictionary = {}
const ITEM_NAMES := {"cutters": "Bolt cutters", "key": "Padlock key", "lever": "Winch lever"}


func setup(director: Node) -> void:
	sqd = director
	name = "CaptiveChapter"


func available() -> bool:
	return ResourceLoader.exists(AbandonedHouse.MODEL)


# ---- 0. the cellar trap (current story): he follows you down and hits you from behind while you look in the box -------------
func prepare() -> void:
	if house == null:
		_build_house()


func cellar_trap() -> void:
	if active:
		return
	active = true
	if house == null:
		_build_house()
	var player: CharacterBody3D = sqd.player
	if player.has_method("set_seated"):
		player.call("set_seated", true, 1.55)
	await _blow_from_behind(player)
	_start_captive()


## Turn the player round: Uncle is on the bottom step, a length of wooden stick raised; one swing, white flash, hard cut to black.
func _blow_from_behind(player: CharacterBody3D) -> void:
	var uncle: Node3D = sqd.get("uncle_actor")
	JumpScareFX.uncle_behind(sqd, player, 1.25)
	# he holds the stick in his right hand, arm raised over his head; the arm itself swings (bone pose, not a floating prop)
	var anim: AnimationPlayer = sqd.get("_uncle_anim")
	if anim != null:
		anim.pause()
	sqd.set("_uncle_pose_hold", true)
	var raised := {"hips_back": 0.0, "thigh_x": 0.0, "thigh_spread": 0.0, "shin_x": 0.0, "spine_x": 0.0, "spine1_x": 0.0, "spine2_x": 0.0,
		"neck_x": 0.0, "head_x": 0.0, "head_y": 0.0, "l_arm_x": 0.0, "l_arm_z": 0.0, "l_fore_x": 0.0, "r_arm_x": 0.0, "r_arm_z": 0.0, "r_fore_x": 0.0}
	raised["r_arm_x"] = -155.0
	raised["r_arm_z"] = 12.0
	raised["r_fore_x"] = -45.0
	raised["spine1_x"] = -6.0
	raised["head_x"] = 8.0
	var strike: Dictionary = raised.duplicate()
	strike["r_arm_x"] = -40.0
	strike["r_arm_z"] = 4.0
	strike["r_fore_x"] = -8.0
	strike["spine1_x"] = 14.0
	sqd.call("_apply_uncle_seated_pose", raised)
	var grip: BoneAttachment3D = null
	var skel: Skeleton3D = sqd.get("_uncle_skeleton")
	if skel != null:
		grip = BoneAttachment3D.new()
		grip.name = "StickGrip"
		grip.bone_name = "mixamorig_RightHand"
		skel.add_child(grip)
		var stick := _make_stick()
		grip.add_child(stick)
		stick.position = Vector3(0.0, 0.07, 0.0)
		stick.rotation_degrees = Vector3(90.0, 0.0, 0.0)   # across the palm, out past the thumb
	if player.has_method("cine_follow") and uncle != null:
		player.call("cine_follow", func() -> Vector3:
			return uncle.global_position + Vector3(0, 1.6, 0) if is_instance_valid(uncle) else Vector3.ZERO, 58.0, 14.0)
	JumpScareFX.sting(sqd, 0.9)
	sqd._play_audio_tone(70.0, 0.5, 1.0)
	await get_tree().create_timer(0.75).timeout
	_one_shot("res://assets/audio/foley/fs_stick_swing.ogg", -4.0)
	var sw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	sw.tween_method(func(w: float) -> void:
		sqd.call("_apply_uncle_seated_pose", sqd.call("_lerp_pose", raised, strike, w)), 0.0, 1.0, 0.14).set_ease(Tween.EASE_IN)
	await sw.finished
	var stick: Node3D = grip
	# the hit: one white frame, a crack, a jolt, and nothing
	_one_shot("res://assets/audio/foley/fs_body_hit.ogg", -1.0)
	JumpScareFX.flash(sqd, Color(1, 1, 1), 0.05)
	JumpScareFX.shake(player, 0.18, 0.4)
	sqd._play_audio_tone(55.0, 0.7, 1.0)
	var fade: ColorRect = sqd.get("_fade_rect")
	if fade != null:
		fade.color = Color(0, 0, 0, 1.0)   # hard cut, no fade
	var audio_mgr := sqd.get_node_or_null("/root/Audio")
	if audio_mgr != null and audio_mgr.has_method("silence_window"):
		audio_mgr.call("silence_window", 2.5)
	if player.has_method("cine_release"):
		player.call("cine_release")
	if stick != null and is_instance_valid(stick):
		stick.queue_free()
	sqd.set("_uncle_pose_hold", false)
	sqd.call("_reset_uncle_skeletal_pose")
	if anim != null:
		anim.play()
	await get_tree().create_timer(2.2).timeout
	await sqd._say("res://assets/audio/voice/uncle_abduct.wav", "Uncle Nadeem", "Shh. Sleep now, beta. Family stays.", 3.5)
	sqd.has_bolt_cutters = false
	sqd.set("has_shotgun", false)
	var gs: Node = sqd.get("gun_system")
	if gs != null and is_instance_valid(gs):
		gs.queue_free()
		sqd.set("gun_system", null)


func _one_shot(path: String, db: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.bus = "SFX"
	p.volume_db = db
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


## A rough length of wood (a broken charpai leg): textured box with a little taper, 0.85 m.
func _make_stick() -> Node3D:
	var root := Node3D.new()
	root.name = "UncleStick"
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.028
	cyl.bottom_radius = 0.036
	cyl.height = 0.85
	cyl.radial_segments = 6
	mi.mesh = cyl
	mi.position = Vector3(0, 0.38, 0)
	var m := StandardMaterial3D.new()
	var tex_path := "res://assets/interior/geometry/floorWood_albedo.png"
	if ResourceLoader.exists(tex_path):
		m.albedo_texture = load(tex_path) as Texture2D
		m.uv1_scale = Vector3(0.3, 2.0, 1.0)
	m.albedo_color = Color(0.5, 0.36, 0.24)
	m.roughness = 0.95
	mi.material_override = m
	root.add_child(mi)
	return root


# ---- 1. the door that was not there (older route, kept for saves that reached it) ------------------------------------------
func begin_door_appears() -> void:
	_build_house()
	get_tree().create_timer(2.5).timeout.connect(_show_door)

func _build_house() -> void:
	if house != null:
		return
	# build the plot now (a one-off hitch while the player reads the cutters line); collision is ready long before the grab
	house = AbandonedHouse.new()
	house.name = "AbandonedHouse"
	sqd.get_parent().add_child(house)
	house.position = HOUSE_OFFSET
	house.build()
	(load("res://scripts/systems/perf_tuner.gd") as GDScript).call("apply", house)


func _show_door() -> void:
	var root: Node = sqd.get_parent()
	door_panel = Node3D.new()
	door_panel.name = "StrangeDoor"
	root.add_child(door_panel)
	door_panel.global_position = Vector3(2.05, -1.4, -24.9)   # hinge edge (west cellar wall, interior face x = 2.0)
	var wood := Color(0.16, 0.10, 0.06)
	sqd._prop_box(door_panel, Vector3(0.12, 2.1, 1.05), Vector3(0.0, 0.0, 0.52), wood)
	sqd._prop_box(door_panel, Vector3(0.14, 2.3, 0.12), Vector3(0.0, 0.0, -0.04), Color(0.08, 0.05, 0.03))
	sqd._prop_box(door_panel, Vector3(0.14, 2.3, 0.12), Vector3(0.0, 0.0, 1.08), Color(0.08, 0.05, 0.03))
	sqd._prop_box(door_panel, Vector3(0.14, 0.12, 1.28), Vector3(0.0, 1.16, 0.52), Color(0.08, 0.05, 0.03))
	sqd._prop_box(door_panel, Vector3(0.2, 0.08, 0.1), Vector3(0.08, -0.05, 0.9), Color(0.55, 0.45, 0.15), 0.8)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.9, 0.2, 0.1)
	glow.light_energy = 0.0
	glow.omni_range = 4.0
	door_panel.add_child(glow)
	glow.position = Vector3(0.6, 0.0, 0.5)
	create_tween().tween_property(glow, "light_energy", 0.8, 1.2)
	# the cellar lights stutter and the stinger hits as it appears
	JumpScareFX.sting(sqd, 0.8)
	JumpScareFX.flash(sqd, Color(0.8, 0.1, 0.1), 0.05)
	door_ia = sqd._create_interactable("StrangeDoorInteractable", Vector3(2.22, -1.35, -24.38), Vector3(0.3, 2.0, 1.1), "Open the Door", func() -> void: _open_door())
	sqd.show_subtitle("Arham", "That door... was not there before.", 4.0)
	sqd.set_objective("A door has appeared in the cellar wall.")


# ---- 2. the grab ---------------------------------------------------------------------------------------------------------
func _open_door() -> void:
	if active:
		return
	active = true
	if is_instance_valid(sqd.guest_stalker):
		sqd.guest_stalker.set_meta("story_cinematic_lock", true)
		sqd.guest_stalker.set_physics_process(false)
	door_ia.call("set_enabled", false)
	sqd.set_objective("")
	var player: CharacterBody3D = sqd.player
	player.call("set_seated", true, 1.55)   # freeze in place: the body stays where it is
	create_tween().tween_property(door_panel, "rotation_degrees:y", -95.0, 0.9)
	sqd._play_door_shut_sfx()
	await get_tree().create_timer(1.1).timeout
	# something behind the player
	JumpScareFX.sting(sqd, 0.9)
	JumpScareFX.uncle_behind(sqd, player, 0.9)
	sqd._play_audio_tone(70.0, 0.5, 1.0)
	await get_tree().create_timer(0.5).timeout
	# the crowbar
	JumpScareFX.flash(sqd, Color(0.9, 0.05, 0.05), 0.09)
	JumpScareFX.shake(player, 0.14, 0.6)
	GoreFX.screen_splatter(sqd, 2.4)
	sqd._play_audio_tone(55.0, 0.7, 1.0)
	await get_tree().create_timer(0.25).timeout
	var fade: ColorRect = sqd.get("_fade_rect")
	if fade != null:
		fade.color = Color(0, 0, 0, 0.0)
		create_tween().tween_property(fade, "color:a", 1.0, 0.18)
	await get_tree().create_timer(0.4).timeout
	await sqd._say("res://assets/audio/voice/uncle_abduct.wav", "Uncle Nadeem", "Shh. Sleep now, beta. Family stays.", 3.5)
	sqd.has_bolt_cutters = false
	sqd.set("has_shotgun", false)
	var gs: Node = sqd.get("gun_system")
	if gs != null and is_instance_valid(gs):
		gs.queue_free()
		sqd.set("gun_system", null)
	_start_captive()


# ---- 3. the other house --------------------------------------------------------------------------------------------------
func _start_captive() -> void:
	var player: CharacterBody3D = sqd.player
	var spawn_hint: Vector3 = house.spawn_point_world()
	var all_cells: Array[Vector3] = house.flood(spawn_hint)
	var cells: Array[Vector3] = house.roomy(all_cells)
	if cells.size() < 150:
		cells = all_cells
	if cells.size() < 150:
		push_warning("[Captive] flood-fill found only %d cells; falling back to the colony gate ending" % cells.size())
		_fallback_to_gate()
		return
	spawn_pos = cells[0]
	# wake-up: lying on the floor, then standing
	player.global_position = spawn_pos + Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	sqd.respawn_point = spawn_pos + Vector3(0, 0.05, 0)
	sqd.is_hiding = false
	var avoid: Array[Vector3] = [spawn_pos]
	# gate: the farthest reachable cell that is outside the house footprint (on the patio)
	var best_d := -1.0
	var hb: AABB = house.house_aabb
	var hb_world := Rect2(house.to_world(hb.position).x, house.to_world(hb.position).z, hb.size.x, hb.size.z)
	for c in cells:
		if hb_world.has_point(Vector2(c.x, c.z)) or c.y < spawn_pos.y - 0.6:
			continue   # inside the house, or down in the pool / a ditch
		var d := Vector2(c.x - spawn_pos.x, c.z - spawn_pos.z).length()
		if d > best_d:
			best_d = d
			gate_pos = c
	if best_d < 12.0:
		gate_pos = cells[cells.size() - 1]
	avoid.append(gate_pos)
	# items live INSIDE the house (all three storeys + basement); the patio is for the gate and the chase
	var interior: Array[Vector3] = []
	for c in cells:
		if hb_world.has_point(Vector2(c.x, c.z)):
			interior.append(c)
	var item_cells: Array[Vector3] = house.pick_spread(interior if interior.size() > 60 else cells, 3, 9.0, avoid)
	_make_items(item_cells)
	for c in item_cells:
		avoid.append(c)
	var gcell: Array[Vector3] = house.pick_spread(cells, 1, 14.0, avoid)
	guest_start = gcell[0] if not gcell.is_empty() else cells[cells.size() / 2]
	_make_gate()
	_make_hide_spots(cells)
	_start_guest(cells)
	# environmental storytelling: old dried blood on the walls of the rooms (found by raycast, so it always sits on a real wall)
	var none2: Array[Vector3] = []
	var dress_cells: Array[Vector3] = house.pick_spread(interior if interior.size() > 60 else cells, 16, 4.5, none2)
	var dress_centers: Array = []
	for c in dress_cells:
		dress_centers.append(c)
	if not dress_centers.is_empty():
		GoreFX.dress_walls(sqd.get_parent(), dress_centers, 34, 77, 3.4)
	for l in house.lamps:   # dim steady lamps so the rooms are not pitch black; every third one flickers
		l.light_energy = 0.4
	for i in range(0, house.lamps.size(), 3):
		_flicker(house.lamps[i])
	sqd.current_stage = sqd.StoryStage.CAPTIVE_ESCAPE
	if not _restore_data.is_empty():
		_apply_restored_layout()
		set_process(true)
		return
	var fade: ColorRect = sqd.get("_fade_rect")
	player.call("set_seated", true, 0.4)   # waking on the floor
	if fade != null:
		create_tween().tween_property(fade, "color:a", 0.0, 2.5)
	sqd._play_voice_line("res://assets/audio/voice/aarav_wake_captive_v3.wav", "Arham", "My head... This isn't Chacha's house. Boarded windows. Dust. He brought me somewhere else.", 5.5)
	await get_tree().create_timer(5.0).timeout
	if is_instance_valid(player):
		player.call("set_seated", false)
	sqd.set_objective("Get out. The gate is out on the patio. It needs bolt cutters, a padlock key and a winch lever. Stay quiet.")
	set_process(true)

func capture_state() -> Dictionary:
	var state := {"spawn": _v(spawn_pos), "guest_start": _v(guest_start), "gate_pos": _v(gate_pos), "gate_outward": _v(gate_outward), "gate_open": gate_open, "used": used.duplicate(), "items": {}}
	for id: String in items:
		state.items[id] = {"have": bool(items[id].have), "position": _v((items[id].mesh as Node3D).global_position)}
	var guest := sqd.get("guest_stalker") as Node3D
	if is_instance_valid(guest):
		state["guest_position"] = _v(guest.global_position)
	return state

func restore_state(state: Dictionary) -> void:
	_restore_data = state
	active = true
	_build_house()
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _start_captive()

func _v(p: Vector3) -> Array:
	return [p.x, p.y, p.z]

func _vec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

func _apply_restored_layout() -> void:
	spawn_pos = _vec(_restore_data.spawn)
	guest_start = _vec(_restore_data.guest_start)
	sqd.respawn_point = spawn_pos + Vector3(0, 0.05, 0)
	sqd.respawn_guest_point = guest_start + Vector3(0, 0.05, 0)
	used = (_restore_data.get("used", {}) as Dictionary).duplicate()
	for id: String in _restore_data.get("items", {}):
		if not items.has(id):
			continue
		var saved: Dictionary = _restore_data.items[id]
		items[id].have = bool(saved.have)
		(items[id].mesh as Node3D).global_position = _vec(saved.position)
		(items[id].mesh as Node3D).visible = not bool(saved.have)
		(items[id].ia as Node3D).global_position = _vec(saved.position) + Vector3(0, 0.26, 0)
		(items[id].ia as Node).call("set_enabled", not bool(saved.have))
	gate_pos = _vec(_restore_data.gate_pos)
	gate_outward = _vec(_restore_data.gate_outward)
	gate_exit_point = gate_pos + gate_outward * 2.2
	gate_prop.global_position = gate_pos + gate_outward * 0.9
	gate_prop.rotation.y = atan2(gate_outward.x, gate_outward.z)
	gate_ia.global_position = gate_pos + gate_outward * 0.7 + Vector3(0, 1, 0)
	gate_open = bool(_restore_data.get("gate_open", false))
	_gate_ready = gate_open
	_gate_entered_from_inside = false
	if gate_open:
		(gate_prop.get_node("GateLeaf") as Node3D).rotation_degrees.y = 100.0
		gate_ia.call("set_enabled", false)
	var guest := sqd.get("guest_stalker") as Node3D
	if guest != null:
		guest.global_position = _vec(_restore_data.get("guest_position", _restore_data.guest_start))
		guest.set("state", 0)
		guest.set("_state_timer", 3.0)
	sqd.player.call("set_seated", false)


func _fallback_to_gate() -> void:
	# should never happen; keeps the game finishable: the old colony-gate route
	var player: CharacterBody3D = sqd.player
	active = false
	player.call("set_seated", false)
	player.global_position = Vector3(5.0, 0.4, -18.0)
	var fade: ColorRect = sqd.get("_fade_rect")
	if fade != null:
		create_tween().tween_property(fade, "color:a", 0.0, 1.5)
	sqd.has_bolt_cutters = true
	sqd.set_objective("The colony gate is chained. Run to it and cut the chain.")
	if sqd.gate_escape_interactable:
		sqd.gate_escape_interactable.call("set_enabled", true)


func _make_items(cells: Array[Vector3]) -> void:
	var ids := ["cutters", "key", "lever"]
	for i in mini(cells.size(), 3):
		var id: String = ids[i]
		var mesh: Node3D
		if id == "cutters":
			mesh = sqd._create_bolt_cutters_mesh()
		elif id == "key":
			mesh = sqd._create_key_mesh()
		else:
			mesh = Node3D.new()
			sqd._prop_box(mesh, Vector3(0.5, 0.06, 0.06), Vector3(0, 0, 0), Color(0.25, 0.25, 0.27), 0.7)
			sqd._prop_box(mesh, Vector3(0.06, 0.18, 0.06), Vector3(0.22, 0.1, 0), Color(0.6, 0.1, 0.08))
		sqd.get_parent().add_child(mesh)
		mesh.global_position = cells[i] + Vector3(0, 0.04, 0)
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.25, 0.15)
		glow.light_energy = 0.55
		glow.omni_range = 2.6
		mesh.add_child(glow)
		var ia: StaticBody3D = sqd._create_interactable("CaptiveItem_" + id, cells[i] + Vector3(0, 0.3, 0), Vector3(0.7, 0.5, 0.7), "Take the " + ITEM_NAMES[id].to_lower(), func() -> void: _pickup(id))
		items[id] = {"ia": ia, "mesh": mesh, "have": false}
		used[id] = false


func _pickup(id: String) -> void:
	var it: Dictionary = items[id]
	if it["have"]:
		return
	it["have"] = true
	it["mesh"].visible = false
	it["ia"].call("set_enabled", false)
	sqd._play_latch_click_sfx()
	var n := 0
	for k in items:
		if items[k]["have"]:
			n += 1
	if I18N.sub_lang() != "off":
		sqd._show_subtitle_raw(I18N.speaker("Arham"), I18N.sub_str("%s.") % [I18N.sub_str(ITEM_NAMES[id])], 2.5)
	# The latch and emitted physical noise carry the pickup; reserve the
	# full horror sting for authored encounters rather than every item.
	sqd.set_objective(I18N.t("Bring them to the gate on the patio."))
	var g := get_node_or_null("/root/Game")
	if g != null and g.has_method("emit_noise"):
		if is_instance_valid(sqd) and is_instance_valid(sqd.player):
			g.call("emit_noise", sqd.player.global_position, 0.55)


func _make_gate() -> void:
	var root: Node = sqd.get_parent()
	gate_prop = sqd._create_gate_mesh()
	gate_prop.name = "CaptiveGate"
	root.add_child(gate_prop)
	# face the nearest patio edge: the gate stands 0.9 m outward of the cell
	var pc: Vector3 = house.to_world(house.patio_aabb.get_center())
	var dir := Vector3(gate_pos.x - pc.x, 0, gate_pos.z - pc.z)
	var yaw := 0.0
	var outward := Vector3(0, 0, 1)
	if absf(dir.x) > absf(dir.z):
		yaw = deg_to_rad(90.0)
		outward = Vector3(signf(dir.x), 0, 0)
	else:
		outward = Vector3(0, 0, signf(dir.z) if dir.z != 0.0 else 1.0)
	# Leave real floor behind the gate: the old farthest-cell placement put it
	# against an invisible perimeter wall and ended the game on approach.
	var inside_hint := gate_pos - outward * 3.6
	var best := gate_pos
	var best_distance := INF
	for cell in house.roomy(house.reachable):
		if absf(cell.y - gate_pos.y) > 0.35:
			continue
		var distance: float = cell.distance_to(inside_hint)
		if distance < best_distance:
			best_distance = distance
			best = cell
	gate_pos = best
	gate_outward = outward
	gate_exit_point = gate_pos + outward * 2.2
	gate_prop.global_position = gate_pos + outward * 0.9
	gate_prop.rotation.y = yaw
	var leaf := gate_prop.get_node_or_null("GateLeaf") as Node3D
	if leaf != null:
		sqd._static_box(leaf, Vector3(2.9, 2.2, 0.12), Vector3(1.45, 1.1, 0), "GateSolid")
	gate_ia = sqd._create_interactable("CaptiveGateInteractable", gate_pos + outward * 0.7 + Vector3(0, 1.0, 0), Vector3(3.0, 2.0, 0.5) if yaw == 0.0 else Vector3(0.5, 2.0, 3.0), "Use the gate", func() -> void: _use_gate())
	gate_ia.set_meta("prompt", "The gate is chained. It needs three things.")


func _use_gate() -> void:
	if gate_open:
		return
	# apply the first carried item that has not been used yet
	for id in ["cutters", "key", "lever"]:
		if items.has(id) and items[id]["have"] and not used[id]:
			used[id] = true
			sqd._play_deadbolt_lock_sfx()
			if id == "cutters" and sqd.gate_chain_mesh:
				sqd.gate_chain_mesh.visible = false
			var left := 0
			for k in used:
				if not used[k]:
					left += 1
			if left == 0:
				_open_gate()
			else:
				if I18N.sub_lang() != "off":
					sqd._show_subtitle_raw(I18N.speaker("Arham"), I18N.sub_str("%s done. %d more.") % [I18N.sub_str(ITEM_NAMES[id]), left], 3.0)
				gate_ia.set_meta("prompt", I18N.tf("Use the gate (%d more needed)", [left]))
			return
	sqd._play_deadbolt_lock_sfx()
	sqd.show_subtitle("Arham", "The gate is chained, padlocked and its winch is missing a lever. I need all three.", 3.5)


func _open_gate() -> void:
	gate_open = true
	gate_ia.call("set_enabled", false)
	var leaf := gate_prop.get_node_or_null("GateLeaf") as Node3D
	if leaf:
		var tween := create_tween()
		tween.tween_property(leaf, "rotation_degrees:y", 100.0, 1.6)
		tween.tween_callback(func() -> void: _gate_ready = true)
	else:
		_gate_ready = true
	sqd._play_firm_knock_sfx()
	sqd._play_voice_line("res://assets/audio/voice/aarav_escape_success.wav", "Arham", "It's open. Run. Don't look back. Just run.", 3.0)
	sqd.set_objective("Run.")
	JumpScareFX.sting(sqd, 0.6)
	# the Uncle roars awake: force a chase
	var g = sqd.guest_stalker
	if g != null and is_instance_valid(g):
		g.set("state", 2)


func _make_hide_spots(cells: Array[Vector3]) -> void:
	var count := 0
	for node in house.find_children("Closet*", "MeshInstance3D", true, false):
		if count >= 3:
			break
		var wp: Vector3 = (node as Node3D).global_position
		# nearest reachable cell is where the Guest stands to open it; the player hides in place beside it
		var best: Vector3 = cells[0]
		var bd := 1e9
		for c in cells:
			var d := Vector2(c.x - wp.x, c.z - wp.z).length()
			if d < bd:
				bd = d
				best = c
		if bd > 4.0:
			continue
		var spot: Node3D = (load("res://scripts/systems/story_hide_spot.gd") as GDScript).new() as Node3D
		spot.name = "CaptiveHide%d" % count
		sqd.get_parent().add_child(spot)
		spot.global_position = Vector3(wp.x, best.y, wp.z)
		spot.set("search_point", best)
		var ia: StaticBody3D = sqd._create_interactable("CaptiveHideIA%d" % count, Vector3(wp.x, best.y + 1.0, wp.z), Vector3(1.4, 2.0, 1.4), "Hide in the closet", func() -> void: sqd.toggle_hide_spot(spot, null))
		spot.connect("hidden_changed", func(h: bool) -> void:
			sqd.is_hiding = h
			if ia:
				ia.set_meta("prompt", "Leave the closet" if h else "Hide in the closet"))
		hide_spots.append(spot)
		count += 1


func _start_guest(cells: Array[Vector3]) -> void:
	var g = sqd.guest_stalker
	if g == null or not is_instance_valid(g):
		var scene: PackedScene = load("res://scenes/enemy/Guest.tscn")
		g = scene.instantiate()
		g.add_child((load("res://scripts/audio/actor_footsteps.gd") as GDScript).new())
		g.name = "GuestStalker"
		sqd.add_child(g)
		sqd.guest_stalker = g
	g.global_position = guest_start + Vector3(0, 0.05, 0)
	g.set_meta("story_cinematic_lock", false)
	g.set_physics_process(true)
	g.set("state", 0)
	g.set("_state_timer", 8.0)   # eight seconds of grace after the wake-up
	var none: Array[Vector3] = []
	var wps: Array[Vector3] = house.pick_spread(cells, 9, 7.0, none)
	g.set("patrol_override", wps)
	sqd.respawn_guest_point = guest_start + Vector3(0, 0.05, 0)


func _flicker(l: OmniLight3D) -> void:
	if bool(A11y.get("reduce_flashing")):
		l.light_energy = 0.35
		return
	var tw := l.create_tween().set_loops()
	tw.tween_property(l, "light_energy", 0.0, 0.05).set_delay(randf_range(0.6, 3.5))
	tw.tween_property(l, "light_energy", 0.5, 0.04)
	tw.tween_property(l, "light_energy", 0.1, 0.06)
	tw.tween_property(l, "light_energy", 0.7, 0.2)


func _process(delta: float) -> void:
	if not active or sqd == null:
		return
	var player: Node3D = sqd.player
	if player == null:
		return
	# gate exit
	var to_gate := player.global_position - (gate_pos + gate_outward * 0.9)
	var along := to_gate.dot(gate_outward)
	var across := absf(to_gate.dot(Vector3(-gate_outward.z, 0, gate_outward.x)))
	if gate_open and along < -0.15:
		_gate_entered_from_inside = true
	if gate_open and _gate_ready and _gate_entered_from_inside and not _ending_done and along > 0.65 and across < 1.5 and absf(to_gate.y) < 1.5:
		_ending_done = true
		sqd._trigger_game_completion_ending()
		return
	# Anticipation cue from the real predator, without a teleport or a free
	# player-position reveal. The enemy still has to see/hear the player.
	_scare_t -= delta
	if _scare_t <= 0.0 and not sqd.is_hiding and sqd.current_stage == sqd.StoryStage.CAPTIVE_ESCAPE and not sqd._catch_active:
		var g = sqd.guest_stalker
		var chasing: bool = g != null and is_instance_valid(g) and int(g.get("state")) == 2
		if not chasing and is_instance_valid(g) and g.global_position.distance_to(player.global_position) < 18.0:
			Audio.play_creak(g.global_position, randf_range(0.9, 1.05))
		_scare_t = randf_range(65.0, 110.0)
