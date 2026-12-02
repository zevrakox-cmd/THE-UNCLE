extends RefCounted
## Authoritative story snapshot. Reconstruct presentation from stable story data;
## callbacks stay in their original scripts and are never serialized.
const FLAGS := ["has_flashlight", "has_cellar_key", "has_bolt_cutters", "has_shotgun", "times_spotted", "_captive_catches", "window_looked", "uncle_room_checked", "_door_is_open", "_has_food_container", "_food_heated", "_door_deadbolted", "_startle_triggered", "_oven_ticking", "fridge_door_open", "micro_state", "_tube_broken", "_player_seated", "_uncle_is_seated", "_cellar_trap_started"]
## Where _start_stealth_horror_survival stands Uncle in the garden (_presence_watch) and where he faces.
const PRESENCE_SPOT := Vector3(7.6, 0.4, -27.0)
const PRESENCE_FACE := Vector3(5.0, 0.4, -17.0)
const PROPS := ["flashlight_world_mesh", "cellar_key_world_mesh", "bolt_cutters_world_mesh", "shotgun_world_mesh", "food_container_mesh", "cellar_pit_mesh", "gate_chain_mesh"]
## [P1-13] Snapshot schema version. Bump it with a MIGRATIONS entry (version N -> N+1) when the shape changes.
## guest_ai.gd State.CHASE (enum index 2). Kept as a literal so save startup does not preload the guest AI tree.
const GUEST_STATE_CHASE := 2
const SNAPSHOT_VERSION := 1
## MIGRATIONS[v] turns a version-v snapshot into version v+1. Version 1 is the only shape shipped, so the table is empty.
const MIGRATIONS := {}

static func vector(v: Vector3) -> Array:
	return [v.x, v.y, v.z]

static func unvector(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

static func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))

static func _is_vec(v: Variant) -> bool:
	if not v is Array or (v as Array).size() != 3:
		return false
	for n: Variant in v:
		if not _is_num(n):
			return false
	return true

## JSON loads every number as a float, so a version of 1.0 and 1 both pass. A missing version is the first shape.
static func migrate(state: Dictionary) -> Dictionary:
	var v := int(state.get("version", 1))
	while v < SNAPSHOT_VERSION and MIGRATIONS.has(v):
		state = (MIGRATIONS[v] as Callable).call(state)
		v += 1
		state["version"] = v
	return state

## Checks every field restore() reads, before anything in the live scene is touched. SaveManager.is_valid_save calls
## this, so a bad story block makes read_slot fall back to the .bak copy. Never throws; returns false on any mismatch.
static func validate(state: Variant) -> bool:
	if not state is Dictionary:
		return false
	var s: Dictionary = state
	var version: Variant = s.get("version", 1)
	if not _is_num(version) or int(version) < 1 or int(version) > SNAPSHOT_VERSION:
		return false
	if not _is_num(s.get("stage")):
		return false
	var stage := int(s.stage)
	if stage < 0 or stage > 26 or stage == 25:
		return false
	for key: String in ["flags", "proxies", "props"]:
		if not s.get(key, {}) is Dictionary:
			return false
	var proxies: Dictionary = s.get("proxies", {})
	for key: Variant in proxies:
		var proxy: Variant = proxies[key]
		if not proxy is Dictionary or not (proxy.get("enabled", false) is bool) or not (proxy.get("prompt", "") is String):
			return false
	var props: Dictionary = s.get("props", {})
	for key: Variant in props:
		var prop: Variant = props[key]
		if not prop is Dictionary or not (prop.get("visible", true) is bool) or not _is_vec(prop.get("position")):
			return false
	for key: String in ["uncle_actor", "officer_actor"]:
		if s.has(key):
			var actor: Variant = s[key]
			if not actor is Dictionary or not (actor.get("visible", false) is bool) or not _is_vec(actor.get("position")) or not _is_num(actor.get("yaw", 0.0)):
				return false
	for key: String in ["respawn", "respawn_guest"]:
		if s.has(key) and not _is_vec(s[key]):
			return false
	if s.has("objective") and not s.objective is String:
		return false
	if s.has("pitch") and not _is_num(s.pitch):
		return false
	if s.has("flashlight_on") and not s.flashlight_on is bool:
		return false
	if s.has("ammo") and not _is_num(s.ammo):
		return false
	if s.has("captive") and not s.captive is Dictionary:
		return false
	if s.has("guest"):
		var guest: Variant = s.guest
		if not guest is Dictionary or not _is_vec(guest.get("position")):
			return false
	return true

## A saved flag keeps the live type: JSON gives floats for ints, and a mismatched value keeps the scene's default.
static func _coerced(current: Variant, saved: Variant) -> Variant:
	if current == null or typeof(current) == typeof(saved):
		return saved
	if _is_num(current) and _is_num(saved):
		return int(saved) if current is int else float(saved)
	return current

static func can_save(d: Node) -> bool:
	if int(d.get("current_stage")) == 26:
		var captive: Node = d.get("captive")
		if not is_instance_valid(captive) or not bool(captive.get("active")):
			return false
	var p: Node = d.get("player")
	var voice: AudioStreamPlayer = d.get("_audio_dialogue")
	var guest: Node = d.get("guest_stalker")
	if is_instance_valid(guest) and int(guest.get("state")) == GUEST_STATE_CHASE:
		return false
	return is_instance_valid(p) and not bool(p.get("cine_lock")) and not bool(d.get("is_hiding")) and not bool(d.get("_catch_active")) and not bool(d.get("game_ended")) and not (voice != null and voice.playing) and (d.get("_voice_queue") as Array).is_empty()

static func capture(d: Node) -> Dictionary:
	var state := {"version": SNAPSHOT_VERSION, "stage": int(d.get("current_stage")), "flags": {}, "proxies": {}, "props": {}}
	for key: String in FLAGS:
		state.flags[key] = d.get(key)
	for node in d.get_children():
		if node.has_meta("callback") and node.has_method("set_enabled"):
			state.proxies[String(node.name)] = {"enabled": bool(node.get_meta("enabled", false)), "prompt": String(node.get_meta("prompt", ""))}
	for key: String in PROPS:
		var prop := d.get(key) as Node3D
		if is_instance_valid(prop):
			state.props[key] = {"visible": prop.visible, "position": vector(prop.global_position)}
	for key in ["uncle_actor", "officer_actor"]:
		var actor := d.get(key) as Node3D
		if is_instance_valid(actor):
			state[key] = {"visible": actor.visible, "position": vector(actor.global_position), "yaw": actor.rotation.y}
	state["respawn"] = vector(d.get("respawn_point"))
	state["respawn_guest"] = vector(d.get("respawn_guest_point"))
	var label := d.get("_obj_label") as Label
	state["objective"] = String(d.get("_objective_source"))
	var p := d.get("player") as Node3D
	state["pitch"] = float(p.get("_pitch"))
	state["flashlight_on"] = bool(p.get("flashlight_on"))
	var gun: Node = d.get("gun_system")
	if is_instance_valid(gun):
		state["ammo"] = int(gun.get("ammo"))
	var captive: Node = d.get("captive")
	if is_instance_valid(captive) and bool(captive.get("active")):
		state["captive"] = captive.call("capture_state")
	# [P1-13 / P0-10] the Guest's place from stage 21 on: he is in the house for 21-24 (the captive chapter, with its
	# escape and hunter memory, only starts at 26 and is captured above while active)
	if int(state.stage) >= 21:
		var guest := d.get("guest_stalker") as Node3D
		if is_instance_valid(guest):
			state["guest"] = {"position": vector(guest.global_position)}
	return state

static func restore(d: Node, raw: Dictionary) -> bool:
	# Everything is checked before the first write, so a rejected snapshot leaves the scene untouched.
	if not validate(raw):
		return false
	var state := migrate(raw)
	var stage := int(state.get("stage", 0))
	var flags: Dictionary = state.get("flags", {})
	for key: String in FLAGS:
		if flags.has(key):
			d.set(key, _coerced(d.get(key), flags[key]))
	d.set("current_stage", stage)
	d.set("respawn_point", unvector(state.get("respawn", [5.3, 3.99, -4.3])))
	d.set("respawn_guest_point", unvector(state.get("respawn_guest", [-2, 0.4, -8])))
	var p := d.get("player") as Node3D
	# Build missing presentation before applying its saved visible state.
	if (state.get("props", {}) as Dictionary).has("food_container_mesh"):
		var food := d.call("_create_food_container_mesh") as Node3D
		d.add_child(food)
		d.set("food_container_mesh", food)
	if stage >= 15:
		d.call("_set_house_lights_for_blackout")
		d.call("_start_rain")
	if stage in [21, 22, 23, 24, 26]:
		d.call("_start_stealth_horror_survival")
		d.set("current_stage", stage)
	# [P0-10] current_stage is already 21+ here, so the call above returns at once and never places the blood trail
	# the stage 21 objective ("Follow the trail into the garden.") points at; place it directly (it is idempotent)
	if stage in [21, 22, 23, 24]:
		d.call("_place_story_gore")
	if stage >= 22:
		var lid := d.get("cellar_lid_body") as Node
		if is_instance_valid(lid):
			lid.queue_free()
			d.set("cellar_lid_body", null)
		var cw := d.get("cellar_world") as Node3D
		if cw != null and cw.get("door_pivot") != null:
			var pl := cw.get("padlock") as Node3D
			if pl != null:
				pl.queue_free()
				cw.set("padlock", null)
			(cw.get("door_pivot") as Node3D).rotation_degrees.y = 96.0
			if stage == 22:
				d.call("_enable_cellar_belongings")
		var hatch := d.get("cellar_hatch_mesh") as Node3D
		if hatch != null and hatch.has_node("HatchLid"):
			(hatch.get_node("HatchLid") as Node3D).rotation_degrees.z = 100.0
	if stage == 26 and state.has("captive"):
		var captive: Node = (load("res://scripts/systems/captive_chapter.gd") as GDScript).new()
		d.add_child(captive)
		d.set("captive", captive)
		captive.call("setup", d)
		await captive.call("restore_state", state.captive)
	elif stage == 23:
		# Resume the appeared cellar door, without replaying the pickup dialogue.
		var captive: Node = (load("res://scripts/systems/captive_chapter.gd") as GDScript).new()
		d.add_child(captive)
		d.set("captive", captive)
		captive.call("setup", d)
		captive.call("begin_door_appears")
	# [P1-13 / P0-10] the Guest goes back to where he stood (not while hunting: that state is never saved)
	if stage >= 21 and state.has("guest") and is_instance_valid(d.get("guest_stalker")):
		var guest := d.get("guest_stalker") as Node3D
		if int(guest.get("state")) != 2:
			guest.global_position = unvector((state.guest as Dictionary).get("position", [0.0, 0.0, 0.0]))
	if stage == 10 and (state.get("officer_actor", {}) as Dictionary).get("visible", false):
		d.call("_spawn_police_officer")
	for key in ["uncle_actor", "officer_actor"]:
		var actor := d.get(key) as Node3D
		var saved: Dictionary = state.get(key, {})
		if is_instance_valid(actor) and not saved.is_empty():
			actor.visible = bool(saved.get("visible", false))
			actor.global_position = unvector(saved.get("position", [0.0, 0.0, 0.0]))
			actor.rotation.y = float(saved.get("yaw", 0.0))
	# [P0-10] the "seen once, gone on look-back" Uncle at the garden end: restored visible but with the watch off he
	# stood there for the rest of the chapter. Re-arm the watch when he was saved standing on its spot.
	var uncle := d.get("uncle_actor") as Node3D
	if stage in [21, 22, 23, 24] and is_instance_valid(uncle) and uncle.visible and uncle.global_position.distance_to(PRESENCE_SPOT) < 1.0:
		d.call("_presence_watch", PRESENCE_SPOT, PRESENCE_FACE)
	for key: String in state.get("props", {}):
		var prop := d.get(key) as Node3D
		var saved: Dictionary = state.props[key]
		if is_instance_valid(prop):
			prop.visible = bool(saved.get("visible", true))
			prop.global_position = unvector(saved.get("position", [0.0, 0.0, 0.0]))
	for key: String in state.get("proxies", {}):
		var proxy := d.get_node_or_null(NodePath(key))
		var saved: Dictionary = state.proxies[key]
		if proxy != null and proxy.has_method("set_enabled"):
			proxy.set_meta("prompt", String(saved.get("prompt", "")))
			proxy.call("set_enabled", bool(saved.get("enabled", false)))
	d.call("set_objective", String(state.get("objective", "")))
	if stage == 26:
		var chapter := d.get("captive") as Node
		var escape := chapter.get("escape") as Node if is_instance_valid(chapter) else null
		if is_instance_valid(escape):
			escape.call("refresh_guidance")
	# the window beat waits for Noor to look out: on a Continue between the torch and the look, put him back at the gate
	var wl := d.get("window_look_interactable") as Node
	if wl != null and bool(wl.get_meta("enabled", false)) and not bool(d.get("window_looked")):
		d.set("_window_watch", true)
		d.call("_window_figure_on")
	if stage >= 8 and stage <= 12:
		d.call("_appliances_restore")   # physical fridge/microwave doors, bowl, lamp, prompts
	# Restore stable interaction boundaries for interrupted transient beats.
	if stage == 1:
		d.set("_door_is_open", false)
		d.call("_start_scene2_porch_approach")
	elif stage in [3, 4]:
		d.set("current_stage", 3)
		d.set("_player_seated", false)
		d.call("_sit_uncle_at_table")
		(d.get("chair_interactable") as Node).call("set_enabled", true)
		p.call("set_seated", false)
		d.call("set_objective", "Sit at the table.")
	elif stage == 5:
		d.call("_sit_uncle_at_table")
		p.call("set_seated", true, 1.2)
	elif stage == 6:
		d.call("_tv_sequence")
	elif stage == 7:
		(d.get("uncle_actor") as Node3D).visible = false
		d.call("_trigger_kitchen_hunger")
	elif stage == 9 and bool(flags.get("_oven_ticking", false)):
		d.get_tree().create_timer(2.5).timeout.connect(Callable(d, "_trigger_police_encounter"))
	elif stage == 11:
		d.call("_micro_refresh")
	elif stage in [13, 14]:
		d.set("current_stage", 13)
		(d.get("uncle_actor") as Node3D).visible = false
		(d.get("bed_interactable") as Node).call("set_enabled", true)
		p.call("set_seated", false)
		d.call("set_objective", "Go to sleep.")
	elif stage == 20:
		d.call("_start_stealth_horror_survival")
		p.global_position = Vector3(6.0, 0.4, -13.8)
		p.call("set_seated", false)
	elif stage == 17 and bool(d.get("uncle_room_checked")):
		d.get_tree().create_timer(2.5).timeout.connect(Callable(d, "_trigger_downstairs_crash"))
	if bool(flags.get("has_shotgun", false)):
		d.set("has_shotgun", false)
		d.call("_on_pickup_shotgun", true)
		(d.get("gun_system") as Node).call("set_ammo", int(state.get("ammo", 2)))
	p.call("equip_flashlight", bool(state.get("flashlight_on", false)), bool(flags.get("has_flashlight", false)))
	# [20 Nov bug hunt] scene setup leaves the front door non-interactive until the greeting; a Continue after the
	# greeting (stage 3+) never re-ran it, so the front door stayed dead for the whole session
	var fd: Node = d.get("front_door")
	if fd != null and is_instance_valid(fd) and int(d.get("current_stage")) >= 3:
		fd.set("enabled", true)
	p.set("_pitch", float(state.get("pitch", 0.0)))
	p.set("cine_lock", false)
	return true
