extends SceneTree
## P0-10: headless Load Last Checkpoint round trip for story stages 0-24 and 26.
##
## For every stage it runs the real Pause > Load Last Checkpoint route (SaveManager slot 0 -> Game.do_quickload ->
## loading screen -> house.tscn reload -> StoryQuestDirector._restore_or_start -> StoryCheckpoint.restore) twice:
##   pass 1: seed  = a genuine play capture (evidence/shots/checkpoint_stage_NN.json) or, if none exists, a synthetic one
##           built from a fresh house; reload, restore, capture A, assert A against the seed (stage, flags, props,
##           objective, player position, actors, captive).
##   pass 2: A is written to the slot, read back, reloaded and restored; capture B must equal A (the checkpoint is a
##           fixed point: Load Last Checkpoint twice in a row lands in the same place).
## The house start-up is staged over frames: each reload waits for the director's "setup_done" and "restore_finished"
## metas, an empty "load_pending" group and the loading screen gone, then a few settle frames.
##
## SAFETY: it writes only SaveManager slot 0 inside the current user:// folder and refuses to run unless APPDATA points
## somewhere other than the real roaming folder, so real saves are never touched.
## Run (Git Bash):
##   APPDATA="<scratch>" "<godot>" --headless --path . -s res://debug_tools/checkpoint_roundtrip.gd -- qa-no-autosave \
##       [stages=0,5,26] [fixtures=res://evidence/shots/]
## Exit code 0 when every stage passes both passes, 1 otherwise.

## loaded at run time: save_manager.gd names autoloads, which do not exist yet when a -s script compiles
var SaveManagerS: GDScript = null
const HOUSE := "res://scenes/environment/house.tscn"
const STAGES: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 26]
## Stages StoryCheckpoint.restore deliberately resumes at a stable boundary (transient beats are not resumable).
const STAGE_RESUME := {1: 0, 4: 3, 7: 8, 14: 13, 20: 21}
## Objectives set by those stable boundaries.
const BOUNDARY_OBJECTIVE := {1: "Knock on Chachu's door.", 3: "Sit at the table.", 4: "Sit at the table.",
		13: "Go to sleep.", 14: "Go to sleep.", 20: "Follow the trail into the garden."}
## Seed-pass only: state the current code rebuilds from other saved data, so an older genuine capture may differ
## (the repeat pass still checks all of it strictly against a fresh capture):
##   food_container_mesh 8-12 comes from the appliance flags (the bowl is held / in the microwave since 16 Nov),
##   uncle_actor 16 is put back at the gate while the window look is pending, 20 stands in the garden (presence),
##   officer_actor 11-12 is walking off and vanishes at the end of that tween, so it is not rebuilt,
##   the stage 26 objective is recomputed by the escape guidance from the captive state.
const SEED_DERIVED := {"food_container_mesh": [8, 9, 10, 11, 12], "uncle_actor": [16, 20], "officer_actor": [11, 12],
		"objective": [26]}
const PRESENCE_SPOT := Vector3(7.6, 0.4, -27.0)
## Flags a stable boundary resets on purpose (seating is rebuilt, the porch door re-closes, the hunger beat replays).
const RESET_FLAGS := ["_player_seated", "_uncle_is_seated"]
const POS_TOLERANCE := 0.6
const PROP_TOLERANCE := 0.05
const WAIT_SECONDS := 120.0

var _fixtures := "res://evidence/shots/"
var _rows: Array[String] = []
var _failed := 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	if not _scratch_user_dir():
		push_error("[ROUNDTRIP] refusing to run: APPDATA must point at a scratch folder (user dir %s)" % OS.get_user_data_dir())
		quit(2)
		return
	if not "qa-no-autosave" in OS.get_cmdline_user_args():
		push_error("[ROUNDTRIP] pass -- qa-no-autosave so the director's autosave cannot race the checks")
		quit(2)
		return
	var stages := STAGES.duplicate()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("stages="):
			stages.clear()
			for s in arg.trim_prefix("stages=").split(",", false):
				stages.append(int(s))
		elif arg.begins_with("fixtures="):
			_fixtures = arg.trim_prefix("fixtures=")
	SaveManagerS = load("res://scripts/systems/save_manager.gd")
	print("[ROUNDTRIP] user dir %s, stages %s" % [OS.get_user_data_dir(), stages])
	var game := root.get_node("Game")
	game.set("play_intro", false)
	var blank: Dictionary = {}
	for stage: int in stages:
		var seed: Variant = _fixture(stage)
		var seed_kind := "fixture"
		if seed == null:
			if blank.is_empty():
				blank = await _blank_capture()
			seed = _synthetic(blank, stage)
			seed_kind = "synthetic"
		if seed == null:
			_row(stage, seed_kind, ["no seed"], ["skipped"])
			continue
		var a: Variant = await _load_checkpoint(seed)
		var errs1: Array[String] = []
		if a is String:
			errs1.append(a)
		else:
			errs1 = _compare(seed, a, seed_kind == "fixture", true)
		var errs2: Array[String] = []
		if a is Dictionary:
			var b: Variant = await _load_checkpoint(a)
			if b is String:
				errs2.append(b)
			else:
				errs2 = _compare(a, b, true, false)
		else:
			errs2.append("not run")
		_row(stage, seed_kind, errs1, errs2)
	SaveManagerS.delete_slot(0)
	print("[ROUNDTRIP] ---- table ----")
	for line in _rows:
		print(line)
	print("[ROUNDTRIP] RESULT %d of %d stages failed" % [_failed, _rows.size()])
	quit(1 if _failed > 0 else 0)


func _scratch_user_dir() -> bool:
	var appdata := OS.get_environment("APPDATA").replace("\\", "/").to_lower().trim_suffix("/")
	var user_dir := OS.get_user_data_dir().replace("\\", "/").to_lower()
	return appdata != "" and not appdata.ends_with("/appdata/roaming") and user_dir.begins_with(appdata)


func _row(stage: int, kind: String, e1: Array, e2: Array) -> void:
	var ok := e1.is_empty() and e2.is_empty()
	if not ok:
		_failed += 1
	_rows.append("[ROUNDTRIP] stage %2d  seed=%-9s  restore=%s  repeat=%s%s" % [stage, kind, "PASS" if e1.is_empty() else "FAIL",
			"PASS" if e2.is_empty() else "FAIL", "" if ok else "  | " + "; ".join(e1 + e2)])
	print(_rows[-1])   # as it happens too, so an aborted run still shows the stages it finished


func _fixture(stage: int) -> Variant:
	var path := _fixtures.path_join("checkpoint_stage_%02d.json" % stage)
	if not FileAccess.file_exists(path):
		return null
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if SaveManagerS.is_valid_save(data) and (data as Dictionary).has("story") else null


## A fresh-house capture at stage 0, the template for stages that have no genuine capture.
func _blank_capture() -> Dictionary:
	if current_scene != null:
		current_scene.queue_free()
		await process_frame
	change_scene_to_file(HOUSE)
	var d: Node = await _wait_director(false)
	if d == null:
		return {}
	return _json(SaveManagerS.build_save_dict())


## Synthetic seed: only the stage and the progress flags it implies. Weaker than a genuine capture (no objective).
func _synthetic(blank: Dictionary, stage: int) -> Variant:
	if blank.is_empty():
		return null
	var s: Dictionary = blank.duplicate(true)
	s.story.stage = stage
	var f: Dictionary = s.story.flags
	f["has_flashlight"] = stage >= 16
	f["window_looked"] = stage >= 16
	f["uncle_room_checked"] = stage >= 18
	f["has_cellar_key"] = stage >= 22
	f["has_bolt_cutters"] = stage >= 24
	s.story.erase("captive")
	return s


## Write the checkpoint to slot 0 and run the real Load Last Checkpoint route; returns the capture after restore
## (JSON round-tripped like a file) or an error string.
func _load_checkpoint(data: Dictionary) -> Variant:
	if not SaveManagerS.write_slot(0, data):
		return "write_slot failed"
	var game := root.get_node("Game")
	if not bool(game.call("do_quickload")):
		return "do_quickload refused the slot"
	var d: Node = await _wait_director(true)
	if d == null:
		return "house did not finish restoring in %ds" % int(WAIT_SECONDS)
	if not bool(d.get_meta("restore_finished", false)):
		return "StoryCheckpoint.restore returned false"
	var cap := _json(SaveManagerS.build_save_dict())
	# live director state the snapshot does not carry: the garden trail and the "seen once" Uncle at 21+
	cap["_live"] = {"gore": bool(d.get("_gore_placed")), "presence": bool(d.get("_presence_active"))}
	return cap


func _wait_director(restore: bool) -> Node:
	var t0 := Time.get_ticks_msec()
	var old := current_scene
	while Time.get_ticks_msec() - t0 < WAIT_SECONDS * 1000.0:
		await process_frame
		var scene := current_scene
		if scene == null or scene == old or not scene.scene_file_path.ends_with("house.tscn"):
			continue
		var d := scene.find_child("StoryQuestDirector", true, false)
		if d == null or not d.has_meta("setup_done"):
			continue
		if restore and not d.has_meta("restore_finished") and Time.get_ticks_msec() - t0 < 20000:
			continue   # setup_done without restore_finished means restore failed; give it a moment to be sure
		if not get_nodes_in_group("load_pending").is_empty() or root.get_node_or_null("LoadingScreen") != null:
			continue
		for i in 4:
			await process_frame
		return d
	return null


func _json(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))


func _derived(key: String, stage: int, seed_pass: bool) -> bool:
	return seed_pass and stage in SEED_DERIVED.get(key, [])


func _compare(expected: Dictionary, actual: Dictionary, strict_objective: bool, seed_pass: bool) -> Array[String]:
	var errs: Array[String] = []
	var es: Dictionary = expected.story
	var as_: Dictionary = actual.story
	var stage := int(es.stage)
	var want_stage := int(STAGE_RESUME.get(stage, stage))
	if int(as_.stage) != want_stage:
		errs.append("stage %d restored as %d (want %d)" % [stage, int(as_.stage), want_stage])
	for key: String in es.flags:
		if key in RESET_FLAGS or (stage == 1 and key == "_door_is_open"):
			continue
		if not _same(es.flags[key], as_.flags.get(key)):
			errs.append("flag %s %s->%s" % [key, es.flags[key], as_.flags.get(key)])
	for key: String in es.get("props", {}):
		if _derived(key, stage, seed_pass):
			continue
		var ep: Dictionary = es.props[key]
		var ap: Dictionary = as_.get("props", {}).get(key, {})
		if ap.is_empty():
			errs.append("prop %s missing" % key)
		elif bool(ep.visible) != bool(ap.visible):
			errs.append("prop %s visible %s->%s" % [key, ep.visible, ap.visible])
		elif bool(ep.visible) and _v(ep.position).distance_to(_v(ap.position)) > PROP_TOLERANCE:
			errs.append("prop %s moved %.2fm" % [key, _v(ep.position).distance_to(_v(ap.position))])
	for key in ["uncle_actor", "officer_actor"]:
		if _derived(key, stage, seed_pass):
			continue
		var ea: Dictionary = es.get(key, {})
		var aa: Dictionary = as_.get(key, {})
		if not ea.is_empty() and stage not in [1, 3, 4, 5, 6, 7, 13, 14] and bool(ea.visible) != bool(aa.get("visible", false)):
			errs.append("%s visible %s->%s" % [key, ea.visible, aa.get("visible")])
	var want_obj := String(BOUNDARY_OBJECTIVE.get(stage, es.get("objective", "")))
	if (strict_objective or BOUNDARY_OBJECTIVE.has(stage)) and stage not in [6, 7] and not _derived("objective", stage, seed_pass) and String(as_.get("objective", "")) != want_obj:
		errs.append("objective '%s' (want '%s')" % [as_.get("objective", ""), want_obj])
	var want_pos := Vector3(6.0, 0.4, -13.8) if stage == 20 else _v(expected.player.origin)
	var got_pos := _v(actual.player.origin)
	if got_pos.distance_to(want_pos) > POS_TOLERANCE:
		errs.append("player %.2fm from save (%s vs %s)" % [got_pos.distance_to(want_pos), got_pos, want_pos])
	if bool(es.flags.get("has_shotgun", false)) and int(as_.get("ammo", -1)) != int(es.get("ammo", 2)):
		errs.append("ammo %s->%s" % [es.get("ammo"), as_.get("ammo")])
	if bool(es.flags.get("has_flashlight", false)) and bool(es.get("flashlight_on", false)) != bool(as_.get("flashlight_on", false)):
		errs.append("flashlight_on %s->%s" % [es.get("flashlight_on"), as_.get("flashlight_on")])
	var live: Dictionary = actual.get("_live", {})
	if stage in [21, 22, 23, 24] and not bool(live.get("gore", false)):
		errs.append("garden/cellar blood trail not placed after restore")
	var eu: Dictionary = es.get("uncle_actor", {})
	if stage in [21, 22, 23, 24] and bool(eu.get("visible", false)) and _v(eu.get("position")).distance_to(PRESENCE_SPOT) < 1.0 			and not bool(live.get("presence", false)):
		errs.append("Uncle stands in the garden but the look-back vanish is not armed")
	if stage == 26:
		errs.append_array(_compare_captive(es.get("captive", {}), as_.get("captive", {})))
	return errs


func _compare_captive(ec: Dictionary, ac: Dictionary) -> Array[String]:
	var errs: Array[String] = []
	if ec.is_empty():
		return errs
	if ac.is_empty():
		return ["captive state missing after restore"]
	if bool(ec.get("gate_open", false)) != bool(ac.get("gate_open", false)):
		errs.append("captive gate_open %s->%s" % [ec.get("gate_open"), ac.get("gate_open")])
	for item: String in ec.get("items", {}):
		var have_e := bool(ec.items[item].get("have", false))
		var have_a := bool(ac.get("items", {}).get(item, {}).get("have", false))
		if have_e != have_a:
			errs.append("captive item %s have %s->%s" % [item, have_e, have_a])
	for item: String in ec.get("used", {}):
		if bool(ec.used[item]) != bool(ac.get("used", {}).get(item, false)):
			errs.append("captive used %s %s->%s" % [item, ec.used[item], ac.get("used", {}).get(item)])
	return errs


func _same(a: Variant, b: Variant) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return absf(float(a) - float(b)) < 0.0001
	return a == b


func _v(a: Variant) -> Vector3:
	if not a is Array or (a as Array).size() != 3:
		return Vector3(INF, INF, INF)
	return Vector3(float(a[0]), float(a[1]), float(a[2]))
