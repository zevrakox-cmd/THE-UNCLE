extends Node
## [P0-09] Escape seed sweep + Guest fairness asserts (MASTER-PLAN section 6, checks 9 and 10). Exits 1 on any failure.
## Run: Godot --headless --path . res://debug_tools/escape_seed_sweep.tscn -- [seeds=200] [first=1]
##
## Builds the captive chapter once (house.tscn, the real CaptiveChapter + EscapeHouse setup), then for every seed
## re-runs the escape's own item placement (_place_items + _place_nadeem_key) on that house with rng.seed = seed and
## checks, with EscapeHouse.unreachable_items() (the lock chain played forward from the live state):
##   1. the fresh layout: every item reachable with the grille shut and an empty bag;
##   2. a walk-through in two phases (everything outside the cellar with the grille SHUT, then the grille opened with
##      the cellar key and the rest): after every pickup the player is caught holding that item and the REAL
##      EscapeHouse.on_caught() re-hides it; after each re-hide every remaining item must still be reachable;
##   3. a second catch of every item picked up in phase 1 after the grille is open (the other barrier state).
## The wall-side boxes, the secret room, the car and the fuse box come from the one boot seed; the item layout and
## the catches vary per seed.
## Check 10: the Guest's chase speed with every multiplier stacked (difficulty, catch-memory bump, variant,
## personality, corridor hunt, burst) is at most 0.88 x the player's sprint.

var house: Node
var sqd: Node
var failures: Array[String] = []
var _orig_prompt := {}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var n_seeds := 200
	var first := 1
	for a in args:
		if String(a).begins_with("seeds="):
			n_seeds = int(String(a).substr(6))
		if String(a).begins_with("first="):
			first = int(String(a).substr(6))
	house = (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	add_child(house)
	for i in 20:
		await get_tree().process_frame
	sqd = house.find_child("StoryQuestDirector", true, false)
	if sqd == null:
		_fail_exit("no StoryQuestDirector")
		return
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	if cap == null:
		_fail_exit("captive chapter not available")
		return
	cap.set("active", true)
	cap.call("_start_captive")
	var esc: Node = null
	var waited := 0.0
	while waited < 90.0:
		await get_tree().create_timer(0.5).timeout
		waited += 0.5
		esc = cap.get("escape")
		if esc != null and is_instance_valid(esc) and not (esc.get("placed") as Dictionary).is_empty() and not bool(cap.get("_building")):
			break
	if esc == null or (esc.get("placed") as Dictionary).is_empty():
		_fail_exit("escape never set up")
		return
	var g: Node = sqd.get("guest_stalker")
	if g != null and is_instance_valid(g):
		g.set_physics_process(false)
		(g as Node3D).visible = false
	await get_tree().create_timer(1.0).timeout
	print("SWEEP boot seed=%d spots=%d containers=%d" % [int(esc.get("seed_value")), (esc.get("spots") as Array).size(), (esc.get("containers") as Dictionary).size()])
	_fairness(g)
	_remember_prompts(esc)
	var t0 := Time.get_ticks_msec()
	var bad_seeds := 0
	for k in n_seeds:
		var sd := first + k
		await _reset_layout(esc, sd)
		var before := failures.size()
		_check_seed(esc, sd)
		if failures.size() > before:
			bad_seeds += 1
	# [P2-05] runs after the seed loop: the noise it makes would otherwise change check 10's personality inputs
	_chilla_asserts(g)
	print("SWEEP done seeds=%d bad_seeds=%d failures=%d ms=%d" % [n_seeds, bad_seeds, failures.size(), Time.get_ticks_msec() - t0])
	for f in failures.slice(0, 40):
		print("SWEEP FAIL " + f)
	print("SWEEP RESULT " + ("PASS" if failures.is_empty() else "FAIL"))
	get_tree().quit(0 if failures.is_empty() else 1)


# ---- P2-05 Chilla mechanic: noise event, multiplier, refresh, use cap and expiry --------------------------------------
var _chilla_noises: Array = []


func _chilla_ok() -> bool:
	return true


func _chilla_refuse() -> bool:
	return false


func _chilla_heard(at: Vector3, loudness: float) -> void:
	_chilla_noises.append([at, loudness])


func _chilla_mult(m: Node, at: Vector3) -> float:
	return float(m.call("senses_mult", at))


func _chilla_asserts(g: Node) -> void:
	# the real house now attaches its own ChillaMechanic; take it out of the group so the Guest's hook sees this test one
	for other in get_tree().get_nodes_in_group("chilla_mechanic"):
		other.remove_from_group("chilla_mechanic")
	var m = (load("res://scripts/systems/chilla_mechanic.gd") as GDScript).new()
	add_child(m)
	var game := get_node_or_null("/root/Game")
	if game == null or not game.has_signal("noise_emitted"):
		failures.append("chilla: no Game.noise_emitted signal")
		m.queue_free()
		return
	game.connect("noise_emitted", _chilla_heard)
	var hall := Vector3(0.0, 0.0, -2.0)        # room_of -> hall
	var kitchen := Vector3(0.0, 0.0, -10.0)    # room_of -> kitchen
	var mult_want: float = (load("res://scripts/systems/chilla_mechanic.gd") as GDScript).get_script_constant_map()["SENSE_MULT"]
	var snuff_want: float = (load("res://scripts/systems/chilla_mechanic.gd") as GDScript).get_script_constant_map()["SNUFF_LOUDNESS"]
	# 1. noise event: a snuff in the hall reaches Game.noise_emitted once, at the snuff loudness and the lamp's position
	_chilla_noises.clear()
	if not bool(m.call("use", &"snuff", &"hall", hall, Callable(self, "_chilla_ok"))):
		failures.append("chilla: first snuff refused")
	if _chilla_noises.size() != 1 or absf(float(_chilla_noises[0][1]) - snuff_want) > 0.001 or not (_chilla_noises[0][0] as Vector3).is_equal_approx(hall):
		failures.append("chilla: snuff did not make one noise at SNUFF_LOUDNESS on the lamp")
	# 2. multiplier: dulled in the hall for the mechanic and for the real Guest's hook, not in the kitchen
	if absf(_chilla_mult(m, hall) - mult_want) > 0.001:
		failures.append("chilla: hall not dulled after snuff (mechanic)")
	if absf(_chilla_mult(m, kitchen) - 1.0) > 0.001:
		failures.append("chilla: kitchen dulled by a hall snuff")
	if g != null and is_instance_valid(g) and absf(float(g.call("_senses_mult", hall)) - mult_want) > 0.001:
		failures.append("chilla: guest_ai _senses_mult did not pick up the dulled hall")
	# 3. a refused action spends nothing
	var left: int = m.get("uses_left")
	if bool(m.call("use", &"cut", &"hall", hall, Callable(self, "_chilla_refuse"))) or int(m.get("uses_left")) != left:
		failures.append("chilla: a refused action spent a use")
	# 4. refresh, not stack: a second cut 50 s in restarts the 90 s; 89 s later it still holds, 2 s more it is over
	m.call("tick", 50.0)
	if not bool(m.call("use", &"cut", &"hall", hall, Callable(self, "_chilla_ok"))):
		failures.append("chilla: second cut refused")
	m.call("tick", 89.0)
	if absf(_chilla_mult(m, hall) - mult_want) > 0.001:
		failures.append("chilla: dulling ended early after a refresh")
	m.call("tick", 2.0)
	if absf(_chilla_mult(m, hall) - 1.0) > 0.001:
		failures.append("chilla: dulling outlived 90 s after a refresh")
	# 5. the use cap: 3 a night, the fourth is refused and makes no noise
	if not bool(m.call("use", &"snuff", &"hall", hall, Callable(self, "_chilla_ok"))):
		failures.append("chilla: third use refused")
	var noises_before := _chilla_noises.size()
	if int(m.get("uses_left")) != 0 or bool(m.call("use", &"snuff", &"kitchen", kitchen, Callable(self, "_chilla_ok"))):
		failures.append("chilla: fourth use allowed or uses_left not 0")
	if _chilla_noises.size() != noises_before:
		failures.append("chilla: refused fourth use still made a noise")
	# 6. the countdown stops processing once nothing is dulled (phone path), and reset_uses restores the night
	m.call("tick", 91.0)
	if bool(m.is_processing()):
		failures.append("chilla: still processing with no room dulled")
	m.call("reset_uses")
	if int(m.get("uses_left")) != 3:
		failures.append("chilla: reset_uses did not restore 3")
	game.disconnect("noise_emitted", _chilla_heard)
	m.queue_free()
	print("SWEEP chilla checks done, noises=%d" % _chilla_noises.size())


func _fail_exit(why: String) -> void:
	print("SWEEP FAIL " + why)
	print("SWEEP RESULT FAIL")
	get_tree().quit(1)


# ---- check 10: chase speed cap ----------------------------------------------------------------------------------------
func _fairness(g: Node) -> void:
	if g == null or not is_instance_valid(g):
		failures.append("fairness: no guest_stalker")
		return
	var sprint: float = g.call("player_sprint_speed")
	var cap: float = g.call("chase_speed_cap")
	var variant_max := 1.0
	for v in ((g.get_script() as Script).get_script_constant_map().get("VARIANT_CHASE_MULT", {}) as Dictionary).values():
		variant_max = maxf(variant_max, float(v))
	var keep_diff: float = g.get("_difficulty_speed_mult")
	var keep_catches: int = g.get("catches_per_run")
	var worst := 0.0
	for diff in [1.0, 1.2, 1.4]:
		for catches in 7:
			g.set("_difficulty_speed_mult", diff)
			g.set("catches_per_run", catches)
			var raw: float = float(g.call("_effective_chase_speed")) * variant_max * 1.18 * 1.15
			raw = maxf(raw * 1.35, 5.0)   # the no-limp burst
			var applied: float = g.call("_fair_speed", raw)
			worst = maxf(worst, applied)
			if applied > 0.88 * sprint + 0.0001:
				failures.append("fairness: diff x%.1f catches %d chase %.2f m/s > 0.88 x sprint %.2f" % [diff, catches, applied, sprint])
	g.set("_difficulty_speed_mult", keep_diff)
	g.set("catches_per_run", keep_catches)
	# P1-08: authored root travel (lunge, search step) is capped at the same chase cap, whatever the clip asks for
	var travel: Vector3 = g.call("root_travel_capped", Vector3(10.0, 0.0, 0.0))
	if travel.length() > 0.88 * sprint + 0.0001:
		failures.append("fairness: root travel %.2f m/s > 0.88 x sprint %.2f" % [travel.length(), sprint])
	print("SWEEP fairness sprint=%.2f cap=%.2f worst_applied=%.2f (%.3f x sprint)" % [sprint, cap, worst, worst / maxf(sprint, 0.01)])


# ---- check 9: sd sweep ----------------------------------------------------------------------------------------------
func _remember_prompts(esc: Node) -> void:
	var spots: Array = esc.get("spots")
	var containers: Dictionary = esc.get("containers")
	for i in spots.size():
		var p := String(spots[i].get("prompt", ""))
		if containers.has(i) and String((containers[i] as Dictionary).get("lock", "")) != "":
			p = "Search the box"   # a locked container's own prompt was overwritten by the lock prompt
			var mi = spots[i].get("mesh")
			if mi is Node:
				var base := String((mi as Node).name).to_lower().rstrip("0123456789_. ")
				p = String(((esc.get_script() as Script).get_script_constant_map().get("SEARCH", {}) as Dictionary).get(base, p))
		_orig_prompt[i] = p


func _reset_layout(esc: Node, sd: int) -> void:
	var placed: Dictionary = esc.get("placed")
	for id in placed.keys():
		esc.call("_unmaterialise", id)
	placed.clear()
	var spots: Array = esc.get("spots")
	var containers: Dictionary = esc.get("containers")
	for i in containers:
		var c: Dictionary = containers[i]
		if String(c.get("lock", "")) != "":
			esc.call("_unlock_container", i)
		c["item"] = ""
		c["searched"] = false
		c.erase("lock_node")
		if is_instance_valid(c.get("ia")):
			(c.ia as Node).call("set_enabled", true)
	for i in _orig_prompt:
		spots[i]["prompt"] = _orig_prompt[i]
	(esc.get("barrier_state") as Dictionary)["grille"] = false
	(esc.get("inventory") as Node).call("restore", [])
	esc.set("last_taken", "")
	(esc.get("_reach_cache") as Dictionary).clear()
	await get_tree().physics_frame
	await get_tree().physics_frame   # the freed proxies leave the physics space
	(esc.get("rng") as RandomNumberGenerator).seed = sd
	esc.set("seed_value", sd)
	esc.call("rebuild_roof_route", sd)   # [P3-05] the roof ladder moves with the seed (its own RNG stream)
	esc.call("_place_items")
	esc.call("_place_nadeem_key")


func _check_seed(esc: Node, sd: int) -> void:
	var placed: Dictionary = esc.get("placed")
	var spots: Array = esc.get("spots")
	var containers: Dictionary = esc.get("containers")
	var inv: Node = esc.get("inventory")
	var barrier: Dictionary = esc.get("barrier_state")
	var missing: Array = []
	for id in (esc.get_script() as Script).get_script_constant_map().get("ITEMS_TO_HIDE", []):
		if not placed.has(id) and not _skipped(esc, String(id)):
			missing.append(id)
	if not missing.is_empty():
		failures.append("seed %d: no spot for %s" % [sd, str(missing)])
	var fresh: Array = esc.call("unreachable_items")
	if not fresh.is_empty():
		failures.append("seed %d fresh layout: unreachable %s" % [sd, str(fresh)])
		return
	# [P3-05] both ways out must be solvable from the live state, and no trap may sit on the critical path
	if not _routes_ok(esc, sd, "fresh layout"):
		return
	_check_traps(esc, sd)
	var catches := 0
	var phase1: Array = []
	for phase in 2:
		if phase == 1:
			if inv.call("has", "key_basement"):
				inv.call("remove", "key_basement")
			barrier["grille"] = true
		var guard := 0
		while guard < 60:
			guard += 1
			var id := _next_pickup(esc, phase == 0)
			if id == "":
				break
			_pick_up(esc, id)
			if phase == 0:
				phase1.append(id)
			catches += 1
			if not _catch_holding(esc, sd, id, "grille open" if barrier.grille else "grille shut"):
				return
		if phase == 1:
			# the other barrier state for the phase-1 items: caught with them once more, the grille now open
			for id in phase1:
				if id == "key_basement" or not inv.call("has", id):
					continue
				esc.set("last_taken", id)
				catches += 1
				if not _catch_holding(esc, sd, id, "grille open (2nd)"):
					return
	var left: Array = []
	for id in placed:
		if not bool(placed[id].taken) and not bool(placed[id].get("dormant", false)):
			left.append(id)
	if not left.is_empty():
		failures.append("seed %d: walk-through ended with %s still in the house" % [sd, str(left)])
	if sd % 20 == 0 or sd <= 2:
		print("SWEEP seed=%d items=%d catches=%d ok" % [sd, placed.size(), catches])


# ---- P3-05: both exits stay solvable ------------------------------------------------------------------------------------
## The gate route (EscapeHouse.gate_route_solvable) and the roof route (roof_route_solvable) must both hold from the live
## state. A missing roof (no ladder cell found for this seed) counts as a failure, not a skip.
func _routes_ok(esc: Node, sd: int, when: String) -> bool:
	if not bool(esc.get("_roof_built")):
		failures.append("seed %d %s: no roof route built" % [sd, when])
		return false
	if not bool(esc.call("gate_route_solvable")):
		failures.append("seed %d %s: gate route not solvable" % [sd, when])
		return false
	if not bool(esc.call("roof_route_solvable")):
		failures.append("seed %d %s: roof route not solvable" % [sd, when])
		return false
	return true


## Traps are noise-only (bucket.glb has no collision node), but none may sit on an item stand or the roof ladder foot.
func _check_traps(esc: Node, sd: int) -> void:
	var tr: Node = esc.get("traps")
	if tr == null or not is_instance_valid(tr):
		return
	var crit: Array = [esc.get("_roof_base")]
	for sp in (esc.get("spots") as Array):
		crit.append(sp.stand)
		crit.append(sp.pos)
	for t in tr.get("traps"):
		var tp: Vector3 = t["pos"]
		for c in crit:
			if tp.distance_to(c as Vector3) < 0.8:
				failures.append("seed %d: trap %s at %s within 0.8 m of a critical point %s" % [sd, String(t["type"]), str(tp), str(c)])
				return


func _skipped(esc: Node, id: String) -> bool:
	if bool(esc.get("secret_gun")) and id in ["key_small", "shells"]:
		return true
	return esc.get("_car") == null and id in ["key_car", "tire_iron"]


## The next item the player can take now (outside the cellar only while `grille_shut_phase`), or `only` if given.
func _next_pickup(esc: Node, grille_shut_phase: bool, only := "") -> String:
	var placed: Dictionary = esc.get("placed")
	var spots: Array = esc.get("spots")
	var spawn_y: float = ((esc.get("cap") as Node).get("spawn_pos") as Vector3).y
	for id in placed:
		if only != "" and id != only:
			continue
		var p: Dictionary = placed[id]
		if bool(p.taken) or bool(p.get("dormant", false)):
			continue
		var dy: float = (spots[int(p.spot)].stand as Vector3).y - spawn_y
		if grille_shut_phase and dy < -1.2:
			continue
		# reachable now = not in the unreachable list of the live state
		if not (id in (esc.call("unreachable_items") as Array)):
			var containers: Dictionary = esc.get("containers")
			var si := int(p.spot)
			if containers.has(si):
				var lock := String((containers[si] as Dictionary).get("lock", ""))
				if lock != "" and not bool((esc.get("inventory") as Node).call("has", lock)):
					continue   # reachable later (its key first)
			return id
	return ""


func _pick_up(esc: Node, id: String) -> void:
	var placed: Dictionary = esc.get("placed")
	var containers: Dictionary = esc.get("containers")
	var inv: Node = esc.get("inventory")
	var p: Dictionary = placed[id]
	var si := int(p.spot)
	if containers.has(si):
		var c: Dictionary = containers[si]
		var lock := String(c.get("lock", ""))
		if lock != "":
			inv.call("remove", lock)
			esc.call("_unlock_container", si)
		c["searched"] = true
		c["item"] = ""
		(c.ia as Node).call("set_enabled", false)
	else:
		esc.call("_unmaterialise", id)
	if not bool(inv.call("add", id, 2 if id in ["shells", "casings"] else 1)):
		failures.append("bag full taking %s" % id)
	p["taken"] = true
	esc.set("last_taken", id)


## Caught holding `id`: the real on_caught() re-hides it; then every item left must still be reachable.
func _catch_holding(esc: Node, sd: int, id: String, state: String) -> bool:
	var placed: Dictionary = esc.get("placed")
	var old := int(placed[id].spot)
	esc.call("on_caught")
	var now := int(placed[id].spot)
	if bool(placed[id].taken):
		failures.append("seed %d: caught with %s (%s) but it was not re-hidden" % [sd, id, state])
		return false
	var left: Array = esc.call("unreachable_items")
	if not left.is_empty():
		failures.append("seed %d: caught with %s (%s), re-hidden at spot %d (was %d): unreachable %s" % [sd, id, state, now, old, str(left)])
		return false
	if not _routes_ok(esc, sd, "after catch with %s (%s)" % [id, state]):
		return false
	# take it straight back (the walk goes on with it in the new place)
	var p := _next_pickup(esc, not bool((esc.get("barrier_state") as Dictionary).grille), id)
	if p != id:
		failures.append("seed %d: %s re-hidden (%s) where it cannot be taken back now" % [sd, id, state])
		return false
	_pick_up(esc, id)
	return true
