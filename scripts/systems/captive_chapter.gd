extends Node
## CaptiveChapter (Granny-style): after the cellar a new door appears in the wall; behind it the Uncle grabs the player from
## behind and hits them with a crowbar. The player wakes up locked in the abandoned house (a different plot, far away) with the
## Uncle patrolling. Escape: scripts/systems/escape_house.gd (random hiding places, containers, gate + side door, weapon chest).
## Items, gate, Guest start and hiding spots are placed on cells that a flood-fill proved reachable (no softlocks by layout).

const AbandonedHouse := preload("res://scripts/systems/abandoned_house.gd")
const ShaderWarmupScript := preload("res://scripts/fx/shader_warmup.gd")
const JumpScareFX := preload("res://scripts/fx/jumpscare_fx.gd")
const GoreFX := preload("res://scripts/fx/gore_fx.gd")
const RecordedSFX := preload("res://scripts/audio/recorded_sfx.gd")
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
var escape: Node = null           # EscapeHouse: random item hiding, searchable containers, side door, weapon chest, inventory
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
	# "Uncle is on the bottom step": he has come down the stairs and stands in the cellar doorway (never spawned into the
	# shelves behind the player), already close - between Noor and the only way out
	if uncle != null:
		var door := Vector3(5.0, player.global_position.y, -23.35)
		var to_p := Vector3(player.global_position.x - door.x, 0, player.global_position.z - door.z)
		var spot := door + to_p.normalized() * maxf(to_p.length() - 1.05, 0.0) * 0.6
		preload("res://scripts/characters/character_appearance.gd").apply(uncle, "res://assets/characters/Uncle_Nadeem_monster_baked.png")
		uncle.global_position = spot
		var face := player.global_position - spot
		uncle.rotation.y = atan2(-face.z, face.x)   # the rig faces +X at yaw 0
		uncle.visible = true
		JumpScareFX.sting(sqd, 1.0)
		JumpScareFX.flash(sqd, Color(0.9, 0.9, 0.95))
		JumpScareFX.shake(player, 0.06, 0.5)
		get_tree().create_timer(4.0).timeout.connect(func() -> void:
			if is_instance_valid(uncle):
				preload("res://scripts/characters/character_appearance.gd").apply(uncle, "res://assets/characters/Uncle_Nadeem_baked.png"))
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
		# [20 Nov] held in a fist: through the curled fingers (the hand bone's +Y runs along them), along the thumb axis,
		# a hand's width poking out the far side - it stuck straight out of the palm before, like part of the arm
		stick.position = Vector3(-0.12, 0.045, 0.035)
		stick.rotation_degrees = Vector3(0.0, 0.0, -90.0)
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
	# [21 Nov] once per run: the cellar blow and the cutters-door route both said it (the tester heard it twice)
	if not bool(sqd.get_meta("abduct_line_said", false)):
		sqd.set_meta("abduct_line_said", true)
		await sqd._say("res://assets/audio/voice/uncle_abduct.wav", "Uncle Nadeem", "Shh... sleep now, beta. Family stays.", 3.5)
	else:
		await get_tree().create_timer(1.2).timeout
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
	var t0 := Time.get_ticks_msec()
	_build_house_inner()
	print("[Timing] captive house build %d ms" % (Time.get_ticks_msec() - t0))


func _build_house_inner() -> void:
	if house != null:
		return
	# build the plot now (a one-off hitch while the player reads the cutters line); collision is ready long before the grab
	house = AbandonedHouse.new()
	house.name = "AbandonedHouse"
	sqd.get_parent().add_child(house)
	house.position = HOUSE_OFFSET
	house.build()
	(load("res://scripts/systems/perf_tuner.gd") as GDScript).call("apply", house)
	get_tree().create_timer(1.0).timeout.connect(house.fill_pool_with_rain)   # after the physics space has the plot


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
	sqd.show_subtitle("Noor", "That door... was not there before.", 4.0)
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
	if Audio != null and Audio.has_method("play_sfx"):
		Audio.play_sfx(RecordedSFX.stream("gore_flesh_gush"), -4.0)
		Audio.play_sfx(RecordedSFX.stream("gore_bone_rip"), -6.0)
	sqd._play_audio_tone(55.0, 0.7, 1.0)
	await get_tree().create_timer(0.25).timeout
	var fade: ColorRect = sqd.get("_fade_rect")
	if fade != null:
		fade.color = Color(0, 0, 0, 0.0)
		create_tween().tween_property(fade, "color:a", 1.0, 0.18)
	await get_tree().create_timer(0.4).timeout
	# [21 Nov] once per run: the cellar blow and the cutters-door route both said it (the tester heard it twice)
	if not bool(sqd.get_meta("abduct_line_said", false)):
		sqd.set_meta("abduct_line_said", true)
		await sqd._say("res://assets/audio/voice/uncle_abduct.wav", "Uncle Nadeem", "Shh... sleep now, beta. Family stays.", 3.5)
	else:
		await get_tree().create_timer(1.2).timeout
	sqd.has_bolt_cutters = false
	sqd.set("has_shotgun", false)
	var gs: Node = sqd.get("gun_system")
	if gs != null and is_instance_valid(gs):
		gs.queue_free()
		sqd.set("gun_system", null)
	_start_captive()


## Box reflections for the rooms (High / Ultra only, see reflection_probes.gd): only cells under the house roof.
func _place_probes(all_cells: Array[Vector3]) -> void:
	var hb: AABB = house.house_aabb
	var lo: Vector3 = house.to_world(hb.position)
	var inside := Rect2(lo.x, lo.z, hb.size.x, hb.size.z)
	var pts: Array[Vector3] = []
	for c in all_cells:
		if inside.has_point(Vector2(c.x, c.z)):
			pts.append(c)
	var n: int = (load("res://scripts/systems/reflection_probes.gd") as GDScript).call("place", house, pts)
	if n > 0:
		print("[Captive] reflection probes: %d" % n)


# ---- 3. the other house --------------------------------------------------------------------------------------------------
## Developer, 16 Nov: in the other house it does not rain - a dry thunderstorm: clouds, lightning and thunder,
## no rain and no rain sound (the ground stays damp).
func _end_the_rain() -> void:
	for n in get_tree().root.find_children("Storm", "Node3D", true, false):
		if n.has_method("set_raining"):
			n.call("set_raining", false)


var _building := false   # the house is being built across frames: nothing reacts to it yet

func _start_captive() -> void:
	_building = true
	_end_the_rain()
	var player: CharacterBody3D = sqd.player
	var spawn_hint: Vector3 = house.spawn_point_world()
	var all_cells: Array[Vector3] = house.flood(spawn_hint)   # all four levels: the stair ramps join them
	var cells: Array[Vector3] = house.roomy(all_cells)
	await get_tree().process_frame   # [20 Nov] the build is spread over frames (one long freeze on phones)
	if cells.size() < 150:
		cells = all_cells
	if cells.size() < 150:
		push_warning("[Captive] flood-fill found only %d cells; falling back to the colony gate ending" % cells.size())
		_fallback_to_gate()
		return
	spawn_pos = cells[0]
	_place_probes(all_cells)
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
	# he starts on your floor: never behind a barrier you have not opened (he could not get out)
	var same_floor: Array[Vector3] = []
	for c in cells:
		if absf(c.y - spawn_pos.y) < 1.2:
			same_floor.append(c)
	if same_floor.size() < 20:
		same_floor = cells
	var gcell: Array[Vector3] = house.pick_spread(same_floor, 1, 14.0, avoid)
	guest_start = gcell[0] if not gcell.is_empty() else same_floor[same_floor.size() / 2]
	_make_gate()
	_make_hide_spots(cells)
	await get_tree().process_frame   # [20 Nov] the build is spread over frames (one long freeze on phones)
	# real hinged doors in the doorways (scripts/systems/captive_doors.gd): some start closed, he opens them, you hear it
	if doors == null:
		doors = (load("res://scripts/systems/captive_doors.gd") as GDScript).new()
		add_child(doors)
		var em: Dictionary = (load("res://scripts/systems/escape_house.gd") as GDScript).get_script_constant_map()
		var keep_d: Array = [spawn_pos, gate_pos, house.to_world(em["GRILLE_AT"]), house.to_world(em["PLANKS_AT"])]
		var drng := RandomNumberGenerator.new()
		drng.randomize()
		var hbw := AABB(house.to_world(hb.position), hb.size)
		doors.call("build", house, all_cells, {}, keep_d, drng, hbw)   # every cell: a wide doorway's cells count as roomy
		doors.call("restore", _restore_data.get("doors", []))
	await get_tree().process_frame   # [20 Nov] the build is spread over frames (one long freeze on phones)
	# the Granny-style escape: items hidden somewhere new every game, containers to search, two exits, the weapon chest
	escape = (load("res://scripts/systems/escape_house.gd") as GDScript).new()
	escape.name = "EscapeHouse"
	add_child(escape)
	var saved_escape: Dictionary = _restore_data.get("escape", {})
	escape.call("setup", self, cells, int(saved_escape.get("seed", 0)))
	await get_tree().process_frame   # [20 Nov] the build is spread over frames (one long freeze on phones)
	# never start him inside Dadi's room (the safe room behind the bookcase): he would be shut in
	var sr = escape.get("secret")
	# ...nor anywhere near the real Chachu's locked room (nadeem_room.gd): his walks and your hiding never reach inside
	var nr = escape.get("nadeem")
	if nr != null:
		var open_cells: Array[Vector3] = []
		for c in cells:
			if not bool(nr.call("contains", c)):
				open_cells.append(c)
		cells = open_cells
	if (sr != null and bool(sr.call("contains", guest_start))) or (nr != null and bool(nr.call("contains", guest_start))):
		var far_d := -1.0
		for c in cells:
			if absf(c.y - spawn_pos.y) < 1.2 and (sr == null or not bool(sr.call("contains", c))):
				var dd := c.distance_to(spawn_pos)
				if dd > far_d and dd < 30.0:
					far_d = dd
					guest_start = c
	# the family room upstairs and the basement workshop (scripts/systems/captive_story_rooms.gd)
	if get_node_or_null("CaptiveStoryRooms") == null:
		var rooms: Node = (load("res://scripts/systems/captive_story_rooms.gd") as GDScript).new()
		add_child(rooms)
		var walk: Array[Vector3] = []
		walk.assign(house.get("reachable"))   # every walkable cell: the "roomy" ones keep away from walls
		if nr != null:
			walk.assign(walk.filter(func(c: Vector3) -> bool: return not bool(nr.call("contains", c))))
		rooms.call("setup", self, walk, int(escape.get("seed_value")))
	await get_tree().process_frame   # [20 Nov] the build is spread over frames (one long freeze on phones)
	# he learns: which way out you keep trying, where you like to hide (scripts/ai/hunter_memory.gd)
	if memory == null:
		memory = (load("res://scripts/ai/hunter_memory.gd") as GDScript).new()
		add_child(memory)
		var exits := {"gate": gate_pos}
		var dp: Vector3 = escape.get("_door_pos")
		if dp != Vector3.ZERO:
			exits["door"] = dp
		var cp: Vector3 = escape.get("_car_spot")
		if cp != Vector3.INF:
			exits["car"] = cp
		memory.call("setup", self, sqd, cells, exits)
		memory.call("restore", _restore_data.get("memory", {}))
	# the second brain: always knows roughly where you are, only ever chooses where he wanders (hunter_director.gd)
	if hunter_director == null:
		hunter_director = (load("res://scripts/ai/hunter_director.gd") as GDScript).new()
		add_child(hunter_director)
		hunter_director.call("setup", self, sqd, cells)
		hunter_director.call("restore", _restore_data.get("director", {}))
	# the place sounds alive: crickets in the forest, wind (full outside, low indoors), a clock, a drip in the basement
	if sqd.get_parent().get_node_or_null("CaptiveAmbience") == null:
		var amb: Node3D = (load("res://scripts/ambient/captive_ambience.gd") as GDScript).new()
		sqd.get_parent().add_child(amb)
		var hbw := AABB(house.to_world(house.house_aabb.position), house.house_aabb.size)
		var pbw := AABB(house.to_world(house.patio_aabb.position), house.patio_aabb.size)
		amb.call("setup", sqd.player, hbw, pbw, cells)
	if house != null and is_instance_valid(house) and not house.has_node("StaticBatches"):
		const CAPTIVE_EXCLUDES := ["cofre", "caja", "closet", "refrigerador", "lavadora", "secadora", "cesta", "estufa", "mesa", "mesa_trabajo", "estanteria", "librero", "anaquel", "estante", "cama", "puerta", "reja", "grille", "plank", "gate", "pasto", "grass", "planta", "flor", "arbol", "basura", "papel"]
		(load("res://scripts/systems/static_geometry_batcher.gd") as GDScript).call("build_sync", house, 20.0, CAPTIVE_EXCLUDES)
	_building = false
	# compile the new props' / items' shaders off-screen now, not the first time the torch lands on them
	get_tree().create_timer(0.4).timeout.connect(func() -> void: ShaderWarmupScript.run(sqd.get_parent()))
	if not saved_escape.is_empty():
		escape.call("restore", saved_escape)
	gate_ia.remove_meta("enabled_at")   # no objective marker in here: the exits are found by looking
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
	_start_meal_consequence()
	if not _restore_data.is_empty():
		_apply_restored_layout()
		set_process(true)
		return
	var fade: ColorRect = sqd.get("_fade_rect")
	player.call("set_seated", true, 0.4)   # waking on the floor
	if fade != null:
		create_tween().tween_property(fade, "color:a", 0.0, 2.5)
	var wake := "res://assets/audio/voice/aarav_wake_captive_v4.wav"
	if not ResourceLoader.exists(I18N.voice_path(wake)) or not I18N.voice_path(wake).contains("_v4"):
		wake = "res://assets/audio/voice/aarav_wake_captive_v3.wav"
	sqd._play_voice_line(wake, "Noor", "My head. Not Chachu's house. Boarded windows, dust everywhere. He took me somewhere else.", 5.5)
	get_tree().create_timer(6.4).timeout.connect(func() -> void:
		if is_instance_valid(sqd):
			sqd._play_voice_line("res://assets/audio/voice/aarav_captive_arrive.wav", "Noor", "Keep quiet. He could be right outside... find a way out.", 3.0))
	await get_tree().create_timer(5.0).timeout
	if is_instance_valid(player):
		player.call("set_seated", false)
	escape.call("refresh_guidance")
	set_process(true)

func capture_state() -> Dictionary:
	var state := {"spawn": _v(spawn_pos), "guest_start": _v(guest_start), "gate_pos": _v(gate_pos), "gate_outward": _v(gate_outward), "gate_open": gate_open, "used": used.duplicate(), "items": {}, "meal_seconds": _meal_seconds}
	if escape != null and is_instance_valid(escape):
		state["escape"] = escape.call("capture")
	if memory != null and is_instance_valid(memory):
		state["memory"] = memory.call("capture")
	if hunter_director != null and is_instance_valid(hunter_director):
		state["director"] = hunter_director.call("capture")
	if doors != null and is_instance_valid(doors):
		state["doors"] = doors.call("capture")
	for id: String in items:
		state.items[id] = {"have": bool(items[id].have), "position": _v((items[id].mesh as Node3D).global_position)}
	var guest := sqd.get("guest_stalker") as Node3D
	if is_instance_valid(guest):
		state["guest_position"] = _v(guest.global_position)
	return state

func restore_state(state: Dictionary) -> void:
	_end_the_rain()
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
	# The rebuilt guest and saved gate must be in place before re-arming an outside run.
	if is_instance_valid(escape):
		var saved_escape: Dictionary = _restore_data.get("escape", {})
		escape.call("restore_outside_run", saved_escape.get("outside_run", {}))
	sqd.player.call("set_seated", false)


func _fallback_to_gate() -> void:
	# should never happen; keeps the game finishable: the old colony-gate route
	var player: CharacterBody3D = sqd.player
	active = false
	_building = false
	player.call("set_seated", false)
	player.global_position = Vector3(5.0, 0.4, -18.0)
	var fade: ColorRect = sqd.get("_fade_rect")
	if fade != null:
		create_tween().tween_property(fade, "color:a", 0.0, 1.5)
	sqd.has_bolt_cutters = true
	# [20 Nov audit] the cellar-door path froze him for its cinematic; only _start_guest released him, and this fallback
	# returns before it - he stood frozen for the whole colony-gate ending
	var g = sqd.guest_stalker
	if g != null and is_instance_valid(g):
		g.set_meta("story_cinematic_lock", false)
		g.set_physics_process(true)
	sqd.set_objective("The colony gate is chained. Run to it and cut the chain.")
	if sqd.gate_escape_interactable:
		sqd.gate_escape_interactable.call("set_enabled", true)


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
	gate_ia.set_meta("prompt", "The gate is chained and padlocked")


func _use_gate() -> void:
	if gate_open:
		return
	if escape != null and bool(escape.call("try_gate")):
		_open_gate()


## Caught by him: the escape takes back the last thing found, and he gets worse every night (Granny-style escalation):
## faster on patrol and in the chase, sharper hearing; on the last night he is relentless.
const ESCALATE := {"patrol": 0.12, "chase": 0.06, "hearing": 0.15}
var _base_ai := {}
var doors: Node = null   # CaptiveDoors: hinged doors in the doorways
var hunter_director: Node = null   # HunterDirector: menace-driven press / retreat of his wandering
var memory: Node = null   # HunterMemory: he learns your exits and hiding places between nights

func on_caught() -> void:
	var rooms: Node = get_node_or_null("CaptiveStoryRooms")
	if is_instance_valid(rooms):
		rooms.call("on_caught")
	if escape != null and is_instance_valid(escape):
		escape.call("on_caught")
	_ending_done = false   # he dragged you back in: the gate counts again next time
	if hunter_director != null and is_instance_valid(hunter_director):
		hunter_director.call("reset_after_catch")   # the wake-up head start stays a head start
	_escalate()
	_refresh_nights_label()
	if memory != null and is_instance_valid(memory):
		memory.call("on_night", int(sqd.get("_captive_catches")))


## What he noticed, for the night card (HunterMemory).
func night_hint() -> String:
	return String(memory.get("last_hint")) if memory != null and is_instance_valid(memory) else ""


func _escalate() -> void:
	var g = sqd.guest_stalker
	if g == null or not is_instance_valid(g):
		return
	if _base_ai.is_empty():
		_base_ai = {"patrol": float(g.get("patrol_speed")), "chase": float(g.get("chase_speed")), "hearing": float(g.get("hearing_radius"))}
	var n := int(sqd.get("_captive_catches"))
	var last := n >= int(sqd.call("captive_nights")) - 1
	var k := float(n) + (1.5 if last else 0.0)
	g.set("patrol_speed", _base_ai.patrol * (1.0 + ESCALATE.patrol * k))
	g.set("chase_speed", minf(_base_ai.chase * (1.0 + ESCALATE.chase * k), 4.6))   # just under a sprinting player (4.76 m/s): outrun him, barely
	g.set("hearing_radius", _base_ai.hearing * (1.0 + ESCALATE.hearing * k))
	print("[Captive] night %d: patrol %.2f chase %.2f hearing %.1f" % [n + 1, float(g.get("patrol_speed")), float(g.get("chase_speed")), float(g.get("hearing_radius"))])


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
	sqd._play_voice_line("res://assets/audio/voice/aarav_escape_success.wav", "Noor", "Gate's open. Run—don't look back!", 3.0)
	sqd.set_objective("Run.")
	JumpScareFX.sting(sqd, 0.6)
	# the Uncle roars awake: force a chase
	var g = sqd.guest_stalker
	if g != null and is_instance_valid(g):
		g.set("state", 2)


## A drop of more than 1.5 m within 1.2 m of the box (a stairwell or a balcony edge beside it).
func _beside_drop(box: AABB) -> bool:
	var space := (sqd.player as Node3D).get_world_3d().direct_space_state
	var c := box.get_center()
	var half := maxf(box.size.x, box.size.z) * 0.5 + 0.6
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var p: Vector3 = Vector3(c.x, box.position.y + 0.3, c.z) + (d as Vector3) * half
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 6.0, 0), 1))
		if not h.is_empty() and (box.position.y - (h.position as Vector3).y) > 1.5:
			return true
	return false


func _make_hide_spots(cells: Array[Vector3]) -> void:
	var count := 0
	for node in house.find_children("Closet*", "MeshInstance3D", true, false):
		if count >= 3:
			break
		var cmi := node as MeshInstance3D
		if cmi.mesh == null:
			continue
		# the closet's real centre: the pack's mesh pivots are not on the mesh (one "closet" ended up in the middle of the
		# house, another under a table - playtest 16 Nov)
		var cbox: AABB = cmi.global_transform * cmi.mesh.get_aabb()
		if cbox.size.y < 1.4 or maxf(cbox.size.x, cbox.size.z) < 0.6:
			continue   # a shelf or a small cabinet: nobody fits in it
		if _beside_drop(cbox):
			continue   # beside the open stairwell: its prompt reached from the landing, you stepped "in" over the void (Argon 020319)
		var wp: Vector3 = cbox.get_center()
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
		spot.set("move_inside", true)
		var ia: StaticBody3D = sqd._create_interactable("CaptiveHideIA%d" % count, Vector3(wp.x, best.y + 1.0, wp.z), Vector3(1.4, 2.0, 1.4), "Hide in the closet", func() -> void: sqd.toggle_hide_spot(spot, null))
		spot.connect("hidden_changed", func(h: bool) -> void:
			sqd.is_hiding = h
			if ia:
				ia.set_meta("prompt", "Leave the closet" if h else "Hide in the closet"))
		hide_spots.append(spot)
		count += 1
	_make_bed_hides(cells)


## Under the beds (Granny-style), where there is room under the frame: the player slides under on his back and looks out
## at the floor of the room. Checked with real collision (a ray up from the floor finds the underside > 0.3 m up).
func _make_bed_hides(cells: Array[Vector3]) -> void:
	var space := (sqd.player as Node3D).get_world_3d().direct_space_state
	var made := 0
	for node in house.find_children("Cama*", "MeshInstance3D", true, false):
		if made >= 2:
			break
		var bmi := node as MeshInstance3D
		if bmi.mesh == null:
			continue
		var box: AABB = bmi.global_transform * bmi.mesh.get_aabb()
		if box.size.y < 0.35 or minf(box.size.x, box.size.z) < 0.8 or maxf(box.size.x, box.size.z) > 2.6:
			continue
		var c := box.get_center()
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(c.x, box.position.y + 0.6, c.z), Vector3(c.x, box.position.y - 0.6, c.z), 1))
		var floor_y := box.position.y
		if not floor_hit.is_empty():
			floor_y = minf(floor_y, (floor_hit.position as Vector3).y)
		var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(c.x, floor_y + 0.04, c.z), Vector3(c.x, floor_y + 1.2, c.z), 1))
		var gap := ((up.position as Vector3).y - floor_y) if not up.is_empty() else 0.0
		if gap < 0.3:
			continue   # a solid bed base: nobody fits under it
		var best: Vector3 = cells[0]
		var bd := 1e9
		for cell in cells:
			var d := Vector2(cell.x - c.x, cell.z - c.z).length()
			if d < bd:
				bd = d
				best = cell
		if bd > 2.5:
			continue
		var spot: Node3D = (load("res://scripts/systems/story_hide_spot.gd") as GDScript).new() as Node3D
		spot.name = "CaptiveBedHide%d" % made
		sqd.get_parent().add_child(spot)
		spot.global_position = Vector3(c.x, best.y, c.z)
		spot.set("search_point", best)
		spot.set("move_inside", true)
		spot.set("eye_height", clampf(gap * 0.6, 0.18, 0.3))
		var ia: StaticBody3D = sqd._create_interactable("CaptiveBedHideIA%d" % made, Vector3(c.x, best.y + 0.4, c.z), Vector3(box.size.x, 0.8, box.size.z), "Hide under the bed", func() -> void: sqd.toggle_hide_spot(spot, null))
		spot.connect("hidden_changed", func(h: bool) -> void:
			sqd.is_hiding = h
			if ia:
				ia.set_meta("prompt", "Come out from under the bed" if h else "Hide under the bed"))
		hide_spots.append(spot)
		made += 1
	print("[Captive] bed hides: %d" % made)


## [P1-10] A visible nights counter for the captive night loop (matches the NIGHT n OF m card). Practice has no nights.
var _nights_label: Label = null

func _refresh_nights_label() -> void:
	var total := int(sqd.call("captive_nights")) if sqd != null and sqd.has_method("captive_nights") else 0
	if total <= 0:
		if _nights_label != null and is_instance_valid(_nights_label):
			_nights_label.visible = false
		return
	if _nights_label == null or not is_instance_valid(_nights_label):
		var layer := CanvasLayer.new()
		layer.layer = 4
		add_child(layer)
		_nights_label = Label.new()
		_nights_label.position = Vector2(16.0, 12.0)
		_nights_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_nights_label.add_theme_font_size_override("font_size", 18)
		_nights_label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.8, 0.85))
		layer.add_child(_nights_label)
	var n := clampi(int(sqd.get("_captive_catches")) + 1, 1, total)
	_nights_label.text = I18N.tf("NIGHT %d OF %d", [n, total])
	_nights_label.visible = true
	if Game != null and Game.has_method("get_tutorial_overlay"):
		var ov: Object = Game.call("get_tutorial_overlay")
		if ov != null and ov.has_method("on_nights_shown"):
			ov.call("on_nights_shown")   # [P1-11] taught once, after the counter first shows


func _start_guest(cells: Array[Vector3]) -> void:
	_refresh_nights_label()
	var g = sqd.guest_stalker
	if g == null or not is_instance_valid(g):
		var scene: PackedScene = load("res://scenes/enemy/Guest.tscn")
		g = scene.instantiate()
		g.add_child((load("res://scripts/audio/actor_footsteps.gd") as GDScript).new())
		g.name = "GuestStalker"
		sqd.add_child(g)
		sqd.guest_stalker = g
	g.global_position = guest_start + Vector3(0, 0.05, 0)
	if String(Game.get("selected_difficulty")) == "practice":
		g.set_meta("story_cinematic_lock", true)
		g.visible = false
		g.set_process(false)
		g.set_physics_process(false)
		return
	g.visible = true
	g.set_meta("story_cinematic_lock", false)
	g.set_physics_process(true)
	g.set("state", 0)
	g.set("_state_timer", 8.0)   # eight seconds of grace after the wake-up
	var none: Array[Vector3] = []
	# his patrol covers every floor (his grid A* climbs the stair ramps); a few more waypoints for the bigger house
	var wps: Array[Vector3] = house.pick_spread(cells, 14, 6.0, none)
	g.set("patrol_override", wps)
	if int(sqd.get("_captive_catches")) > 0:
		_escalate.call_deferred()   # a continued game keeps the nights he has already "earned"
		if memory != null:
			memory.call_deferred("on_night", int(sqd.get("_captive_catches")))
	# his voice while he hunts (taunts, laughs, the moment he sees you)
	if g.get_node_or_null("ChachaVoice") == null:
		var v: Node = (load("res://scripts/ai/chacha_voice.gd") as GDScript).new()
		g.add_child(v)
		v.call("setup", g, sqd)
	# his head is alive: eyes on you in a chase, sweeping while he searches, glances on patrol
	if g.get_node_or_null("HunterHeadLook") == null:
		var hl: Node = (load("res://scripts/ai/hunter_head_look.gd") as GDScript).new()
		g.add_child(hl)
		hl.call("setup", g, sqd)
	# breathing / hunch while he stands, panting after a chase, arms for the grab
	(load("res://scripts/ai/hunter_body.gd") as GDScript).call("ensure", g)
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
	_tick_meal_consequence(delta)
	if not active or sqd == null or _building:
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
		# [20 Nov bug hunt] back in through the gate: the escape's "outside" state (x1.2 speed, the forced chase 9 s
		# later, no flash figure) was only ever reset by a catch
		if along < -1.0 and escape != null and is_instance_valid(escape) and bool(escape.get("outside")) and String(escape.get("_left_via")) == "gate":
			escape.call("reset_outside")
	if gate_open and _gate_ready and _gate_entered_from_inside and not _ending_done and not bool(sqd.get("game_ended")) and not bool(sqd.get("_catch_active")) and along > 0.65 and across < 1.5 and absf(to_gate.y) < 1.5:
		# out through the gate: not the end - the car (and the keys) are. [20 Nov audit] no _ending_done here: it made a
		# second gate exit (after stepping back in) silently do nothing for the rest of the night; walk back in first
		_gate_entered_from_inside = false
		if escape != null and is_instance_valid(escape):
			escape.call("player_left", "gate")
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


const MEAL_SLOWDOWN: float = 0.78
var _meal_seconds: float = 0.0
var _meal_walk_base: float = 0.0
var _meal_blur: CanvasLayer = null

func _start_meal_consequence() -> void:
	if int(sqd.get("micro_state")) == int(sqd.MEAL_EATEN):
		_meal_seconds = clampf(float(_restore_data.get("meal_seconds", 60.0)), 0.0, 60.0)
		if _meal_seconds > 0.0:
			_meal_walk_base = float(sqd.player.get("walk_speed"))
			sqd.player.set("walk_speed", _meal_walk_base * MEAL_SLOWDOWN)
			if not A11y.reduce_motion:
				_meal_blur = preload("res://scripts/fx/sleep_sequence.gd").make_drowsy_overlay(self)
			if _restore_data.is_empty():
				get_tree().create_timer(13.0, false).timeout.connect(func() -> void:
					if _meal_seconds > 0.0 and is_instance_valid(sqd) and not bool(sqd.get("game_ended")) and not bool(sqd.get("_catch_active")):
						sqd._say("res://assets/audio/voice/noor_after_meal_effect.ogg", "Noor", "My legs... That food. I should've listened.", 4.0))
			else:
				sqd._say("res://assets/audio/voice/noor_after_meal_effect.ogg", "Noor", "My legs... That food. I should've listened.", 4.0)
	elif int(sqd.get("micro_state")) == int(sqd.MEAL_REFUSED) and _restore_data.is_empty():
		get_tree().create_timer(13.0, false).timeout.connect(func() -> void:
			if is_instance_valid(sqd) and not bool(sqd.get("game_ended")) and not bool(sqd.get("_catch_active")):
				sqd._say("res://assets/audio/voice/v2_chachu_didnt_eat.ogg", "Chachu Nadeem", "You didn't eat.", 3.0))

func _tick_meal_consequence(delta: float) -> void:
	if _meal_seconds <= 0.0 or get_tree().paused or not active or not is_instance_valid(sqd):
		return
	_meal_seconds = maxf(0.0, _meal_seconds - delta)
	if is_instance_valid(_meal_blur):
		var blur_rect: ColorRect = _meal_blur.get_node("Blur") as ColorRect
		(blur_rect.material as ShaderMaterial).set_shader_parameter("strength", minf(_meal_seconds / 10.0, 1.0))
	if _meal_seconds <= 0.0:
		if is_instance_valid(sqd.player):
			sqd.player.set("walk_speed", _meal_walk_base)
		if is_instance_valid(_meal_blur):
			_meal_blur.queue_free()
		_meal_blur = null
		sqd.request_story_checkpoint()
