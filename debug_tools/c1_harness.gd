extends Node
const I18N_PATH := preload("res://scripts/systems/i18n.gd")
## Phase C.1 gameplay harness. Drives the REAL player controller through Input actions
## (ui_up etc.) and real physics; no teleporting except where a step says so explicitly.
## Run: Godot --path . --resolution 1280x720 res://debug_tools/c1_harness.tscn -- <mode>
const OUT := "res://evidence/shots/"
const RoadForksScriptH := preload("res://scripts/cinematics/road_forks.gd")
var house: Node
var player: CharacterBody3D
var sqd: Node
var log_lines: PackedStringArray = []
var failures: Array[String] = []
var _mode := ""
var _saw_ending := false
var _checkpoint_captured: Dictionary = {}
var _checkpoint_observed: Dictionary = {}

func _process(delta: float) -> void:
	if _watch_on:
		_watch_tick(delta)
	if _mode == "hitch":
		_hp_tick()
	if _mode == "station":
		_process_figure_watch()
	if _mode != "full" or not "checkpoint-capture" in OS.get_cmdline_user_args() or not is_instance_valid(sqd):
		return
	var stage := int(sqd.get("current_stage"))
	_checkpoint_observed[stage] = true
	if _checkpoint_captured.has(stage) or not preload("res://scripts/systems/story_checkpoint.gd").can_save(sqd):
		return
	var data := preload("res://scripts/systems/save_manager.gd").build_save_dict()
	var file := FileAccess.open(OUT + "checkpoint_stage_%02d.json" % stage, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	_checkpoint_captured[stage] = true
	say("CHECKPOINT captured saveable stage %d" % stage)

func _ready() -> void:
	var mode := String(get_meta("test_mode", "porch"))
	var args: Array = Array(OS.get_cmdline_user_args()).filter(func(arg: String) -> bool: return not arg.begins_with("qa-"))
	if args.size() > 0: mode = args[0]
	_mode = mode
	if "watch" in args:   # [bug hunt 18 Nov] passive brightness/hitch sidecar (tasks 2+3); see _start_watch
		_start_watch()
	# Checks and recordings hear the voices (the shipped default is text only); "textmode" plays it the default way.
	A11y.voices_on = not ("textmode" in args)
	if "ur" in args:
		A11y.voice_language = "ur"
		A11y.subtitle_language = "ur"
	elif "en" in args:
		A11y.voice_language = "en"
		A11y.subtitle_language = "en"
	if mode in ["full", "creditscheck", "parsecheck", "endingsgallery", "loadprofile", "thermalcheck"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		call("run_" + mode)
		return
	if mode in ["introshots", "junction", "introend", "station", "looks2", "arrival", "handover", "forks", "drivehud"]:
		Game.set("play_intro", true)
	# [priority 18 Nov, task 2] station -> house hand-over instrumented: the arrival flow, no screenshots, HO lines
	if mode == "handover":
		_ho = true
		mode = "arrival"
	if mode == "looks2":   # quality tier for the screenshots: low / medium / high / ultra
		var tiers := {"low": 0, "medium": 1, "high": 2, "ultra": 3}
		for t in tiers:
			if t in args:
				(load("res://scripts/systems/graphics_settings.gd") as GDScript).call("set_option", "preset", tiers[t], get_tree())
	house = (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	add_child(house)
	for i in 20: await get_tree().process_frame
	player = house.find_child("Player", true, false)
	sqd = house.find_child("StoryQuestDirector", true, false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	call("run_" + mode)


# ---- [bug hunt 18 Nov] tasks 2+3 watch sidecar (passive, user arg `watch`, works with full / arrival / any mode) ----
# BLACKWATCH: screen brightness ~3 Hz with story/lighting context, for the "ground and background suddenly go
# fully black for a moment" report. A designed hard cut reads as fade>=0.5 (logged cut=1, no shot); a real
# blackout (fade < 0.2 and near-zero brightness) also saves bw_NN.png as evidence.
# HITCH: every frame over 40 ms logged with the same context, to place the release-like stutter at the scene
# hand-overs (static batch / house collision / captive build). A hitch landing on the frame after a brightness
# read is tagged bwread=1: get_image() stalls the GPU->CPU bus and is not a real stutter.
var _watch_on := false
var _watch_bw_t := 0.0
var _watch_bw_n := 0
var _watch_bw_last_read := false
var _watch_bw_busy := false
var _watch_atm: Node = null
var _watch_atm_at := -100000

func _start_watch() -> void:
	_watch_on = true
	say("watch on: BLACKWATCH brightness ~3 Hz + HITCH frames >40 ms")

func _watch_tick(delta: float) -> void:
	if _watch_atm_at < Time.get_ticks_msec() - 5000:
		_watch_atm = get_tree().root.find_child("Atmosphere", true, false)
		_watch_atm_at = Time.get_ticks_msec()
	var fade_a := 0.0
	if is_instance_valid(sqd):
		var fade: Variant = sqd.get("_fade_rect")
		if fade is ColorRect:
			fade_a = (fade as ColorRect).color.a
	var ctx := _watch_ctx()
	if delta > 0.04:
		say("[HITCH] ms=%d %s%s" % [int(delta * 1000.0), "bwread=1 " if _watch_bw_last_read else "", ctx])
	_watch_bw_last_read = false
	_watch_bw_t -= delta
	if _watch_bw_t > 0.0 or DisplayServer.get_name() == "headless":
		return
	_watch_bw_t = 0.3
	if not _watch_bw_busy:
		_watch_bw_sample()

## [priority 18 Nov, task 1] sample like shot() does: two frames after the request, so the picture is the one the
## player sees. A read inside _process caught frames mid-present (a lit porch sampled 0.0018 next to a 0.25 screenshot).
func _watch_bw_sample() -> void:
	_watch_bw_busy = true
	await get_tree().process_frame
	await get_tree().process_frame
	var fade_a := 0.0
	if is_instance_valid(sqd):
		var fade: Variant = sqd.get("_fade_rect")
		if fade is ColorRect:
			fade_a = (fade as ColorRect).color.a
	var ctx := _watch_ctx()
	var img := get_viewport().get_texture().get_image()
	_watch_bw_busy = false
	if img == null:
		return
	_watch_bw_last_read = true
	img.resize(64, 36, Image.INTERPOLATE_BILINEAR)
	var lum := 0.0
	for y in 36:
		for x in 64:
			var c := img.get_pixel(x, y)
			lum += 0.2126 * float(c.r) + 0.7152 * float(c.g) + 0.0722 * float(c.b)
	lum /= float(64 * 36)
	# [priority 18 Nov, task 1] the loader is a black screen and the intro's own black overlay hides the world:
	# log both so a "black at start" frame can be attributed instead of guessed. `watchall` logs every sample.
	if fade_a >= 0.5:
		say("[BLACKWATCH] lum=%.4f %s cut=1" % [lum, ctx])   # designed fade: logged, no evidence shot
		return
	if fade_a < 0.2 and lum < 0.01:
		_watch_bw_n += 1
		var nm := "bw_%02d.png" % _watch_bw_n
		img.save_png(ProjectSettings.globalize_path(OUT + nm))
		say("[BLACKWATCH] BLACKOUT lum=%.4f %s saved %s" % [lum, ctx, nm])
		return
	if lum < 0.05:
		say("[BLACKWATCH] low lum=%.4f %s" % [lum, ctx])
	elif "watchall" in OS.get_cmdline_user_args():
		say("[BLACKWATCH] ok lum=%.4f %s" % [lum, ctx])

func _watch_ctx() -> String:
	var parts: Array[String] = ["t=%.1f" % (Time.get_ticks_msec() / 1000.0)]
	# [priority 18 Nov, task 1] who is covering the screen: the loading screen (black backdrop) or the intro's
	# own black overlay (alpha 1 until its title card fades the world in)
	parts.append("load=%d" % (1 if get_tree().root.get_node_or_null("LoadingScreen") != null else 0))
	# [priority 18 Nov, task 2] the petrol station tree is freed whole when the intro hands over; mark its lifetime so
	# the frames around that free can be picked out of the log.
	parts.append("stn=%d" % (1 if get_tree().root.find_child("StationOpening", true, false) != null else 0))
	var intro := get_tree().root.find_child("IntroSequence", true, false)
	if intro != null and is_instance_valid(intro):
		var bo: Variant = intro.get("_black_overlay")
		if bo is ColorRect:
			parts.append("intro=%.2f" % (bo as ColorRect).color.a)
	if is_instance_valid(sqd):
		parts.append("stage=%d" % int(sqd.get("current_stage")))
		var fade: Variant = sqd.get("_fade_rect")
		if fade is ColorRect:
			parts.append("fade=%.2f" % (fade as ColorRect).color.a)
	if is_instance_valid(player):
		parts.append("torch=%d" % (1 if bool(player.get("flashlight_on")) else 0))
		parts.append("pos=%s" % str((player as Node3D).global_position.snapped(Vector3(0.1, 0.1, 0.1))))
	if _watch_atm != null and is_instance_valid(_watch_atm):
		parts.append("zone=%s" % String(_watch_atm.get("zone")))
		parts.append("indoor=%.2f" % float(_watch_atm.get("_indoor")))
		var env: Variant = _watch_atm.get("env")
		if env is Environment:
			parts.append("exp=%.2f" % (env as Environment).tonemap_exposure)
	return " ".join(parts)


func run_notescheck() -> void:
	await get_tree().create_timer(3.0).timeout
	var notes := get_tree().get_nodes_in_group("authored_notes")
	if notes.size() != 13:
		say("FAILED: expected thirteen authored readable notes, got %d" % notes.size())
		_finish()
		return
	var gates := {
		"fridge-reminder": 8, "dadi-prayer-card": 10, "missing-person-flyer": 8, "grocery-list-two": 13,
		"mothers-unsent-letter": 22, "chachu-diary": 22, "guest-ledger": 26, "box-note": 26,
		"other-house-note": 26, "missing-boy-diary": 26, "bus-pass-note": 26, "chachu-room-list": 26,
		"family-photo-back": 26
	}
	var data: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/notes.json"))
	player.set("cine_lock", true)
	for stage in [0, 8, 10, 13, 22, 26]:
		sqd.set("current_stage", stage)
		await get_tree().process_frame
		await get_tree().process_frame
		for note: Node3D in notes:
			var id := String(note.get_meta("note_id"))
			var expected: bool = stage >= int(gates[id]) and (stage < 26 if int(gates[id]) < 26 else stage == 26)
			if note.visible != expected or bool(note.call("can_interact")) != expected:
				say("FAILED: note %s visibility/interaction gate at stage %d" % [id, stage])
			if not expected:
				continue
			for language in ["en", "ur"]:
				A11y.ui_language = language
				var entry: Dictionary = {}
				for row: Dictionary in data:
					if row.id == id:
						entry = row
				note.call("interact")
				await get_tree().create_timer(0.6).timeout
				var body_text := String(Game.get("_note_body").text)
				var right_text := String(Game.get("_note_body_right").text)
				if right_text != "":
					var sep: String = "\n\n" if String(entry["text_" + language]).contains("\n\n") else " "
					body_text = (body_text + sep + right_text).strip_edges()
				if not Game.is_note_open() or String(Game.get("_note_title").text) != String(entry["title_" + language]) or body_text != String(entry["text_" + language]).strip_edges():
					say("FAILED: note %s content/language %s (got title '%s', body '%s' vs '%s')" % [id, language, Game.get("_note_title").text, body_text.substr(0, 30), String(entry["text_" + language]).substr(0, 30)])
				if id in ["mothers-unsent-letter", "other-house-note"]:
					await shot("notes_%s_%s" % [id, language])
				Game.call("_close_note")
				await get_tree().create_timer(0.3).timeout
				if Game.is_note_open() or get_tree().paused:
					say("FAILED: note reader failed to close/unpause")
	say("Authored note gates and both UI languages checked")
	_finish()

func run_noteplaces() -> void:
	await get_tree().create_timer(3.0).timeout
	for mesh: MeshInstance3D in house.find_child("HouseModel", true, false).find_children("*", "MeshInstance3D", true, false):
		var name_lower := String(mesh.name).to_lower()
		if name_lower.contains("book_02") or name_lower.contains("cabinet") or name_lower.contains("cutlery") or name_lower.contains("table") or name_lower.contains("kitchen_01") or name_lower.contains("picture") or name_lower.contains("drawer"):
			if mesh.mesh != null:
				var bounds: AABB = mesh.global_transform * mesh.mesh.get_aabb()
				say("ANCHOR %s center=%s size=%s local=%s basis=%s" % [mesh.name, bounds.get_center(), bounds.size, mesh.mesh.get_aabb(), mesh.global_transform.basis])
	var captive := preload("res://scripts/systems/captive_chapter.gd").new()
	sqd.add_child(captive)
	captive.setup(sqd)
	captive.prepare()
	await get_tree().physics_frame
	await get_tree().physics_frame
	for note: Node3D in get_tree().get_nodes_in_group("authored_notes"):
		var id := String(note.get_meta("note_id"))
		sqd.set("current_stage", 26 if id in ["guest-ledger", "box-note", "other-house-note"] else 22)
		await get_tree().process_frame
		await get_tree().process_frame
		var max_floor := 0.5 if sqd.current_stage == 26 else (4.2 if id in ["dadi-prayer-card", "hamzad-page"] else (-2.0 if id == "mothers-unsent-letter" else 0.9))
		var cell := find_reach_cell(note, 2.4, max_floor)
		if cell.is_empty():
			say("FAILED: no unobstructed reachable floor for note " + id)
			continue
		player.global_position = cell.pos
		player.velocity = Vector3.ZERO
		look_at_point(note.global_position)
		await get_tree().create_timer(0.2).timeout
		if player.call("_interact_target") != note:
			say("FAILED: player ray cannot target note " + id)
		say("note %s position=%s player=%s prompt=%s" % [id, note.global_position, player.global_position, prompt_now()])
		await shot("note_place_" + id)
	_finish()

func run_creditscheck() -> void:
	await get_tree().process_frame
	var required := [
		"ABDUL MUEED LASHARY", "Lashary Studio",
		"PSX Animation Library Free by heyheythere - https://heyheythere.itch.io/psx-animation-library-free - CC BY 4.0",
		"Animations retargeted to the game's character rigs; proportions preserved, root motion kept in place.",
		"PS1/PSX Visuals GD4 Port by Joschua Becker — MIT Licence. Copyright 2026 Joschua Becker.",
		"Additional sound effects from freesound.org (CC0) — see docs/SOUND_SOURCES.md.",
		"Footstep and impact sounds by Kenney (kenney.nl) — CC0 1.0.",
		"Creaking doors and ambient wind from Liminal Games, Free Horror SFX Vol. 1 — CC0 1.0.",
		"Blood textures by Screaming Brain Studios and 1up Indie; blood sprite by AntumDeluge — CC0 1.0.",
		"no commercial-release clearance is claimed.",
	]
	for language in ["en", "ur"]:
		A11y.ui_language = language
		var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
		get_tree().root.add_child(menu)
		await get_tree().create_timer(1.0).timeout
		menu.call("_on_credits")
		await get_tree().create_timer(0.4).timeout
		var panel: Control = menu.get("_overlay_credits")
		var content := ""
		for label: Label in panel.find_children("*", "Label", true, false):
			content += label.text + "\n"
		for line: String in required:
			if not content.contains(line):
				say("FAILED: credits %s missing %s" % [language, line])
		await shot("credits_" + language)
		menu.queue_free()
		await get_tree().process_frame
	_finish()

func run_endingsgallery() -> void:
	await get_tree().process_frame
	A11y.ui_language = "en"
	A11y.endings_found = ["gate", "car"]
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(menu)
	await get_tree().create_timer(5.2).timeout   # the launch card runs ~4.8 s before the menu is visible
	if "phone" in OS.get_cmdline_user_args():
		get_window().mode = Window.MODE_WINDOWED
		get_window().size = Vector2i(800, 360)
		await get_tree().create_timer(0.4).timeout
	var btn := menu.find_child("Btn_endings", true, false) as Button
	if btn == null:
		say("FAILED: ENDINGS button missing on the main menu with 2 endings found")
		_finish()
		return
	say("menu: ENDINGS button '%s' visible=%s" % [btn.text, str(btn.is_visible_in_tree())])
	if btn.text != "ENDINGS 2/5":
		say("FAILED: ENDINGS button text expected 'ENDINGS 2/5', got '%s'" % btn.text)
	btn.pressed.emit()
	await get_tree().create_timer(0.5).timeout
	var overlay: Control = menu.get("_overlay_endings")
	if overlay == null or not overlay.visible:
		say("FAILED: ENDINGS overlay did not open")
		_finish()
		return
	var texts: Array[String] = []
	for label: Label in overlay.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			texts.append(label.text)
	for expected in [
		"ENDING A — THE OPEN GATE",
		"ENDING D — NO LOOKING BACK",
		"You left the gate open and ran straight into the dark forest.",
		"The wooden gate splintered across the bonnet. You never lifted your foot off the accelerator.",
	]:
		if not texts.has(String(expected)):
			say("FAILED: endings gallery missing '%s'" % expected)
	var locked := 0
	for t in texts:
		if t == "Not found yet":
			locked += 1
	if locked != 3:
		say("FAILED: endings gallery expected 3 locked cards, got %d" % locked)
	say("endings gallery: found=2 locked=%d card_labels=%d" % [locked, texts.size()])
	await shot("endings_gallery")
	menu.queue_free()
	await get_tree().process_frame
	_finish()

## Continue from the captured stage 26 checkpoint. Reposition only between
## stations so the test can exercise actual interaction rays and game callbacks
## while the separate POCO playthrough checks traversal between rooms.
## Uses the captive save written by `full checkpoint-capture`. Position between interactions to isolate escape logic.
func run_escape_guidance() -> void:
	A11y.ui_language = "en"
	_shot_prefix = "escape_guidance_"
	await get_tree().create_timer(2.0).timeout
	var checkpoint := OUT + "checkpoint_stage_26.json"
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(checkpoint))
	if not saved is Dictionary or not saved.has("story") or not await preload("res://scripts/systems/story_checkpoint.gd").restore(sqd, saved.story):
		say("FAILED: could not restore checkpoint_stage_26.json (capture with full checkpoint-capture)")
		_finish()
		return
	var chapter: Node = sqd.get("captive")
	var escape: Node = chapter.get("escape")
	var guest: Node3D = sqd.get("guest_stalker")
	var inventory: Node = sqd.get("inventory")
	guest.set_physics_process(false)
	player.call("equip_flashlight", true, true)
	say("[GUIDANCE] restored stage=%s seed=%s" % [stage_name(), str(escape.get("seed_value"))])
	_guidance_expect(sqd.get("_objective_source"), "Find the patio gate and see what is keeping it shut.", "checkpoint objective")
	_guidance_expect(String(chapter.get("gate_ia").get_meta("prompt")), "The gate is chained and padlocked", "restored gate prompt")
	_guidance_expect(String(escape.get("_car_ia").get_meta("prompt")), "Car keys needed", "car interaction without a key")

	if not await _guide_take(escape, "key_toolbox") or not await _guide_take(escape, "hammer"):
		_finish()
		return
	if not await _guide_take(escape, "key_basement"):
		_finish()
		return
	if not await _guide_press(escape.get("_grille_ia"), "cellar grille"):
		_finish()
		return
	var barriers: Dictionary = escape.get("barrier_state")
	_guidance_expect(bool(barriers.grille), true, "cellar grille opened")
	_guidance_expect(bool(barriers.planks), true, "upstairs stairs start open")
	_guidance_expect(sqd.get("_objective_source"), "The cellar grille is open. Search downstairs.", "grille objective")
	for id in ["key_desk", "key_car", "cutters", "wrench", "screwdriver", "key_padlock"]:
		if not await _guide_take(escape, id):
			_finish()
			return
		if id == "key_car":
			_guidance_expect(sqd.get("_objective_source"), "You have your car keys. Find a way out of the house.", "keys inside")
			_guidance_expect(String(escape.get("_car_ia").get_meta("prompt")), "Insert the car keys", "car interaction with a key")

	var catches_before := int(sqd.get("_captive_catches"))
	guest.global_position = player.global_position + Vector3(0.6, 0, 0)
	guest.set("_stagger_t", 0.0)
	guest.call("_catch_player")
	await get_tree().create_timer(1.2).timeout
	var waited := 0.0
	while (bool(sqd.get("_catch_active")) or bool(guest.get("_catch_recovery_pending"))) and waited < 20.0:
		await get_tree().create_timer(0.2).timeout
		waited += 0.2
	_guidance_expect(int(sqd.get("_captive_catches")), catches_before + 1, "catch counted once")
	_guidance_expect(bool(sqd.get("_catch_active")) or bool(player.get("cine_lock")) or bool(player.get("seated")), false, "catch released controls")
	_guidance_expect(bool(inventory.call("has", "key_padlock")), false, "catch took the last pickup")
	if not await _guide_take(escape, "key_padlock"):
		_finish()
		return

	var gate: Node3D = chapter.get("gate_ia")
	if not await _guide_press(gate, "gate with tools and no power"):
		_finish()
		return
	var state: Dictionary = escape.get("gate_used")
	_guidance_expect(bool(state.chain) and bool(state.padlock) and bool(state.winch), true, "gate tools applied")
	_guidance_expect(bool(state.power) or bool(chapter.get("gate_open")), false, "gate stayed locked without power")
	_guidance_expect(sqd.get("_objective_source"), "The gate needs power. Find the fuse box.", "power-only gate objective")
	await shot("gate_without_power")

	var fuse: Node3D = escape.get("_fuse_ia")
	if not await _guide_press(fuse, "unscrew the fuse cover"):
		_finish()
		return
	_guidance_expect(sqd.get("_objective_source"), "Throw the main breaker to power the gate.", "exposed breaker objective")
	if not await _guide_press(fuse, "throw the breaker"):
		_finish()
		return
	_guidance_expect(bool(state.power), true, "real fuse interaction restored power")
	_guidance_expect(sqd.get("_objective_source"), "The gate has power. Go back and open it.", "powered gate objective")
	_guidance_expect(String(gate.get_meta("prompt")), "Open the gate", "powered gate prompt")
	if not await _guide_press(gate, "open the powered gate"):
		_finish()
		return
	_guidance_expect(chapter.get("gate_open"), true, "real gate opened")

	var gate_pos: Vector3 = chapter.get("gate_pos")
	var outward: Vector3 = chapter.get("gate_outward")
	var inside := gate_pos - outward * 0.8
	var stand_floor := _floor_at(inside.x, inside.z, inside.y)
	if is_nan(stand_floor):
		say("FAILED: no floor at the inside gate approach")
		_finish()
		return
	player.global_position = Vector3(inside.x, stand_floor + 0.04, inside.z)
	player.velocity = Vector3.ZERO
	await get_tree().create_timer(2.0).timeout
	_guidance_expect(await walk_to(chapter.get("gate_exit_point"), 0.35, 5.0), true, "reached the other side of the gate")
	_guidance_expect(escape.get("outside"), true, "walked through the gate")

	var car: Node3D = escape.get("_car_ia")
	if not await _guide_press(car, "insert the car keys"):
		_finish()
		return
	_guidance_expect(String(car.get_meta("prompt")), "Start the car", "key installed")
	await shot("car_with_key")
	if not await _guide_press(car, "start the car"):
		_finish()
		return
	_guidance_expect(bool(escape.get("car_state").gone), true, "car escape committed")
	var elapsed := 0.0
	while not bool(sqd.get("game_ended")) and elapsed < 25.0:
		await get_tree().create_timer(0.25).timeout
		elapsed += 0.25
	_guidance_expect(bool(sqd.get("game_ended")), true, "car escape reached the ending")
	_saw_ending = bool(sqd.get("game_ended"))
	_finish()


func _guidance_expect(actual: Variant, expected: Variant, label: String) -> void:
	if actual != expected:
		say("FAILED: [GUIDANCE] %s expected=%s actual=%s" % [label, str(expected), str(actual)])
	else:
		say("[GUIDANCE] %s=%s" % [label, str(actual)])


func _guide_take(escape: Node, id: String) -> bool:
	var item: Dictionary = escape.get("placed").get(id, {})
	if item.is_empty():
		say("FAILED: checkpoint layout missing " + id)
		return false
	var containers: Dictionary = escape.get("containers")
	var proxy := item.ia as Node3D
	if not is_instance_valid(proxy):
		proxy = containers[int(item.spot)].ia as Node3D
	if not await _guide_press(proxy, id):
		return false
	if not escape.get("inventory").call("has", id):
		say("FAILED: normal pickup did not grant " + id)
		return false
	say("[GUIDANCE] acquired " + id)
	# ItemInspect pauses gameplay and dismisses itself in harness runs.
	var elapsed := 0.0
	while get_tree().paused and elapsed < 5.0:
		await get_tree().create_timer(0.1, true, false, true).timeout
		elapsed += 0.1
	if get_tree().paused:
		say("FAILED: inspect screen did not dismiss for " + id)
		return false
	return true


func _guide_press(proxy: Node3D, label: String) -> bool:
	if not is_instance_valid(proxy) or not bool(proxy.get_meta("enabled", false)):
		say("FAILED: missing or disabled interaction for " + label)
		return false
	var stand := find_reach_cell(proxy, 2.4, 1e9, 0.3, true)
	if stand.is_empty():
		say("FAILED: no physical interaction position for " + label)
		return false
	say("[GUIDANCE] positioned at stand for " + label)
	player.global_position = stand.pos
	player.velocity = Vector3.ZERO
	await get_tree().create_timer(0.35).timeout
	var shape := proxy.get_child(0) as CollisionShape3D
	var box := shape.shape as BoxShape3D
	for offset in [0.0, box.size.y * 0.45, -box.size.y * 0.45]:
		look_at_point(proxy.global_position + Vector3.UP * float(offset))
		await get_tree().create_timer(0.15).timeout
		if player.call("_interact_target") == proxy:
			await press_interact()
			return true
	say("FAILED: player could not target " + label)
	return false


func run_endingb() -> void:
	A11y.ui_language = "en"
	var cc := preload("res://scripts/systems/captive_chapter.gd").new()
	sqd.add_child(cc)
	sqd.set("captive", cc)
	cc.setup(sqd)
	cc.prepare()
	cc.active = true
	await cc.call("_start_captive")
	await get_tree().create_timer(1.0).timeout
	var guest: Node3D = sqd.get("guest_stalker")
	if guest == null or sqd.current_stage != 26:
		say("FAILED: captive chapter did not start for Ending B")
		_finish()
		return
	for count in range(1, 4):
		guest.set_physics_process(false)
		guest.global_position = player.global_position + Vector3(0.6, 0, 0)
		guest.set("_stagger_t", 0.0)
		guest.call("_catch_player")
		await get_tree().create_timer(1.1).timeout
		if int(sqd.get("_captive_catches")) != count:
			say("FAILED: captive catch count expected %d, got %s" % [count, sqd.get("_captive_catches")])
			_finish()
			return
		await shot("ending_b_catch_%d" % count)
		if count < 3:
			var wait := 0.0
			while (bool(sqd.get("_catch_active")) or bool(guest.get("_catch_recovery_pending"))) and wait < 20.0:
				await get_tree().create_timer(0.1).timeout
				wait += 0.1
			if sqd.game_ended or sqd.get("_catch_active"):
				say("FAILED: catch retry did not restore playable captive state")
	var expected := ["He was not angry. He washed your face. He set a second plate.", "In the morning the colony was quiet.", "Nobody asked questions. Nobody ever does on Briar Lane."]
	var seen: Dictionary = {}
	var wait := 0.0
	while not (sqd.get("_end_screen") as Control).visible and wait < 50.0:
		for label: Label in sqd.find_children("*", "Label", true, false):
			if label.is_visible_in_tree() and label.text in expected and not seen.has(label.text):
				seen[label.text] = true
				await get_tree().create_timer(0.7).timeout
				await shot("ending_b_epilogue_%d" % seen.size())
		await get_tree().create_timer(0.1).timeout
		wait += 0.1
	if seen.size() != 3 or not sqd.game_ended or String((sqd.get("_end_sub") as Label).text) != "ENDING B — FAMILY STAYS" or not (sqd.get("_end_screen") as Control).visible:
		say("FAILED: third catch did not show all FAMILY STAYS epilogue lines and result card")
		say("Ending B epilogue seen=%s" % seen.keys())
		_finish()
		return
	await get_tree().create_timer(10.0).timeout
	if int(sqd.times_spotted) != 3 or guest.is_physics_processing():
		say("FAILED: catch recovery restarted gameplay after Ending B (catches=%s physics=%s)" % [sqd.times_spotted, guest.is_physics_processing()])
	say("ENDING reached=true: FAMILY STAYS after three real Guest catches")
	await _verify_ending_and_menu()

func run_continues() -> void:
	var saves := preload("res://scripts/systems/save_manager.gd")
	var checked: Array[int] = []
	var missing: Array[int] = []
	for attempt in range(28):
		var stage := 26 if attempt == 27 else attempt
		if stage == 25:
			continue
		var path := OUT + "checkpoint_stage_%02d.json" % stage
		if not FileAccess.file_exists(path):
			missing.append(stage)
			continue
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		if attempt == 27:
			saved.story.flags["_captive_catches"] = 2
			saved.story.flags["times_spotted"] = 2
		if not saves.write_slot(0, saved):
			say("FAILED: could not write checkpoint fixture for stage %d" % stage)
			continue
		if house.get_parent() != get_tree().root:
			house.reparent(get_tree().root)
		get_tree().current_scene = house
		Game.call("_quit_to_title")
		await get_tree().create_timer(1.5).timeout
		var menu := get_tree().current_scene
		if menu == null or not menu.scene_file_path.ends_with("main_menu.tscn"):
			say("FAILED: quit to title at stage %d" % stage)
			break
		menu.call("_on_continue")
		var wait := 0.0
		while wait < 40.0:
			await get_tree().create_timer(0.1).timeout
			wait += 0.1
			var scene := get_tree().current_scene
			if scene != null and scene.scene_file_path.ends_with("house.tscn"):
				var director := scene.find_child("StoryQuestDirector", true, false)
				if director != null and bool(director.get_meta("restore_finished", false)):
					house = scene
					sqd = director
					player = scene.find_child("Player", true, false)
					break
		if wait >= 40.0:
			say("FAILED: Continue did not finish restoring stage %d" % stage)
			break
		var expected_stage := 0 if stage == 1 else (3 if stage in [3, 4] else (8 if stage == 7 else (13 if stage in [13, 14] else (21 if stage == 20 else stage))))
		if int(sqd.current_stage) != expected_stage:
			say("FAILED: stage %d restored as %s instead of %d" % [stage, sqd.current_stage, expected_stage])
		var expected_objective := "Knock on Chacha's door." if stage in [0, 1] else ("Sit at the table." if stage in [3, 4] else ("Go to sleep." if stage in [13, 14] else ("Follow the trail into the garden." if stage == 20 else String(saved.story.objective))))
		if stage not in [6, 7] and String(sqd.get("_objective_source")) != expected_objective:
			say("FAILED: restored objective differs for stage %d" % stage)
		if stage in [0, 1] and not bool(sqd.get("knock_interactable").call("can_interact")):
			say("FAILED: no usable knock interaction after Continue stage %d" % stage)
		if stage in [3, 4] and (bool(sqd.get("_player_seated")) or bool(player.get("seated")) or not bool(sqd.get("chair_interactable").call("can_interact"))):
			say("FAILED: dinner seating cannot restart after Continue stage %d" % stage)
		for key: String in saved.story.flags:
			if key in ["_player_seated", "_uncle_is_seated"]:
				continue
			if sqd.get(key) != saved.story.flags[key]:
				say("FAILED: stage %d restored flag %s incorrectly" % [stage, key])
		var pose: Array = saved.player.origin
		var expected_position := Vector3(6.0, 0.4, -13.8) if stage == 20 else Vector3(float(pose[0]), float(pose[1]), float(pose[2]))
		if player.global_position.distance_to(expected_position) > 0.6:
			say("FAILED: Continue stage %d restored player %.2fm away from save" % [stage, player.global_position.distance_to(expected_position)])
		checked.append(stage)
		say("CONTINUE stage %d -> %d objective=%s pos=%s" % [stage, sqd.current_stage, sqd.get("_objective_source"), player.global_position])
		await shot("continue_stage_%02d" % stage)
	say("CONTINUE checked stages=%s; no saveable snapshot for=%s (transient/legacy stages are not claimed tested)" % [checked, missing])
	_finish()

func run_phoneui() -> void:
	for resolution in [Vector2i(1280, 720), Vector2i(2400, 1080)]:
		get_window().size = resolution
		await get_tree().create_timer(0.5).timeout
		var dp := get_viewport().get_visible_rect().size.y / 411.0
		for language in ["en", "ur"]:
			A11y.ui_language = language
			var settings := preload("res://scripts/ui/settings_menu.gd").new()
			settings.set_meta("qa_touch", true)
			add_child(settings)
			settings.show_menu()
			await get_tree().create_timer(0.3).timeout
			for button: Button in settings.get("_tab_buttons"):
				if button.size.y / dp < 48.0:
					say("FAILED: settings tab below 48dp at %s/%s: %.1fdp" % [resolution, language, button.size.y / dp])
			var panel: Control = settings.get("_panel")
			if not get_viewport().get_visible_rect().encloses(panel.get_global_rect()):
				say("FAILED: settings panel outside phone viewport")
			await shot("phone_settings_%d_%s" % [resolution.x, language])
			settings.close_menu()
			settings.queue_free()
			await get_tree().process_frame
			var pause: Control = Game.get("_pause_panel")
			pause.set_meta("qa_touch", true)
			Game.call("_toggle_pause")
			await get_tree().create_timer(0.3).timeout
			for button: Button in pause.get("_buttons"):
				if button.size.y / dp < 48.0:
					say("FAILED: pause action below 48dp at %s/%s" % [resolution, language])
			await shot("phone_pause_%d_%s" % [resolution.x, language])
			Game.call("_toggle_pause")
			await get_tree().process_frame
		var touch := preload("res://scripts/ui/mobile_controls.gd").new()
		touch.set_meta("qa_touch", true)
		add_child(touch)
		await get_tree().create_timer(0.2).timeout
		sqd.set("current_stage", 5)
		sqd.set("_player_seated", true)
		player.call("set_seated", true)
		Game.set_prompt("")
		await get_tree().process_frame
		await get_tree().process_frame
		if not (touch.get("_btn_interact") as Control).visible:
			say("FAILED: no touch Interact while dinner is finished and player seated")
		else:
			touch.call("_press_button", "interact")
			await get_tree().physics_frame
			touch.call("_release_button", "interact")
			if player.get("seated"):
				say("FAILED: touch Interact cannot stand after dinner")
		await shot("phone_touch_dinner_%d" % resolution.x)
		touch.queue_free()
		player.call("set_seated", false)
		sqd.set("current_stage", 0)
		await get_tree().process_frame
	_finish()

func run_notepause() -> void:
	await get_tree().create_timer(3.0).timeout
	sqd.call("_on_oven_timer_dial")
	sqd.call("show_subtitle", "Arham", "Cold dal and rice. It'll do.", 6.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var reminder: Node = null
	for note in get_tree().get_nodes_in_group("authored_notes"):
		if note.get_meta("note_id") == "fridge-reminder":
			reminder = note
	reminder.call("interact")
	await get_tree().create_timer(3.0).timeout
	if int(sqd.current_stage) != 9 or float(sqd.get("_subtitle_timer")) < 5.5:
		say("FAILED: story timer/subtitle advanced behind paused note")
	(Game.get("_note_overlay").get_node("NoteClose") as Button).pressed.emit()
	await get_tree().create_timer(3.0).timeout
	if int(sqd.current_stage) != 10:
		say("FAILED: police timer did not resume after closing note")
	var cc := preload("res://scripts/systems/captive_chapter.gd").new()
	sqd.add_child(cc)
	sqd.set("captive", cc)
	cc.setup(sqd)
	cc.prepare()
	cc.active = true
	await cc.call("_start_captive")
	var guest: Node3D = sqd.get("guest_stalker")
	guest.set_physics_process(false)
	# Park him far away first: the director's proximity grab runs every frame, so
	# placing him beside the player before the note opens catches on setup alone.
	guest.global_position = player.global_position + Vector3(40.0, 0, 0)
	await get_tree().process_frame
	var ledger: Node = null
	for note in get_tree().get_nodes_in_group("authored_notes"):
		if note.get_meta("note_id") == "guest-ledger":
			ledger = note
	if ledger == null or not bool(ledger.get("enabled")):
		say("FAILED: captive ledger note not readable at stage %d" % int(sqd.current_stage))
		_finish()
		return
	ledger.call("interact")
	await get_tree().process_frame
	if not Game.is_note_open() or not get_tree().paused:
		say("FAILED: ledger note did not take the world pause")
	var spotted_before := int(sqd.times_spotted)
	guest.global_position = player.global_position + Vector3(0.6, 0, 0)
	await get_tree().create_timer(0.6).timeout
	guest.call("_catch_player")
	await get_tree().process_frame
	if int(sqd.times_spotted) != spotted_before:
		say("FAILED: stalker caught frozen player while note reader owns pause")
	await shot("note_pause_captive")
	(Game.get("_note_overlay").get_node("NoteClose") as Button).pressed.emit()
	await get_tree().create_timer(0.3).timeout
	if Game.is_note_open() or get_tree().paused:
		say("FAILED: touch note close did not release world pause")
	# Positive control: the same grab must land once the reader is gone, otherwise
	# the blocked catch above proves nothing about the pause guard.
	guest.global_position = player.global_position + Vector3(0.6, 0, 0)
	guest.call("_catch_player")
	await get_tree().process_frame
	if int(sqd.times_spotted) == spotted_before:
		say("FAILED: control catch did not land after the note closed")
	_finish()

func run_p0language() -> void:
	await get_tree().create_timer(3.0).timeout
	var chapter := preload("res://scripts/systems/captive_chapter.gd").new()
	sqd.add_child(chapter)
	chapter.setup(sqd)
	var mesh := Node3D.new()
	chapter.add_child(mesh)
	var proxy: Node = sqd.call("_create_interactable", "P0Item", Vector3.ZERO, Vector3.ONE, "Take the bolt cutters", func() -> void: pass)
	chapter.gate_ia = sqd.call("_create_interactable", "P0Gate", Vector3.ZERO, Vector3.ONE, "Use the gate", func() -> void: pass)
	for ui_language in ["en", "ur"]:
		for subtitle_language in ["en", "ur", "off"]:
			A11y.ui_language = ui_language
			A11y.subtitle_language = subtitle_language
			chapter.items = {"cutters": {"have": false, "mesh": mesh, "ia": proxy}}
			chapter.used = {"cutters": false, "key": false, "lever": false}
			(sqd.get("_subtitle_text") as Label).text = "unchanged"
			chapter.call("_pickup", "cutters")
			var pickup := String((sqd.get("_subtitle_text") as Label).text)
			var expected := "unchanged" if subtitle_language == "off" else ('"بولٹ کٹر۔"' if subtitle_language == "ur" else '"Bolt cutters."')
			if pickup != expected:
				say("FAILED: P0 pickup ui=%s subtitles=%s got=%s" % [ui_language, subtitle_language, pickup])
			chapter.call("_use_gate")
			var gate := String((sqd.get("_subtitle_text") as Label).text)
			expected = "unchanged" if subtitle_language == "off" else ('"بولٹ کٹر ہو گیا۔ 2 باقی۔"' if subtitle_language == "ur" else '"Bolt cutters done. 2 more."')
			if gate != expected:
				say("FAILED: P0 gate ui=%s subtitles=%s got=%s" % [ui_language, subtitle_language, gate])
			say("P0 ui=%s subtitles=%s pickup=%s gate=%s" % [ui_language, subtitle_language, pickup, gate])
	_finish()

func _process_figure_watch() -> void:
	var f: Node3D = sqd.get("uncle_actor") as Node3D if is_instance_valid(sqd) else null
	if f != null and f.has_meta("treeline_figure") and f.is_visible_in_tree() and not has_meta("fig_shot"):
		set_meta("fig_shot", true)
		shot("station_figure")


func say(s: String) -> void:
	print("[C1] ", s)
	log_lines.append(s)
	if s.begins_with("FAILED:") or s.begins_with("ENDING reached=false"):
		failures.append(s)
	if s.begins_with("ENDING reached=true"):
		_saw_ending = true

func shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if DisplayServer.get_name() == "headless" or "noshots" in OS.get_cmdline_user_args():
		say("headless checkpoint " + name)
		return
	if _shot_prefix != "":
		_shot_n += 1
		name = "%s%02d_%s" % [_shot_prefix, _shot_n, name]
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	say("shot " + name)

func hold(action: String, on: bool) -> void:
	if on: Input.action_press(action)
	else: Input.action_release(action)

func face(p: Vector3) -> void:
	var d := p - player.global_position
	player.rotation.y = atan2(-d.x, -d.z)
	player.get("head").rotation.x = 0.0

## Walk with real input toward a world XZ target. Returns true if reached.
func walk_to(target: Vector3, tol := 0.35, timeout := 12.0) -> bool:
	var caught_before: int = sqd.times_spotted if is_instance_valid(sqd) else 0
	# the talk / window / bed cameras lock movement for a few seconds: a human just waits them out
	var waited := 0.0
	while player.get("cine_lock") and waited < 40.0:
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
	var t := 0.0
	var last := player.global_position
	var stuck := 0.0
	while t < timeout:
		face(target)
		hold("ui_up", true)
		hold("sprint", sprint_on)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if is_instance_valid(sqd) and sqd.times_spotted != caught_before:
			hold("ui_up", false)
			hold("sprint", false)
			say("walk interrupted by catch; replanning from recovery checkpoint")
			return false
		var d := Vector2(player.global_position.x - target.x, player.global_position.z - target.z).length()
		if d < tol:
			hold("ui_up", false)
			hold("sprint", false)
			return true
		if t > 1.0 and int(t * 10) % 10 == 0:
			if player.global_position.distance_to(last) < 0.05: stuck += 0.1
			last = player.global_position
		if stuck > 1.0:
			# a human would open a closed door that is in the way
			if prompt_now().find("Open") != -1 and prompt_now().find("Door") != -1 and prompt_now().find("Front") == -1:
				hold("ui_up", false)
				await press_interact()
				await get_tree().create_timer(1.2).timeout
				stuck = 0.0
				continue
			break
	hold("ui_up", false)
	hold("sprint", false)
	say("walk_to FAILED/stuck at %s (target %s)" % [str(player.global_position), str(target)])
	return false

func look_at_point(p: Vector3) -> void:
	var cam: Camera3D = player.get_node("Head/Camera3D")
	var d := p - cam.global_position
	player.rotation.y = atan2(-d.x, -d.z)
	var pitch := atan2(d.y, Vector2(d.x, d.z).length())
	player.set("_pitch", pitch)
	player.get("head").rotation.x = pitch

func prompt_now() -> String:
	var t = player.call("_interact_target")
	if t != null and t.has_method("get_prompt"): return t.get_prompt()
	return "(none)"

func run_porch() -> void:
	await shot("porch_00_spawn")
	var route := [Vector3(-1.5, 0.4, 2.8), Vector3(2.04, 0.4, 3.0), Vector3(2.04, 0.7, 1.4), Vector3(2.04, 1.0, 0.5), Vector3(2.04, 0.7, -0.6)]
	var i := 0
	for p in route:
		var ok: bool = await walk_to(p)
		say("waypoint %d ok=%s pos=%s floorY=%.3f onfloor=%s prompt=%s" % [i, ok, str(player.global_position), player.global_position.y, player.is_on_floor(), prompt_now()])
		await shot("porch_%02d" % (i + 1))
		i += 1
	# stand where the knock prompt should be available
	look_at_point(Vector3(2.04, 1.5, -1.7))
	await get_tree().create_timer(0.3).timeout
	say("at threshold pos=%s prompt=%s" % [str(player.global_position), prompt_now()])
	await shot("porch_door_view")
	_finish()

var _chain := false
var _catch_in_run := false
var _shot_prefix := ""
var _shot_n := 0
func _finish() -> void:
	var f := FileAccess.open(OUT + "last_run_log.txt", FileAccess.WRITE)
	f.store_string("\n".join(log_lines))
	f.close()
	if _chain:
		return
	if _mode == "full" and not _saw_ending:
		failures.append("Complete route did not reach the actual ending")
	print("[C1-RESULT] failures=", failures.size(), " actual_ending=", _saw_ending)
	get_tree().quit(0 if failures.is_empty() else 1)

# ---- Seated-pose verification: measures the REAL result and renders it ----
func run_seat() -> void:
	sqd._sit_uncle_at_table()
	player.global_position = Vector3(8.62, 0.6114, -6.89)
	player.rotation_degrees.y = 90.0
	player.set("_pitch", deg_to_rad(-4.0))
	player.get("head").rotation.x = deg_to_rad(-4.0)
	player.call("set_seated", true, sqd.PLAYER_SEATED_EYE_LOCAL_Y)
	for i in 90: await get_tree().process_frame
	var cam: Camera3D = player.get_node("Head/Camera3D")
	say("player cam world pos = %s (floor 0.6114, eye above floor %.3f)" % [str(cam.global_position), cam.global_position.y - 0.6114])
	var sk: Skeleton3D = sqd._uncle_skeleton
	for b in ["Hips","Spine2","Head","LeftUpLeg","LeftLeg","LeftFoot","LeftToeBase","RightFoot","LeftArm","LeftForeArm","LeftHand","RightHand"]:
		var w: Vector3 = sqd._bone_world_pos(sk.find_bone("mixamorig_" + b))
		say("  %s %s" % [b, str(w)])
	say("actor basis=%s rot=%s skeleton gt basis=%s" % [str(sqd.uncle_actor.global_transform.basis), str(sqd.uncle_actor.rotation_degrees), str(sk.global_transform.basis)])
	say("RightUpLeg %s RightHand %s" % [str(sqd._bone_world_pos(sk.find_bone("mixamorig_RightUpLeg"))), str(sqd._bone_world_pos(sk.find_bone("mixamorig_RightHand")))])
	var fwd: Vector3 = (sqd._bone_world_pos(sk.find_bone("mixamorig_LeftToeBase")) - sqd._bone_world_pos(sk.find_bone("mixamorig_LeftFoot")))
	say("toe-forward vector (should point +X): %s" % str(fwd))
	var head_p: Vector3 = sqd._bone_world_pos(sk.find_bone("mixamorig_Head"))
	say("distance cam->uncle head %.2f" % cam.global_position.distance_to(head_p))
	await shot("seat_aarav_view")
	# profile view of Nadeem from the south side
	var sc := Camera3D.new()
	house.add_child(sc)
	sc.global_position = Vector3(6.5, 1.7, -4.8)
	sc.look_at(Vector3(6.5, 1.6, -6.9), Vector3.UP)
	sc.current = true
	player.get_node("Head/Camera3D").current = false
	await get_tree().process_frame
	await shot("seat_profile_side")
	sc.global_position = Vector3(7.9, 2.4, -6.9)
	sc.look_at(Vector3(6.3, 1.5, -6.9), Vector3.UP)
	await shot("seat_front_high")
	_finish()

func run_stand() -> void:
	sqd.uncle_actor.global_position = Vector3(6.314, 0.6114, -6.888)
	sqd.uncle_actor.rotation_degrees = Vector3(0, 90, 0)
	await get_tree().process_frame
	sqd._capture_standing_snapshot()
	sqd._restore_standing_snapshot()
	var sk: Skeleton3D = sqd._uncle_skeleton
	say("anim playing=%s cur=%s" % [str(sqd._uncle_anim.is_playing()), sqd._uncle_anim.current_animation])
	for b in ["Hips","Head","LeftUpLeg","RightUpLeg","LeftFoot","LeftToeBase","LeftHand","RightHand"]:
		say("  %s %s" % [b, str(sqd._bone_world_pos(sk.find_bone("mixamorig_" + b)))])
	say("bone count %d, snap %d" % [sk.get_bone_count(), sqd._stand_snap.size()])
	_finish()

func run_stand2() -> void:
	sqd.uncle_actor.global_position = Vector3(6.314, 0.6114, -6.888)
	sqd.uncle_actor.rotation_degrees = Vector3(0, 90, 0)
	sqd._play_uncle_anim("guest_idle", 0.0)
	for i in 30: await get_tree().process_frame
	var sk: Skeleton3D = sqd._uncle_skeleton
	say("PLAYING anim=%s pos=%.2f" % [sqd._uncle_anim.current_animation, sqd._uncle_anim.current_animation_position])
	for b in ["Hips","Head","LeftFoot","LeftToeBase"]:
		say("  %s %s pose=%s" % [b, str(sqd._bone_world_pos(sk.find_bone("mixamorig_" + b))), str(sk.get_bone_pose(sk.find_bone("mixamorig_" + b)))])
	sqd._uncle_anim.pause()
	say("hips pose after pause %s rest %s" % [str(sk.get_bone_pose_position(sk.find_bone("mixamorig_Hips"))), str(sk.get_bone_rest(sk.find_bone("mixamorig_Hips")))])
	_finish()

func run_tracks() -> void:
	for nm in ["guest_idle", "guest_walk"]:
		var packed: PackedScene = load("res://assets/animations/%s.glb" % nm)
		var inst := packed.instantiate()
		var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
		for an in ap.get_animation_list():
			var a: Animation = ap.get_animation(an)
			say("%s / %s len=%.2f tracks=%d" % [nm, an, a.length, a.get_track_count()])
			for t in a.get_track_count():
				if a.track_get_type(t) == Animation.TYPE_POSITION_3D and a.track_get_key_count(t) > 0:
					var path := str(a.track_get_path(t))
					if "Hips" in path or "hips" in path:
						say("   hips track %s keys=%d first=%s last=%s" % [path, a.track_get_key_count(t), str(a.track_get_key_value(t, 0)), str(a.track_get_key_value(t, a.track_get_key_count(t) - 1))])
		inst.free()
	_finish()

func run_foyer() -> void:
	sqd._play_uncle_anim("guest_idle", 0.0)
	var a: Node3D = sqd.uncle_actor
	a.global_position = Vector3(2.04, 0.704, -2.2)
	a.rotation_degrees = Vector3(0, 0, 0)
	if sqd.front_door: sqd.front_door.call("open")
	player.global_position = Vector3(2.04, 0.73, 0.1)
	await get_tree().create_timer(2.0).timeout
	look_at_point(Vector3(2.04, 1.9, -2.2))
	await get_tree().create_timer(0.3).timeout
	await shot("foyer_uncle_idle_front")
	var sk: Skeleton3D = sqd._uncle_skeleton
	say("hips %s head %s foot %s" % [str(sqd._bone_world_pos(sk.find_bone("mixamorig_Hips"))), str(sqd._bone_world_pos(sk.find_bone("mixamorig_Head"))), str(sqd._bone_world_pos(sk.find_bone("mixamorig_LeftFoot")))])
	_finish()

func run_facing() -> void:
	var sk: Skeleton3D = sqd._uncle_skeleton
	sqd._play_uncle_anim("guest_idle", 0.0)
	for yaw in [0.0, 90.0]:
		sqd.uncle_actor.global_position = Vector3(6.314, 0.6114, -6.888)
		sqd.uncle_actor.rotation_degrees = Vector3(0, yaw, 0)
		for i in 10: await get_tree().process_frame
		var L: Vector3 = sqd._bone_world_pos(sk.find_bone("mixamorig_LeftUpLeg"))
		var R: Vector3 = sqd._bone_world_pos(sk.find_bone("mixamorig_RightUpLeg"))
		var toe: Vector3 = sqd._bone_world_pos(sk.find_bone("mixamorig_LeftToeBase")) - sqd._bone_world_pos(sk.find_bone("mixamorig_LeftFoot"))
		var h: Vector3 = sqd._bone_world_pos(sk.find_bone("mixamorig_Head"))
		say("yaw %d: Lhip-Rhip=%s toe_dir=%s head=%s" % [yaw, str(L - R), str(toe), str(h)])
	_finish()

# ---- HUD tests: objective fade/TAB recall, repeated updates, subtitle fit at several window sizes ----
func _rect_ok(c: Control, vp: Vector2) -> String:
	var r := c.get_global_rect()
	var inside := r.position.x >= -0.5 and r.position.y >= -0.5 and r.end.x <= vp.x + 0.5 and r.end.y <= vp.y + 0.5
	return "%s rect=%s inside=%s" % [c.name, str(r), str(inside)]

func _press_tab() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_TAB
	ev.physical_keycode = KEY_TAB
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	ev = InputEventKey.new()
	ev.keycode = KEY_TAB
	ev.physical_keycode = KEY_TAB
	ev.pressed = false
	Input.parse_input_event(ev)
	await get_tree().process_frame

func run_hud() -> void:
	var win := get_window()
	win.mode = Window.MODE_WINDOWED
	win.borderless = false
	var long_obj := "Enter the house and follow Uncle Nadeem to the dining room, then take your seat at the table when he gestures."
	var long_sub := "Good. You need good food. Long drive from the station. Try the mutton salan, made with Dadi's spice blend, and have some more rice."
	for sz in [Vector2i(1280, 720), Vector2i(960, 540), Vector2i(800, 450), Vector2i(640, 360)]:
		win.size = sz
		win.content_scale_size = sz   # emulate a genuinely smaller layout viewport
		for i in 8: await get_tree().process_frame
		var vp := Vector2(get_viewport().get_visible_rect().size)
		sqd.set_objective(long_obj)
		sqd.show_subtitle("Uncle Nadeem", long_sub, 6.0)
		for i in 12: await get_tree().process_frame
		say("viewport %s" % str(vp))
		say("  " + _rect_ok(sqd._obj_container, vp))
		say("  " + _rect_ok(sqd._subtitle_container, vp))
		await shot("hud_%dx%d" % [sz.x, sz.y])
	# --- fade timing ---
	win.size = Vector2i(1280, 720)
	win.content_scale_size = Vector2i(1280, 720)
	for i in 8: await get_tree().process_frame
	sqd.set_objective("First objective")
	await get_tree().create_timer(1.0).timeout
	say("t+1s alpha=%.2f (expect ~1)" % sqd._obj_container.modulate.a)
	await get_tree().create_timer(5.5).timeout
	say("t+6.5s alpha=%.2f (expect 0 after auto-fade)" % sqd._obj_container.modulate.a)
	await _press_tab()
	await get_tree().create_timer(0.6).timeout
	say("TAB recall alpha=%.2f (expect ~1)" % sqd._obj_container.modulate.a)
	await get_tree().create_timer(6.5).timeout
	say("TAB recall auto-fades: alpha=%.2f (expect 0)" % sqd._obj_container.modulate.a)
	# repeated updates must not flicker / get stuck
	for n in 6:
		sqd.set_objective("Objective update %d" % n)
		await get_tree().create_timer(0.25).timeout
	say("after 6 rapid updates alpha=%.2f (expect ~1)" % sqd._obj_container.modulate.a)
	await get_tree().create_timer(6.5).timeout
	say("after rapid updates settle alpha=%.2f (expect 0)" % sqd._obj_container.modulate.a)
	await _press_tab()
	await get_tree().create_timer(0.5).timeout
	await _press_tab()
	await get_tree().create_timer(0.5).timeout
	say("TAB twice (show then dismiss) alpha=%.2f (expect 0)" % sqd._obj_container.modulate.a)
	sqd.set_objective("New objective after manual TAB use")
	await get_tree().create_timer(0.6).timeout
	say("new objective after TAB use alpha=%.2f (expect ~1)" % sqd._obj_container.modulate.a)
	await get_tree().create_timer(6.5).timeout
	say("...and still auto-fades alpha=%.2f (expect 0)" % sqd._obj_container.modulate.a)
	_finish()

func run_porchfloor() -> void:
	if sqd.front_door: sqd.front_door.call("open")
	await get_tree().create_timer(1.5).timeout
	for z in [1.5, 0.9, 0.5, 0.15]:
		player.global_position = Vector3(2.04, 1.3 if z > 0.3 else 0.9, z)
		player.velocity = Vector3.ZERO
		for i in 20: await get_tree().physics_frame
		look_at_point(Vector3(2.04, 0.75, z - 1.6))
		await get_tree().create_timer(0.2).timeout
		say("z=%.2f settled at %s onfloor=%s" % [z, str(player.global_position), str(player.is_on_floor())])
		await shot("porchfloor_z%03d" % int(z * 100))
	_finish()

# Visual-vs-collision floor check: vertical ray against the actual render triangles.
func _visual_hits(x: float, z: float) -> Array:
	var hits: Array = []
	var o := Vector3(x, 5.0, z)
	var d := Vector3.DOWN
	for m in house.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null: continue
		var wa: AABB = mi.global_transform * mi.get_aabb()
		if x < wa.position.x or x > wa.end.x or z < wa.position.z or z > wa.end.z: continue
		if wa.size.x > 30 or wa.size.z > 30: continue
		var f := mi.mesh.get_faces()
		var gt := mi.global_transform
		var i := 0
		while i + 2 < f.size():
			var h = Geometry3D.ray_intersects_triangle(o, d, gt * f[i], gt * f[i + 1], gt * f[i + 2])
			if h != null and h.y < 2.2 and h.y > 0.2:
				hits.append([snappedf(h.y, 0.001), mi.name])
			i += 3
	hits.sort_custom(func(a, b): return a[0] > b[0])
	return hits

func run_visfloor() -> void:
	for z in [2.6, 2.2, 2.0, 1.8, 1.6, 1.4, 1.0, 0.5, 0.3, 0.0, -0.5]:
		var h := _visual_hits(2.04, z)
		var col: Dictionary = house.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(2.04, 1.9, z), Vector3(2.04, -1, z), 1))
		say("z=%.1f collision=%s visual(top3)=%s" % [z, str(snappedf(col.position.y, 0.001)) if not col.is_empty() else "-", str(h.slice(0, 3))])
	_finish()

# ---- Full natural playthrough of Scenes 2-3: real walking, real E presses, real story timers ----
func press_interact() -> void:
	# A genuine input event (same path as a real keypress), not just action state.
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var up := InputEventAction.new()
	up.action = "interact"
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().physics_frame

func stage_name() -> String:
	return str(sqd.StoryStage.keys()[sqd.current_stage])

func run_story() -> void:
	say("start stage=%s uncle_vis=%s" % [stage_name(), str(sqd.uncle_actor.visible)])
	# Walk around the physical parked sedan's front bumper.
	var route := [Vector3(-3.2, 0.4, 1.0), Vector3(-0.2, 0.4, 1.0), Vector3(2.04, 0.7, 1.4), Vector3(2.04, 0.74, 0.0)]
	for p in route:
		var ok: bool = await walk_to(p)
		say("  reached %s ok=%s y=%.3f onfloor=%s prompt=%s" % [str(p), ok, player.global_position.y, player.is_on_floor(), prompt_now()])
	look_at_point(Vector3(2.04, 1.5, -1.7))
	await get_tree().create_timer(0.3).timeout
	say("at door prompt=[%s] (expect Knock, not Open Front Door)" % prompt_now())
	await shot("story_01_at_door")
	await press_interact()
	say("pressed E -> stage=%s" % stage_name())
	var t := 0.0
	while not sqd._door_is_open and t < 15.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	say("door open after %.1fs stage=%s" % [t, stage_name()])
	await get_tree().create_timer(1.2).timeout
	look_at_point(Vector3(2.04, 1.6, -2.2))
	await shot("story_02_door_open_uncle")
	say("uncle visible=%s pos=%s" % [str(sqd.uncle_actor.visible), str(sqd.uncle_actor.global_position)])
	# walk in through the doorway
	for p in [Vector3(2.04, 0.73, -0.8), Vector3(2.7, 0.7, -2.6), Vector3(3.0, 0.7, -3.4)]:
		var ok2: bool = await walk_to(p, 0.4, 8.0)
		say("  walked to %s ok=%s y=%.3f" % [str(p), ok2, player.global_position.y])
		if p.z < -2.0: await shot("story_03_foyer")
	t = 0.0
	while sqd.current_stage != sqd.StoryStage.WAIT_FOR_DINNER_SEATING and t < 5.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	say("stage=%s uncle yaw=%.0f" % [stage_name(), sqd.uncle_actor.rotation_degrees.y])
	# Uncle walks to the table on his own tween
	var wait := 0.0
	while not sqd._uncle_is_seated and wait < 20.0:
		await get_tree().create_timer(0.5).timeout
		wait += 0.5
		if int(wait * 2) % 4 == 0:
			say("   uncle at %s yaw=%.0f floor_ok" % [str(sqd.uncle_actor.global_position), sqd.uncle_actor.rotation_degrees.y])
	say("uncle seated=%s after %.1fs stage=%s" % [str(sqd._uncle_is_seated), wait, stage_name()])
	# player follows to the chair using real walking
	var okp: bool = await walk_via(Vector3(8.95, 0.65, -6.0))
	say("  walk_via chair approach ok=%s pos=%s" % [str(okp), str(player.global_position)])
	look_at_point(Vector3(8.58, 1.5, -6.9))
	await get_tree().create_timer(0.3).timeout
	say("chair prompt=[%s] chair_enabled=%s" % [prompt_now(), str(sqd.chair_interactable.get_meta("enabled"))])
	await shot("story_04_at_chair")
	await press_interact()
	await get_tree().create_timer(1.5).timeout
	say("after E stage=%s player seated=%s cam y=%.3f" % [stage_name(), str(player.get("seated")), player.get_node("Head/Camera3D").global_position.y])
	await shot("story_05_seated_dinner")
	# try to walk away while seated: must stay put
	var p0 := player.global_position
	hold("ui_up", true)
	await get_tree().create_timer(1.0).timeout
	hold("ui_up", false)
	say("walk attempt while seated moved %.3f m (expect 0)" % player.global_position.distance_to(p0))
	# watch dinner dialogue with gestures
	await get_tree().create_timer(9.0).timeout
	await shot("story_06_dinner_line")
	await get_tree().create_timer(12.0).timeout
	await shot("story_07_dinner_serve")
	var cam: Camera3D = player.get_node("Head/Camera3D")
	say("seated eye world y=%.3f (floor 0.6114 -> %.3f above floor)" % [cam.global_position.y, cam.global_position.y - 0.6114])
	var w2 := 0.0
	while sqd.current_stage != sqd.StoryStage.DINNER_FINISHED and w2 < 150.0:
		await get_tree().create_timer(0.5).timeout
		w2 += 0.5
	say("stage=%s after extra %.1fs; stand-up prompt=[%s]" % [stage_name(), w2, prompt_now()])
	await press_interact()
	await get_tree().create_timer(2.5).timeout
	say("after E: stage=%s seated=%s head local y=%.2f" % [stage_name(), str(player.get("seated")), player.get_node("Head").position.y])
	hold("ui_up", true)
	await get_tree().create_timer(1.2).timeout
	hold("ui_up", false)
	say("player can walk again: moved from seat? pos=%s" % str(player.global_position))
	_finish()

# ---- Grid BFS over real collision, so "natural" walking can navigate furniture/walls like a human would ----
func _floor_at(x: float, z: float, y_hint: float) -> float:
	var ss: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	var r := PhysicsRayQueryParameters3D.create(Vector3(x, y_hint + 0.6, z), Vector3(x, y_hint - 0.8, z), 1)
	var h := ss.intersect_ray(r)
	return h.position.y if not h.is_empty() else NAN

var check_edges := true
var cap_h := 1.3   # planner capsule height (the captive-house test raises it to 1.7: beams at ~1.5 m)
func _cell_free(x: float, z: float, y_hint: float) -> bool:
	var fy := _floor_at(x, z, y_hint)
	if is_nan(fy) or absf(fy - y_hint) > 0.35: return false
	var ss: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.27
	cap.height = cap_h
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, Vector3(x, fy + 0.15 + cap_h * 0.5 + 0.05, z))
	q.collision_mask = 1
	return ss.intersect_shape(q, 1).is_empty()

func _cell_floor(x: float, z: float, hint: float) -> float:
	var fy := _floor_at(x, z, hint)
	if is_nan(fy) or absf(fy - hint) > 0.35: return NAN
	var ss: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.27
	cap.height = cap_h
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, Vector3(x, fy + 0.15 + cap_h * 0.5 + 0.05, z))
	q.collision_mask = 1
	return NAN if not ss.intersect_shape(q, 1).is_empty() else fy

## Multi-level BFS: each cell remembers its own floor height, so stairs/ramps (<=0.35 m per 0.3 m cell) work.
func plan_path(a: Vector3, b: Vector3, step := 0.3) -> Array:
	var key := func(p: Vector2i) -> int: return p.x * 100000 + p.y
	var start := Vector2i(roundi(a.x / step), roundi(a.z / step))
	var goal := Vector2i(roundi(b.x / step), roundi(b.z / step))
	var ys := {key.call(start): a.y}
	var came := {key.call(start): start}
	var q: Array[Vector2i] = [start]
	var found := false
	var qi := 0
	while qi < q.size() and q.size() < 200000:
		var c := q[qi]; qi += 1
		var cy: float = ys[key.call(c)]
		if max(absi(c.x - goal.x), absi(c.y - goal.y)) <= 2 and absf(cy - b.y) < 1.2:
			goal = c; found = true; break
		for d in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1), Vector2i(1,1), Vector2i(1,-1), Vector2i(-1,1), Vector2i(-1,-1)]:
			var n: Vector2i = c + d
			var k: int = key.call(n)
			if came.has(k): continue
			var fy := _cell_floor(n.x * step, n.y * step, cy)
			if is_nan(fy): continue
			if check_edges:
				# thin walls between two free cells (the abandoned house): need a clear line at knee/hip/head height
				var ss2: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
				var edge_blocked := false
				for hh in [0.35, 0.95, 1.55]:
					var rq := PhysicsRayQueryParameters3D.create(Vector3(c.x * step, cy + hh, c.y * step), Vector3(n.x * step, fy + hh, n.y * step), 1)
					if not ss2.intersect_ray(rq).is_empty():
						edge_blocked = true
						break
				if edge_blocked: continue
			came[k] = c
			ys[k] = fy
			q.append(n)
	if not found: return []
	var path: Array = []
	var cur := goal
	while cur != start:
		path.append(Vector3(cur.x * step, ys[key.call(cur)], cur.y * step))
		cur = came[key.call(cur)]
	path.reverse()
	var thin: Array = []
	for i in path.size():
		if i % (2 if check_edges else 3) == (1 if check_edges else 2) or i == path.size() - 1: thin.append(path[i])
	return thin

func walk_via(target: Vector3, tol := 0.4) -> bool:
	# floor changes: use the real stairs like a player would (12 Briar Lane only - the captive house has ramps that the
	# multi-level BFS walks by itself; it sits ~350 m away)
	var main_house := absf(player.global_position.x) < 60.0 and absf(target.x) < 60.0
	if not main_house:
		pass
	elif player.global_position.y > 2.8 and target.y < 2.0:
		var okd: bool = await use_stairs(false)
		if not okd: return false
	elif player.global_position.y < 2.0 and target.y > 2.8:
		var oku: bool = await use_stairs(true)
		if not oku: return false
	var wp := plan_path(player.global_position, target)
	if wp.is_empty():
		say("plan_path: NO ROUTE from %s to %s" % [str(player.global_position), str(target)])
		return false
	for p in wp:
		var ok: bool = await walk_to(p, 0.35, 6.0)
		if not ok: return false
	await walk_to(target, 0.2, 3.0)   # BFS stops within 2 cells of the goal; finish the last stretch for real
	return true

func run_chairray() -> void:
	sqd.chair_interactable.call("set_enabled", true)
	for spot in [Vector3(8.74, 0.648, -5.8), Vector3(7.9, 0.61, -8.0), Vector3(9.2, 0.61, -7.6)]:
		player.global_position = spot
		await get_tree().physics_frame
		for tgt in [Vector3(8.58, 1.5, -6.9), Vector3(8.58, 1.1, -6.9), Vector3(8.58, 2.0, -6.9)]:
			look_at_point(tgt)
			await get_tree().physics_frame
			await get_tree().physics_frame
			var ray: RayCast3D = player.interact_ray
			ray.force_raycast_update()
			var col = ray.get_collider()
			say("spot %s look %s -> collider=%s layer=%s point=%s prompt=%s" % [str(spot), str(tgt), str(col.name) if col else "none", str(col.collision_layer) if col else "-", str(ray.get_collision_point()), prompt_now()])
	_finish()

func run_arms() -> void:
	var arms = player.get("arms")
	say("arms node=%s visible=%s flashlight_on=%s held=%s" % [str(arms), str(arms.visible) if arms else "-", str(player.get("flashlight_on")), str(player.get("held_item_id"))])
	var cam: Camera3D = player.get_node("Head/Camera3D")
	say("camera world pos=%s fov=%.0f near=%.3f" % [str(cam.global_position), cam.fov, cam.near])
	if arms:
		var bb := AABB()
		for m in arms.find_children("*", "MeshInstance3D", true, false):
			var a: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
			bb = a if bb.size == Vector3.ZERO else bb.merge(a)
		say("arms world AABB=%s (cam local: %s)" % [str(bb), str(cam.global_transform.affine_inverse() * bb.get_center())])
	await shot("arms_check_spawn")
	if arms:
		arms.visible = true
		player.call("_play_arms_clip", "guard_idle" if player.get("_arms_anim") and player.get("_arms_anim").has_animation("guard_idle") else "relax", 0.0)
		for i in 30: await get_tree().process_frame
		await shot("arms_visible_forced")
	_finish()

func run_porchlook() -> void:
	player.global_position = Vector3(2.04, 0.75, 1.0)
	look_at_point(Vector3(2.04, 1.6, -0.5))
	await get_tree().create_timer(0.5).timeout
	await shot("porch_lit_door")
	player.global_position = Vector3(1.0, 0.4, 3.4)
	look_at_point(Vector3(2.04, 1.8, 0.0))
	await get_tree().create_timer(0.4).timeout
	await shot("porch_lit_approach")
	_finish()

# ---- Audio: verify the voice duck actually moves Music/Ambient buses and that peaks stay below 0 dBFS ----
func run_audio() -> void:
	var music := AudioServer.get_bus_index("Music")
	var master := 0
	for i in 30: await get_tree().process_frame
	var base_m := AudioServer.get_bus_volume_db(music)
	say("baseline Music=%.2f dB; ambience player vol=%.1f bus=%s playing=%s; sfx bus=%s voice bus=%s" % [base_m, sqd._audio_ambience.volume_db, sqd._audio_ambience.bus, str(sqd._audio_ambience.playing), sqd._audio_sfx.bus, sqd._audio_dialogue.bus])
	var peak := -99.0
	var t0 := Time.get_ticks_msec()
	# two lines back-to-back: the second must queue, not cut the first
	var l1: float = sqd._play_voice_line("res://assets/audio/voice/uncle_dinner_line1.wav", "Uncle Nadeem", "Eat, eat beta.", 6.2)
	sqd._play_voice_line("res://assets/audio/voice/aarav_dinner_line1.wav", "Arham", "She is doing well.", 3.0)
	say("line1 real length=%.2fs; queue size right after 2nd request=%d (expect 1)" % [l1, sqd._voice_queue.size()])
	var seen_second := false
	for i in 1500:
		await get_tree().process_frame
		peak = maxf(peak, maxf(AudioServer.get_bus_peak_volume_left_db(master, 0), AudioServer.get_bus_peak_volume_right_db(master, 0)))
		if i == 60:
			say("during voice: Music %.2f dB (duck %.2f), ambience player %.2f dB, voice playing=%s" % [AudioServer.get_bus_volume_db(music), AudioServer.get_bus_volume_db(music) - base_m, sqd._audio_ambience.volume_db, str(sqd._audio_dialogue.playing)])
		if not seen_second and sqd._voice_queue.is_empty() and (Time.get_ticks_msec() - t0) / 1000.0 > l1:
			seen_second = true
			say("second line started at %.2fs after first (first length %.2fs)" % [(Time.get_ticks_msec() - t0) / 1000.0, l1])
		if seen_second and not sqd._audio_dialogue.playing: break
	say("master peak = %.2f dBFS (must be < 0)" % peak)
	await get_tree().create_timer(2.0).timeout
	say("after voices: Music=%.2f dB, ambience player %.2f dB (should be back to baseline)" % [AudioServer.get_bus_volume_db(music), sqd._audio_ambience.volume_db])
	_finish()

func run_voicelen() -> void:
	var names := ["uncle_knock_response","uncle_door_greeting","aarav_door_reply","uncle_dinner_ready","uncle_dinner_line1","aarav_dinner_line1","uncle_dinner_line2","uncle_dinner_line3","uncle_dinner_finish","uncle_tv_line1","uncle_tv_react","tv_news_bulletin","uncle_bedtime"]
	for n in names:
		var mp3 := "res://assets/audio/voice/%s.mp3" % n
		var wav := "res://assets/audio/voice/%s.wav" % n
		var a: AudioStream = load(mp3) if ResourceLoader.exists(mp3) else null
		var b: AudioStream = load(wav) if ResourceLoader.exists(wav) else null
		say("%s mp3=%.2fs wav=%.2fs" % [n, a.get_length() if a else -1.0, b.get_length() if b else -1.0])
	_finish()

func run_dinner() -> void:
	sqd.current_stage = sqd.StoryStage.WAIT_FOR_DINNER_SEATING
	sqd._sit_uncle_at_table()
	var t0 := Time.get_ticks_msec()
	# [100x plan, item 1] `window`: Noor saw the man in the gable window on arrival - log the subtitles, no shots
	var skiptest := "skiptest" in OS.get_cmdline_user_args()
	var lines_only := "window" in OS.get_cmdline_user_args() or skiptest
	var skip_shot := false
	if lines_only:
		Engine.set_meta("saw_window_figure", true)
	var last_sub := ""
	sqd.advance_to_dinner()
	var t := 0.0
	while sqd.current_stage != sqd.StoryStage.DINNER_FINISHED and t < 90.0:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
		if lines_only:
			var st: Label = sqd.get("_subtitle_text") as Label
			if st != null and st.text != last_sub:
				last_sub = st.text
				say("[DINNER] t=%.1f %s: %s" % [t, (sqd.get("_subtitle_speaker") as Label).text, last_sub])
				if skiptest and last_sub != "":
					await get_tree().create_timer(0.6).timeout
					var sb: Button = sqd.get("_skip_btn")
					say("[DINNER] skip button visible=%s at=%s" % [str(sb.visible), str(sb.position.snapped(Vector2.ONE))])
					if not skip_shot:
						skip_shot = true
						await shot("skip_button")
					sqd.call("skip_line")
					t += 0.6
			continue
		if int(t) % 8 == 0 and t - int(t) < 0.1:
			await shot("dinner_t%02d" % int(t))
	say("DINNER_FINISHED after %.1fs" % ((Time.get_ticks_msec() - t0) / 1000.0))
	_finish()

func run_doortarget() -> void:
	var door: Node = sqd.front_door
	door.set("enabled", true)
	sqd.knock_interactable.call("set_enabled", false)
	player.global_position = Vector3(2.49, 0.45, -0.6)
	var cam: Camera3D = player.get_node("Head/Camera3D")
	cam.look_at(Vector3(2.49, 1.6, -1.66), Vector3.UP)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var ray: RayCast3D = player.interact_ray
	ray.force_raycast_update()
	say("door=%s enabled=%s open=%s | ray collider=%s | target=%s" % [str(door), str(door.get("enabled")), str(door.get("is_open")), str(ray.get_collider()), str(player._interact_target())])
	say("door gpos=%s player floor y=%.2f cam y=%.2f" % [str(door.global_position), player.global_position.y, cam.global_position.y])
	_finish()

func run_door8() -> void:
	var hm = house.find_child("HouseModel", true, false)
	var dmesh = hm.find_child("Door_008", true, false) as MeshInstance3D
	var hdoor = dmesh.find_child("HouseDoor", true, false)
	var col = hdoor.find_child("DoorCollision", true, false) as CollisionShape3D
	var c: Vector3 = col.global_position
	say("door center %s mesh %s open=%s enabled=%s locked=%s layer=%d" % [str(c), str(dmesh.global_position), str(hdoor.get("is_open")), str(hdoor.get("enabled")), str(hdoor.get("locked")), hdoor.collision_layer])
	for off in [Vector3(1.2,0,0), Vector3(-1.2,0,0), Vector3(0,0,1.2), Vector3(0,0,-1.2)]:
		var spot: Vector3 = c + off
		var fy := _floor_at(spot.x, spot.z, 0.7)
		player.global_position = Vector3(spot.x, fy if not is_nan(fy) else 0.7, spot.z)
		await get_tree().physics_frame
		look_at_point(c)
		await get_tree().physics_frame
		await get_tree().physics_frame
		player.interact_ray.force_raycast_update()
		say("off %s floor %s ray=%s target=%s prompt=%s" % [str(off), str(fy), str(player.interact_ray.get_collider()), str(player._interact_target()), prompt_now()])
	_finish()

func run_cutters() -> void:
	var n := house.find_child("ChainCutters", true, false)
	say("cutters %s at %s class=%s layer=%s" % [str(n), str(n.global_position) if n else "-", n.get_class() if n else "-", str(n.collision_layer) if n else "-"])
	_finish()

func run_pickups() -> void:
	var all := house.find_children("*", "StaticBody3D", true, false)
	for n in all:
		if n.has_method("get_prompt") and str(n.call("get_prompt")).begins_with("Pick up"):
			say("pickup %s at %s enabled=%s prompt=%s" % [n.name, str(n.global_position), str(n.get("enabled")), n.call("get_prompt") if n.has_method("get_prompt") else ""])
	_finish()

# ======================= PHASE C.2: post-dinner replay =======================
var _mon_on := false
var _mon_log := {"samples": 0, "max_dy": 0.0, "clip": [], "worst": []}

func _monitor_uncle() -> void:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.22
	cap.height = 1.2
	var ss: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	while _mon_on:
		await get_tree().create_timer(0.1).timeout
		var a: Node3D = sqd.uncle_actor
		if a == null or not a.visible or sqd._uncle_is_seated: continue
		var p := a.global_position
		var r := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), p + Vector3(0, -1.5, 0), 1)
		var h := ss.intersect_ray(r)
		_mon_log.samples += 1
		if not h.is_empty():
			_mon_log.max_dy = maxf(_mon_log.max_dy, absf(p.y - h.position.y))
			if absf(p.y - h.position.y) > 0.3 and _mon_log.has("worst") and _mon_log.worst.size() < 40:
				_mon_log.worst.append("%s dy=%.2f" % [str(p.snapped(Vector3(0.01,0.01,0.01))), p.y - h.position.y])
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.collision_mask = 1
		q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.95, 0))
		if not ss.intersect_shape(q, 1).is_empty() and _mon_log.clip.size() < 6:
			_mon_log.clip.append(p)

func mon_report(tag: String) -> void:
	say("[%s] uncle samples=%d max |y-floor|=%.2f clip_samples=%s" % [tag, _mon_log.samples, _mon_log.max_dy, str(_mon_log.clip)])
	say("   worst: %s" % str(_mon_log.worst))
	_mon_log = {"samples": 0, "max_dy": 0.0, "clip": [], "worst": []}

func wait_stage(st: int, timeout: float) -> bool:
	var t := 0.0
	while sqd.current_stage != st and t < timeout:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	say("  stage -> %s after %.1fs (wanted %s)" % [stage_name(), t, str(sqd.StoryStage.keys()[st])])
	if sqd.current_stage != st:
		failures.append("Timed out waiting for story stage %s" % str(st))
	return sqd.current_stage == st

func aim_and_press(target: Vector3, expect_prompt: String) -> bool:
	look_at_point(target)
	await get_tree().create_timer(0.25).timeout
	var pr := prompt_now()
	say("  prompt=[%s] expected~[%s] pos=%s" % [pr, expect_prompt, str(player.global_position)])
	if pr.find(expect_prompt) == -1: return false
	await press_interact()
	return true

func run_post() -> void:
	_mon_on = true
	_monitor_uncle()
	sqd.current_stage = sqd.StoryStage.WAIT_FOR_DINNER_SEATING
	sqd._sit_uncle_at_table()
	sqd.chair_interactable.call("set_enabled", true)
	player.global_position = Vector3(5.2, 0.62, -6.0)
	say("== SCENE 3: dinner (setup: stage/uncle seated by director, player walks for real)")
	var okp: bool = await walk_via(Vector3(8.95, 0.65, -6.0))
	var ok1: bool = await aim_and_press(Vector3(8.58, 1.5, -6.9), "Sit Down")
	say("seated=%s" % str(player.get("seated")))
	await wait_stage(sqd.StoryStage.DINNER_FINISHED, 90.0)
	await shot("post_01_dinner_finished")
	await press_interact()
	await _post_from_tv()

func _post_from_tv() -> void:
	say("== SCENE 4: TV")
	await wait_stage(sqd.StoryStage.TV_EVENING, 5.0)
	await get_tree().create_timer(4.0).timeout
	await shot("post_02_uncle_waits_by_sofa")
	# he waits for the player to sit: walk to the sofa and sit (real reach + interact)
	var sofa_wait := 0.0
	while sqd.get("sofa_interactable") == null and sofa_wait < 20.0:
		await get_tree().create_timer(0.5).timeout
		sofa_wait += 0.5
	var oks: bool = await reach_and_press(sqd.get("sofa_interactable"), "Sofa", "sofa")
	say("  sat on the sofa ok=%s uncle seated=%s" % [str(oks), str(sqd.get("_uncle_is_seated"))])
	if not oks and sqd.get("sofa_interactable") != null:
		sqd.call("_on_player_sit_sofa")
	await get_tree().create_timer(3.0).timeout
	await shot("post_02b_both_on_sofa")
	await get_tree().create_timer(10.0).timeout
	await shot("post_03_tv_bulletin")
	await wait_stage(sqd.StoryStage.UNCLE_BEDTIME, 60.0)
	await shot("post_04_bedtime_start")
	await wait_stage(sqd.StoryStage.KITCHEN_HUNGER, 40.0)
	mon_report("uncle TV+bedtime")
	say("uncle visible after going upstairs=%s pos=%s" % [str(sqd.uncle_actor.visible), str(sqd.uncle_actor.global_position)])
	await shot("post_05_kitchen_hunger")
	say("== SCENE 5: kitchen")
	var okk: bool = await walk_via(Vector3(7.3, 0.62, -9.25))
	say("  walk to fridge ok=%s pos=%s" % [str(okk), str(player.global_position)])
	var f1: bool = await aim_and_press(Vector3(8.45, 1.7, -9.25), "Take Leftovers")
	await get_tree().create_timer(3.6).timeout   # the fridge opens, the bowl is seen, then the cut
	await shot("post_06_fridge")
	var f2: bool = sqd._has_food_container
	var okv: bool = await walk_via(Vector3(7.9, 0.62, -9.4))
	var f3 := false
	for step in 5:   # open, put the bowl in, close, start (one press each)
		if sqd.micro_state == 4:
			break
		f3 = await aim_and_press(Vector3(8.74, 1.8, -10.54), "the")
		await get_tree().create_timer(1.0).timeout
	var f4: bool = sqd.micro_state == 4
	say("  fridge=%s food=%s oven_walk=%s oven=%s dial=%s stage=%s" % [str(f1), str(f2), str(okv), str(f3), str(f4), stage_name()])
	say("== SCENE 6: police")
	await wait_stage(sqd.StoryStage.POLICE_ENCOUNTER, 10.0)
	await shot("post_07_police_knock")
	sqd.knock_interactable.call("set_enabled", false)
	var kw := 0.0
	while not sqd.police_door_interactable.get_meta("enabled", false) and kw < 30.0:   # the officer must reach the door and knock first
		await get_tree().create_timer(0.5).timeout
		kw += 0.5
	say("  officer knocked after %.1fs (police door enabled=%s)" % [kw, str(sqd.police_door_interactable.get_meta("enabled", false))])
	var okd: bool = await walk_via(Vector3(2.04, 0.70, -2.6))
	say("  walk to front door ok=%s pos=%s" % [str(okd), str(player.global_position)])
	var d1: bool = await aim_and_press(Vector3(2.04, 1.4, -1.7), "Open Front Door")
	for retry in 3:
		await get_tree().create_timer(1.5).timeout
		if bool(sqd.front_door.get("is_open")):
			break
		say("  police door still closed (cine_lock=%s ui_open=%s frozen=%s): pressing again" % [str(player.get("cine_lock")), str(Game.is_ui_open()), str(player.get("_freeze_timer"))])
		d1 = await aim_and_press(Vector3(2.04, 1.4, -1.7), "Open Front Door")
	await get_tree().create_timer(1.5).timeout
	await shot("post_08_police_door_open")
	say("  officer at %s visible=%s (floor ~0.72)" % [str(sqd.officer_actor.global_position), str(sqd.officer_actor.visible)])
	var w := 0.0
	while not sqd.deadbolt_interactable.get_meta("enabled", false) and w < 90.0:
		await get_tree().create_timer(0.5).timeout
		w += 0.5
	say("  police dialogue done after %.1fs (deadbolt enabled=%s) voice queue=%d" % [w, str(sqd.deadbolt_interactable.get_meta("enabled", false)), sqd._voice_queue.size()])
	await get_tree().create_timer(3.8).timeout
	await shot("post_09_officer_left")
	var d2: bool = await aim_and_press(Vector3(2.04, 1.4, -1.7), "Deadbolt")
	say("  deadbolt pressed=%s stage=%s door open=%s" % [str(d2), stage_name(), str(sqd.front_door.get("is_open"))])
	await get_tree().create_timer(2.0).timeout
	var okr: bool = await walk_via(Vector3(7.9, 0.62, -9.4))
	var mw := 0.0
	while sqd.micro_state < 5 and mw < 60.0:   # the microwave countdown (30 s) must finish
		await get_tree().create_timer(0.5).timeout
		mw += 0.5
	if sqd.micro_state == 5:
		await aim_and_press(Vector3(8.74, 1.8, -10.54), "Open")
		await get_tree().create_timer(0.8).timeout
	var r1: bool = await aim_and_press(Vector3(8.74, 1.8, -10.54), "Take the Heated")
	var fc_wait := 0.0
	while not is_instance_valid(sqd.get("_food_choice")) and sqd.current_stage < sqd.StoryStage.OVEN_RETRIEVED and fc_wait < 5.0:
		await get_tree().create_timer(0.1).timeout
		fc_wait += 0.1
	if is_instance_valid(sqd.get("_food_choice")) and sqd.has_method("_choose_food"):
		sqd.call("_choose_food", true)
	await get_tree().create_timer(0.4).timeout
	say("  retrieve=%s stage=%s" % [str(r1), stage_name()])
	say("== SCENE 7: upstairs (player climbs the real stairs)")
	var okb: bool = await walk_via(Vector3(5.2, 0.65, -6.6))
	say("  to stair base ok=%s pos=%s" % [str(okb), str(player.global_position)])
	for p in [Vector3(4.8, 0.66, -6.6), Vector3(2.3, 1.97, -6.6), Vector3(1.7, 2.32, -6.0), Vector3(1.9, 2.32, -5.4), Vector3(2.9, 2.55, -5.4), Vector3(4.7, 3.97, -5.4)]:
		var okw: bool = await walk_to(p, 0.45, 8.0)
		say("  stair wp %s ok=%s y=%.2f onfloor=%s" % [str(p), str(okw), player.global_position.y, str(player.is_on_floor())])
	await shot("post_10_top_of_stairs")
	await get_tree().create_timer(1.0).timeout
	var okh: bool = await walk_via(Vector3(5.5, 3.97, -8.3))
	say("  walk into hallway ok=%s pos=%s stage=%s" % [str(okh), str(player.global_position), stage_name()])
	if sqd.current_stage == sqd.StoryStage.OVEN_RETRIEVED and sqd.has_method("_trigger_upstairs_startle"):
		sqd.call("_trigger_upstairs_startle")
	await wait_stage(sqd.StoryStage.UPSTAIRS_STARTLE, 6.0)
	await get_tree().create_timer(1.5).timeout
	look_at_point(sqd.uncle_actor.global_position + Vector3(0, 1.4, 0))
	await shot("post_11_startle_uncle")
	say("  startle uncle visible=%s pos=%s" % [str(sqd.uncle_actor.visible), str(sqd.uncle_actor.global_position)])
	var bw := 0.0
	while not sqd.bed_interactable.get_meta("enabled", false) and bw < 40.0:
		await get_tree().create_timer(0.5).timeout
		bw += 0.5
	say("  bed enabled after %.1fs queue=%d uncle visible=%s" % [bw, sqd._voice_queue.size(), str(sqd.uncle_actor.visible)])
	var okbed: bool = await walk_via(Vector3(5.1, 3.97, -3.6))
	say("  walk to bed ok=%s pos=%s" % [str(okbed), str(player.global_position)])
	var bs: bool = await aim_and_press(Vector3(4.6, 4.7, -1.55), "Lie Down")
	await get_tree().create_timer(1.0).timeout
	say("== SCENE 8: sleep/blackout. pressed=%s stage=%s seated(frozen)=%s" % [str(bs), stage_name(), str(player.get("seated"))])
	hold("ui_up", true)
	await get_tree().create_timer(0.8).timeout
	hold("ui_up", false)
	say("  walk attempt during sleep: pos=%s" % str(player.global_position))
	await wait_stage(sqd.StoryStage.BLACKOUT_WAKE, 60.0)   # the sleep scene now includes the TV, eating and drowsy phase
	await get_tree().create_timer(5.5).timeout
	look_at_point(Vector3(3.58, 4.95, -2.82))
	await shot("post_12_blackout_wake")
	var lit := 0
	for l in house.find_children("*", "Light3D", true, false):
		var l3 := l as Light3D
		if l3.visible and l3.light_energy > 0.01 and not (l3 is DirectionalLight3D):
			lit += 1
			say("   still lit: %s e=%.2f pos=%s" % [l3.name, l3.light_energy, str(l3.global_position.snapped(Vector3(0.1,0.1,0.1)))])
	say("  lights still on during blackout: %d  head local y=%.2f" % [lit, player.get_node("Head").position.y])
	# the wake-up animation (blinks, dialogue while rising, turn, sit, stand) takes ~15 s and locks the camera: wait it out like a player
	var wake_wait := 0.0
	while (player.get("cine_lock") or not bool(sqd.flashlight_pickup_interactable.get_meta("enabled", false))) and wake_wait < 60.0:
		await get_tree().create_timer(0.5).timeout
		wake_wait += 0.5
	say("  wake-up animation finished after %.1fs more; pos=%s" % [wake_wait, str(player.global_position)])
	var fl: bool = await aim_and_press(Vector3(3.58, 4.95, -2.82), "Flashlight")
	say("  flashlight pickup=%s stage=%s" % [str(fl), stage_name()])
	mon_report("whole run")
	_finish()

func run_s7check() -> void:
	await get_tree().create_timer(1.0).timeout
	if sqd.fridge_interactable != null:
		sqd.fridge_interactable.call("set_enabled", false)
	sqd._ensure_appliances()
	sqd.current_stage = sqd.StoryStage.DOOR_LOCKED
	sqd._has_food_container = true
	sqd.micro_state = 6
	sqd._micro_refresh()
	player.global_position = Vector3(7.845, 0.645, -9.345)
	await get_tree().create_timer(0.5).timeout
	var r1: bool = await aim_and_press(Vector3(8.74, 1.8, -10.54), "Take the Heated")
	var fc_wait := 0.0
	while not is_instance_valid(sqd.get("_food_choice")) and sqd.current_stage < sqd.StoryStage.OVEN_RETRIEVED and fc_wait < 5.0:
		await get_tree().create_timer(0.1).timeout
		fc_wait += 0.1
	if is_instance_valid(sqd.get("_food_choice")) and sqd.has_method("_choose_food"):
		sqd.call("_choose_food", true)
	await get_tree().create_timer(0.4).timeout
	say("  retrieve=%s stage=%s" % [str(r1), stage_name()])
	var okb: bool = await walk_via(Vector3(5.2, 0.65, -6.6))
	say("  to stair base ok=%s pos=%s" % [str(okb), str(player.global_position)])
	for p in [Vector3(4.8, 0.66, -6.6), Vector3(2.3, 1.97, -6.6), Vector3(1.7, 2.32, -6.0), Vector3(1.9, 2.32, -5.4), Vector3(2.9, 2.55, -5.4), Vector3(4.7, 3.97, -5.4)]:
		await walk_to(p, 0.45, 8.0)
	var okh: bool = await walk_via(Vector3(5.5, 3.97, -8.3))
	say("  walk into hallway ok=%s pos=%s stage=%s" % [str(okh), str(player.global_position), stage_name()])
	if sqd.current_stage == sqd.StoryStage.OVEN_RETRIEVED and sqd.has_method("_trigger_upstairs_startle"):
		sqd.call("_trigger_upstairs_startle")
	await wait_stage(sqd.StoryStage.UPSTAIRS_STARTLE, 6.0)
	var bw := 0.0
	while not sqd.bed_interactable.get_meta("enabled", false) and bw < 40.0:
		await get_tree().create_timer(0.5).timeout
		bw += 0.5
	var okbed: bool = await walk_via(Vector3(5.1, 3.97, -3.6))
	var bs: bool = await aim_and_press(Vector3(4.6, 4.7, -1.55), "Lie Down")
	say("  bed ok=%s pressed=%s stage=%s" % [str(okbed), str(bs), stage_name()])
	await wait_stage(sqd.StoryStage.BLACKOUT_WAKE, 60.0)
	var wake_wait := 0.0
	while (player.get("cine_lock") or not bool(sqd.flashlight_pickup_interactable.get_meta("enabled", false))) and wake_wait < 60.0:
		await get_tree().create_timer(0.5).timeout
		wake_wait += 0.5
	var fl: bool = await aim_and_press(Vector3(3.58, 4.95, -2.82), "Flashlight")
	say("  flashlight pickup=%s stage=%s" % [str(fl), stage_name()])
	if not fl or sqd.current_stage != sqd.StoryStage.FLASHLIGHT_ACQUIRED:
		say("FAILED: s7check did not reach FLASHLIGHT_ACQUIRED")
	_finish()

func run_flood() -> void:
	var step := 0.3
	var start := Vector2i(roundi(8.95 / step), roundi(-6.05 / step))
	var seen := {start: true}
	var q: Array[Vector2i] = [start]
	var qi := 0
	var minz := 99.0
	var rowmap := {}
	while qi < q.size() and q.size() < 40000:
		var c := q[qi]; qi += 1
		for d in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
			var n: Vector2i = c + d
			if seen.has(n): continue
			if not _cell_free(n.x * step, n.y * step, 0.64): continue
			seen[n] = true
			q.append(n)
	for c in q:
		var key := int(round(c.y * step))
		rowmap[key] = (rowmap.get(key, "") as String) + ("%d," % int(round(c.x * step)))
	var keys := rowmap.keys()
	keys.sort()
	for k in keys:
		var xs: Array = Array((rowmap[k] as String).split(",", false))
		var uniq := {}
		for x in xs: uniq[int(x)] = true
		var ul := uniq.keys(); ul.sort()
		say("z=%d x=%s" % [k, str(ul)])
	_finish()

func run_kdebug() -> void:
	var z := -6.0
	while z > -13.0:
		var line := "z=%.1f " % z
		var x := 5.0
		while x <= 10.0:
			var fy := _floor_at(x, z, 0.64)
			line += ("." if _cell_free(x, z, 0.64) else ("#" if not is_nan(fy) else "?"))
			x += 0.3
		say(line)
		z -= 0.3
	_finish()

func run_kitchenray() -> void:
	var items := {"fridge": sqd.fridge_interactable, "food": sqd.food_pickup_interactable, "oven": sqd.oven_interactable, "dial": sqd.oven_dial_interactable, "retrieve": sqd.oven_retrieve_interactable}
	for k in items:
		items[k].call("set_enabled", true)
		say("%s at %s" % [k, str(items[k].global_position)])
	for spot in [Vector3(7.4, 0.6, -11.5), Vector3(7.4, 0.6, -12.3), Vector3(7.4, 0.6, -10.2)]:
		player.global_position = spot
		await get_tree().physics_frame
		for k in ["fridge", "oven", "dial"]:
			for dy in [0.0, 0.5, -0.4]:
				var t: Vector3 = items[k].global_position + Vector3(0, dy, 0)
				look_at_point(t)
				await get_tree().physics_frame
				await get_tree().physics_frame
				player.interact_ray.force_raycast_update()
				var c = player.interact_ray.get_collider()
				say("spot %s -> %s dy %.1f ray=%s pt=%s prompt=%s" % [str(spot), k, dy, str(c.name) if c else "none", str(player.interact_ray.get_collision_point()), prompt_now()])
	_finish()

func run_kitchenmeshes() -> void:
	for m in house.find_children("*", "MeshInstance3D", true, false):
		var n := String(m.name).to_lower()
		for k in ["oven", "stove", "range", "cook", "fridge", "refriger", "kitchen", "microwave", "burner"]:
			if n.find(k) != -1:
				var a: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
				say("%s aabb pos=%s size=%s" % [m.name, str(a.position), str(a.size)])
				break
	_finish()


func run_unclestairs() -> void:
	_mon_on = true
	_monitor_uncle()
	sqd.current_stage = sqd.StoryStage.TV_EVENING
	sqd.uncle_actor.global_position = Vector3(8.2, 0.6114, -2.5)
	sqd._advance_to_bedtime()
	var t := 0.0
	var shots := 0
	while sqd.current_stage == sqd.StoryStage.UNCLE_BEDTIME and t < 40.0:
		await get_tree().create_timer(1.0).timeout
		t += 1.0
		var up: Vector3 = sqd.uncle_actor.global_position
		if up.y > 1.0 and shots < 6 and int(t) % 2 == 0:
			player.global_position = Vector3(up.x + 2.5, up.y - 0.9, up.z - 0.3) if up.y < 3.0 else Vector3(up.x - 1.5, up.y - 0.1, up.z + 2.0)
			look_at_point(up + Vector3(0, 1.0, 0))
			await get_tree().process_frame
			await shot("uncle_stairs_%d" % shots)
			shots += 1
	mon_report("uncle stairs")
	_finish()

func run_stairgrid() -> void:
	var ss: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	var xs := []
	var x := 0.6
	while x <= 5.4: xs.append(x); x += 0.4
	say("x: " + str(xs.map(func(v): return snappedf(v, 0.1))))
	var z := -4.6
	while z >= -8.0:
		var line := "z=%.1f " % z
		for xx in xs:
			var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(xx, 3.4, z), Vector3(xx, 0.0, z), 1))
			line += (" %.2f" % h.position.y) if not h.is_empty() else "  -- "
		say(line)
		z -= 0.4
	_finish()

func run_tvmap() -> void:
	for m in house.find_children("*", "MeshInstance3D", true, false):
		var n := String(m.name).to_lower()
		if n.find("tv") != -1 or n.find("sofa") != -1 or n.find("couch") != -1 or n.find("television") != -1:
			var a: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
			say("%s pos=%s size=%s" % [m.name, str(a.position.snapped(Vector3(0.01,0.01,0.01))), str(a.size.snapped(Vector3(0.01,0.01,0.01)))])
	var z := -1.0
	while z > -5.2:
		var line := "z=%.1f " % z
		var x := 5.5
		while x <= 10.0:
			line += ("." if _cell_free(x, z, 0.7) else "#")
			x += 0.3
		say(line)
		z -= 0.3
	say("x from 5.5 step 0.3")
	_finish()

func run_enemytracks() -> void:
	for nm in ["idle", "walk", "chase", "grab", "attack", "lurk"]:
		var packed: PackedScene = load("res://assets/animations/guest_%s.glb" % nm)
		var inst := packed.instantiate()
		var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
		var hips := sk.find_bone("mixamorig_Hips")
		var ap: AnimationPlayer = inst.find_child("AnimationPlayer", true, false)
		say("== guest_%s skeleton bones=%d rest hips=%s" % [nm, sk.get_bone_count(), str(sk.get_bone_rest(hips).origin.snapped(Vector3(0.001,0.001,0.001)))])
		for an in ap.get_animation_list():
			var a: Animation = ap.get_animation(an)
			var line := "   %s len=%.2f loop=%d tracks=%d" % [an, a.length, a.loop_mode, a.get_track_count()]
			for t in a.get_track_count():
				if a.track_get_type(t) == Animation.TYPE_POSITION_3D and String(a.track_get_path(t)).to_lower().find("hips") != -1:
					var n := a.track_get_key_count(t)
					var mn := Vector3(1e9,1e9,1e9); var mx := Vector3(-1e9,-1e9,-1e9)
					for k in n:
						var v: Vector3 = a.track_get_key_value(t, k)
						mn = Vector3(minf(mn.x, v.x), minf(mn.y, v.y), minf(mn.z, v.z)); mx = Vector3(maxf(mx.x, v.x), maxf(mx.y, v.y), maxf(mx.z, v.z))
					line += " hipsPos keys=%d min=%s max=%s" % [n, str(mn.snapped(Vector3(0.001,0.001,0.001))), str(mx.snapped(Vector3(0.001,0.001,0.001)))]
			say(line)
		inst.free()
	_finish()

func run_bedray() -> void:
	sqd.flashlight_pickup_interactable.call("set_enabled", true)
	var proxy: Node3D = sqd.flashlight_pickup_interactable
	say("flashlight proxy at %s" % str(proxy.global_position))
	for spot in [Vector3(4.6, 4.0, -2.64), Vector3(4.0, 4.0, -2.6), Vector3(3.4, 4.0, -2.8)]:
		player.global_position = spot
		await get_tree().physics_frame
		for dy in [0.5, 0.0, -0.3, -0.1]:
			look_at_point(Vector3(4.0, 4.7 + dy, -1.4))
			await get_tree().physics_frame
			await get_tree().physics_frame
			player.interact_ray.force_raycast_update()
			var c = player.interact_ray.get_collider()
			say("spot %s dy %.1f ray=%s pt=%s prompt=%s" % [str(spot), dy, str(c.name) if c else "none", str(player.interact_ray.get_collision_point().snapped(Vector3(0.01,0.01,0.01))), prompt_now()])
	_finish()

func run_bedroomlook() -> void:
	var views := [[Vector3(2.4, 3.9, -10.0), Vector3(2.4, 4.6, -11.8)], [Vector3(4.0, 3.9, -8.5), Vector3(2.6, 4.4, -11.5)], [Vector3(4.6, 3.95, -4.0), Vector3(4.6, 4.4, -1.5)], [Vector3(2.0, 3.9, -7.0), Vector3(2.4, 4.4, -11.5)]]
	var i := 0
	for v in views:
		player.global_position = v[0]
		await get_tree().physics_frame
		look_at_point(v[1])
		await get_tree().create_timer(0.4).timeout
		await shot("bedroom_view_%d" % i)
		i += 1
	_finish()

func run_planbed() -> void:
	player.global_position = Vector3(4.7, 3.97, -5.4)
	await get_tree().physics_frame
	for g in [Vector3(4.6, 3.95, -3.2), Vector3(4.6, 3.95, -2.9)]:
		var wp := plan_path(player.global_position, g)
		say("route to %s: %d waypoints %s" % [str(g), wp.size(), str(wp.slice(0, 6))])
	var ok: bool = await walk_via(Vector3(4.6, 3.95, -3.2))
	say("walk ok=%s pos=%s" % [str(ok), str(player.global_position)])
	sqd.bed_interactable.global_position = Vector3(4.6, 4.6, -1.55)
	sqd.bed_interactable.get_child(0).shape.size = Vector3(2.9, 1.4, 2.1)
	sqd.bed_interactable.call("set_enabled", true)
	look_at_point(Vector3(4.6, 4.6, -1.55))
	await get_tree().create_timer(0.3).timeout
	say("prompt=%s pos=%s" % [prompt_now(), str(player.global_position)])
	_finish()

# ---- Enemy: play every Guest clip in the real Guest scene and measure grounding ----
func run_guestanim() -> void:
	var gs: PackedScene = load("res://scenes/enemy/Guest.tscn")
	var g: CharacterBody3D = gs.instantiate()
	house.add_child(g)
	g.global_position = Vector3(5.2, 0.62, -8.0)   # open dining-room floor, floor y 0.61
	for i in 10: await get_tree().process_frame
	g.set_physics_process(false)
	g.set_process(false)
	var ap: AnimationPlayer = g._anim_player
	var sk: Skeleton3D = g.find_children("*", "Skeleton3D", true, false)[0]
	say("guest anims: %s" % str(ap.get_animation_list()))
	var floor_y := 0.6114
	var cam := Camera3D.new()
	house.add_child(cam)
	player.get_node("Head/Camera3D").current = false
	cam.current = true
	cam.global_position = Vector3(5.2, 1.7, -5.9)
	cam.look_at(Vector3(5.2, 1.1, -8.0), Vector3.UP)
	for clip in ["idle", "walk", "chase", "grab", "attack", "lurk"]:
		if not ap.has_animation(clip):
			say("MISSING clip %s" % clip)
			continue
		ap.play(clip)
		var an := ap.get_animation(clip)
		var minfoot := 9.0; var minhips := 9.0; var maxhips := -9.0; var maxhead := -9.0
		var t := 0.0
		while t < minf(an.length, 4.7):
			ap.seek(t, true)
			await get_tree().process_frame
			var lf: float = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_LeftFoot")).origin).y
			var rf: float = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_RightFoot")).origin).y
			var hy: float = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_Hips")).origin).y
			var hd: float = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_Head")).origin).y
			minfoot = minf(minfoot, minf(lf, rf)); minhips = minf(minhips, hy); maxhips = maxf(maxhips, hy); maxhead = maxf(maxhead, hd)
			t += 0.1
			if absf(t - an.length * 0.5) < 0.06:
				await shot("guest_%s_mid" % clip)
		say("%s: len=%.2f lowest ankle %.2f above floor, hips %.2f..%.2f above floor, head max %.2f above floor" % [clip, an.length, minfoot - floor_y, minhips - floor_y, maxhips - floor_y, maxhead - floor_y])
	_finish()

func run_guestwalk() -> void:
	var g: CharacterBody3D = (load("res://scenes/enemy/Guest.tscn") as PackedScene).instantiate()
	house.add_child(g)
	g.global_position = Vector3(4.0, 0.65, -8.2)
	player.global_position = Vector3(9.0, 0.65, -8.2)
	await get_tree().process_frame
	g.set("state", 2)   # CHASE toward the player
	var sk: Skeleton3D = g.find_children("*", "Skeleton3D", true, false)[0]
	var p0 := g.global_position
	for i in 40:
		await get_tree().create_timer(0.1).timeout
		var L: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_LeftUpLeg")).origin
		var R: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_RightUpLeg")).origin
		var face := ((L - R).cross(Vector3.UP)).normalized()
		var v := Vector3(g.velocity.x, 0, g.velocity.z)
		if i % 8 == 0:
			say("t=%.1f state=%s pos=%s vel=%.2f model_face=%s dot(face, body -Z)=%.2f anim=%s" % [i * 0.1, str(g.get("state")), str(g.global_position.snapped(Vector3(0.01,0.01,0.01))), v.length(), str(face.snapped(Vector3(0.01,0.01,0.01))), face.dot(-g.global_transform.basis.z), str(g._anim_player.current_animation)])
	await shot("guest_chase_walk")
	_finish()

## [100x plan, item 2] Chachu's gait: stare + head tilt at chase start, a burst, then the limp. Numbers every 0.1 s
## (gait weights, the head's roll, the trunk's lateral lean, the right knee bend, speed) and one shot of each.
func run_gait() -> void:
	var g: CharacterBody3D = (load("res://scenes/enemy/Guest.tscn") as PackedScene).instantiate()
	house.add_child(g)
	g.global_position = Vector3(4.0, 0.65, -8.2)
	player.global_position = Vector3(9.0, 0.65, -8.2)
	player.set_physics_process(false)
	for i in 10: await get_tree().process_frame
	g.set("catch_distance", 0.01)   # he never strikes: the whole run is his walk
	var sk: Skeleton3D = g.find_children("*", "Skeleton3D", true, false)[0]
	var gait: Node = sk.get_node_or_null("UncleGait")
	say("GAIT node=%s order=%s" % [str(gait != null), str(sk.get_children().map(func(c): return String(c.name)))])
	if gait == null:
		_finish()
		return
	var cam := Camera3D.new()
	house.add_child(cam)
	player.get_node("Head/Camera3D").current = false
	cam.current = true
	cam.global_position = Vector3(5.6, 1.6, -7.7)
	cam.look_at(Vector3(4.0, 1.45, -8.2), Vector3.UP)
	g.set("state", 2)
	# the modified pose only exists inside the modifier stage (the skeleton restores the clip pose after it): a probe at
	# the end of the chain copies the final bone transforms
	var probe_src := GDScript.new()
	probe_src.source_code = "extends SkeletonModifier3D
var data := {}
func _process_modification_with_delta(_d: float) -> void:
	var sk := get_skeleton()
	for n in [\"Hips\", \"Neck\", \"Head\", \"LeftArm\", \"RightArm\", \"RightUpLeg\", \"RightLeg\", \"RightFoot\"]:
		data[n] = sk.get_bone_global_pose(sk.find_bone(\"mixamorig_\" + n))
"
	probe_src.reload()
	var probe: SkeletonModifier3D = probe_src.new()
	sk.add_child(probe)
	var bx := func(n: String) -> Transform3D: return sk.global_transform * (probe.get("data").get(n, Transform3D.IDENTITY) as Transform3D)
	var bi := func(n: String) -> Vector3: return (bx.call(n) as Transform3D).origin
	var shots := {}
	var bursted := false
	for i in 45:
		await get_tree().create_timer(0.1).timeout
		if i == 20:   # standing at the player: back to 5 m, the burst clock run out
			g.global_position = Vector3(4.0, 0.65, -8.2)
			g.set("_burst_cd", 0.0)
		var hips: Vector3 = bi.call("Hips")
		var neck: Vector3 = bi.call("Neck")
		var right: Vector3 = (bi.call("RightArm") as Vector3) - (bi.call("LeftArm") as Vector3)
		var up := (neck - hips).normalized()
		right = (right - up * right.dot(up)).normalized()
		var hb := (bx.call("Head") as Transform3D).basis
		var head_up := hb.y.normalized()
		var roll := rad_to_deg(asin(clampf(head_up.dot(right), -1.0, 1.0)))
		var lean := rad_to_deg(asin(clampf(up.dot(Vector3(right.x, 0, right.z).normalized()), -1.0, 1.0)))
		var th: Vector3 = (bi.call("RightLeg") as Vector3) - (bi.call("RightUpLeg") as Vector3)
		var sh: Vector3 = (bi.call("RightFoot") as Vector3) - (bi.call("RightLeg") as Vector3)
		var knee := rad_to_deg(th.angle_to(sh))
		var v := Vector2(g.velocity.x, g.velocity.z).length()
		var bl := float(g.get("_burst_left"))
		say("[GAIT] t=%.1f frozen=%.2f state=%d v=%.2f anim=%s x%.2f limp_w=%.2f s=%+.2f tilt_w=%.2f head_roll=%+.1f trunk_lean=%+.1f r_knee=%.0f burst=%.2f dist=%.2f" % [i * 0.1, maxf(float(g.get("_freeze_until")) - Time.get_ticks_msec() / 1000.0, 0.0), int(g.get("state")), v, str(g._anim_player.current_animation), g._anim_player.speed_scale, float(gait.get("_limp_w")), float(gait.get("_s")), float(gait.get("_tilt_w")), roll, lean, knee, bl, g.global_position.distance_to(player.global_position)])
		if not shots.has("tilt") and float(gait.get("_tilt_w")) >= 0.95:
			shots["tilt"] = true
			await shot("gait_tilt")
		if not shots.has("burst") and bl > 0.0 and bl < 0.25:
			shots["burst"] = true
			bursted = true
			cam.global_position = g.global_position + Vector3(0.6, 1.3, 2.6)
			cam.look_at(g.global_position + Vector3(0, 1.0, 0), Vector3.UP)
			await shot("gait_burst")
		if shots.has("tilt") and not shots.has("limp") and bl <= 0.0 and float(gait.get("_limp_w")) > 0.8 and float(gait.get("_s")) > 0.6:
			shots["limp"] = true   # from in front: the lurch is sideways
			cam.global_position = g.global_position + Vector3(2.4, 1.2, 0.3)
			cam.look_at(g.global_position + Vector3(0, 1.0, 0), Vector3.UP)
			await shot("gait_limp")
	_finish()

func run_tableitems() -> void:
	var box := AABB(Vector3(6.4, 1.0, -7.3), Vector3(2.2, 0.8, 0.9))
	for m in house.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		if a.intersects(box) and a.size.x < 1.5:
			say("%s parent=%s pos=%s size=%s vis=%s" % [m.name, m.get_parent().name, str(a.position.snapped(Vector3(0.01,0.01,0.01))), str(a.size.snapped(Vector3(0.01,0.01,0.01))), str((m as MeshInstance3D).visible)])
	_finish()


# ======================= PHASE C.3 =======================
## Find a standable cell near a proxy from which the interact ray really hits it (checked with physics, no teleport).
var _reach_candidates: Array = []
func find_reach_cell(proxy: Node3D, max_r := 2.4, max_floor := 1e9, tol := 0.0, allow_under := false) -> Dictionary:
	_reach_candidates = []
	var ss: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	var c: Vector3 = proxy.global_position
	var best := {}
	var best_d := 1e9
	var step := 0.3
	var r := -max_r
	var x := c.x - max_r
	while x <= c.x + max_r:
		var z := c.z - max_r
		while z <= c.z + max_r:
			# floor candidates: scan down from proxy centre
			var fy := NAN
			for hh in [c.y, c.y - 0.9, c.y - 1.8]:
				fy = _floor_at(x, z, hh)
				if not is_nan(fy): break
			var half: Vector3 = (proxy.get_child(0) as CollisionShape3D).shape.size * 0.5
			var inside_box := absf(x - c.x) < half.x + 0.3 and absf(z - c.z) < half.z + 0.3
			# allow_under (bug hunt 18 Nov): a surface item sitting on a support (bench, crate top) is taken from
			# right up against it - the real player is not grid-locked and its body never reaches the item box;
			# the capsule fit below still keeps cells inside the actual support or a wall out.
			if inside_box and allow_under and not is_nan(fy) and fy <= c.y - 0.5:
				inside_box = false
			if not inside_box and not is_nan(fy) and fy > c.y - 2.6 and fy < c.y + 0.6 and fy <= max_floor:
				var cf := _cell_floor(x, z, fy)
				if not is_nan(cf):
					var eye := Vector3(x, cf + 1.6, z)
					# The crosshair can aim at ANY exposed part of the proxy, not just its centre: try centre, top and
					# bottom (bug hunt 18 Nov: a screwdriver on a crate top had its centre buried in the crate's own
					# proxy box - every centre ray hit the crate first, but aiming at the exposed top takes it fine).
					var hit_ok := false
					for oy in [0.0, half.y, -half.y]:
						var t2: Vector3 = c + Vector3(0.0, oy, 0.0)
						var rq := PhysicsRayQueryParameters3D.create(eye, eye + (t2 - eye).normalized() * 2.8, 1 | 8)
						var h := ss.intersect_ray(rq)
						# tol (bug hunt 18 Nov): the game's own gate lets a surface item be taken when the ray hits its
						# support right at the item (escape_house._reachable, tolerance 0.3 m); callers pass tol=0.3 for
						# surface spots so a small item on a bench is not flagged unreachable the strict ray would miss.
						if not h.is_empty() and (h.collider == proxy or h.position.distance_to(t2) < tol):
							hit_ok = true
							break
					if hit_ok:
						var d := Vector2(x - c.x, z - c.z).length()
						_reach_candidates.append({"pos": Vector3(x, cf, z), "d": d})
						if d < best_d:
							best_d = d
							best = {"pos": Vector3(x, cf, z), "d": d}
			z += step
		x += step
	return best

func reach_and_press(proxy: Node3D, prompt_part: String, label: String, max_floor := 1e9) -> bool:
	if proxy == null:
		say("%s: proxy missing" % label); return false
	# the story enables each interactable when its objective starts (often a few seconds after the previous line): wait for it
	var gate_wait := 0.0
	while not proxy.get_meta("enabled", false) and gate_wait < 30.0:
		await get_tree().create_timer(0.5).timeout
		gate_wait += 0.5
	if gate_wait > 0.0:
		say("%s: waited %.1fs for the story to enable it (enabled=%s)" % [label, gate_wait, str(proxy.get_meta("enabled", false))])
	var was_enabled: bool = proxy.get_meta("enabled", false)
	proxy.call("set_enabled", true)        # collision is removed while disabled; the reach scan needs it
	var cell := find_reach_cell(proxy, 2.4, max_floor)
	# prefer the nearest candidate the player can actually WALK to (a "standable" cell on the other side of a wall,
	# e.g. the porch roof outside the bedroom window, is not reachable)
	var cands := _reach_candidates.duplicate()
	cands.sort_custom(func(p, q): return p["d"] < q["d"])
	for cd in cands.slice(0, 120):
		if absf(float(cd["pos"].y) - player.global_position.y) > 1.5:
			continue   # another floor: leave it to walk_via's stair logic
		var side := Vector2(cd["pos"].x - proxy.global_position.x, cd["pos"].z - proxy.global_position.z).dot(Vector2(player.global_position.x - proxy.global_position.x, player.global_position.z - proxy.global_position.z))
		if side < 0.0:
			continue   # the far side of the proxy (outside the window / behind the wall)
		var pp := plan_path(player.global_position, cd["pos"])
		if not pp.is_empty() and Vector2(pp[pp.size() - 1].x - cd["pos"].x, pp[pp.size() - 1].z - cd["pos"].z).length() < 1.0:
			cell = cd
			break
	if not was_enabled:
		proxy.call("set_enabled", false)
	if cell.is_empty():
		say("%s: UNREACHABLE (no standable cell with a clear interact ray within 2.4 m of %s)" % [label, str(proxy.global_position)])
		return false
	# already standing there (e.g. after a teleport upstairs): no walk - the stair logic of walk_via failed on an upper
	# floor even 12 cm from the cell and looped the search forever (q_full18, Caja_016)
	var here := Vector2(player.global_position.x - cell.pos.x, player.global_position.z - cell.pos.z).length() < 0.6 \
		and absf(player.global_position.y - float(cell.pos.y)) < 0.6
	var ok: bool = true if here else await walk_via(cell.pos, 0.4)
	if not ok:
		say("%s: could not walk to %s (at %s)" % [label, str(cell.pos), str(player.global_position)])
		return false
	if not was_enabled:
		say("%s: NOTE proxy not enabled by story at this point (stage=%s) - pressing anyway only if prompt shows" % [label, stage_name()])
	look_at_point(proxy.global_position)
	await get_tree().create_timer(0.25).timeout
	var pr := prompt_now()
	if pr.find(prompt_part) == -1 and proxy.get_meta("enabled", false):
		# the planner can stop with the camera inside the interact box (no ray hit): back off in 0.3 m steps like a player would
		var away := Vector3(player.global_position.x - proxy.global_position.x, 0, player.global_position.z - proxy.global_position.z)
		if away.length() < 0.05: away = Vector3(0, 0, 1)
		away = away.normalized()
		for k in range(1, 6):
			var tgt: Vector3 = cell.pos + away * (0.3 * k)
			tgt.y = player.global_position.y
			await walk_to(tgt, 0.25, 2.0)
			look_at_point(proxy.global_position)
			await get_tree().create_timer(0.2).timeout
			pr = prompt_now()
			if pr.find(prompt_part) != -1:
				break
	say("%s: at %s prompt=[%s]" % [label, str(player.global_position.snapped(Vector3(0.01,0.01,0.01))), pr])
	if pr.find(prompt_part) == -1: return false
	await press_interact()
	return true

func run_audit3() -> void:
	for n in ["light_switch", "window_look", "uncle_room", "cellar_key", "chained_door", "kitchen_window", "wardrobe", "cellar_door", "bolt_cutters", "gate_escape", "bed", "flashlight_pickup"]:
		var p: Node3D = sqd.get(n + "_interactable")
		p.call("set_enabled", true)
		var cell := find_reach_cell(p)
		say("%-16s at %s -> %s" % [n, str(p.global_position), ("reach %s d=%.1f" % [str(cell.pos.snapped(Vector3(0.1,0.1,0.1))), cell.d]) if not cell.is_empty() else "UNREACHABLE"])
		p.call("set_enabled", false)
	_finish()

func run_names3() -> void:
	var kws := ["cellar", "basement", "hatch", "trap", "bulk", "gate", "fence", "garage", "stair", "wardrobe", "closet", "wine", "tool", "bench", "shed", "yard", "window"]
	var seen := {}
	for m in house.find_children("*", "MeshInstance3D", true, false):
		var n := String(m.name).to_lower()
		for k in kws:
			if n.find(k) != -1:
				var a: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
				if a.size.x < 40:
					say("%s [%s] pos=%s size=%s" % [m.name, k, str(a.position.snapped(Vector3(0.1,0.1,0.1))), str(a.size.snapped(Vector3(0.1,0.1,0.1)))])
				break
	for g in ["hatch_down", "hatch_up", "cellar", "back_porch"]:
		for n in get_tree().get_nodes_in_group(g):
			say("group %s: %s at %s" % [g, n.name, str((n as Node3D).global_position)])
	_finish()

func run_yardmap() -> void:
	say("-- backyard free map (x 0..10 step .5, '.'=standable, '#'=blocked, '-'=no floor); y hint .45")
	var z := -13.0
	while z >= -22.0:
		var line := "z=%5.1f " % z
		var x := 0.0
		while x <= 10.0:
			var cf := _cell_floor(x, z, 0.45)
			var fy := _floor_at(x, z, 0.45)
			line += ("." if not is_nan(cf) else ("#" if not is_nan(fy) else "-"))
			x += 0.5
		say(line)
		z -= 0.5
	say("-- front street floor y along x=2.04")
	for zz in [4.0, 6.0, 8.0, 10.0, 12.0, 14.0, 14.5, 16.0, 18.0, 22.0, 24.0]:
		say("z=%.1f floor=%s" % [zz, str(_floor_at(2.04, zz, 0.45))])
	_finish()

func g_state() -> String:
	if sqd.guest_stalker == null: return "(no guest)"
	var g = sqd.guest_stalker
	return "state=%s pos=%s anim=%s" % [str(g.get("state")), str(g.global_position.snapped(Vector3(0.1,0.1,0.1))), str(g._anim_player.current_animation) if g._anim_player else "-"]

func run_c3() -> void:
	# --- setup (state only): the validated dinner->blackout prefix is skipped; player starts in the bedroom after waking
	sqd.current_stage = sqd.StoryStage.BLACKOUT_WAKE
	sqd.knock_interactable.call("set_enabled", false)   # (setup: the knock scene was played earlier)
	sqd._set_house_lights_for_blackout()
	sqd.flashlight_pickup_interactable.call("set_enabled", true)
	player.global_position = Vector3(5.3, 3.99, -4.3)
	await get_tree().create_timer(1.0).timeout
	say("== C3 start stage=%s" % stage_name())
	var r1: bool = await reach_and_press(sqd.flashlight_pickup_interactable, "Flashlight", "flashlight", 4.3)
	say("  -> stage=%s flashlight_on=%s" % [stage_name(), str(player.get("flashlight_on"))])
	await _c3_tail()

func _c3_tail() -> void:
	var r2: bool = await reach_and_press(sqd.light_switch_interactable, "Light", "light switch")
	await get_tree().create_timer(0.5).timeout
	await shot("n1_switch")
	await get_tree().create_timer(1.0).timeout
	await shot("n2_burst")
	await get_tree().create_timer(2.5).timeout
	await shot("n3_after_burst")
	var r3: bool = await reach_and_press(sqd.window_look_interactable, "Look", "window", 4.3)
	await get_tree().create_timer(5.0).timeout
	say("  -> stage=%s (expect CHECK_UNCLE_ROOM)" % stage_name())
	await shot("c3_01_window_look")
	var r4: bool = await reach_and_press(sqd.cellar_key_interactable, "Cellar Key", "cellar key (upstairs)")
	say("  key=%s has_cellar_key=%s" % [str(r4), str(sqd.has_cellar_key)])
	var okr: bool = await walk_via(Vector3(5.6, 3.95, -10.4), 0.5)
	say("  walk into uncle's room zone ok=%s pos=%s stage=%s" % [str(okr), str(player.global_position), stage_name()])
	await shot("n4_uncle_room")
	await get_tree().create_timer(1.5).timeout
	await shot("n5_uncle_room_b")
	await wait_stage(sqd.StoryStage.DOWNSTAIRS_CRASH, 12.0)
	await get_tree().create_timer(4.0).timeout
	var okd: bool = await use_stairs(false)
	say("  downstairs ok=%s pos=%s" % [str(okd), str(player.global_position)])
	var r5: bool = await reach_and_press(sqd.chained_door_interactable, "Front Door", "front door (chained)")
	await get_tree().create_timer(5.0).timeout
	say("  -> stage=%s" % stage_name())
	await shot("c3_02_front_door_chained")
	var r6: bool = await reach_and_press(sqd.kitchen_window_interactable, "Slide", "kitchen door (slides)")
	for tap in 2:   # retries only if the first press did not land (it slides open on the first press now)
		await get_tree().create_timer(1.2).timeout
		if sqd.current_stage == sqd.StoryStage.FRONT_DOOR_CHAINED:
			r6 = await reach_and_press(sqd.kitchen_window_interactable, "Slide", "kitchen door try %d" % (tap + 2))
	await get_tree().create_timer(3.0).timeout
	say("  -> stage=%s player=%s guest: %s" % [stage_name(), str(player.global_position), g_state()])
	await shot("c3_03_backyard_stealth_start")
	_guest_log_on = true
	_log_guest()
	sprint_on = true
	await _stealth_cellar_gate_ending(_catch_in_run)

## Backyard -> (optional natural Guest encounter) -> cellar -> bolt cutters -> gate -> physically walking out -> ending screen -> menu.
func _stealth_cellar_gate_ending(_with_catch: bool) -> void:
	# Story v3: no chase before the cellar. Yard -> stone stairwell -> padlocked door -> the box -> the blow ->
	# the captive house -> gate -> ending.
	_guest_log_on = true
	await _cellar_v3()
	if sqd.current_stage != sqd.StoryStage.CAPTIVE_ESCAPE:
		say("FAILED: the cellar trap did not lead to the captive house (stage=%s)" % stage_name())
		_finish()
		return
	await _captive_core()
	if not sqd.game_ended:
		say("FAILED: captive route did not reach the ending")
		_finish()
		return
	await _verify_ending_and_menu()

func _cellar_v3() -> void:
	say("== v3: yard -> cellar stairwell")
	sprint_on = false
	if player.global_position.y > 2.0:
		await use_stairs(false)
	await walk_via(Vector3(6.0, 0.5, -13.8))
	await walk_via(Vector3(5.0, 0.42, -17.6))
	await shot("garden_toward_cellar")
	for wp in [Vector3(5.0, 0.42, -18.9), Vector3(5.0, -0.6, -20.6), Vector3(5.0, -1.9, -22.3), Vector3(5.0, -2.3, -22.75)]:
		if not await walk_to(wp, 0.4, 8.0):
			say("  stairwell waypoint %s not reached, pos=%s" % [str(wp), str(player.global_position.snapped(Vector3(0.01, 0.01, 0.01)))])
			break
	say("  at the cellar door pos=%s on_floor=%s" % [str(player.global_position.snapped(Vector3(0.01, 0.01, 0.01))), str(player.is_on_floor())])
	var ok_door: bool = await aim_and_press(Vector3(5.0, -1.35, -23.05), "Unlock the Cellar Door")
	say("  door prompt pressed=%s stage=%s" % [str(ok_door), stage_name()])
	if not ok_door:
		say("FAILED: no 'Unlock the Cellar Door' prompt at the bottom of the stairs")
		return
	await get_tree().create_timer(3.4).timeout
	await shot("cellar_door_open")
	for wp in [Vector3(5.0, -2.35, -23.8), Vector3(5.2, -2.35, -24.85)]:
		if not await walk_to(wp, 0.4, 8.0):
			say("  room waypoint %s not reached, pos=%s" % [str(wp), str(player.global_position.snapped(Vector3(0.01, 0.01, 0.01)))])
	var ok_box: bool = await aim_and_press(Vector3(5.25, -1.4, -25.65), "Look in the Box")
	say("  box prompt pressed=%s" % str(ok_box))
	for k in 5:
		await get_tree().create_timer(1.2).timeout
		await shot("n6_box_%d" % k)
	if not ok_box:
		say("FAILED: no 'Look in the Box' prompt in the cellar")
		return
	var w := 0.0
	while sqd.current_stage != sqd.StoryStage.CAPTIVE_ESCAPE and w < 60.0:
		await get_tree().create_timer(0.5).timeout
		w += 0.5
	say("  captive stage after %.1fs: stage=%s player=%s" % [w, stage_name(), str(player.global_position.snapped(Vector3(0.1, 0.1, 0.1)))])

func _verify_ending_and_menu() -> void:
	await get_tree().create_timer(2.0).timeout
	say("  -> stage=%s game_ended=%s end_screen_visible=%s spotted=%d" % [stage_name(), str(sqd.game_ended), str(sqd._end_screen.visible if sqd._end_screen else "none"), sqd.times_spotted])
	await shot("ending")
	await get_tree().create_timer(3.0).timeout
	say("== post-ending: player frozen=%s mouse_mode=%s (VISIBLE=0) guest physics=%s" % [str(player.get("seated")), str(Input.mouse_mode), str(sqd.guest_stalker.is_physics_processing())])
	var p0 := player.global_position
	hold("ui_up", true)
	await get_tree().create_timer(1.0).timeout
	hold("ui_up", false)
	say("  walk attempt after ending moved %.2f m (expect 0)" % player.global_position.distance_to(p0))
	if player.global_position.distance_to(p0) > .01:
		say("FAILED: movement still active after ending")
	var terminal_ui := Game.is_ui_open() and not (Game.get("_ui") as CanvasLayer).visible
	for layer: CanvasLayer in player.find_children("*","CanvasLayer",true,false):
		terminal_ui = terminal_ui and not layer.visible
	say("  ending HUD hidden and terminal input owner=%s" % str(terminal_ui))
	# the escapes now go on into the playable morning after (dawn_epilogue.gd) before the case file: HUD and control
	# belong to it there, which the bot does not play
	var dawn_on := sqd.get_node_or_null("DawnEpilogue") != null
	if not terminal_ui and not dawn_on: say("FAILED: gameplay HUD or input remains above ending")
	elif dawn_on: say("  ending: the dawn epilogue is playing (HUD + control are its own)")
	var btn: Button = sqd._end_screen.find_children("*", "Button", true, false)[0]
	say("  button '%s' visible=%s; pressing it (returns to main menu)" % [btn.text, str(btn.is_visible_in_tree())])
	_guest_log_on = false
	await get_tree().create_timer(2.5).timeout
	var cur := get_tree().current_scene
	if cur == null or cur == self or cur == house:
		# harness runs the house as a child: make it the current scene so change_scene frees only the house
		if house.get_parent() != get_tree().root:
			house.reparent(get_tree().root)
		get_tree().current_scene = house
	btn.pressed.emit()
	for i in 30: await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout
	say("  scene after button: %s" % str(get_tree().current_scene.scene_file_path if get_tree().current_scene else "none"))
	if get_tree().current_scene == null or not get_tree().current_scene.scene_file_path.ends_with("main_menu.tscn"):
		say("FAILED: ending action did not return to menu")
	await shot("main_menu_after_ending")
	_finish()

func run_upmap() -> void:
	say("upstairs map y~3.95 ('.' standable '#' blocked '-' none); x from -4 to 10 step 0.4")
	var z := -0.4
	while z >= -14.4:
		var line := "z=%5.1f " % z
		var x := -4.0
		while x <= 10.0:
			var cf := _cell_floor(x, z, 3.95)
			var fy := _floor_at(x, z, 3.95)
			line += ("." if not is_nan(cf) else ("#" if not is_nan(fy) else "-"))
			x += 0.4
		say(line)
		z -= 0.4
	_finish()


const STAIR_UP := [Vector3(4.8, 0.66, -6.6), Vector3(2.3, 1.97, -6.6), Vector3(1.7, 2.32, -6.0), Vector3(1.9, 2.32, -5.4), Vector3(2.9, 2.55, -5.4), Vector3(4.7, 3.97, -5.4)]

func use_stairs(up: bool) -> bool:
	var pts: Array = STAIR_UP.duplicate()
	if up:
		var okb: bool = await walk_via(Vector3(5.2, 0.65, -6.6))
		if not okb: return false
	else:
		var okt: bool = await walk_via(Vector3(4.7, 3.97, -5.4), 0.5)
		if not okt: return false
		pts.reverse()
	for p in pts:
		var ok: bool = await walk_to(p, 0.5, 8.0)
		if not ok: return false
	return true


var _guest_log_on := false
var sprint_on := false
func _log_guest() -> void:
	while _guest_log_on:
		await get_tree().create_timer(2.0).timeout
		if not _guest_log_on or sqd == null or not is_instance_valid(sqd) or not is_instance_valid(sqd.guest_stalker): return
		say("   [guest] %s | player=%s dist=%.1f spotted=%d" % [g_state(), str(player.global_position.snapped(Vector3(0.1,0.1,0.1))), player.global_position.distance_to(sqd.guest_stalker.global_position) if sqd.guest_stalker else -1.0, sqd.times_spotted])


func run_yardroute() -> void:
	player.global_position = Vector3(6.8, 0.52, -14.5)
	await get_tree().physics_frame
	for g in [Vector3(6.8, 0.65, -11.5), Vector3(2.0, 0.7, -2.7), Vector3(2.04, 0.4, 3.0), Vector3(2.04, 0.4, 13.3), Vector3(-6.0, 0.4, -14.0), Vector3(12.0, 0.4, -10.0)]:
		var wp := plan_path(player.global_position, g, 0.6)
		say("route %s -> %s : %s" % [str(player.global_position.snapped(Vector3(0.1,0.1,0.1))), str(g), ("%d wp, last %s" % [wp.size(), str(wp[wp.size()-1].snapped(Vector3(0.1,0.1,0.1)))]) if not wp.is_empty() else "NO ROUTE"])
	_finish()

func run_frontmap() -> void:
	var z := 2.0
	while z <= 16.0:
		var line := "z=%5.1f " % z
		var x := -8.0
		while x <= 12.0:
			var cf := _cell_floor(x, z, 0.4)
			var fy := _floor_at(x, z, 0.4)
			line += ("." if not is_nan(cf) else ("#" if not is_nan(fy) else "-"))
			x += 0.5
		say(line)
		z += 0.5
	_finish()

func run_curb() -> void:
	var ss: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	var z := 5.0
	while z <= 8.2:
		var hits := []
		var y := 3.0
		var from := Vector3(2.04, 3.0, z)
		var cur := from
		for k in 4:
			var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(cur, Vector3(2.04, -1.0, z), 1))
			if h.is_empty(): break
			hits.append(snappedf(h.position.y, 0.01))
			cur = h.position + Vector3(0, -0.02, 0)
		say("z=%.1f hits=%s" % [z, str(hits)])
		z += 0.25
	_finish()

# ======================= Enemy AI test =======================
var _ai_log: Array = []
var _ai_states_seen := {}
var _ai_clips_seen := {}
var _ai_prev := Vector3.ZERO
var _ai_moved := 0.0
var _ai_min_dot := 1.0
var _ai_bad_ticks := 0
var _ai_move_ticks := 0
var _ai_clip_hits := 0
var _ai_teleports := 0

func _ai_monitor() -> void:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.2
	cap.height = 1.2
	var ss: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	var g = sqd.guest_stalker
	_ai_prev = g.global_position
	while _guest_log_on and is_instance_valid(g):
		await get_tree().create_timer(0.1).timeout
		var st: String = str(g.STATE_NAMES[g.state]) if "STATE_NAMES" in g else str(g.state)
		_ai_states_seen[st] = _ai_states_seen.get(st, 0) + 1
		var clip := str(g._anim_player.current_animation)
		_ai_clips_seen[st + ":" + clip] = _ai_clips_seen.get(st + ":" + clip, 0) + 1
		var p: Vector3 = g.global_position
		var d := p.distance_to(_ai_prev)
		if d > 1.2: _ai_teleports += 1; say("   !! jump %.2f m  %s -> %s (state %s)" % [d, str(_ai_prev.snapped(Vector3(0.1,0.1,0.1))), str(p.snapped(Vector3(0.1,0.1,0.1))), st])
		_ai_moved += d
		var v := Vector3(g.velocity.x, 0, g.velocity.z)
		if v.length() > 0.5:
			var L: Vector3 = g.get_node("Visual/Model").find_children("*", "Skeleton3D", true, false)[0].global_transform * g.get_node("Visual/Model").find_children("*", "Skeleton3D", true, false)[0].get_bone_global_pose(g.get_node("Visual/Model").find_children("*", "Skeleton3D", true, false)[0].find_bone("mixamorig_LeftUpLeg")).origin
			var R: Vector3 = g.get_node("Visual/Model").find_children("*", "Skeleton3D", true, false)[0].global_transform * g.get_node("Visual/Model").find_children("*", "Skeleton3D", true, false)[0].get_bone_global_pose(g.get_node("Visual/Model").find_children("*", "Skeleton3D", true, false)[0].find_bone("mixamorig_RightUpLeg")).origin
			var face := ((L - R).cross(Vector3.UP)).normalized()
			_ai_min_dot = minf(_ai_min_dot, face.dot(v.normalized()))
			_ai_move_ticks += 1
			if face.dot(v.normalized()) < 0.3: _ai_bad_ticks += 1
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.collision_mask = 1
		q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.95, 0))
		if not ss.intersect_shape(q, 1).is_empty(): _ai_clip_hits += 1
		_ai_prev = p

func ai_report(tag: String) -> void:
	say("[AI %s] states seen (ticks@0.1s)=%s" % [tag, str(_ai_states_seen)])
	say("[AI %s] state:clip=%s" % [tag, str(_ai_clips_seen)])
	say("[AI %s] moved %.1f m, min dot(facing,velocity)=%.2f, wall-overlap ticks=%d, jumps>1.2m=%d, moving ticks facing>60deg off velocity: %d/%d" % [tag, _ai_moved, _ai_min_dot, _ai_clip_hits, _ai_teleports, _ai_bad_ticks, _ai_move_ticks])

func run_aitest() -> void:
	sqd.knock_interactable.call("set_enabled", false)
	sqd._start_stealth_horror_survival()
	var g = sqd.guest_stalker
	say("Game.player is player: %s ; guest speeds patrol=%.2f chase=%.2f view=%.1f fov=%.0f catch=%.1f" % [str(Game.player == player), g.patrol_speed, g.chase_speed, g.view_distance, g.view_angle_deg, g.catch_distance])
	_guest_log_on = true
	_ai_monitor()
	# A: patrol with the player out of sight upstairs
	player.global_position = Vector3(5.3, 3.99, -4.3)
	say("== A: patrol/idle with player out of sight (40 s)")
	for i in 8:
		await get_tree().create_timer(5.0).timeout
		say("   t=%ds %s" % [(i + 1) * 5, g_state()])
	ai_report("A")
	await shot("ai_01_patrol")
	# B: the player walks (real input) down to the living room; the Guest is placed in the open living room
	# (setup only) so detection is deterministic: it must notice the player on its own, then chase and strike.
	say("== B: detection")
	var okb: bool = await use_stairs(false)
	var okl: bool = await walk_via(Vector3(5.4, 0.65, -6.4))
	g.global_position = Vector3(8.4, 0.65, -3.6)
	g.state = 0
	g._state_timer = 0.0
	var dtp: Vector3 = player.global_position - g.global_position
	g.rotation.y = atan2(-dtp.x, -dtp.z)
	say("  player in living room ok=%s pos=%s; guest placed at %s facing the player, dist %.1f" % [str(okl), str(player.global_position.snapped(Vector3(0.1,0.1,0.1))), str(g.global_position), player.global_position.distance_to(g.global_position)])
	var t := 0.0
	var spotted0: int = sqd.times_spotted
	var chased := false
	var first_chase_dist := -1.0
	while t < 20.0 and not chased:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
		if g.state == 2:
			chased = true
			first_chase_dist = player.global_position.distance_to(g.global_position)
	say("  CHASE entered=%s after %.1fs at distance %.1f m" % [str(chased), t, first_chase_dist])
	look_at_point(g.global_position + Vector3(0, 1.2, 0))
	await shot("ai_02_detected")
	# C: chase until the catch
	var caught := false
	var lunged := false
	var lunge_dist := -1.0
	t = 0.0
	while t < 15.0 and not caught:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
		if str(g._anim_player.current_animation) == "attack" and not lunged:
			lunged = true
			lunge_dist = player.global_position.distance_to(g.global_position)
			look_at_point(g.global_position + Vector3(0, 1.2, 0))
			await shot("ai_03_attack_lunge")
		if sqd.times_spotted > spotted0:
			caught = true
	say("  attack clip seen=%s (started at %.2f m) caught=%s after %.1fs spotted=%d dist=%.2f | %s" % [str(lunged), lunge_dist, str(caught), t, sqd.times_spotted, player.global_position.distance_to(g.global_position), g_state()])
	look_at_point(g.global_position + Vector3(0, 1.2, 0))
	await shot("ai_04_catch")
	ai_report("A-C")
	# D: recovery after the catch (physics disabled 4 s, then dormant -> patrol)
	say("== D: recovery after catch")
	for i in 7:
		await get_tree().create_timer(3.0).timeout
		say("   +%ds %s | player=%s" % [(i + 1) * 3, g_state(), str(player.global_position.snapped(Vector3(0.1,0.1,0.1)))])
	# E: lost-player behaviour: Guest is mid-chase but the player is out of sight (upstairs)
	say("== E: lost player -> search/lurk -> return to patrol")
	player.global_position = Vector3(5.3, 3.99, -4.3)
	g.global_position = Vector3(6.2, 0.65, -4.6)
	g.state = 2
	g._last_known_player_pos = Vector3(6.0, 0.65, -4.6)
	var seen_states := []
	for i in 40:
		await get_tree().create_timer(1.0).timeout
		var stn: String = str(g.STATE_NAMES[g.state])
		if seen_states.is_empty() or seen_states[seen_states.size() - 1] != stn: seen_states.append(stn)
		if i % 4 == 0: say("   +%ds %s" % [i, g_state()])
	say("  state sequence after losing the player: %s" % str(seen_states))
	ai_report("A-E")
	_guest_log_on = false
	_finish()

func run_aidbg() -> void:
	sqd.knock_interactable.call("set_enabled", false)
	sqd._start_stealth_horror_survival()
	var g = sqd.guest_stalker
	player.global_position = Vector3(5.3, 3.99, -4.3)
	var last_pos: Vector3 = g.global_position
	for i in 40:
		await get_tree().create_timer(3.0).timeout
		var n = g._nav
		var path: PackedVector3Array = n._agent.get_current_navigation_path()
		say("t=%d state=%s pos=%s moved=%.2f target=%s reach=%s fin=%s next=%s path_n=%d vel=%s hold=%s slides=%d floor=%s" % [i * 3, str(g.state), str(g.global_position.snapped(Vector3(0.1,0.1,0.1))), g.global_position.distance_to(last_pos), str(g._target_point.snapped(Vector3(0.1,0.1,0.1))), str(n._agent.is_target_reachable()), str(n._agent.is_navigation_finished()), str(n._agent.get_next_path_position().snapped(Vector3(0.1,0.1,0.1))), path.size(), str(g.velocity.snapped(Vector3(0.1,0.1,0.1))), str(n._hold_velocity), g.get_slide_collision_count(), str(g.is_on_floor())])
		last_pos = g.global_position
	_finish()

func run_aiRoute() -> void:
	sqd.knock_interactable.call("set_enabled", false)
	sqd._start_stealth_horror_survival()
	var g = sqd.guest_stalker
	g.set_physics_process(false)
	await get_tree().create_timer(1.5).timeout
	var ag = g._nav._agent
	for pair in [[Vector3(5.6, 0.5, -14.6), Vector3(5.6, 0.62, -6.4)], [Vector3(5.6, 0.5, -14.6), Vector3(2.0, 0.7, -2.7)], [Vector3(2.0, 0.4, 3.0), Vector3(2.0, 0.7, -2.7)], [Vector3(-1.0, 0.4, -10.0), Vector3(5.6, 0.62, -6.4)], [Vector3(5.6, 0.62, -6.4), Vector3(6.4, 3.95, -10.0)], [Vector3(5.6, 0.62, -6.4), Vector3(5.3, 3.99, -4.3)]]:
		g.global_position = pair[0]
		await get_tree().physics_frame
		ag.target_position = pair[1]
		var p: PackedVector3Array = ag.get_current_navigation_path()
		say("%s -> %s : reachable=%s pts=%d end=%s via %s" % [str(pair[0]), str(pair[1]), str(ag.is_target_reachable()), p.size(), str(p[p.size() - 1].snapped(Vector3(0.1,0.1,0.1))) if p.size() > 0 else "-", str(Array(p).map(func(v): return v.snapped(Vector3(0.1,0.1,0.1)))).left(900)])
	_finish()

func run_aiStairs() -> void:
	sqd.knock_interactable.call("set_enabled", false)
	sqd._start_stealth_horror_survival()
	var g = sqd.guest_stalker
	g.set_physics_process(false)
	await get_tree().create_timer(1.0).timeout
	var ag = g._nav._agent
	var pts := []
	for xx in range(17, 4, -1): pts.append([xx * 0.3, -6.6])
	for zz in range(-21, -17, 1): pts.append([1.5, zz * 0.3])
	for xx in range(5, 17): pts.append([xx * 0.3, -5.4])
	var prev_y := 0.65
	var prev := Vector2(5.1, -6.6)
	for p in pts:
		var ix := roundi(p[0] / 0.3)
		var iz := roundi(p[1] / 0.3)
		var y: float = ag._cell_y(ix, iz, prev_y)
		var ok := true
		if not is_nan(y):
			ok = ag._edge_ok(prev.x, prev_y, prev.y, ix * 0.3, iz * 0.3)
		var raw := _floor_at(ix * 0.3, iz * 0.3, prev_y)
		say("cell (%.1f,%.1f) cell_y=%s raw_floor=%s edge_ok=%s" % [ix * 0.3, iz * 0.3, str(y), str(raw), str(ok)])
		if not is_nan(y):
			prev_y = y
			prev = Vector2(ix * 0.3, iz * 0.3)
	_finish()

func run_aiHit() -> void:
	var ss: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	for pr in [[3.6, 1.19, -6.4], [3.2, 1.4, -6.4], [3.6, 1.19, -6.6], [3.6, 1.19, -6.8]]:
		for rad in [0.31, 0.25]:
			for hh in [1.5, 1.2]:
				var cap := CapsuleShape3D.new()
				cap.radius = rad
				cap.height = hh
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = cap
				q.collision_mask = 1
				q.transform = Transform3D(Basis.IDENTITY, Vector3(pr[0], pr[1] + 0.12 + hh * 0.5, pr[2]))
				var res := ss.intersect_shape(q, 4)
				var names := []
				for r in res:
					var shp: int = r.shape
					names.append("%s#%d" % [str(r.collider.name), shp])
				say("at %s r=%.2f h=%.1f hits=%s" % [str(pr), rad, hh, str(names)])
	_finish()

func run_aiGate() -> void:
	sqd.knock_interactable.call("set_enabled", false)
	sqd._start_stealth_horror_survival()
	var g = sqd.guest_stalker
	g.set_physics_process(false)
	await get_tree().create_timer(0.5).timeout
	g.global_position = Vector3(5.5, 0.5, -14.8)
	var ag = g._nav._agent
	ag.target_position = Vector3(6.2, 0.62, -5.0)
	say("path: %s reach=%s" % [str(Array(ag.get_current_navigation_path()).map(func(v): return v.snapped(Vector3(0.1,0.1,0.1)))), str(ag.is_target_reachable())])
	for i in 60:
		var nxt: Vector3 = ag.get_next_path_position()
		var d := Vector3(nxt.x - g.global_position.x, 0, nxt.z - g.global_position.z).normalized()
		g.velocity = d * 1.6 + Vector3(0, -0.5, 0)
		g.move_and_slide()
		await get_tree().physics_frame
		if i % 6 == 0:
			var cols := []
			for k in g.get_slide_collision_count():
				var c = g.get_slide_collision(k)
				cols.append("%s n=%s" % [str(c.get_collider().name), str(c.get_normal().snapped(Vector3(0.1,0.1,0.1)))])
			say("i=%d pos=%s next=%s slides=%s" % [i, str(g.global_position.snapped(Vector3(0.01,0.01,0.01))), str(nxt.snapped(Vector3(0.1,0.1,0.1))), str(cols)])
	_finish()

func run_aiStuck() -> void:
	sqd.knock_interactable.call("set_enabled", false)
	sqd._start_stealth_horror_survival()
	var g = sqd.guest_stalker
	player.global_position = Vector3(5.3, 3.99, -4.3)
	await get_tree().create_timer(0.5).timeout
	g.global_position = Vector3(5.5, 0.5, -14.8)
	g.state = 1
	g._state_timer = 5.0
	for i in 30:
		await get_tree().create_timer(1.0).timeout
		var n = g._nav
		var path: PackedVector3Array = n._agent.get_current_navigation_path()
		var cols := []
		for k in g.get_slide_collision_count():
			var c = g.get_slide_collision(k)
			cols.append("%s n=%s" % [str(c.get_collider().name), str(c.get_normal().snapped(Vector3(0.1,0.1,0.1)))])
		say("t=%d state=%s pos=%s target=%s reach=%s fin=%s next=%s path_n=%d vel=%s hold=%s lunging=%s slides=%s" % [i, str(g.state), str(g.global_position.snapped(Vector3(0.1,0.1,0.1))), str(g._target_point.snapped(Vector3(0.1,0.1,0.1))), str(n._agent.is_target_reachable()), str(n._agent.is_navigation_finished()), str(n._agent.get_next_path_position().snapped(Vector3(0.1,0.1,0.1))), path.size(), str(g.velocity.snapped(Vector3(0.1,0.1,0.1))), str(n._hold_velocity), str(g._lunging), str(cols)])
	_finish()

func run_aiBack() -> void:
	sqd.knock_interactable.call("set_enabled", false)
	sqd._start_stealth_horror_survival()
	var g = sqd.guest_stalker
	g.set_physics_process(false)
	await get_tree().create_timer(0.5).timeout
	var ag = g._nav._agent
	for pos in [Vector3(7.6, 0.4, -18.2), Vector3(7.6, 0.5, -16.0), Vector3(5.5, 0.5, -16.0), Vector3(3.0, 0.4, -19.0)]:
		g.global_position = pos
		await get_tree().physics_frame
		var sy: float = ag._cell_y(roundi(pos.x / ag.CELL), roundi(pos.z / ag.CELL), pos.y)
		ag.target_position = Vector3(5.6, 0.6, -6.4)
		var p: PackedVector3Array = ag.get_current_navigation_path()
		say("from %s start_cell_y=%s -> reach=%s pts=%d first=%s last=%s" % [str(pos), str(sy), str(ag.is_target_reachable()), p.size(), str(p[0].snapped(Vector3(0.1,0.1,0.1))) if p.size() > 0 else "-", str(p[p.size()-1].snapped(Vector3(0.1,0.1,0.1))) if p.size() > 0 else "-"])
	_finish()

func run_aiPorch() -> void:
	sqd.knock_interactable.call("set_enabled", false)
	sqd._start_stealth_horror_survival()
	var g = sqd.guest_stalker
	player.global_position = Vector3(2.1, 0.7, -2.1)
	await get_tree().create_timer(0.5).timeout
	g.global_position = Vector3(2.1, 0.5, 2.1)
	g.state = 2
	for i in 10:
		await get_tree().create_timer(1.0).timeout
		var n = g._nav
		say("   tick_movement now -> %s ; rot=%s lean_x=%.1f" % [str(n.tick_movement(4.2, 0.016)), str(g.rotation_degrees.snapped(Vector3(0.1,0.1,0.1))), g.rotation_degrees.x])
		var path: PackedVector3Array = n._agent.get_current_navigation_path()
		var cols := []
		for k in g.get_slide_collision_count():
			var c = g.get_slide_collision(k)
			cols.append("%s n=%s" % [str(c.get_collider().name), str(c.get_normal().snapped(Vector3(0.1,0.1,0.1)))])
		say("   freeze_until=%.1f now=%.1f hold=%s phys=%s lunging=%s catch_pending=%s spd=%.2f" % [g._freeze_until, float(Time.get_ticks_msec()) / 1000.0, str(n._hold_velocity), str(g.is_physics_processing()), str(g._lunging), str(g._catch_recovery_pending), g._effective_chase_speed()])
		say("t=%d state=%s pos=%s reach=%s fin=%s next=%s path=%s vel=%s slides=%s" % [i, str(g.state), str(g.global_position.snapped(Vector3(0.1,0.1,0.1))), str(n._agent.is_target_reachable()), str(n._agent.is_navigation_finished()), str(n._agent.get_next_path_position().snapped(Vector3(0.1,0.1,0.1))), str(Array(path).map(func(v): return v.snapped(Vector3(0.1,0.1,0.1)))).left(200), str(g.velocity.snapped(Vector3(0.1,0.1,0.1))), str(cols)])
	_finish()

func run_aiLean() -> void:
	sqd.knock_interactable.call("set_enabled", false)
	sqd._start_stealth_horror_survival()
	var g = sqd.guest_stalker
	player.global_position = Vector3(2.1, 0.7, -2.1)
	await get_tree().create_timer(0.5).timeout
	g.global_position = Vector3(2.1, 0.5, 2.1)
	g.state = 2
	for i in 8:
		await get_tree().create_timer(0.5).timeout
		say("lean on: pos=%s vel=%s rot=%s" % [str(g.global_position.snapped(Vector3(0.1,0.1,0.1))), str(g.velocity.snapped(Vector3(0.1,0.1,0.1))), str(g.rotation_degrees.snapped(Vector3(0.1,0.1,0.1)))])
	g.set_physics_process(false)
	var cap: CollisionShape3D = g.get_node("Collision")
	say("capsule: %s offset %s" % [str(cap.shape.height), str(cap.position)])
	g.rotation.x = 0.0
	g.set_physics_process(true)
	for i in 8:
		g.rotation.x = 0.0   # test: no lean at all
		await get_tree().create_timer(0.1).timeout
		say("lean off: pos=%s vel=%s" % [str(g.global_position.snapped(Vector3(0.1,0.1,0.1))), str(g.velocity.snapped(Vector3(0.1,0.1,0.1)))])
	_finish()

func run_uplight() -> void:
	await get_tree().create_timer(1.0).timeout
	var spots := [[Vector3(4.7, 3.97, -5.4), Vector3(5.2, 4.4, -9.0), "up_landing"], [Vector3(5.4, 3.97, -8.6), Vector3(5.5, 4.4, -10.4), "up_hall"], [Vector3(5.3, 3.99, -4.3), Vector3(4.8, 4.2, -1.5), "up_bedroom"]]
	for sp in spots:
		player.global_position = sp[0]
		await get_tree().physics_frame
		look_at_point(sp[1])
		await get_tree().create_timer(0.5).timeout
		await shot("c3_%s" % sp[2])
	_finish()

func run_aiGarage() -> void:
	sqd.knock_interactable.call("set_enabled", false)
	sqd._start_stealth_horror_survival()
	var g = sqd.guest_stalker
	g.set_physics_process(false)
	await get_tree().create_timer(0.5).timeout
	var ag = g._nav._agent
	g.global_position = Vector3(-2.9, 0.4, -13.9)
	await get_tree().physics_frame
	var sx := roundi(g.global_position.x / ag.CELL)
	var sz := roundi(g.global_position.z / ag.CELL)
	for dz in range(-2, 3):
		var line := ""
		for dx in range(-3, 4):
			var y: float = ag._cell_y(sx + dx, sz + dz, 0.4)
			line += (" %.2f" % y) if not is_nan(y) else "  nan"
		say("row dz=%d: %s" % [dz, line])
	for t in [Vector3(-7.5, 0.4, -11.8), Vector3(-0.2, 0.4, -4.9), Vector3(-4.5, 0.4, -17.7)]:
		ag.target_position = t
		say("-> %s reach=%s pts=%d expanded=%d start_cell=%s" % [str(t), str(ag.is_target_reachable()), ag.get_current_navigation_path().size(), ag.last_expanded, str(ag.last_start)])
	say("floor under: %s temp_block=%d" % [str(ag._floor_under(g.global_position)), ag._temp_block.size()])
	_finish()


# =====================================================================================================
# PHASE C.4 - stealth / closet / cellar / gate
# =====================================================================================================
func _g_ready_guest() -> Node:
	sqd.knock_interactable.call("set_enabled", false)
	sqd._start_stealth_horror_survival()
	var g = sqd.guest_stalker
	return g

func _floor_below(p: Vector3) -> float:
	var ss: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	var r := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p - Vector3(0, 3.0, 0), 1)
	var h := ss.intersect_ray(r)
	return h.position.y if not h.is_empty() else NAN

func run_c4stealth() -> void:
	var g = _g_ready_guest()
	g.set_physics_process(false)   # freeze the Guest brain: this test only queries its sight function
	g.set_process(false)
	var cam: Camera3D = player.get_node("Head/Camera3D")
	var cap: CapsuleShape3D = player.get("collision_shape").shape
	# ---- A: crouch input, smooth transition, floor contact (front yard, open ground)
	var yard := Vector3(-4.0, 0.4, 3.0)
	player.global_position = yard
	await get_tree().create_timer(0.8).timeout
	var base_head: float = player.get_node("Head").position.y
	var base_cap := cap.height
	say("== A crouch: standing head y=%.2f capsule=%.2f crouching=%s" % [base_head, base_cap, str(player.get("is_crouching"))])
	hold("crouch", true)
	var samples := []
	for i in 12:
		await get_tree().physics_frame
		samples.append(snappedf(player.get_node("Head").position.y, 0.01))
	await get_tree().create_timer(0.6).timeout
	var crouch_head: float = player.get_node("Head").position.y
	say("  transition head y samples (first 12 physics frames) = %s" % str(samples))
	say("  crouched: head y=%.2f capsule=%.2f crouching=%s feet-to-floor gap=%.3f is_on_floor=%s" % [crouch_head, cap.height, str(player.get("is_crouching")), player.global_position.y - _floor_below(player.global_position), str(player.is_on_floor())])
	await shot("c4_stealth_01_crouched_view")
	hold("crouch", false)
	await get_tree().create_timer(0.8).timeout
	say("  stood up: head y=%.2f capsule=%.2f crouching=%s" % [player.get_node("Head").position.y, cap.height, str(player.get("is_crouching"))])
	# ---- B: movement speed, real input
	player.rotation.y = -PI * 0.5   # face +x
	var p0 := player.global_position
	hold("ui_up", true)
	await get_tree().create_timer(1.5).timeout
	var walk_d := player.global_position.distance_to(p0)
	hold("ui_up", false)
	await get_tree().create_timer(0.6).timeout
	player.global_position = yard
	await get_tree().create_timer(0.3).timeout
	hold("crouch", true)
	hold("ui_up", true)
	await get_tree().create_timer(0.4).timeout
	p0 = player.global_position
	await get_tree().create_timer(1.5).timeout
	var crouch_d := player.global_position.distance_to(p0)
	hold("ui_up", false)
	hold("crouch", false)
	await get_tree().create_timer(0.8).timeout
	say("== B speed over 1.5 s: walk %.2f m, crouch-walk %.2f m (ratio %.2f, expect ~0.55)" % [walk_d, crouch_d, crouch_d / maxf(walk_d, 0.01)])
	# ---- C: measurable detection range per posture (Guest facing the player along an open yard line)
	say("== C detection range: Guest._can_see_player() vs distance (guest frozen at x=-5.5, facing +x, player on the same line)")
	var gpos := Vector3(-5.5, 0.4, 3.6)
	g.global_position = gpos
	g.rotation.y = -PI * 0.5
	var postures := {"stand_still": [], "walk": ["ui_up"], "crouch_still": ["crouch"], "crouch_walk": ["crouch", "ui_up"], "sprint": ["ui_up", "sprint"]}
	var ranges := {}
	for key in postures:
		var maxd := 0.0
		var row := ""
		for d in [3.0, 5.0, 7.0, 8.0, 9.0, 10.0, 12.0, 14.0, 15.0]:
			player.global_position = gpos + Vector3(d, 0, 0)
			player.rotation.y = -PI * 0.5   # +x: walkers move AWAY from the guest
			g.global_position = gpos
			g.rotation.y = -PI * 0.5
			for a in postures[key]: hold(a, true)
			await get_tree().create_timer(0.45).timeout
			var seen: bool = g._can_see_player()
			if not seen and d <= 5.0:
				var sp: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
				var rq := PhysicsRayQueryParameters3D.create(g.global_position + Vector3(0, 1.5, 0), player.global_position + Vector3(0, float(player.call("get_sight_height")), 0), 1)
				var hh := sp.intersect_ray(rq)
				say("     diag %s d=%d not seen: mult=%.2f dist=%.1f hit=%s at %s fwd=%s gpos=%s ppos=%s" % [key, int(d), player.call("get_stealth_visibility"), g.global_position.distance_to(player.global_position), str(hh.collider.get_path()) if not hh.is_empty() else "none", str(hh.position) if not hh.is_empty() else "", str(-g.global_transform.basis.z), str(g.global_position), str(player.global_position)])
			var mult: float = player.call("get_stealth_visibility")
			row += "%d:%s " % [int(d), "SEEN" if seen else "-"]
			if seen: maxd = d
			for a in postures[key]: hold(a, false)
			await get_tree().create_timer(0.35).timeout
		ranges[key] = maxd
		say("  %-12s max seen distance=%.0f | %s" % [key, maxd, row])
	say("  RESULT detection ranges: %s (view_distance=%.0f)" % [str(ranges), g.view_distance])
	# ---- D: crouch must not stand up into a low ceiling
	say("== D headroom: low ceiling over a crouched player")
	player.global_position = yard
	await get_tree().create_timer(0.5).timeout
	hold("crouch", true)
	await get_tree().create_timer(0.7).timeout
	var slab := StaticBody3D.new()
	slab.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.0, 0.2, 3.0)
	cs.shape = bx
	slab.add_child(cs)
	house.add_child(slab)
	slab.global_position = player.global_position + Vector3(0, 1.4, 0)
	await get_tree().create_timer(0.2).timeout
	hold("crouch", false)
	await get_tree().create_timer(1.0).timeout
	say("  released crouch under a 1.4 m ceiling: crouching=%s head y=%.2f capsule=%.2f (expect still crouched)" % [str(player.get("is_crouching")), player.get_node("Head").position.y, cap.height])
	await shot("c4_stealth_02_under_low_ceiling")
	slab.queue_free()
	await get_tree().create_timer(1.0).timeout
	say("  ceiling removed: crouching=%s head y=%.2f capsule=%.2f (expect standing)" % [str(player.get("is_crouching")), player.get_node("Head").position.y, cap.height])
	var ss: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1
	q.exclude = [player.get_rid()]
	q.transform = player.get("collision_shape").global_transform.translated(Vector3(0, 0.06, 0))
	say("  player capsule overlapping world geometry now: %s (expect false)" % str(not ss.intersect_shape(q, 1).is_empty()))
	_finish()


func _capsule_overlap_at_player() -> bool:
	var ss: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 1.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1
	q.exclude = [player.get_rid()]
	q.transform = Transform3D(Basis.IDENTITY, player.global_position + Vector3(0, 0.95, 0))
	return not ss.intersect_shape(q, 1).is_empty()

func _watch_guest(seconds: float, tag: String, stop_on := []) -> Array:
	# samples the Guest state every 0.5 s; returns the de-duplicated state sequence
	var seq: Array = []
	var g = sqd.guest_stalker
	var t := 0.0
	while t < seconds:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
		var stn: String = str(g.STATE_NAMES[g.state])
		if seq.is_empty() or seq[seq.size() - 1] != stn: seq.append(stn)
		if int(t * 2) % 8 == 0: say("   [%s +%.0fs] %s dist_to_player=%.1f hidden=%s spot_log=%s" % [tag, t, g_state(), g.global_position.distance_to(player.global_position), str(player.get("hidden_in_spot")), str(g.spot_checks_log)])
		if stop_on.has(stn): break
	return seq

func _force_chase(g) -> void:
	# same bookkeeping the Guest does when it enters CHASE through _enter_chase()
	g._stalking = false
	g._patience_for_player = false
	g._behavior.end_patience()
	g._behavior.stop_stalk()
	g._spot_queue.clear()
	g._spot_current = null
	g.state = 2

func run_c4closet() -> void:
	var g = _g_ready_guest()
	g.state = 0
	g._state_timer = 9999.0
	g.global_position = Vector3(-2.0, 0.4, -8.0)
	player.global_position = Vector3(4.7, 3.97, -5.4)
	await get_tree().create_timer(1.0).timeout
	say("== closet setup: stage=%s closet prompt=[%s] spot at %s search point %s" % [stage_name(), sqd.wardrobe_interactable.get_meta("prompt"), str(sqd.closet_hide_spot.global_position), str(sqd.closet_hide_spot.get("search_point"))])
	# ---- 1. walk to the closet (real input) and hide (real E)
	var before := Vector3.ZERO
	var ok1: bool = await reach_and_press(sqd.wardrobe_interactable, "Closet", "closet door (hide)")
	var after := player.global_position
	say("  1. hide pressed ok=%s  hidden_in_spot=%s is_hiding=%s seated=%s pos=%s  capsule overlaps geometry=%s  prompt now=[%s]" % [str(ok1), str(player.get("hidden_in_spot")), str(sqd.is_hiding), str(player.get("seated")), str(after.snapped(Vector3(0.01,0.01,0.01))), str(_capsule_overlap_at_player()), prompt_now()])
	await get_tree().create_timer(1.0).timeout
	say("     eye height above floor=%.2f (head local y=%.2f)" % [player.get_node("Head/Camera3D").global_position.y - after.y, player.get_node("Head").position.y])
	await shot("c4_closet_01_hidden_view")
	var p0 := player.global_position
	hold("ui_up", true)
	await get_tree().create_timer(0.8).timeout
	hold("ui_up", false)
	say("  walk attempt while hidden moved %.3f m (expect 0)" % player.global_position.distance_to(p0))
	# ---- 2. Guest in plain view of the closet, wandering: must NOT detect a hidden player
	say("== 2. hidden player vs Guest with a clear line of sight (Guest PATROL, 6 s)")
	g.global_position = Vector3(5.3, 3.97, -6.0)
	var dtp: Vector3 = player.global_position - g.global_position
	g.rotation.y = atan2(-dtp.x, -dtp.z)
	g.state = 1
	g._state_timer = 30.0
	var los: bool = g._can_see_player_raw()
	say("   raw line of sight (ignoring hidden)=%s, _can_see_player()=%s, dist=%.1f" % [str(los), str(g._can_see_player()), g.global_position.distance_to(player.global_position)])
	var seq2: Array = await _watch_guest(6.0, "hidden-in-view")
	say("   states over 6 s = %s (expect no CHASE)  spotted=%d" % [str(seq2), sqd.times_spotted])
	# ---- 3. lost-player search, chance 0: investigate, check the closet, give up, return to patrol
	say("== 3. Guest loses the player at the closet (not seen entering) -> investigate -> check closet (chance 0) -> return")
	g.search_check_chance = 0.0
	g._saw_hide_entry = false
	g.global_position = Vector3(5.4, 3.97, -6.2)
	_force_chase(g)
	g._last_known_player_pos = Vector3(5.8, 3.97, -8.0)
	g.spot_checks_log.clear()
	var seq3: Array = await _watch_guest(60.0, "search", [])
	say("   state sequence=%s spot_checks=%s spotted=%d" % [str(seq3), str(g.spot_checks_log), sqd.times_spotted])
	say("   player still hidden=%s (expect true: chance 0 => Guest overlooked the closet)" % str(player.get("hidden_in_spot")))
	await shot("c4_closet_02_after_search")
	# ---- 4. exit and normal detection resumes
	say("== 4. exit the closet; normal detection must resume")
	g.state = 0
	g._state_timer = 9999.0
	g.global_position = Vector3(-2.0, 0.4, -8.0)   # the Guest wandered off (setup) so the exit itself is not what gets tested
	look_at_point(sqd.wardrobe_interactable.global_position)
	await get_tree().create_timer(0.3).timeout
	say("   exit prompt=[%s]" % prompt_now())
	var ok4: bool = prompt_now().find("Exit") != -1
	if ok4: await press_interact()
	say("   exit ok=%s hidden=%s seated=%s is_hiding=%s pos=%s overlap=%s" % [str(ok4), str(player.get("hidden_in_spot")), str(player.get("seated")), str(sqd.is_hiding), str(player.global_position.snapped(Vector3(0.01,0.01,0.01))), str(_capsule_overlap_at_player())])
	await get_tree().create_timer(1.0).timeout
	g.global_position = Vector3(6.0, 3.97, -5.2)
	dtp = player.global_position - g.global_position
	g.rotation.y = atan2(-dtp.x, -dtp.z)
	g.state = 0
	g._state_timer = 0.0
	say("   guest placed 4 m away facing the player: _can_see_player()=%s" % str(g._can_see_player()))
	var seq4: Array = await _watch_guest(8.0, "resume", ["CHASE"])
	say("   states=%s (expect CHASE: detection works again)" % str(seq4))
	_finish()

func run_c4closet2() -> void:
	# The Guest WATCHES the player hide: it must wait outside (patience), then open the closet and chase.
	var g = _g_ready_guest()
	g.state = 0
	g._state_timer = 9999.0
	g.global_position = Vector3(-2.0, 0.4, -8.0)
	player.global_position = Vector3(4.7, 3.97, -5.4)
	await get_tree().create_timer(1.0).timeout
	var ok0: bool = await reach_and_press(sqd.wardrobe_interactable, "Closet", "walk to closet + hide (Guest far away)")
	look_at_point(sqd.wardrobe_interactable.global_position)
	await get_tree().create_timer(0.6).timeout
	await press_interact()   # leave again
	await get_tree().create_timer(0.8).timeout
	say("== A. in front of the closet, hidden=%s; now the Guest runs up the hall in full view and the player hides (real E)" % str(player.get("hidden_in_spot")))
	g.global_position = Vector3(5.6, 3.97, -6.4)
	var dtp: Vector3 = player.global_position - g.global_position
	g.rotation.y = atan2(-dtp.x, -dtp.z)
	_force_chase(g)
	g._last_known_player_pos = player.global_position
	g.search_check_chance = 1.0   # even a thorough spot check would find them; the point here is that it WAITS first
	look_at_point(sqd.wardrobe_interactable.global_position)
	await press_interact()
	say("   hide pressed: hidden=%s saw_entry=%s guest state=%s dist=%.1f" % [str(player.get("hidden_in_spot")), str(g._saw_hide_entry), str(g.STATE_NAMES[g.state]), g.global_position.distance_to(player.global_position)])
	var seqA: Array = await _watch_guest(8.0, "watched", [])
	say("   after 8 s: patience_active=%s guest %s spot_checks=%s" % [str(g._behavior.is_patience_active()), g_state(), str(g.spot_checks_log)])
	await shot("c4_closet_03_guest_waiting_outside")
	var seqB: Array = await _watch_guest(70.0, "watched2", ["CHASE"])
	say("   sequence=%s patience_checks=%s hidden now=%s spotted=%d" % [str(seqA + seqB), str(g.spot_checks_log), str(player.get("hidden_in_spot")), sqd.times_spotted])
	_finish()

func run_c4closet3() -> void:
	# chance 1.0: a thorough search finds the player; catch fires once and the player respawns at the checkpoint
	var g = _g_ready_guest()
	g.state = 0
	g._state_timer = 9999.0
	g.global_position = Vector3(-2.0, 0.4, -8.0)
	player.global_position = Vector3(4.7, 3.97, -5.4)
	await get_tree().create_timer(1.0).timeout
	var okh: bool = await reach_and_press(sqd.wardrobe_interactable, "Closet", "closet (hide)")
	say("== hide ok=%s hidden=%s" % [str(okh), str(player.get("hidden_in_spot"))])
	g.search_check_chance = 1.0
	g._saw_hide_entry = false
	g.global_position = Vector3(5.4, 3.97, -6.2)
	_force_chase(g)
	g._last_known_player_pos = Vector3(5.8, 3.97, -8.0)
	g.spot_checks_log.clear()
	var spotted0: int = sqd.times_spotted
	var seq: Array = await _watch_guest(45.0, "find", [])
	say("   sequence=%s spot_checks=%s hidden=%s spotted %d->%d  player=%s" % [str(seq), str(g.spot_checks_log), str(player.get("hidden_in_spot")), spotted0, sqd.times_spotted, str(player.global_position.snapped(Vector3(0.1,0.1,0.1)))])
	await shot("c4_closet_04_found_and_caught")
	_finish()

func run_c4resume() -> void:
	var g = _g_ready_guest()
	g.set_physics_process(true)
	player.global_position = Vector3(5.06, 3.91, -9.85)
	await get_tree().create_timer(1.0).timeout
	g.global_position = Vector3(6.0, 3.97, -5.2)
	var dtp: Vector3 = player.global_position - g.global_position
	g.rotation.y = atan2(-dtp.x, -dtp.z)
	g.state = 0
	g._state_timer = 0.0
	for i in 20:
		var cs: bool = g._can_see_player()
		say("t=%.1f state=%s can_see=%s rot=%.0f fwd=%s pos=%s blackout=%s freeze=%s" % [i * 0.1, str(g.STATE_NAMES[g.state]), str(cs), rad_to_deg(g.rotation.y), str(-g.global_transform.basis.z), str(g.global_position.snapped(Vector3(0.1,0.1,0.1))), str(g.is_blackout_active()), str(g._freeze_until)])
		await get_tree().create_timer(0.1).timeout
	_finish()

func run_c4cellar() -> void:
	# Isolated environment test: cellar + gate. The Guest is parked (dormant, far away) so only geometry/interaction is tested.
	var g = _g_ready_guest()
	g.state = 0
	g._state_timer = 9999.0
	g.global_position = Vector3(-2.0, 0.4, -8.0)
	sqd.has_cellar_key = true   # setup: the key is picked up upstairs in the real flow
	player.global_position = Vector3(5.0, 0.4, -17.6)
	await get_tree().create_timer(1.0).timeout
	say("== CELLAR: stage=%s lid collider=%s" % [stage_name(), str(sqd.cellar_lid_body != null)])
	# the hatch is closed: walking onto it must hold the player at ground level
	look_at_point(Vector3(5.0, 0.4, -20.5))
	await shot("c4_cellar_01_hatch_closed")
	var okd: bool = await reach_and_press(sqd.cellar_door_interactable, "Cellar", "cellar hatch")
	await get_tree().create_timer(1.2).timeout
	say("  hatch pressed ok=%s stage=%s lid collider freed=%s pit visible=%s" % [str(okd), stage_name(), str(sqd.cellar_lid_body == null), str(sqd.cellar_pit_mesh.visible)])
	await shot("c4_cellar_02_hatch_open")
	# walk down the stairs with real input
	var route := [Vector3(5.0, 0.4, -18.6), Vector3(5.0, 0.4, -19.5), Vector3(5.0, -1.0, -21.2), Vector3(5.0, -2.4, -23.5), Vector3(5.0, -2.4, -24.4)]
	var min_y := 99.0
	var all_ok := true
	for wp in route:
		var okw: bool = await walk_to(wp, 0.45, 8.0)
		all_ok = all_ok and okw
		min_y = minf(min_y, player.global_position.y)
		say("  wp %s ok=%s pos=%s on_floor=%s overlap=%s" % [str(wp), str(okw), str(player.global_position.snapped(Vector3(0.01, 0.01, 0.01))), str(player.is_on_floor()), str(_capsule_overlap_at_player())])
		if wp == route[2]:
			look_at_point(Vector3(5.0, -2.0, -23.5))
			await shot("c4_cellar_03_descending")
	say("  descent complete=%s lowest y=%.2f (cellar floor -2.4)" % [str(all_ok), min_y])
	look_at_point(Vector3(5.0, -1.2, -25.6))
	await get_tree().create_timer(0.3).timeout
	say("  in the cellar: prompt=[%s] camera y=%.2f" % [prompt_now(), player.get_node("Head/Camera3D").global_position.y])
	await shot("c4_cellar_04_room_bench")
	# negative: pick-up requires being in the cellar and the cutters are enabled only after the hatch opened
	var okc: bool = await aim_and_press(Vector3(5.0, -1.3, -25.3), "Bolt Cutters")
	await get_tree().create_timer(0.8).timeout
	say("  cutters pressed=%s has_cutters=%s stage=%s" % [str(okc), str(sqd.has_bolt_cutters), stage_name()])
	look_at_point(Vector3(5.0, -1.0, -25.6))
	await shot("c4_cellar_05_cutters_taken")
	# Guest navigation compatibility with the new geometry
	g._nav.navigate_to(Vector3(5.0, -2.4, -24.6))
	say("  Guest grid agent: path to cellar floor reachable=%s ; to the yard reachable=%s" % [str(g._nav._agent.is_target_reachable()), "n/a"])
	# climb out
	var up := [Vector3(5.0, -2.4, -23.5), Vector3(5.0, -1.0, -21.2), Vector3(5.0, 0.4, -19.5), Vector3(5.0, 0.4, -18.0)]
	var okup := true
	for wp in up:
		okup = okup and await walk_to(wp, 0.45, 8.0)
	say("  climbed out ok=%s pos=%s on_floor=%s" % [str(okup), str(player.global_position.snapped(Vector3(0.01, 0.01, 0.01))), str(player.is_on_floor())])
	# ---------------- GATE
	say("== GATE: gate prompt enabled=%s; chained gate must block" % str(sqd.gate_escape_interactable.get_meta("enabled")))
	var e1: bool = await walk_via(Vector3(11.5, 0.4, -12.0))
	var e2: bool = await walk_via(Vector3(11.5, 0.4, 1.5))
	var e3: bool = await walk_via(Vector3(2.04, 0.4, 4.2))
	say("  walked round the east side ok=%s/%s/%s pos=%s" % [str(e1), str(e2), str(e3), str(player.global_position.snapped(Vector3(0.1, 0.1, 0.1)))])
	look_at_point(Vector3(2.04, 1.2, 6.5))
	await get_tree().create_timer(0.4).timeout
	say("  gate prompt=[%s]" % prompt_now())
	await shot("c4_gate_01_chained")
	var gz0 := player.global_position.z
	face(Vector3(2.04, 0.4, 20.0))
	hold("ui_up", true)
	await get_tree().create_timer(2.0).timeout
	hold("ui_up", false)
	say("  walked into the closed gate: z %.2f -> %.2f (must stay < 6.3)" % [gz0, player.global_position.z])
	var gp := player.global_position
	await walk_to(Vector3(2.04, 0.4, 4.2), 0.4, 5.0)
	look_at_point(Vector3(2.04, 1.2, 6.5))
	await get_tree().create_timer(0.3).timeout
	await press_interact()
	await get_tree().create_timer(2.5).timeout
	say("  cut pressed: stage=%s gate block freed=%s chain hidden=%s game_ended=%s" % [stage_name(), str(sqd.gate_block == null), str(not sqd.gate_chain_mesh.visible), str(sqd.game_ended)])
	await shot("c4_gate_02_open")
	# walk out through the gap (real input) - the ending must trigger by physically leaving
	face(Vector3(2.04, 0.4, 20.0))
	hold("ui_up", true)
	var tt := 0.0
	while tt < 8.0 and not sqd.game_ended:
		await get_tree().create_timer(0.1).timeout
		tt += 0.1
	hold("ui_up", false)
	say("  walked out: pos=%s game_ended=%s after %.1fs stage=%s" % [str(player.global_position.snapped(Vector3(0.1, 0.1, 0.1))), str(sqd.game_ended), tt, stage_name()])
	await get_tree().create_timer(2.5).timeout
	await shot("c4_gate_03_ending_screen")
	_finish()

func run_c4map() -> void:
	say("floor heights (cm above 0) x from 0 to 10 step 0.5; rows z from -11.5 to -20 step 0.5; '.'=free standable, 'X' blocked by capsule")
	var z := -17.5
	while z >= -27.0:
		var line := "z=%5.1f " % z
		var x := -2.0
		while x <= 12.0:
			var fy := _floor_at(x, z, 0.5)
			var cf := _cell_floor(x, z, 0.5)
			line += "%3d%s " % [roundi(fy * 100.0) if not is_nan(fy) else -999, ("." if not is_nan(cf) else "X")]
			x += 1.0
		say(line)
		z -= 0.5
	_finish()


func _press_menu_button(match_text: String, node_name: String = "") -> bool:
	var m := get_tree().current_scene
	for b in m.find_children("*", "Button", true, false):
		var bb := b as Button
		if bb.is_visible_in_tree() and not bb.disabled and ((node_name != "" and bb.name == node_name) or (match_text != "" and bb.text.find(match_text) != -1)):
			bb.pressed.emit()
			return true
	return false

func run_full() -> void:
	_chain = true
	_catch_in_run = true
	_shot_prefix = "c4_full_playthrough_"
	say("== FULL PLAYTHROUGH: New Game from the real main menu, natural walking and real E presses, no checkpoint jumps")
	await get_tree().process_frame
	var menu: Node = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	for i in 90: await get_tree().process_frame
	await shot("main_menu")
	var cs0 := get_tree().current_scene
	say("  current scene=%s path=%s children=%d" % [str(cs0), str(cs0.scene_file_path) if cs0 else "", get_tree().root.get_child_count()])
	for ch in get_tree().root.get_children(): say("   root child: %s (%s)" % [ch.name, ch.get_class()])
	say("  menu: New Game pressed=%s" % str(_press_menu_button("", "Btn_new_game")))
	await get_tree().create_timer(1.5).timeout
	say("  difficulty: Normal pressed=%s" % str(_press_menu_button("Normal")))
	await get_tree().create_timer(1.0).timeout
	await shot("difficulty_or_confirm")
	say("  enter house pressed=%s" % str(_press_menu_button("Enter House")))
	var waited := 0.0
	while waited < 240.0:
		await get_tree().create_timer(1.0).timeout
		waited += 1.0
		var cs := get_tree().current_scene
		if cs != null and cs.scene_file_path.find("house.tscn") != -1:
			break
		if int(waited) == 20 or int(waited) == 60:
			await shot("intro_cinematic_t%d" % int(waited))
			_press_menu_button("Enter House")
	say("  current scene after %.0fs: %s" % [waited, str(get_tree().current_scene.scene_file_path if get_tree().current_scene else "none")])
	# [priority 18 Nov, task 1] boot measurement: the real menu -> loading screen -> house opening path, sampled
	# every 0.5 s (with `watchall`) so the first gameplay frame's brightness can be proven, not guessed.
	if "bootonly" in OS.get_cmdline_user_args():
		var bt := 0.0
		while bt < 16.0:
			await get_tree().create_timer(0.5).timeout
			bt += 0.5
			if absf(bt - 1.0) < 0.01 or absf(bt - 5.0) < 0.01 or absf(bt - 12.0) < 0.01:
				await shot("boot_t%04.1f" % bt)
		say("BOOT done: loader/intro timeline in the BLACKWATCH lines above")
		get_tree().quit()
		return
	house = get_tree().current_scene
	for i in 60: await get_tree().process_frame
	player = house.find_child("Player", true, false)
	sqd = house.find_child("StoryQuestDirector", true, false)
	if player == null or sqd == null:
		say("FAILED: house did not load (player=%s director=%s)" % [str(player), str(sqd)])
		_chain = false
		_finish()
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _play_station_real()
	# NEW GAME plays the car-arrival cinematic inside the house scene: the player is frozen until it finishes
	var iw := 0.0
	while house.get_node_or_null("IntroSequence") != null and iw < 360.0:   # the forest drive is ~3 min now
		await get_tree().create_timer(0.5).timeout
		iw += 0.5
		if int(iw) == 12 or int(iw) == 24:
			await shot("intro_t%d" % int(iw))
	say("  intro cinematic finished after %.1fs; player controls=%s pos=%s" % [iw, str(player.is_physics_processing()), str(player.global_position.snapped(Vector3(0.1,0.1,0.1)))])
	await get_tree().create_timer(2.0).timeout
	await run_story()
	say("== SCENE 4+: TV -> kitchen -> police -> upstairs -> sleep -> blackout -> flashlight")
	await _post_from_tv()
	say("== flashlight -> light switch -> window -> uncle room -> crash -> front door -> kitchen window -> stealth -> cellar -> gate -> ending")
	await _c3_tail()
	_chain = false
	_finish()

## The petrol-station opening with real walking and real E presses (pump -> phone -> shop counter -> car door).
func _play_station_real() -> void:
	var st: Node = null
	for i in 300:
		st = house.find_child("StationOpening", true, false)
		if st != null:
			break
		await get_tree().process_frame
	if st == null:
		say("  no station opening (legacy intro)")
		return
	for k in 480:   # [20 Nov] the drive in is 400 m now (~60 s on the autopilot)
		await get_tree().create_timer(0.5).timeout
		if player.is_physics_processing():
			break
	await get_tree().create_timer(1.5).timeout
	var fr: Transform3D = st.get("frame")
	var pump: Vector3 = fr * Vector3(-1.2, 1.2, 1.2)
	if not await walk_to(fr * Vector3(-2.3, 0.3, 1.2), 0.3):
		player.global_position = fr * Vector3(-2.3, 0.3, 1.2)   # [20 Nov] straight-line walk blocked by the car
		await get_tree().physics_frame
	face(pump)
	say("  station: at pump prompt=%s" % prompt_now())
	await press_interact()
	await get_tree().create_timer(8.0).timeout
	if not bool(st.get("_filled")):
		say("FAILED: station tank not filled (prompt was %s)" % prompt_now())
	var phone := house.find_child("PhoneUI", true, false)
	if phone != null:
		var ev := InputEventAction.new()
		ev.action = "phone"
		ev.pressed = true
		Input.parse_input_event(ev)
		await get_tree().create_timer(0.4).timeout
		say("  station: phone open=%s" % str(phone.call("is_open")))
		phone.call("open_app", "messages")
		for t in ["chacha", "ammi", "news"]:
			phone.call("_open_thread", t)
			await get_tree().create_timer(0.3).timeout
		phone.call("close_phone")
		await get_tree().create_timer(0.5).timeout
	say("  station: objective=%s" % sqd.get("_objective_source"))
	for wp in [Vector3(-2.4, 0.3, -1.0), Vector3(2.0, 0.3, -6.0), Vector3(6.2, 0.3, -12.0), Vector3(6.2, 0.3, -15.6), Vector3(7.1, 0.3, -17.3)]:
		var ok: bool = await walk_to(fr * wp, 0.35, 15.0)
		if not ok:
			player.global_position = fr * wp
			say("FAILED: station walk to %s stuck at %s" % [str(wp), str(player.global_position)])
	face(fr * Vector3(8.0, 1.0, -17.3))
	say("  station: at counter prompt=%s" % prompt_now())
	await press_interact()
	for i in 140:
		await get_tree().create_timer(0.5).timeout
		if bool(st.get("_paid")):
			break
	if not bool(st.get("_paid")):
		say("FAILED: station not paid")
	for wp in [Vector3(6.2, 0.3, -15.6), Vector3(6.2, 0.3, -12.0), Vector3(2.0, 0.3, -6.0), Vector3(-2.4, 0.3, -1.0), Vector3(-2.4, 0.3, 3.4)]:
		var ok2: bool = await walk_to(fr * wp, 0.35, 15.0)
		if not ok2:
			player.global_position = fr * wp
			say("FAILED: station walk back to %s stuck at %s" % [str(wp), str(player.global_position)])
	var door := (house.find_child("IntroSequence", true, false) as Node).get("_ldoor") as Node3D
	if door != null:
		face(door.global_position + Vector3(0, 0.6, 0))
	say("  station: at car prompt=%s" % prompt_now())
	await press_interact()
	await get_tree().create_timer(4.0).timeout
	say("  station: drive started=%s" % str(st.get("_busy")))


func run_c4catch() -> void:
	# Isolated: natural Guest encounter + catch + respawn from the stealth stage (setup skips the dinner prefix).
	var g = _g_ready_guest()
	sqd.has_cellar_key = true # fixture starts after the authored upstairs pickup
	_chain = true
	player.global_position = Vector3(6.0, 0.5, -13.8)
	await get_tree().create_timer(1.0).timeout
	_guest_log_on = true
	_log_guest()
	await _stealth_cellar_gate_ending(true)
	_chain = false
	_finish()

func run_c4escape() -> void:
	# Can the player outrun a chasing Guest? Open flat yard row z=-20 (x -2..12). Real sprint input.
	var g = _g_ready_guest()
	g.global_position = Vector3(-2.0, 0.4, -20.0)
	g.rotation.y = -PI * 0.5
	player.global_position = Vector3(3.0, 0.4, -20.0)
	player.rotation.y = -PI * 0.5
	await get_tree().create_timer(0.5).timeout
	_force_chase(g)
	g._last_known_player_pos = player.global_position
	say("== escape: Guest chase speed=%.2f (patrol %.2f), player sprint=%.2f walk=%.2f; start gap %.1f m" % [g.chase_speed, g.patrol_speed, player.walk_speed * player.sprint_multiplier, player.walk_speed, player.global_position.distance_to(g.global_position)])
	hold("sprint", true)
	hold("ui_up", true)
	var t := 0.0
	var gaps := []
	while t < 2.9:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
		gaps.append(snappedf(player.global_position.distance_to(g.global_position), 0.1))
	hold("ui_up", false)
	hold("sprint", false)
	say("  gap over time (every 0.5 s while sprinting 2.9 s): %s ; guest state=%s ; caught=%d" % [str(gaps), str(g.STATE_NAMES[g.state]), sqd.times_spotted])
	_finish()

## From "cutters just picked up": the door appears, the abduction, the other house, the three items, the gate, the ending.
func _captive_core() -> void:
	cap_h = 1.7
	check_edges = true
	var g = sqd.guest_stalker
	var t := 0.0
	if sqd.current_stage == sqd.StoryStage.CAPTIVE_ESCAPE:
		await _captive_items_gate()
		return
	while (sqd.captive == null or sqd.captive.door_ia == null) and t < 15.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	say("door appeared after %.1fs" % t)
	if sqd.captive == null or sqd.captive.door_ia == null:
		say("FAILED: captive entry door did not appear")
		return
	for entry_attempt in 3:
		var recovery_wait := 0.0
		while (sqd._catch_active or bool(player.get("seated")) or bool(player.get("cine_lock"))) and recovery_wait < 45.0:
			await get_tree().create_timer(.25).timeout
			recovery_wait += .25
		if player.global_position.y > -1.0:
			say("  cutters retained after catch; returning to cellar door via stairs and yard")
			await _cellar_v3()
		if player.global_position.y > -1.0 or sqd._catch_active:
			continue
		var caught_before: int = sqd.times_spotted
		await shot("door_appeared")
		if not await walk_to(Vector3(3.6, -2.4, -24.4), 0.4, 8.0): continue
		look_at_point(Vector3(2.2, -1.35, -24.4))
		await get_tree().create_timer(0.3).timeout
		say("door prompt=[%s]" % prompt_now())
		if sqd.times_spotted != caught_before: continue
		await press_interact()
		if sqd.captive.active: break
	if not sqd.captive.active:
		say("FAILED: could not enter appeared door after catch recovery")
		return
	_guest_log_on = true
	_log_guest()
	await get_tree().create_timer(1.8).timeout
	await shot("abduction_behind")
	await get_tree().create_timer(0.9).timeout
	await shot("abduction_hit")
	var w := 0.0
	while sqd.current_stage != sqd.StoryStage.CAPTIVE_ESCAPE and w < 60.0:
		await get_tree().create_timer(0.5).timeout
		w += 0.5
	say("captive stage reached after %.1fs: stage=%s player=%s" % [w, stage_name(), str(player.global_position.snapped(Vector3(0.1,0.1,0.1)))])
	if sqd.current_stage != sqd.StoryStage.CAPTIVE_ESCAPE:
		say("FAILED: abduction did not transition to captive chapter")
		return
	await _captive_items_gate()

## One captive item: walk to it and take / search it (teleport to its stand cell after two failed walks).
func _cap_collect(id: String, esc: Node, inv: Node, tries: Dictionary) -> void:
	var p: Dictionary = (esc.get("placed") as Dictionary)[id]
	var sp: Dictionary = (esc.get("spots") as Array)[int(p.spot)]
	var target: Node = p.ia
	var word := "Take"
	if sp.type == "search":
		var cont: Dictionary = (esc.get("containers") as Dictionary)[int(p.spot)]
		target = cont.ia
		word = String(sp.prompt).split(" ")[0]
		var lock := String(cont.get("lock", ""))
		if lock != "" and not inv.call("has", lock):
			inv.call("add", lock)   # the chain's earlier key (its own pickup is covered by the escape check)
			say("  gave %s for the locked %s" % [lock, id])
	if target == null or not is_instance_valid(target):
		return
	tries[id] = int(tries.get(id, 0)) + 1
	if int(tries[id]) > 2:
		var st: Vector3 = sp.stand
		say("  TELEPORT to %s for %s (walker could not reach it)" % [str(st.snapped(Vector3(0.1, 0.1, 0.1))), id])
		player.global_position = st + Vector3(0, 0.1, 0)
		await get_tree().create_timer(0.3).timeout
	var okp: bool = await reach_and_press(target, word, "item " + id)
	say("  item %s (%s %s) ok=%s have=%s guest: %s spotted=%d" % [id, sp.type, String((sp.mesh as Node).name), str(okp), str(inv.call("has", id)), g_state(), sqd.times_spotted])
	if inv.call("has", id):
		await shot("item_" + id)


func _captive_items_gate() -> void:
	await get_tree().create_timer(7.0).timeout
	await shot("wake_up")
	var g = sqd.guest_stalker
	var cc = sqd.captive
	sprint_on = false
	var t0 := Time.get_ticks_msec()
	var esc: Node = cc.escape
	var inv: Node = sqd.get("inventory")
	var need := ["cutters", "key_padlock", "wrench", "key_car"]   # the gate gets you out; the car (keys) gets you away
	if cc.get("doors") != null:
		cc.doors.call("open_all")   # the bot walks; it does not open doors
	esc.call("_open_grille")
	esc.call("_open_planks", false)
	(esc.get("gate_used") as Dictionary)["power"] = true   # the fuse-box step (screwdriver + breaker) is covered by its own check
	var tries := {}
	while (Time.get_ticks_msec() - t0) < 300000:
		var all := true
		for id in need:
			if inv.call("has", id):
				continue
			all = false
			if player.global_position.y < -50.0 or sqd.current_stage != sqd.StoryStage.CAPTIVE_ESCAPE: break
			await _cap_collect(id, esc, inv, tries)
		if all: break
		await get_tree().create_timer(0.5).timeout
	say("items collected: %s" % str(need.map(func(k): return inv.call("has", k))))
	if absf(player.global_position.y - (cc.get("spawn_pos") as Vector3).y) > 1.5:
		# the test walker plans on one storey: bring it back down the stairs the way a player would walk (ramp end)
		say("  back to the ground floor from y=%.1f (test walker limitation)" % player.global_position.y)
		player.global_position = (cc.house as Node3D).call("to_world", Vector3(-28.7, -0.1, -126.7))
		await get_tree().create_timer(0.5).timeout
	# A catch may move the player during ANY approach. Reacquire the actual
	# gate after recovery; never keep pressing E at the previous location.
	var gate_deadline := Time.get_ticks_msec() + 180000
	var gate_attempt := 0
	sprint_on = true # use the real sprint action while escaping the pursuer
	while not cc.gate_open and Time.get_ticks_msec() < gate_deadline:
		gate_attempt += 1
		var gate_recovery_wait := 0.0
		while (sqd._catch_active or bool(player.get("cine_lock")) or bool(player.get("seated"))) and gate_recovery_wait < 45.0:
			await get_tree().create_timer(.25).timeout
			gate_recovery_wait += .25
		if sqd._catch_active or bool(player.get("cine_lock")):
			say("FAILED: captive gate recovery did not release control")
			return
		# a catch takes back the last thing found: fetch whatever the gate still needs again
		var gu: Dictionary = cc.escape.get("gate_used")
		var use_of := {"cutters": "chain", "key_padlock": "padlock", "wrench": "winch", "key_car": "-"}
		var refetched := false
		for id in need:
			if not inv.call("has", id) and not bool(gu.get(use_of[id], false)) and not (id == "key_car" and bool((cc.escape.get("car_state") as Dictionary).get("key", false))):
				say("  %s was taken back: fetching it again" % id)
				await _cap_collect(id, cc.escape, inv, tries)
				refetched = true
		if refetched:
			if absf(player.global_position.y - (cc.get("spawn_pos") as Vector3).y) > 1.5:
				player.global_position = (cc.house as Node3D).call("to_world", Vector3(-28.7, -0.1, -126.7))
				await get_tree().create_timer(0.5).timeout
			continue
		var gate_caught_before: int = sqd.times_spotted
		var okg: bool = await reach_and_press(cc.gate_ia, "gate", "gate step %d" % gate_attempt)
		await get_tree().create_timer(.5).timeout
		say("  gate step ok=%s used=%s open=%s" % [str(okg), str(cc.escape.get("gate_used")), str(cc.gate_open)])
		if sqd.times_spotted != gate_caught_before:
			say("  caught on gate approach; walking again from the real recovery checkpoint")
	if not cc.gate_open:
		say("FAILED: physical gate did not open before deadline")
		return
	await shot("gate_open")
	face(cc.gate_exit_point)
	hold("ui_up", true)
	var tt := 0.0
	while tt < 4.0 and not bool(cc.escape.get("outside")):
		await get_tree().create_timer(0.1).timeout
		tt += 0.1
		face(cc.gate_exit_point)
	hold("ui_up", false)
	say("  outside=%s objective=%s" % [str(cc.escape.get("outside")), str(sqd.get("_objective_source"))])
	await shot("outside_car")
	var car_ia: Node = cc.escape.get("_car_ia")
	for attempt in 3:
		# a catch out here sends Noor back inside and takes the last find (the car keys): fetch them again, out again
		var inv2: Node = sqd.get("inventory")
		var cs: Dictionary = cc.escape.get("car_state")
		if not bool(cs.get("key", false)) and inv2 != null and not inv2.call("has", "key_car"):
			say("  car keys were taken back (catch outside): fetching them again")
			await get_tree().create_timer(2.0).timeout
			while sqd._catch_active or bool(player.get("cine_lock")):
				await get_tree().create_timer(0.25).timeout
			await _cap_collect("key_car", cc.escape, inv2, {})
			player.global_position = cc.gate_exit_point + Vector3(0, 0.1, 0)
			await get_tree().create_timer(0.5).timeout
		for k in 3:   # key in, then start
			if sqd.game_ended or car_ia == null or not bool(car_ia.get_meta("enabled", true)):
				break
			await reach_and_press(car_ia, "car", "car step %d" % k, player.global_position.y + 0.4)   # stand on the ground, not on the car
			await get_tree().create_timer(1.0).timeout
		if sqd.game_ended or bool((cc.escape.get("car_state") as Dictionary).get("gone", false)):
			break
	var te := 0.0
	while te < 25.0 and not sqd.game_ended:
		await get_tree().create_timer(0.25).timeout
		te += 0.25
	await get_tree().create_timer(3.0).timeout
	say("ENDING reached=%s stage=%s spotted=%d" % [str(sqd.game_ended), stage_name(), sqd.times_spotted])
	await shot("ending")

func run_c6captive() -> void:
	cap_h = 1.7
	check_edges = true
	# Natural run of the captive chapter from the cellar: shotgun, cutters -> door appears -> abduction -> other house -> items -> gate -> ending.
	var g = _g_ready_guest()
	g.state = 0
	g._state_timer = 9999.0
	g.global_position = Vector3(-2.0, 0.4, -8.0)
	sqd.has_cellar_key = true
	player.global_position = Vector3(5.0, 0.4, -17.6)
	await get_tree().create_timer(1.0).timeout
	for hatch_try in 3:
		await walk_via(Vector3(5.0, 0.4, -18.3), 0.5)
		look_at_point(Vector3(5.0, 0.5, -20.0))
		await get_tree().create_timer(0.3).timeout
		if prompt_now().find("Cellar") != -1:
			await press_interact()
			await get_tree().create_timer(1.0).timeout
		if sqd.current_stage == sqd.StoryStage.CELLAR_EXPLORATION: break
	say("hatch open: stage=%s" % stage_name())
	for wp in [Vector3(5.0, 0.4, -18.8), Vector3(5.0, 0.4, -19.6), Vector3(5.0, -1.0, -21.2), Vector3(5.0, -2.4, -23.5), Vector3(4.0, -2.4, -24.2)]:
		await walk_to(wp, 0.45, 8.0)
	look_at_point(Vector3(2.9, -1.3, -25.1))
	await get_tree().create_timer(0.3).timeout
	say("shotgun prompt=[%s]" % prompt_now())
	if prompt_now().find("Shotgun") != -1:
		await press_interact()
	await get_tree().create_timer(0.8).timeout
	say("has_shotgun=%s" % str(sqd.has_shotgun))
	await walk_to(Vector3(5.0, -2.4, -24.1), 0.45, 8.0)
	var c2: bool = await aim_and_press(Vector3(5.0, -1.3, -25.3), "Bolt Cutters")
	say("cutters pressed=%s stage=%s captive=%s" % [str(c2), stage_name(), str(sqd.captive != null)])
	await shot("door_phase_a")
	await _captive_core()
	_guest_log_on = false
	_finish()

func run_c6win() -> void:
	sqd.current_stage = sqd.StoryStage.BLACKOUT_WAKE
	sqd.knock_interactable.call("set_enabled", false)
	sqd._set_house_lights_for_blackout()
	sqd.flashlight_pickup_interactable.call("set_enabled", true)
	player.global_position = Vector3(5.3, 3.99, -4.3)
	await get_tree().create_timer(1.0).timeout
	await reach_and_press(sqd.flashlight_pickup_interactable, "Flashlight", "flashlight", 4.3)
	await reach_and_press(sqd.light_switch_interactable, "Light", "light switch")
	await get_tree().create_timer(4.0).timeout
	var w = sqd.window_look_interactable
	say("window proxy pos=%s enabled=%s collision_layer=%d size=%s stage=%s" % [str(w.global_position), str(w.get_meta("enabled")), w.collision_layer, str((w.get_child(0) as CollisionShape3D).shape.size), stage_name()])
	for t in range(1, 12):
		await get_tree().create_timer(2.0).timeout
		say("   t=%ds window enabled=%s stage=%s" % [t * 2, str(w.get_meta("enabled")), stage_name()])
		if w.get_meta("enabled"): break
	var cell := find_reach_cell(w, 2.4, 4.3)
	say("reach cell=%s candidates=%d" % [str(cell), _reach_candidates.size()])
	var cds := _reach_candidates.duplicate()
	cds.sort_custom(func(p, q): return p["d"] < q["d"])
	var shown := 0
	for cd in cds:
		var side := Vector2(cd["pos"].x - w.global_position.x, cd["pos"].z - w.global_position.z).dot(Vector2(player.global_position.x - w.global_position.x, player.global_position.z - w.global_position.z))
		if side < 0.0: continue
		var pp := plan_path(player.global_position, cd["pos"])
		say("   inside cand %s d=%.2f path_len=%d" % [str(cd["pos"].snapped(Vector3(0.1,0.1,0.1))), cd["d"], pp.size()])
		shown += 1
		if shown >= 4: break
	say("player at %s" % str(player.global_position))
	var ss: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	for zz in [-1.2, -1.6, -2.0]:
		var eye := Vector3(4.4, 3.98 + 1.6, zz)
		var rq := PhysicsRayQueryParameters3D.create(eye, eye + (w.global_position - eye).normalized() * 2.8, 1 | 8)
		var h := ss.intersect_ray(rq)
		say("ray from z=%.1f -> %s at %s" % [zz, str(h.collider.get_path()) if not h.is_empty() else "none", str(h.position) if not h.is_empty() else ""])
	var ok: bool = await reach_and_press(w, "Look", "window", 4.3)
	say("window ok=%s stage=%s" % [str(ok), stage_name()])
	_finish()


## Scout mode: `-- scout x,y,z,yaw,pitch,name [more specs...]`. Teleports the player and saves a screenshot per spec.
## Lights are NOT changed (use `scout_dark` style tweaks by editing here when needed). Output: OUT/scout_<name>.png
func run_scout() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(1, args.size()):
		var p: PackedStringArray = args[i].split(",")
		if p.size() < 6:
			continue
		player.global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		player.rotation.y = deg_to_rad(float(p[3]))
		player.get("head").rotation.x = deg_to_rad(float(p[4]))
		for k in 6: await get_tree().process_frame
		await shot("scout_" + p[5])
	get_tree().quit()


## Probe: print global AABBs of meshes whose name matches a substring: `-- probe_mesh <substr> [ymin] [ymax]`
func run_probe_mesh() -> void:
	var args := OS.get_cmdline_user_args()
	var sub := String(args[1]).to_lower() if args.size() > 1 else "window"
	var ymin := float(args[2]) if args.size() > 2 else -99.0
	var ymax := float(args[3]) if args.size() > 3 else 99.0
	for n in house.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.name.to_lower().find(sub) == -1 and String(mi.get_parent().name).to_lower().find(sub) == -1:
			continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		var c := ab.get_center()
		if c.y < ymin or c.y > ymax:
			continue
		say("%s (%s) center=(%.2f,%.2f,%.2f) size=(%.2f,%.2f,%.2f)" % [mi.name, mi.get_parent().name, c.x, c.y, c.z, ab.size.x, ab.size.y, ab.size.z])
	get_tree().quit()


## Light switch + tube burst sequence preview (house lights off, flashlight on).
func run_lightsw() -> void:
	await get_tree().create_timer(1.5).timeout
	sqd.call("_set_house_lights_for_blackout")
	sqd.set("current_stage", sqd.StoryStage.FLASHLIGHT_ACQUIRED)
	player.global_position = Vector3(4.6, 4.1, -3.6)
	player.rotation.y = deg_to_rad(0)   # facing the north wall (switch) first
	player.set("flashlight_on", true)
	for k in 10: await get_tree().process_frame
	await shot("lsw_0_before")
	sqd.call("_on_interact_light_switch")
	for t in [0.5, 1.1, 1.7, 2.3, 2.6, 2.8, 3.2, 4.2, 6.0]:
		await get_tree().create_timer(0.0 + (t if t == 0.5 else 0.5)).timeout
		await shot("lsw_t%s" % str(t).replace(".", "_"))
	say("burst=%s lock=%s" % [str(sqd.get("_tube_fx").get("burst_happened")), str(player.get("cine_lock"))])
	get_tree().quit()


## Rain preview: `-- rain x,y,z,yaw,pitch,name ...` (rain started, flashlight off)
func run_rain() -> void:
	sqd.call("_start_rain")
	var args := OS.get_cmdline_user_args()
	for i in range(1, args.size()):
		var p: PackedStringArray = args[i].split(",")
		if p.size() < 6:
			continue
		player.global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		player.rotation.y = deg_to_rad(float(p[3]))
		player.get("head").rotation.x = deg_to_rad(float(p[4]))
		for k in 40: await get_tree().process_frame
		await shot("rain_" + p[5])
	get_tree().quit()


## Collision-vs-visual map of a rectangle: `-- cmap x0,z0,x1,z1,floor_y [step]`. '#'=blocked+mesh, 'c'=blocked but nothing visible (phantom), 'm'=mesh but walkable (walk-through), '.'=free.
func run_cmap() -> void:
	var args := OS.get_cmdline_user_args()
	var r: PackedStringArray = String(args[1]).split(",")
	var x0 := float(r[0]); var z0 := float(r[1]); var x1 := float(r[2]); var z1 := float(r[3]); var fy := float(r[4])
	var step := float(args[2]) if args.size() > 2 else 0.2
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.6
	var space := player.get_world_3d().direct_space_state
	var meshes: Array = []
	for n in house.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		if ab.position.y > fy + 1.5 or ab.end.y < fy + 0.25 or ab.size.y < 0.15:
			continue
		if ab.size.x > 6.0 or ab.size.z > 6.0:
			continue   # walls / floors / ceilings
		meshes.append([mi, ab])
	var z := z0
	while z <= z1:
		var line := "%6.2f " % z
		var x := x0
		while x <= x1:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = cap
			q.collision_mask = 1
			q.transform = Transform3D(Basis.IDENTITY, Vector3(x, fy + 0.05 + 0.8, z))
			var blocked := not space.intersect_shape(q, 1).is_empty()
			var vis := false
			for e in meshes:
				var ab2: AABB = e[1]
				if x >= ab2.position.x - 0.05 and x <= ab2.end.x + 0.05 and z >= ab2.position.z - 0.05 and z <= ab2.end.z + 0.05:
					vis = true
					break
			line += ("#" if blocked and vis else ("c" if blocked else ("m" if vis else ".")))
			x += step
		say(line)
		z += step
	var names := PackedStringArray()
	for e in meshes:
		var mi2: MeshInstance3D = e[0]
		var ab3: AABB = e[1]
		if ab3.get_center().x >= x0 and ab3.get_center().x <= x1 and ab3.get_center().z >= z0 and ab3.get_center().z <= z1:
			names.append("%s@(%.1f,%.1f,%.1f)" % [mi2.name, ab3.get_center().x, ab3.get_center().y, ab3.get_center().z])
	say("meshes: " + ", ".join(names))
	get_tree().quit()


## Bed sleep + wake-up sequence preview (go to bed, overhead shot, blinks, rise while talking, turn + sit, stand).
func run_sleep() -> void:
	player.global_position = Vector3(5.1, 3.97, -3.7)
	player.rotation.y = deg_to_rad(180)
	for k in 10: await get_tree().process_frame
	sqd.call("_on_player_sleep")
	var n := 0
	for t in [0.8, 1.3, 1.6, 1.4, 1.2, 1.5, 3.0, 2.0, 2.2, 1.4, 1.2, 1.6, 1.6, 1.4, 1.3, 1.3, 1.4, 1.5]:
		await get_tree().create_timer(t).timeout
		n += 1
		await shot("sleep_%02d" % n)
	say("stage=%s cine_lock=%s pos=%s" % [str(sqd.get("current_stage")), str(player.get("cine_lock")), str(player.global_position)])
	get_tree().quit()


## Police arrival + doorstep conversation (officer model, walk-in, talk camera, acting).
func run_police() -> void:
	player.global_position = Vector3(2.04, 0.68, -3.4)
	player.rotation.y = deg_to_rad(180)
	player.get("head").rotation.x = 0.0
	for k in 10: await get_tree().process_frame
	var ua = sqd.get("uncle_actor")
	if ua != null: ua.visible = false   # in the real story the Uncle has gone upstairs by now
	sqd.call("_trigger_police_encounter")
	await get_tree().create_timer(2.0).timeout
	await shot("pol_a_walking")
	await get_tree().create_timer(4.2).timeout
	await shot("pol_b_arrived")
	sqd.call("_on_open_door_for_police")
	await get_tree().create_timer(3.5).timeout
	await shot("pol_c_talk1")
	await get_tree().create_timer(3.0).timeout
	await shot("pol_d_talk2")
	await get_tree().create_timer(5.0).timeout
	await shot("pol_e_talk3")
	say("cine_lock=%s fov=%.1f" % [str(player.get("cine_lock")), (player.get("camera") as Camera3D).fov])
	get_tree().quit()


## Porch greeting with the Uncle: talk camera + acting layer.
func run_uncle() -> void:
	player.global_position = Vector3(2.04, 0.75, 0.6)
	player.rotation.y = deg_to_rad(0)
	for k in 10: await get_tree().process_frame
	sqd.call("_start_scene2_porch_approach")
	await get_tree().create_timer(1.0).timeout
	sqd.call("interact_front_door_knock")
	for t in [2.5, 3.0, 3.0, 3.5, 3.5]:
		await get_tree().create_timer(t).timeout
		await shot("unc_t%02d" % (int(Time.get_ticks_msec() / 1000.0) % 100))
	say("cine_lock=%s" % str(player.get("cine_lock")))
	get_tree().quit()


## Story gore + cellar texture preview: `-- gore`
func run_gore() -> void:
	sqd.call("_place_story_gore")
	var shots := [
		[Vector3(5.0, -1.6, -23.6), 0.0, -5.0, "cellar_n"],
		[Vector3(5.0, -1.6, -24.6), 90.0, -5.0, "cellar_w"],
		[Vector3(5.0, -1.6, -24.6), -90.0, -5.0, "cellar_e"],
		[Vector3(5.0, -1.2, -21.5), 0.0, -15.0, "cellar_stairs"],
		[Vector3(4.6, 4.1, -9.0), 90.0, 0.0, "upstairs_hall"],
	]
	for e in shots:
		player.global_position = e[0]
		player.rotation.y = deg_to_rad(float(e[1]))
		player.get("head").rotation.x = deg_to_rad(float(e[2]))
		player.set("flashlight_on", true)
		for k in 12: await get_tree().process_frame
		await shot("gore_" + String(e[3]))
	get_tree().quit()


## Top-down orthographic capture with ceilings/roof hidden: `-- topdown cx,cz,size,y_cut,name`  (everything above y_cut is hidden)
func run_topdown() -> void:
	var args := OS.get_cmdline_user_args()
	var p: PackedStringArray = String(args[1]).split(",")
	var cx := float(p[0]); var cz := float(p[1]); var size := float(p[2]); var ycut := float(p[3]); var nm := String(p[4])
	for n in house.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		if ab.position.y > ycut - 0.05 or (ab.size.y < 0.3 and ab.position.y > ycut - 0.8 and ab.size.x > 2.0):
			mi.visible = false
	var cam := Camera3D.new()
	house.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	cam.global_position = Vector3(cx, ycut + 20.0, cz)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.current = true
	var sun := DirectionalLight3D.new(); house.add_child(sun); sun.rotation_degrees = Vector3(-90, 0, 0); sun.light_energy = 1.2
	for k in 10: await get_tree().process_frame
	await shot("topdown_" + nm)
	get_tree().quit()


## Detailed transform/AABB dump for named nodes: `-- probe_nodes Name1,Name2`
func run_probe_nodes() -> void:
	var args := OS.get_cmdline_user_args()
	for nm in String(args[1]).split(","):
		var n := house.find_child(nm, true, false) as Node3D
		if n == null:
			say("%s: NOT FOUND" % nm); continue
		var gt := n.global_transform
		say("%s parent=%s pos=%s basis_x=%s y=%s z=%s det=%.3f scale=%s" % [nm, n.get_parent().name, str(gt.origin.snapped(Vector3(0.001,0.001,0.001))), str(gt.basis.x.snapped(Vector3(0.01,0.01,0.01))), str(gt.basis.y.snapped(Vector3(0.01,0.01,0.01))), str(gt.basis.z.snapped(Vector3(0.01,0.01,0.01))), gt.basis.determinant(), str(n.scale)])
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var la := mi.get_aabb()
			var ga: AABB = gt * la
			say("   local aabb pos=%s size=%s | global min=%s max=%s" % [str(la.position.snapped(Vector3(0.001,0.001,0.001))), str(la.size.snapped(Vector3(0.001,0.001,0.001))), str(ga.position.snapped(Vector3(0.001,0.001,0.001))), str(ga.end.snapped(Vector3(0.001,0.001,0.001)))])
		say("   children=%s" % str(n.get_children().map(func(c): return c.name)))
	get_tree().quit()


## Kitchen appliance walkthrough: fridge door -> food -> microwave open/place/close/start -> cooking shots.
func run_kitchen() -> void:
	sqd.call("_trigger_kitchen_hunger")
	await get_tree().create_timer(0.5).timeout
	player.global_position = Vector3(7.7, 0.65, -9.5)
	player.call("look_at_target", Vector3(8.8, 1.5, -9.25))
	await get_tree().create_timer(0.5).timeout
	await shot("kit_1_fridge_closed")
	sqd.call("_on_fridge_open")
	await get_tree().create_timer(2.2).timeout
	await shot("kit_2_fridge_open")
	sqd.call("_on_food_pickup")
	await get_tree().create_timer(1.2).timeout
	player.global_position = Vector3(7.7, 0.65, -10.9)
	player.call("look_at_target", Vector3(9.0, 1.8, -10.2))
	await get_tree().create_timer(0.4).timeout
	await shot("kit_3_micro_closed")
	for step in ["open", "place", "close", "start"]:
		sqd.call("_microwave_interact")
		await get_tree().create_timer(1.2).timeout
		await shot("kit_4_micro_" + step)
	await get_tree().create_timer(3.0).timeout
	await shot("kit_5_cooking")
	say("micro_state=%d stage=%s prompt=%s" % [sqd.micro_state, stage_name(), str(sqd.oven_interactable.get_meta("prompt", ""))])
	get_tree().quit()


## List meshes whose centre lies in a box: `-- probe_box x0,y0,z0,x1,y1,z1`
func run_probe_box() -> void:
	var args := OS.get_cmdline_user_args()
	var p: PackedStringArray = String(args[1]).split(",")
	var box := AABB(Vector3(float(p[0]), float(p[1]), float(p[2])), Vector3(float(p[3]) - float(p[0]), float(p[4]) - float(p[1]), float(p[5]) - float(p[2])))
	for n in house.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		if box.has_point(ab.get_center()):
			say("%s center=(%.2f,%.2f,%.2f) size=(%.2f,%.2f,%.2f) vis=%s" % [mi.name, ab.get_center().x, ab.get_center().y, ab.get_center().z, ab.size.x, ab.size.y, ab.size.z, str(mi.visible)])
	get_tree().quit()


## Patio slider test: shots closed / open from inside and outside, and a collision walk-through map.
func run_patio() -> void:
	player.global_position = Vector3(6.7, 0.65, -11.6)
	player.call("look_at_target", Vector3(6.7, 1.4, -13.7))
	for k in 10: await get_tree().create_timer(0.1).timeout
	await shot("patio_1_closed_inside")
	say("prompt closed: " + prompt_now())
	var door := house.find_child("garden_gate", true, false)
	var hd := door.get_node_or_null("HouseDoor")
	say("HouseDoor found=%s" % str(hd != null))
	if hd != null:
		hd.call("interact")
		await get_tree().create_timer(2.0).timeout
		await shot("patio_2_open_inside")
		say("prompt open: " + prompt_now())
		player.global_position = Vector3(6.2, 0.45, -15.0)
		player.call("look_at_target", Vector3(6.2, 1.4, -13.7))
		await get_tree().create_timer(0.5).timeout
		await shot("patio_3_open_outside")
		say("prompt outside: " + prompt_now())
	get_tree().quit()


## Uncle going to bed in his own room.
func run_unclebed() -> void:
	var ua: Node3D = sqd.get("uncle_actor")
	ua.visible = true
	ua.global_position = sqd.UNCLE_BED_EDGE
	player.global_position = Vector3(6.4, 4.06, -9.3)
	player.call("look_at_target", Vector3(6.7, 4.7, -11.6))
	sqd.call("_uncle_lie_in_bed")
	await get_tree().create_timer(5.6).timeout
	if ua.get_node_or_null("Razai") == null:
		sqd.call("_uncle_blanket_on")
	await get_tree().create_timer(0.3).timeout
	var rz := ua.get_node_or_null("Razai") as Node3D
	var mid := Vector3(sqd.UNCLE_BED_LIE.x + 0.87, sqd.UNCLE_BED_LIE.y, sqd.UNCLE_BED_LIE.z)
	var hit := ua.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(mid + Vector3(0, 1.2, 0), mid - Vector3(0, 1.0, 0), 1))
	var sk: Skeleton3D = sqd.get("_uncle_skeleton")
	var hip := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_Hips")).origin
	say("RAZAI y=%s ray_hit=%s on=%s hips=%s actor=%s" % [str(rz.global_position.y) if rz != null else "none", str((hit.position as Vector3).y) if not hit.is_empty() else "-", str(hit.collider.name) if not hit.is_empty() else "-", str(hip.snapped(Vector3.ONE * 0.01)), str(ua.global_position.snapped(Vector3.ONE * 0.01))])
	var bc := Camera3D.new()
	house.add_child(bc)
	bc.global_position = Vector3(6.6, 5.75, -9.9)
	bc.look_at(Vector3(6.4, 4.75, -11.85), Vector3.UP)
	bc.make_current()
	for i in 4: await get_tree().process_frame
	await shot("ubed")
	get_tree().quit()


## Torch check in the dark: wall close, corridor far, held model.
## [21 Nov] the moon no longer lights the rooms indoors: are the night rooms and the blackout still playable? Five rooms,
## lamps lit / blackout without the torch / blackout with it; prints each frame's mean luminance.
func run_moodcheck() -> void:
	await get_tree().create_timer(2.0).timeout
	var spots := [["foyer", Vector3(2.0, 0.7, -3.0), 180.0], ["living", Vector3(6.6, 0.7, -2.6), 0.0],
		["kitchen", Vector3(6.4, 0.7, -9.6), 0.0], ["uphall", Vector3(4.5, 3.97, -7.2), 90.0], ["upfront", Vector3(5.0, 3.97, -3.0), 0.0]]
	for phase in ["lit", "blackout", "torch"]:
		if phase == "blackout":
			sqd.call("_set_house_lights_for_blackout")
			await get_tree().create_timer(2.5).timeout
		if phase == "torch":
			player.call("equip_flashlight", true)
		for s in spots:
			player.global_position = s[1]
			player.rotation.y = deg_to_rad(float(s[2]))
			player.velocity = Vector3.ZERO
			for k in 25: await get_tree().process_frame
			var img := get_viewport().get_texture().get_image()
			var sum := 0.0
			var n := 0
			for y in range(40, img.get_height() - 40, 60):
				for x in range(40, img.get_width() - 40, 80):
					sum += img.get_pixel(x, y).get_luminance()
					n += 1
			var fl: SpotLight3D = player.get("flashlight")
			say("[MOOD] %s %s mean=%.3f torch=%.2f near=%.2f centre=%.2f" % [phase, s[0], sum / maxf(n, 1),
				fl.light_energy if fl != null else -1.0, float(player.get("_torch_near")),
				img.get_pixel(img.get_width() / 2 - 60, img.get_height() / 2).get_luminance()])
			await shot("mood_%s_%s" % [phase, s[0]])
	get_tree().quit()


func run_torch() -> void:
	await get_tree().create_timer(1.5).timeout
	sqd.call("_set_house_lights_for_blackout")
	player.global_position = Vector3(4.5, 3.97, -7.2)
	player.rotation.y = deg_to_rad(90)
	player.call("equip_flashlight", true)
	for k in 20: await get_tree().process_frame
	for e in [["near", Vector3(0.0, 0, 0), 2.0], ["far", Vector3.ZERO, 0.0]]:
		await shot("torch_" + e[0])
		player.rotation.y = deg_to_rad(0)
		player.global_position = Vector3(5.0, 3.97, -3.0)
		for k in 10: await get_tree().process_frame
	get_tree().quit()


## 3D menu preview: instantiate the real menu scene and capture it.
func run_menu() -> void:
	house.queue_free()
	var menu: Node = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	add_child(menu)
	for t in [3.5, 6.0, 8.0]:
		await get_tree().create_timer(t).timeout
		await shot("menu3d_%d" % int(t))
	var dio: Node = menu.get("_diorama")
	var vp: SubViewport = dio.get("_vp")
	var img := vp.get_texture().get_image()
	var sum := 0.0
	for yy in range(0, img.get_height(), 16):
		for xx in range(0, img.get_width(), 16):
			sum += img.get_pixel(xx, yy).get_luminance()
	say("diorama ok=%s vp_size=%s mean_lum=%.4f children=%d cam=%s" % [str(dio.get("ok")), str(vp.size), sum / float((img.get_height() / 16) * (img.get_width() / 16)), vp.get_child_count(), str((dio.get("_cam") as Camera3D).global_position)])
	get_tree().quit()


## Real-ray interaction check at the microwave: stand where a player would and read the prompt.
func run_microray() -> void:
	sqd.call("_trigger_kitchen_hunger")
	sqd.set("_has_food_container", true)
	sqd.call("_micro_refresh")
	for pos in [Vector3(7.9, 0.62, -9.4), Vector3(7.7, 0.62, -10.3), Vector3(7.5, 0.62, -11.1)]:
		player.global_position = pos
		look_at_point(Vector3(8.74, 1.8, -10.54))
		for k in 8: await get_tree().process_frame
		say("from %s prompt=[%s]" % [str(pos), prompt_now()])
	get_tree().quit()


## Uncle route collision audit: greeting step-aside, door-open overlap, to table, to TV.
func run_unclewalk() -> void:
	sqd.call("_start_scene2_porch_approach")
	await get_tree().create_timer(0.6).timeout
	var y0 := 0.704
	var start := Vector3(2.04, y0, -2.2)
	say("start pos hits (door closed): %d" % sqd.debug_route_hits([start, start], y0).size())
	sqd.front_door.call("open")
	await get_tree().create_timer(1.6).timeout
	var h0: Array = sqd.debug_route_hits([start, start], y0)
	say("start pos hits with the door OPEN (door sweep): %d %s" % [h0.size(), str(h0.slice(0, 2))])
	var aside := [start, Vector3(3.1, 0.0, -2.9)]
	var h1: Array = sqd.debug_route_hits(aside, y0)
	say("step aside straight-line hits=%d first=%s" % [h1.size(), str(h1.slice(0, 3))])
	var planned: Array = sqd.call("_plan_walk_path", start, Vector3(3.1, 0.0, -2.9))
	say("planned aside waypoints=%s hits=%d" % [str(planned), sqd.debug_route_hits([start] + planned, y0).size()])
	var back := Vector3(6.30, 0.6114, -5.90)
	var route: Array = [back]
	route.append_array(sqd.call("_plan_walk_path", back, Vector3(8.60, 0.0, -3.30)))
	var tab: Array = [Vector3(3.1, y0, -2.9), Vector3(3.2, 0.0, -3.0), Vector3(3.4, 0.0, -4.8), Vector3(5.2, 0.0, -6.89), Vector3(sqd.UNCLE_SEAT_ROOT.x - 0.5, 0.0, sqd.UNCLE_SEAT_ROOT.z)]
	var seat_front := Vector3(sqd.UNCLE_SEAT_ROOT.x - 0.5, 0.0, sqd.UNCLE_SEAT_ROOT.z)
	var planned_tab: Array = [Vector3(3.1, y0, -2.9)]
	planned_tab.append_array(sqd.call("_plan_walk_path", Vector3(3.1, 0.65, -2.9), seat_front))
	say("PLANNED table route points=%d hits=%d" % [planned_tab.size(), sqd.debug_route_hits(planned_tab, 0.65).size()])
	var th: Array = sqd.debug_route_hits(tab, 0.65)
	say("TABLE route hits=%d at %s" % [th.size(), str(th.slice(0, 6))])
	say("TV route waypoints=%d hits=%d first=%s" % [route.size(), sqd.debug_route_hits(route, 0.6114).size(), str(sqd.debug_route_hits(route, 0.6114).slice(0, 3))])
	get_tree().quit()


## Probe: every mesh whose centre lies in a box: `-- probe_area x0,z0,x1,z1,ymin,ymax`
func run_probe_area() -> void:
	var r: PackedStringArray = String(OS.get_cmdline_user_args()[1]).split(",")
	var x0 := float(r[0]); var z0 := float(r[1]); var x1 := float(r[2]); var z1 := float(r[3])
	var y0 := float(r[4]); var y1 := float(r[5])
	for n in house.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var ab: AABB = mi.global_transform * mi.get_aabb()
		var c := ab.get_center()
		if c.x < minf(x0, x1) or c.x > maxf(x0, x1) or c.z < minf(z0, z1) or c.z > maxf(z0, z1) or c.y < y0 or c.y > y1:
			continue
		say("%s (%s) center=(%.2f,%.2f,%.2f) size=(%.2f,%.2f,%.2f) surf=%d" % [mi.name, mi.get_parent().name, c.x, c.y, c.z, ab.size.x, ab.size.y, ab.size.z, mi.mesh.get_surface_count() if mi.mesh else 0])
	get_tree().quit()


## Probe: per-surface vertex/UV extents of a mesh node: `-- probe_tvuv TV_03`
func run_probe_tvuv() -> void:
	var nm := String(OS.get_cmdline_user_args()[1])
	var mi := house.find_child(nm, true, false) as MeshInstance3D
	if mi == null:
		say("not found")
		_finish()
		return
	say("xform=%s" % str(mi.global_transform))
	for si in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv = arr[Mesh.ARRAY_TEX_UV]
		var vmin := Vector3(1e9, 1e9, 1e9); var vmax := Vector3(-1e9, -1e9, -1e9)
		for v in vs:
			vmin = vmin.min(v); vmax = vmax.max(v)
		var umin := Vector2(1e9, 1e9); var umax := Vector2(-1e9, -1e9)
		if uv != null:
			for u in uv:
				umin = umin.min(u); umax = umax.max(u)
		var ov := mi.get_surface_override_material(si)
		var base := mi.mesh.surface_get_material(si)
		say("surf %d verts=%d vmin=%s vmax=%s uvmin=%s uvmax=%s ov=%s base=%s" % [si, vs.size(), str(vmin), str(vmax), str(umin), str(umax), ov.resource_name if ov else "-", base.resource_name if base else "-"])
	_finish()


## TV evening: Uncle walks to the sofa arm, takes the remote, sits on the three-seater, turns the TV on (news), turns it off, stands.
var _tv_close_done := false

func run_tvscene() -> void:
	sqd.call("_start_scene2_porch_approach")
	await get_tree().create_timer(0.8).timeout
	sqd.uncle_actor.global_position = Vector3(6.30, 0.65, -5.90)
	sqd.uncle_actor.visible = true
	sqd.front_door.call("close")
	player.global_position = Vector3(5.0, 0.7, -4.6)
	sqd.call("_advance_to_living_room")
	var views := [Vector3(9.3, 0.75, -1.0), 20.0, -6.0, Vector3(5.2, 0.75, -0.6), -62.0, -8.0]
	var n := 0
	var t := 0.0
	while t < 60.0:
		var vi := (n % 2) * 3
		player.global_position = views[vi]
		player.rotation.y = deg_to_rad(float(views[vi + 1]))
		player.get("head").rotation.x = deg_to_rad(float(views[vi + 2]))
		for k in 3: await get_tree().process_frame
		var ua: Node3D = sqd.uncle_actor
		say("t=%.0f stage=%d uncle=(%.2f,%.2f,%.2f) yaw=%.0f seated=%s tv_on=%s" % [t, int(sqd.current_stage), ua.global_position.x, ua.global_position.y, ua.global_position.z, ua.rotation_degrees.y, str(sqd.get("_uncle_is_seated")), str(sqd.get("_living_tv_on"))])
		await shot("tv_%02d" % n)
		if bool(sqd.get("_living_tv_on")) and not _tv_close_done:
			_tv_close_done = true
			player.global_position = Vector3(6.6, 0.75, -2.4)
			player.rotation.y = deg_to_rad(-90.0)
			player.get("head").rotation.x = deg_to_rad(0.0)
			for k in 3: await get_tree().process_frame
			await shot("tv_closeup")
		n += 1
		t += 2.0
		await get_tree().create_timer(1.6).timeout
	_finish()


## Ground probe along a line: `-- groundline x0,z0,x1,z1,step`
func run_groundline() -> void:
	var r: PackedStringArray = String(OS.get_cmdline_user_args()[1]).split(",")
	var a := Vector2(float(r[0]), float(r[1]))
	var b := Vector2(float(r[2]), float(r[3]))
	var step := float(r[4])
	var space: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
	var n := int(a.distance_to(b) / step)
	var line := ""
	for i in n + 1:
		var p := a.lerp(b, float(i) / maxf(n, 1))
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 80, p.y), Vector3(p.x, -20, p.y))
		var h: Dictionary = space.intersect_ray(q)
		line += "(%.0f,%.0f)=%s " % [p.x, p.y, ("%.1f" % h["position"].y) if not h.is_empty() else "none"]
	say(line)
	_finish()


## Police scene alone: knock -> open door -> does the dialogue run?
func run_policetest() -> void:
	sqd.call("_start_scene2_porch_approach")
	await get_tree().create_timer(0.8).timeout
	sqd.front_door.call("close")
	sqd.uncle_actor.visible = false
	sqd.uncle_actor.global_position = Vector3(7.0, 0.65, -6.0)
	player.global_position = Vector3(2.04, 0.70, -2.6)
	sqd.call("_trigger_police_encounter")
	await get_tree().create_timer(9.0).timeout
	say("fd enabled=%s pol enabled=%s prompt=%s" % [str(sqd.front_door.get("enabled")), str(sqd.police_door_interactable.get_meta("enabled", false)), str(sqd.police_door_interactable.get_meta("prompt", ""))])
	player.global_position = Vector3(2.07, 0.65, -2.64)
	var d1: bool = await aim_and_press(Vector3(2.04, 1.4, -1.7), "Open Front Door")
	say("pressed=%s" % str(d1))
	for i in 6:
		await get_tree().create_timer(2.0).timeout
		say("t=%d playing=%s queue=%d stage=%s door_open=%s" % [i * 2, str(sqd._audio_dialogue.playing), sqd._voice_queue.size(), stage_name(), str(sqd.front_door.get("is_open"))])
	_finish()


## Screenshots only (no pass/fail): the rebuilt cellar stairwell, padlocked door, open door, room, garden figure, window figure.
func _place_and_shot(pos: Vector3, look: Vector3, name: String, settle: int = 12) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	look_at_point(look)
	for i in settle:
		player.global_position = pos
		player.velocity = Vector3.ZERO
		look_at_point(look)
		await get_tree().process_frame
	await shot(name)

## The "needs seeing" spots from docs/OPEN_ISSUES_2026-11-16.md: foyer door, the corner above the TV, the yard, the stove.
func run_spots() -> void:
	_shot_prefix = "spot_"
	await get_tree().create_timer(6.0).timeout
	player.set_physics_process(false)
	var fd = sqd.get("front_door")
	if fd != null and fd.has_method("open"):
		fd.set("enabled", true)
		fd.call("open")
	await get_tree().create_timer(1.8).timeout
	await _place_and_shot(Vector3(2.05, 0.65, 0.6), Vector3(2.05, 1.5, -3.0), "foyer_enter")
	await _place_and_shot(Vector3(2.05, 0.65, -1.0), Vector3(2.0, 1.5, -4.0), "foyer_inside")
	await _place_and_shot(Vector3(2.4, 0.65, -2.8), Vector3(1.8, 1.6, -1.6), "foyer_back_to_door")
	await _place_and_shot(Vector3(6.3, 0.65, -2.6), Vector3(9.4, 2.7, -2.2), "tv_corner")
	await _place_and_shot(Vector3(2.0, 0.65, 1.2), Vector3(2.5, 0.4, 9.0), "yard_from_porch")
	await _place_and_shot(Vector3(7.9, 0.65, -11.4), Vector3(9.0, 1.75, -11.6), "stove_lids")
	await get_tree().create_timer(2.0).timeout
	await _place_and_shot(Vector3(8.7, 0.65, -4.2), Vector3(9.6, 1.6, -4.2), "window_close")
	_finish()


## Motion capture for animation fixes (Claude cannot watch video): plays one scripted moment and saves frames at a fixed
## rate, then tools/video/frames_at.py-style sheets are made from them with tools/video/sheet_dir.py.
##   --args capture sofa | stairs | bed
func _capture(tag: String, seconds: float, fps: float) -> void:
	var dir := OUT + "capture_" + tag + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var n := int(seconds * fps)
	for i in n:
		await get_tree().create_timer(1.0 / fps).timeout
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(dir + "f_%03d.png" % (i + 1)))
	say("CAPTURE %s: %d frames at %.0f fps -> %s" % [tag, n, fps, dir])


func run_capture() -> void:
	var what := "sofa"
	for w in ["sofa", "stairs", "bed", "monster"]:
		if w in OS.get_cmdline_user_args():
			what = w
	await get_tree().create_timer(5.0).timeout
	player.set_physics_process(false)
	var a := sqd.uncle_actor as Node3D
	a.visible = true
	match what:
		"monster":
			# the catch face at arm's length, lit from below like the scare
			preload("res://scripts/characters/character_appearance.gd").apply(a, "res://assets/characters/Uncle_Nadeem_monster_v2.png")
			sqd._reset_uncle_skeletal_pose()
			sqd._play_uncle_anim("guest_idle", 0.0)
			a.global_position = Vector3(5.0, 0.62, -6.0)
			a.rotation_degrees = Vector3(0, -90.0, 0)   # facing +Z (the rig faces +X at yaw 0)
			var fl := OmniLight3D.new()
			fl.light_color = Color(1.0, 0.78, 0.55)
			fl.light_energy = 0.75
			fl.omni_range = 1.4
			sqd.add_child(fl)
			fl.global_position = Vector3(5.0, 1.2, -5.4)
			await _place_and_shot(Vector3(5.0, 0.65, -4.9), Vector3(5.0, 1.62, -6.0), "monster_face", 8)
		"sofa":
			# from the dinner chair round to the sofa, sit, remote, turn to Noor, pat the cushion
			a.global_position = sqd.UNCLE_SEAT_ROOT
			sqd._uncle_is_seated = false
			sqd._reset_uncle_skeletal_pose()
			sqd._play_uncle_anim("guest_idle", 0.0)
			_place_and_shot(Vector3(5.2, 0.65, -1.6), Vector3(7.2, 1.0, -4.5), "cap_sofa_start", 4)
			sqd._tv_sequence()
			await _capture("sofa", 22.0, 8.0)
		"stairs":
			a.global_position = sqd.UNCLE_STAIR_TOP
			a.rotation_degrees = Vector3.ZERO
			_place_and_shot(Vector3(6.6, 0.65, -6.65), Vector3(2.5, 1.9, -6.65), "cap_stairs_start", 4)
			sqd._uncle_come_downstairs()
			await _capture("stairs", 9.0, 10.0)
		"bed":
			sqd._uncle_place_in_bed()
			_place_and_shot(Vector3(5.6, 4.0, -9.9), sqd.UNCLE_BED_LIE + Vector3(0.6, 0.1, 0), "cap_bed_start", 4)
			await _capture("bed", 6.0, 4.0)
	_finish()


## Round-2 features at a glance: sleeves on the arms, the sofa pat, Chachu asleep, the item inspection, the book note.
func run_newlooks() -> void:
	_shot_prefix = "new_"
	await get_tree().create_timer(5.0).timeout
	player.set_physics_process(false)
	player.call("equip_flashlight", true)
	await _place_and_shot(Vector3(6.0, 0.65, -5.5), Vector3(8.0, 1.0, -7.0), "arms_torch")
	# Chachu on the sofa, turned to Noor, patting the cushion
	var a := sqd.uncle_actor as Node3D
	a.visible = true
	a.global_position = sqd.SOFA_STAND_SPOT + Vector3(0, sqd.SOFA_SEAT_ROOT.y, 0)
	await sqd._uncle_sit_on_sofa(true)
	sqd._sofa_turn_to_noor(true)
	await get_tree().create_timer(0.9).timeout
	sqd._uncle_pat_cushion()
	await get_tree().create_timer(0.7).timeout
	await _place_and_shot(Vector3(6.6, 0.65, -2.4), Vector3(8.0, 1.1, -4.0), "sofa_pat")
	# asleep upstairs
	await get_tree().create_timer(3.0).timeout   # let the pat finish (its tweens pose him seated)
	sqd._uncle_place_in_bed()
	await get_tree().create_timer(0.5).timeout
	var usk := sqd.get("_uncle_skeleton") as Skeleton3D
	say("ASLEEP vis=%s pos=%s head=%s hips=%s sleep=%s" % [str(a.is_visible_in_tree()), str(a.global_position), str(usk.global_transform * usk.get_bone_global_pose(usk.find_bone("mixamorig_Head")).origin) if usk else "-", str(usk.global_transform * usk.get_bone_global_pose(usk.find_bone("mixamorig_Hips")).origin) if usk else "-", str(usk.get_node_or_null("SleepPose") != null) if usk else "-"])
	await _place_and_shot(Vector3(5.6, 4.0, -9.9), sqd.UNCLE_BED_LIE + Vector3(0.6, 0.1, 0), "uncle_asleep")
	# the item view and a note as a book
	var II := load("res://scripts/ui/item_inspect.gd") as GDScript
	II.present(sqd, "hammer", sqd)
	await get_tree().process_frame
	var cards := get_tree().root.get_children().filter(func(n): return n.get_script() == II)
	say("INSPECT cards=%d paused=%s" % [cards.size(), str(get_tree().paused)])
	await get_tree().create_timer(0.4).timeout
	await shot("inspect_hammer")
	await get_tree().create_timer(1.0).timeout
	Game.open_note("Nadeem's diary, the last page", String((JSON.parse_string(FileAccess.get_file_as_string("res://data/notes.json")) as Array).filter(func(r): return r.id == "chachu-diary")[0].text_en))
	await get_tree().create_timer(0.8).timeout
	await shot("note_book")
	_finish()


## Developer, 16 Nov: "doors go very dark when they open". Each house door shot closed, then open, from the room side.
func run_doorlook() -> void:
	_shot_prefix = "door_"
	await get_tree().create_timer(5.0).timeout
	player.set_physics_process(false)
	var k := 0
	for d in get_tree().get_nodes_in_group("door"):
		var leaf := d.get("_door_mesh") as Node3D
		if leaf == null or not (leaf is MeshInstance3D) or (leaf as MeshInstance3D).mesh == null:
			continue
		var bb: AABB = leaf.global_transform * (leaf as MeshInstance3D).mesh.get_aabb()
		var c := bb.get_center()
		var thin := Vector3(1, 0, 0) if bb.size.x < bb.size.z else Vector3(0, 0, 1)
		for side in [1.0, -1.0]:
			var eye: Vector3 = c + thin * 2.2 * float(side)
			eye.y = c.y + 0.4
			var mi := leaf as MeshInstance3D
			var mats := []
			for s in mi.mesh.get_surface_count():
				var m := mi.get_active_material(s)
				mats.append("%s:%s" % [m.get_class(), (m as ShaderMaterial).shader.resource_path.get_file() if m is ShaderMaterial and (m as ShaderMaterial).shader != null else String(m.resource_name)] if m != null else "-")
			say("DOOR %s side %s mats %s gi=%d baked=%s" % [leaf.name, str(side), str(mats), mi.gi_mode, str(mi.has_meta("baked_light"))])
			await _place_and_shot(eye, c, "%02d_%s_%d_closed" % [k, leaf.name, int(side)])
			d.call("open")
			await get_tree().create_timer(1.6).timeout
			await _place_and_shot(eye, c, "%02d_%s_%d_open" % [k, leaf.name, int(side)])
			say("  fill mats=%d" % (d.get("_fill_mats") as Array).size())
			d.call("close")
			await get_tree().create_timer(1.4).timeout
		k += 1
		if k >= 4:
			break
	_finish()


func run_boxshots() -> void:
	_shot_prefix = "box_"
	player.set_physics_process(false)
	sqd.call("_set_house_lights_for_blackout")
	sqd.current_stage = sqd.StoryStage.STEALTH_SURVIVAL
	await get_tree().create_timer(4.0).timeout
	var cw: Node = sqd.cellar_world
	cw.call("open_door")
	await get_tree().create_timer(2.6).timeout
	var eye := Vector3(5.1, -2.35, -24.95)
	var look: Vector3 = cw.call("belongings_focus")
	await _place_and_shot(eye, look, "0_closed", 6)
	for i in 4:
		cw.call("take_out_next_belonging")
		for f in 10:
			player.global_position = eye
			look_at_point(look)
			await get_tree().process_frame
		await shot("%d_mid" % (i + 1))
		await get_tree().create_timer(1.1).timeout
		await _place_and_shot(eye, look, "%d_laid" % (i + 1), 4)
	await _place_and_shot(Vector3(4.7, -2.0, -25.0), Vector3(4.6, -1.5, -25.7), "5_close", 4)
	for n in cw.find_children("Belonging_*", "MeshInstance3D", false, false):
		say("item %s at %s rot=%s" % [n.name, str((n as Node3D).global_position), str((n as Node3D).rotation_degrees)])
	say("boxshots done")
	get_tree().quit()

## D1 wall pictures, checked with stand-in images before the real art arrives.
func run_picshots() -> void:
	_shot_prefix = "pic_"
	var sd: GDScript = load("res://scripts/world/set_dressing.gd")
	var c := "res://assets/textures/props/cellar/"
	sd.set("picture_override", {"family_dadi.png": c + "photo_arham.png", "family_chacha_young.png": c + "photo_arham.png",
		"ayat_ul_kursi.png": c + "box_label.png", "calendar_urdu.png": c + "id_card_boy.png"})
	player.set_physics_process(false)
	await get_tree().create_timer(5.0).timeout
	var dress := sqd.get_parent().get_node_or_null("SetDressing")
	for ch in dress.get_children():
		var n := ch as Node3D
		say("dress %s at %s" % [n.name, str(n.global_position)])
		for mm in n.find_children("*", "MeshInstance3D", true, false):
			var am: Material = (mm as MeshInstance3D).get_active_material(0)
			var tx: Variant = null
			if am is StandardMaterial3D: tx = (am as StandardMaterial3D).albedo_texture
			elif am is ShaderMaterial: tx = (am as ShaderMaterial).get_shader_parameter("albedo_tex")
			if am is ShaderMaterial and String(n.name) == "painting22":
				say("   painting22 mesh=%s vis=%s layers=%d" % [mm.name, str((mm as MeshInstance3D).is_visible_in_tree()), (mm as MeshInstance3D).layers])
			if tx is Texture2D and (tx as Texture2D).get_width() == 512:
				(tx as Texture2D).get_image().save_png(OUT + "pic_sheet_%s.png" % String(n.name).replace("@", "_"))
			say("   mat %s tex=%s size=%s meta=%s" % [am.get_class() if am else "-", str(tx), str((tx as Texture2D).get_size()) if tx is Texture2D else "-", str(mm.get_meta_list())])
		var out := n.global_transform.basis.x.normalized()
		if n.name.begins_with("painting2") or n.name.begins_with("WallPaper") or String(n.scene_file_path).ends_with("painting2.glb"):
			var eye := n.global_position + out * 1.6
			eye.y = n.global_position.y - 1.55 if n.global_position.y < 3.5 else 3.97
			if n.global_position.y > 3.5:
				eye.y = 3.97
			else:
				eye.y = 0.62
			await _place_and_shot(eye, n.global_position, String(n.name), 6)
	sqd.uncle_actor.visible = false
	await _place_and_shot(Vector3(2.7, 0.62, -1.9), Vector3(1.34, 1.95, -3.0), "foyer_wall", 6)
	var cal := dress.get_node_or_null("WallPaper_calendar_urdu") as Node3D
	if cal != null:
		await _place_and_shot(cal.global_position + cal.global_transform.basis.x * 2.2 + Vector3(0, -1.3, 0), cal.global_position, "calendar_view", 6)
	say("picshots done")
	get_tree().quit()

func run_wallprobe() -> void:
	await get_tree().create_timer(4.0).timeout
	var sd: GDScript = load("res://scripts/world/set_dressing.gd")
	var space := player.get_world_3d().direct_space_state
	var cands := []
	for p0 in [Vector3(2.04, 2.15, -1.6), Vector3(2.04, 2.15, -2.0), Vector3(2.04, 1.8, -3.3), Vector3(2.04, 1.8, -3.8), Vector3(7.5, 1.9, -10.0), Vector3(6.5, 1.9, -11.5), Vector3(8.0, 2.2, -12.0), Vector3(9.0, 1.9, -9.6)]:
		for d0 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			cands.append([p0, d0])
	for c in cands:
		var near: Vector3 = c[0]
		var dir: Vector3 = c[1]
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(near, near + dir * 4.0, 1))
		var flat: bool = (not r.is_empty()) and bool(sd.call("_flat_wall", space, near, dir, r))
		say("probe %s dir %s -> %s n=%s flat=%s" % [str(near), str(dir), str(r.get("position", "-")), str(r.get("normal", "-")), str(flat)])
	get_tree().quit()

## Hand twist / shoulder levelling variants on the standing Uncle, then the seated pose against the chair (bone + chair numbers).
func run_posetest() -> void:
	_shot_prefix = "pose_"
	player.set_physics_process(false)
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	var u: Node3D = sqd.uncle_actor
	var acting: Node = sqd.get("_uncle_acting")
	var spot := Vector3(6.2, 0.65, -3.4)
	sqd.call("_reset_uncle_skeletal_pose", not ("nofade" in OS.get_cmdline_user_args()))
	sqd.set("_uncle_pose_hold", false)
	sqd.set("_uncle_is_seated", false)
	sqd.call("_play_uncle_anim", "guest_idle", 0.0)
	u.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), spot)
	u.visible = true
	for v in [[0.0, false, "c_none"]]:
		acting.set("hand_twist_right", v[0])
		acting.set("hand_twist_left", -float(v[0]))
		acting.set("level_shoulders", v[1])
		await get_tree().create_timer(0.6).timeout
		await _place_and_shot(spot + Vector3(0.0, 0.0, -1.5), spot + Vector3(0, 1.0, 0), String(v[2]) + "_front", 4)
		await _place_and_shot(spot + Vector3(0.5, 0.25, -0.75), spot + Vector3(0, 0.95, 0), String(v[2]) + "_hands", 4)
	sqd.call("_sit_uncle_at_table")
	await get_tree().create_timer(1.0).timeout
	var sk: Skeleton3D = sqd.get("_uncle_skeleton")
	for b in ["mixamorig_Hips", "mixamorig_Spine2", "mixamorig_Head", "mixamorig_LeftShoulder", "mixamorig_RightShoulder", "mixamorig_LeftArm", "mixamorig_RightArm", "mixamorig_LeftLeg", "mixamorig_LeftFoot"]:
		var i := sk.find_bone(b)
		if i >= 0:
			say("SEAT bone %s at %s" % [b, str((sk.global_transform * sk.get_bone_global_pose(i).origin).snapped(Vector3.ONE * 0.01))])
	for n in house.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var bb: AABB = mi.global_transform * mi.get_aabb()
		if bb.get_center().distance_to(Vector3(6.2, 1.0, -6.9)) < 0.9 and bb.size.length() < 2.5:
			say("SEAT near %s layers=%d aabb=%s" % [mi.name, mi.layers, str(bb)])
	var us := u.global_position
	await _place_and_shot(us + Vector3(1.6, 0.6, 0.0), us + Vector3(0, 0.9, 0), "seat_front", 6)
	await _place_and_shot(us + Vector3(0.2, 0.5, 1.6), us + Vector3(0, 0.8, 0), "seat_side", 6)
	get_tree().quit()

## First-person torch / hand framing (run at 1280x720 and at a 20:9 phone shape).
func run_handwide() -> void:
	get_window().size = Vector2i(1600, 720)   # 20:9 phone shape
	await get_tree().process_frame
	await run_handshot()

func run_handshot() -> void:
	_shot_prefix = "hand_%dx%d_" % [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y]
	await get_tree().create_timer(4.0).timeout
	player.set_physics_process(false)
	player.call("equip_flashlight", true)
	await get_tree().create_timer(1.0).timeout
	await _place_and_shot(Vector3(5.4, 3.97, -5.0), Vector3(5.6, 4.6, -9.0), "upstairs", 10)
	await _place_and_shot(Vector3(5.6, 0.65, -4.0), Vector3(8.0, 1.2, -7.0), "living", 10)
	sqd.call("_set_house_lights_for_blackout")
	await get_tree().create_timer(0.6).timeout
	await _place_and_shot(Vector3(5.4, 3.97, -5.0), Vector3(5.6, 4.6, -9.0), "dark_hall", 10)
	await _place_and_shot(Vector3(8.0, 0.65, -9.5), Vector3(9.5, 0.9, -10.5), "dark_wall_close", 10)
	var fl: Node3D = player.get("flashlight")
	var fm: Node3D = player.get("flashlight_model")
	var cam: Camera3D = player.get_node("Head/Camera3D")
	say("TORCH light local=%s model local=%s owns=%s" % [str(cam.to_local(fl.global_position).snapped(Vector3(0.01, 0.01, 0.01))), str(cam.to_local(fm.global_position).snapped(Vector3(0.01, 0.01, 0.01))), str(player.get("owns_flashlight"))])
	get_tree().quit()

## Phone main-menu background: render the live 3D menu diorama once, at the middle of its camera drift, to a still image.
func run_menubg() -> void:
	get_window().size = Vector2i(1920, 1080)
	var cl := CanvasLayer.new()
	cl.layer = 200
	get_tree().root.add_child(cl)
	var holder := Control.new()
	holder.size = Vector2(1920, 1080)
	cl.add_child(holder)
	var dio: Control = (load("res://scripts/ui/menu_house_diorama.gd") as GDScript).new()
	holder.add_child(dio)
	dio.size = Vector2(1920, 1080)
	await get_tree().create_timer(9.0).timeout
	dio.set("_t", 22.4)   # k = 0.5 on the drift: halfway between the two framings
	await get_tree().create_timer(0.5).timeout
	var vp: SubViewport = dio.get("_vp")
	var img := vp.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("res://assets/ui/menu")
	img.save_png("res://assets/ui/menu/menu_bg_mobile_src.png")
	say("menubg saved %s" % str(img.get_size()))
	get_tree().quit()

## Touch controls as a phone shows them (20:9), during normal play with the torch on and a USE prompt.
func run_touchshots() -> void:
	get_window().size = Vector2i(1600, 720)
	_shot_prefix = "touch_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.current_stage = sqd.StoryStage.KITCHEN_HUNGER
	player.set("cine_lock", false)
	player.set_physics_process(true)
	player.call("equip_flashlight", true)
	var touch: CanvasLayer = preload("res://scripts/ui/mobile_controls.gd").new()
	touch.set_meta("qa_touch", true)
	add_child(touch)
	await get_tree().create_timer(0.5).timeout
	await _place_and_shot(Vector3(5.6, 0.65, -4.0), Vector3(8.0, 1.2, -7.0), "play", 10)
	Game.set_prompt("[E] Open Front Door")
	await get_tree().create_timer(0.4).timeout
	await shot("with_prompt")
	for b in ["interact", "flashlight", "sprint", "crouch", "pause"]:
		var c := touch.get("_buttons").get(b) as Control if touch.get("_buttons") != null else null
		say("touch %s visible=%s rect=%s" % [b, str(c.visible) if c else "-", str(c.get_global_rect()) if c else "-"])
	get_tree().quit()

## Blackout hall figure: placed when you step out of the bedroom, gone after the torch cut.
func run_hallfig() -> void:
	_shot_prefix = "hallfig_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_set_house_lights_for_blackout")
	sqd.uncle_actor.visible = false
	player.call("equip_flashlight", true)
	sqd.current_stage = sqd.StoryStage.CHECK_UNCLE_ROOM
	await _place_and_shot(Vector3(5.35, 3.97, -5.7), Vector3(5.45, 5.2, -8.75), "0_placed", 10)
	say("figure vis=%s at %s state=%d" % [str(sqd.uncle_actor.visible), str(sqd.uncle_actor.global_position), int(sqd.get("_hall_fig"))])
	for i in 4:
		await get_tree().process_frame
	await get_tree().create_timer(0.62).timeout
	await shot("1_cut")
	await get_tree().create_timer(0.9).timeout
	await shot("2_after")
	say("after vis=%s state=%d" % [str(sqd.uncle_actor.visible), int(sqd.get("_hall_fig"))])
	get_tree().quit()

## Check the story-owned TV sources and cellar sound ramp without recording new content.
func run_storyaudio() -> void:
	await get_tree().create_timer(2.0).timeout
	sqd.call("_turn_on_tv_screen")
	sqd.call("_play_tv_murmur")
	if is_instance_valid(sqd.get("_bedroom_tv_audio")):
		say("FAILED: bedroom audio created while living TV was on")
	sqd.call("_turn_off_living_tv")
	sqd.call("_bedroom_tv_on")
	var upstairs: AudioStreamPlayer3D = sqd.get("_bedroom_tv_audio")
	sqd.call("_play_tv_murmur")
	if not is_instance_valid(upstairs) or not upstairs.playing or sqd.get("_bedroom_tv_audio") != upstairs:
		say("FAILED: bedroom TV did not reuse its audio player")
	sqd.call("_start_voice_line", "res://assets/audio/voice/tv_news_bulletin_n2.wav", "TV Anchor", "", 2.0)
	var bulletin: AudioStreamPlayer = sqd.get("_audio_dialogue")
	if not bulletin.playing or (is_instance_valid(upstairs) and upstairs.playing):
		say("FAILED: TV bulletin failed to take exclusive playback")
	say("[STORYAUDIO] bulletin=%s bedroom_playing=%s" % [
		str(bulletin.stream.resource_path) if bulletin.stream != null else "(missing)",
		str(is_instance_valid(upstairs) and upstairs.playing)])
	bulletin.stop()

	sqd.current_stage = sqd.StoryStage.CELLAR_EXPLORATION
	player.set_physics_process(false)
	player.global_position = Vector3(5.0, -0.3, -20.2)
	await get_tree().create_timer(0.4).timeout
	var cellar := sqd.get_node_or_null("CellarTension")
	if cellar == null:
		say("FAILED: no stair audio")
		get_tree().quit(1)
		return
	var drone := cellar.get_node("CellarDrone") as AudioStreamPlayer3D
	var creak := cellar.get_node("CellarCreak") as AudioStreamPlayer3D
	var initial := drone.volume_db
	player.global_position = Vector3(5.0, -2.35, -24.8)
	await get_tree().create_timer(1.0).timeout
	var in_room := drone.volume_db
	cellar.call("begin_box")
	await get_tree().create_timer(0.45).timeout
	cellar.call("lean_in")
	await get_tree().create_timer(0.45).timeout
	say("[STORYAUDIO] drone=%.1f/%.1f/%.1f dB creak=%s" % [
		initial, in_room, drone.volume_db, creak.stream.resource_path if creak.stream != null else "(missing)"])
	if not drone.playing or initial >= in_room or in_room >= drone.volume_db or creak.stream == null:
		say("FAILED: missing cellar build or creak")
	get_tree().quit(0 if failures.is_empty() else 1)


func run_upstairs_aftermath() -> void:
	_shot_prefix = "aftermath_phone_" if RenderingServer.get_current_rendering_method() == "gl_compatibility" else "aftermath_pc_"
	player.set_physics_process(false)
	get_window().size = Vector2i(1640, 720)
	await get_tree().create_timer(5.0).timeout
	var original_reduce := A11y.reduce_gore
	A11y.reduce_gore = true
	sqd.call("_place_story_gore")
	if not house.find_children("*", "Decal", false, false).is_empty():
		say("FAILED: story gore bypassed reduce gore")
	sqd.set("_gore_placed", false)
	A11y.reduce_gore = false
	sqd.call("_set_house_lights_for_blackout")
	sqd.call("_place_story_gore")
	sqd.uncle_actor.hide()
	player.call("equip_flashlight", true, true)
	var counts := {"bare_footprint": 0, "handprint": 0, "bedroom_wall": 0}
	for decal: Decal in house.find_children("*", "Decal", false, false):
		if decal.has_meta("story_gore"):
			var kind := String(decal.get_meta("story_gore"))
			counts[kind] += 1
			say("[AFTERMATH] %s at %s" % [kind, str(decal.global_position)])
	if counts["bare_footprint"] < 4 or counts["handprint"] == 0 or counts["bedroom_wall"] == 0:
		say("FAILED: missing aftermath placements %s" % str(counts))
	await _place_and_shot(Vector3(6.65, 3.97, -10.70), Vector3(7.8, 5.22, -11.8), "bedroom_wall")
	# Floor-level evidence camera keeps the furniture and closed doors out of the ray.
	var closeup := Camera3D.new()
	closeup.fov = 75.0
	add_child(closeup)
	var lamp := SpotLight3D.new()
	lamp.light_energy = 1.25
	lamp.spot_range = 3.0
	lamp.spot_angle = 50.0
	closeup.add_child(lamp)
	closeup.make_current()
	var upstairs := Vector3(6.36, 3.97, -9.92)
	closeup.global_position = upstairs + Vector3(0.17, 0.85, 0.35)
	closeup.look_at(upstairs, Vector3.UP)
	await shot("upstairs_bare_prints")
	var kitchen := Vector3(6.84, 0.65, -12.19)
	closeup.global_position = kitchen + Vector3(-0.25, 0.95, -0.1)
	closeup.look_at(kitchen, Vector3.UP)
	await shot("kitchen_back_door")
	A11y.reduce_gore = original_reduce
	get_tree().quit(0 if failures.is_empty() else 1)


func run_cellarshots() -> void:
	_shot_prefix = "cellar_"
	player.set_physics_process(false)
	sqd.call("_set_house_lights_for_blackout")
	sqd.current_stage = sqd.StoryStage.STEALTH_SURVIVAL
	await get_tree().create_timer(5.0).timeout   # ground hole cut runs at 1 s and 4 s
	(load("res://scripts/fx/gore_fx.gd") as GDScript).set("debug", true)
	sqd.call("_place_story_gore")
	await get_tree().create_timer(0.5).timeout
	var torch := SpotLight3D.new()   # the player's torch, for the dark blood shots
	torch.light_energy = 2.2
	torch.spot_range = 14.0
	torch.spot_angle = 28.0
	torch.light_color = Color(1.0, 0.93, 0.8)
	(player.get_node("Head/Camera3D") as Node3D).add_child(torch)
	var nblood := 0
	for n: Decal in house.find_children("*", "Decal", false, false):
		nblood += 1
		say("  blood at %s size=%s" % [str(n.global_position), str(n.size)])
	say("blood decals placed: %d" % nblood)
	await _place_and_shot(Vector3(5.05, -2.4, -23.45), Vector3(5.05, -2.4, -24.7), "blood_cellar_topdown")
	await _place_and_shot(Vector3(5.6, 3.97, -7.4), Vector3(6.1, 3.97, -9.9), "blood_upstairs_trail")
	await _place_and_shot(Vector3(6.3, 0.65, -10.9), Vector3(6.6, 0.65, -12.9), "blood_kitchen_trail")
	await _place_and_shot(Vector3(5.0, 0.42, -15.5), Vector3(5.0, -0.6, -22.0), "garden_view")
	await _place_and_shot(Vector3(5.0, 0.42, -18.4), Vector3(5.0, -2.0, -23.2), "stair_top")
	await _place_and_shot(Vector3(5.0, -1.55, -21.9), Vector3(5.0, -1.3, -23.3), "door_locked")
	await _place_and_shot(Vector3(4.6, -1.7, -22.4), Vector3(5.45, -1.4, -23.2), "padlock_close")
	sqd.cellar_world.call("open_door")
	await get_tree().create_timer(3.4).timeout
	await _place_and_shot(Vector3(5.0, -1.55, -21.9), Vector3(5.0, -1.6, -24.6), "door_open")
	await _place_and_shot(Vector3(5.0, -2.35, -23.7), Vector3(5.0, -1.7, -25.9), "room_north")
	await _place_and_shot(Vector3(4.0, -2.35, -24.2), Vector3(7.8, -1.6, -25.4), "room_east")
	await _place_and_shot(Vector3(6.6, -2.35, -24.0), Vector3(2.2, -1.6, -25.2), "room_west")
	await _place_and_shot(Vector3(5.0, -2.35, -25.0), Vector3(5.0, -1.0, -20.0), "room_back_to_stairs")
	for t in get_tree().get_processed_tweens():
		t.kill()   # the opening porch scene still tweens the Uncle in this harness mode
	sqd.current_stage = sqd.StoryStage.STEALTH_SURVIVAL
	sqd.call("_presence_watch", Vector3(9.2, 0.4, -24.6), Vector3(5.0, 0.4, -21.0))
	say("uncle vis=%s pos=%s" % [str(sqd.uncle_actor.visible), str(sqd.uncle_actor.global_position)])
	await _place_and_shot(Vector3(5.6, 0.42, -16.0), Vector3(7.6, 1.2, -27.0), "garden_figure", 4)
	say("garden uncle vis_tree=%s" % str((sqd.uncle_actor.find_children("*", "GeometryInstance3D", true, false)[0] as GeometryInstance3D).is_visible_in_tree()))
	sqd.set("_presence_active", false)
	sqd.call("_window_figure_on")
	say("uncle vis=%s pos=%s" % [str(sqd.uncle_actor.visible), str(sqd.uncle_actor.global_position)])
	await _place_and_shot(Vector3(5.44, 0.42, 3.2), Vector3(5.6, 1.45, 9.8), "window_figure_from_porch")
	await _place_and_shot(Vector3(5.44, 3.99, -0.6), Vector3(5.6, 1.45, 9.8), "window_figure_from_bedroom")
	sqd.call("_window_figure_off")
	await _place_and_shot(Vector3(5.25, -2.35, -24.95), Vector3(5.25, -1.5, -25.7), "trap_00_box", 6)
	var cc: Node = (load("res://scripts/systems/captive_chapter.gd") as GDScript).new()
	sqd.add_child(cc)
	cc.call("setup", sqd)
	cc.call("prepare")
	await get_tree().create_timer(1.0).timeout
	player.set_physics_process(true)
	cc.call("cellar_trap")
	await get_tree().create_timer(0.55).timeout
	await shot("trap_01_turned")
	await get_tree().create_timer(0.22).timeout
	await shot("trap_02_swing")
	await get_tree().create_timer(0.6).timeout
	await shot("trap_03_cut")
	for n in house.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if not gi.is_visible_in_tree() or sqd.cellar_world.is_ancestor_of(gi): continue
		var bb: AABB = gi.global_transform * gi.get_aabb()
		if bb.position.x < 5.0 and bb.end.x > 5.0 and bb.position.z < -21.0 and bb.end.z > -21.0 and bb.position.y < 0.6 and bb.end.y > 0.2:
			var mat = gi.material_override
			if mat == null and gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null and (gi as MeshInstance3D).mesh.get_surface_count() > 0:
				mat = (gi as MeshInstance3D).get_active_material(0)
			say("AT-HOLE %s %s %s aabb=%s mat=%s" % [gi.get_class(), gi.name, str(gi.get_path()).right(70), str(bb), str(mat)])
	var ua: Node3D = sqd.uncle_actor
	for n in ua.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		say("UNCLE-MESH %s vis_tree=%s layers=%d range_end=%.1f aabb=%s" % [gi.name, str(gi.is_visible_in_tree()), gi.layers, gi.visibility_range_end, str(gi.global_transform * gi.get_aabb())])
	say("uncle parent=%s top=%s scale=%s" % [str(ua.get_parent().name), str(ua.top_level), str(ua.global_transform.basis.get_scale())])
	sqd.call("_play_epilogue", ["Then she asked who was calling."])
	await get_tree().create_timer(3.4).timeout
	await shot("text_epilogue")
	await get_tree().create_timer(4.0).timeout
	sqd.call("_show_result_card", "CAUGHT", "He carried you back to the room. He was not angry. That was the worst part.", 3.0)
	await get_tree().create_timer(1.8).timeout
	await shot("text_caught")
	say("cellarshots done")
	get_tree().quit()


## Screenshots only: the parked wagon from the side, wheel level.
func run_carshots() -> void:
	_shot_prefix = "car_"
	player.set_physics_process(false)
	await get_tree().create_timer(3.0).timeout
	var car: Node3D = house.find_child("CarModel", true, false)
	var c := car.global_position
	say("car at %s" % str(c))
	await _place_and_shot(c + Vector3(4.5, 0.0, 0.0), c + Vector3(0, 0.4, 0), "side")
	await _place_and_shot(c + Vector3(3.0, -0.9, 1.5), c + Vector3(0, 0.1, 0), "wheel_level")
	var space := player.get_world_3d().direct_space_state
	for off in [Vector3(0.9, 0, 1.6), Vector3(-0.9, 0, 1.6), Vector3(0.9, 0, -1.6), Vector3(-0.9, 0, -1.6)]:
		var q := PhysicsRayQueryParameters3D.create(c + off + Vector3(0, 3, 0), c + off + Vector3(0, -3, 0), 1)
		var h := space.intersect_ray(q)
		say("ground under %s = %s (%s)" % [str(off), str(h.get("position", "none")), str(h.get("collider", null))])
	get_tree().quit()


## Screenshots only: fixed angles around the house, PSX look off then on (same frame), for before/after review.
const LOOK_ANGLES := [
	["porch", Vector3(2.04, 0.75, 3.2), Vector3(2.04, 1.6, -0.45)],
	["front_yard", Vector3(4.0, 0.45, 9.5), Vector3(2.0, 2.6, -2.0)],
	["dining", Vector3(6.4, 0.65, -4.6), Vector3(8.6, 1.0, -6.9)],
	["kitchen", Vector3(7.0, 0.62, -8.4), Vector3(8.8, 1.5, -10.0)],
	["living_tv", Vector3(6.3, 0.65, -3.4), Vector3(9.25, 1.4, -2.23)],
	["upstairs_hall", Vector3(5.5, 3.97, -9.2), Vector3(5.0, 4.8, -5.4)],
	["bedroom", Vector3(5.6, 3.97, -4.6), Vector3(4.6, 4.6, -1.55)],
	["garden", Vector3(5.6, 0.42, -16.0), Vector3(6.0, 0.4, -24.0)],
	["stove", Vector3(7.4, 0.62, -9.4), Vector3(8.4, 1.0, -10.6)],
	["landing", Vector3(3.6, 3.97, -5.8), Vector3(1.9, 4.3, -5.8)],
	["living_clock", Vector3(6.0, 0.62, -3.6), Vector3(9.0, 1.6, -4.6)],
	["dining_wall", Vector3(8.4, 0.62, -5.0), Vector3(4.8, 1.8, -5.4)],
	["hall_painting", Vector3(4.0, 3.97, -8.0), Vector3(6.0, 5.2, -8.0)],
]

func run_looks() -> void:
	_shot_prefix = "look_"
	player.set_physics_process(false)
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	var fx: Node = house.find_child("PSXEffects", true, false)
	if fx == null:
		for n in house.find_children("*", "CanvasLayer", true, false):
			if n.get_script() != null and String(n.get_script().resource_path).ends_with("psx_effects.gd"):
				fx = n
	say("psx node=%s" % str(fx))
	for a in LOOK_ANGLES:
		for on in [false, true]:
			if fx != null:
				fx.set("enabled", on)
			await get_tree().create_timer(0.4).timeout
			await _place_and_shot(a[1], a[2], "%s_%s" % [a[0], "psx" if on else "plain"], 8)
	say("looks done")
	get_tree().quit()


## Isolate the PSX look: plain / world materials only / post only / both.
func run_lookparts() -> void:
	_shot_prefix = "part_"
	player.set_physics_process(false)
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	var fx: Node = house.find_child("PSXEffects", true, false)
	var PM = load("res://scripts/fx/psx_materials.gd")
	for a in [LOOK_ANGLES[2], LOOK_ANGLES[3]]:
		for mode in ["plain", "mat", "post", "both"]:
			fx.set("enabled", mode == "post" or mode == "both")
			await get_tree().process_frame
			if mode == "post":
				PM.revert_tree(get_tree().root)
			elif mode == "mat":
				PM.apply_tree(get_tree().root)
			await get_tree().create_timer(0.4).timeout
			await _place_and_shot(a[1], a[2], "%s_%s" % [a[0], mode], 8)
	get_tree().quit()


## Is the wash-out from the low-res render path or from the post shader?
func run_lookscale() -> void:
	_shot_prefix = "scale_"
	player.set_physics_process(false)
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	var fx: Node = house.find_child("PSXEffects", true, false)
	var a = LOOK_ANGLES[3]
	for mode in ["plain", "lowres_only", "post_fullres", "both"]:
		fx.set("enabled", mode == "post_fullres" or mode == "both")
		await get_tree().process_frame
		if mode == "lowres_only":
			get_tree().root.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
			get_tree().root.scaling_3d_scale = 0.5
		elif mode == "post_fullres":
			get_tree().root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			get_tree().root.scaling_3d_scale = 1.0
		await get_tree().create_timer(0.4).timeout
		await _place_and_shot(a[1], a[2], "%s_%s" % [a[0], mode], 8)
	get_tree().quit()


## Pass-through screen copy: does reading hint_screen_texture and writing it back change brightness?
func run_lookpass() -> void:
	_shot_prefix = "pass_"
	player.set_physics_process(false)
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	var a = LOOK_ANGLES[3]
	await _place_and_shot(a[1], a[2], "none", 8)
	var layer := CanvasLayer.new()
	layer.layer = 100
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; uniform sampler2D st : hint_screen_texture, filter_nearest; void fragment() { COLOR = vec4(texture(st, SCREEN_UV).rgb, 1.0); }"
	sm.shader = sh
	rect.material = sm
	layer.add_child(rect)
	add_child(layer)
	await _place_and_shot(a[1], a[2], "passthrough", 8)
	sh.code = "shader_type canvas_item; uniform sampler2D st : hint_screen_texture, filter_nearest; void fragment() { vec3 c = texture(st, SCREEN_UV).rgb; COLOR = vec4(pow(c, vec3(2.2)), 1.0); }"
	await _place_and_shot(a[1], a[2], "pass_pow22", 8)
	get_tree().quit()


## Audio tour for level measurement (run with --write-movie): each segment is marked in the log with its start time.
func run_audiocheck() -> void:
	player.set_physics_process(false)
	var t0 := Time.get_ticks_msec()
	var mark := func(label: String) -> void:
		var vols := []
		for b in AudioServer.bus_count:
			vols.append("%s=%.1f%s" % [AudioServer.get_bus_name(b), AudioServer.get_bus_volume_db(b), "(M)" if AudioServer.is_bus_mute(b) else ""])
		say("SEG %s frame=%d buses %s" % [label, Engine.get_process_frames(), " ".join(vols)])
	await get_tree().create_timer(3.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	if "clean" in OS.get_cmdline_user_args():
		for b in AudioServer.bus_count:
			for e in AudioServer.get_bus_effect_count(b):
				var keep := b == 0 and AudioServer.get_bus_effect(b, e) is AudioEffectLimiter
				AudioServer.set_bus_effect_enabled(b, e, keep)
		say("CLEAN chain: only the Master limiter is on")
	var beds: Node = sqd.get("_beds")
	if beds != null and beds.get("player") == null:
		beds.call("setup", player)
	player.global_position = Vector3(4.0, 0.45, 9.5)
	mark.call("outside")
	await get_tree().create_timer(6.0).timeout
	player.global_position = Vector3(6.3, 0.65, -3.4)
	mark.call("inside")
	await get_tree().create_timer(6.0).timeout
	player.global_position = Vector3(5.0, -2.35, -24.6)
	mark.call("cellar")
	await get_tree().create_timer(6.0).timeout
	player.global_position = Vector3(6.3, 0.65, -3.4)
	await get_tree().create_timer(2.0).timeout
	var door: Node = null
	for d in get_tree().root.find_children("*", "", true, false):
		if d.get_script() != null and String(d.get_script().resource_path).ends_with("house_door.gd") and not bool(d.get("is_front_door")):
			door = d
			break
	for n in get_tree().root.find_children("*", "", true, false):
		if (n is AudioStreamPlayer or n is AudioStreamPlayer3D) and n.playing:
			say("PLAYING %s bus=%s vol=%.1f stream=%s" % [n.get_path(), n.bus, n.volume_db, n.stream.resource_path if n.stream else "?"])
	mark.call("door_open")
	if door != null:
		door.call("open")
	await get_tree().create_timer(2.0).timeout
	mark.call("door_close")
	if door != null:
		door.call("close")
	await get_tree().create_timer(2.0).timeout
	mark.call("footsteps")
	for i in 4:
		player.call("_play_footstep_sound")
		await get_tree().create_timer(0.62).timeout
	await get_tree().create_timer(1.0).timeout
	for b in [AudioServer.get_bus_index("SFX"), 0]:
		for e in AudioServer.get_bus_effect_count(b):
			var fx := AudioServer.get_bus_effect(b, e)
			var extra := ""
			if fx is AudioEffectEQ:
				for band in (fx as AudioEffectEQ).get_band_count():
					extra += " %.1f" % (fx as AudioEffectEQ).get_band_gain_db(band)
			if fx is AudioEffectReverb:
				extra = " dry=%.2f wet=%.2f" % [fx.dry, fx.wet]
			say("FX %s #%d %s on=%s%s" % [AudioServer.get_bus_name(b), e, fx.get_class(), str(AudioServer.is_bus_effect_enabled(b, e)), extra])
	mark.call("calib_2d_step_0db")
	var cal := AudioStreamPlayer.new()
	cal.bus = "SFX"
	cal.stream = load("res://assets/audio/sfx/footsteps/footstep_wood_000.ogg")
	add_child(cal)
	cal.play()
	var pk_sfx := -200.0
	var pk_master := -200.0
	var sfx_i := AudioServer.get_bus_index("SFX")
	for k in 36:
		await get_tree().process_frame
		pk_sfx = maxf(pk_sfx, AudioServer.get_bus_peak_volume_left_db(sfx_i, 0))
		pk_master = maxf(pk_master, AudioServer.get_bus_peak_volume_left_db(0, 0))
	say("CALIB meter peak SFX=%.1f dB Master=%.1f dB" % [pk_sfx, pk_master])
	for e in AudioServer.get_bus_effect_count(0):
		var fx := AudioServer.get_bus_effect(0, e)
		var info := ""
		for prop in ["threshold", "ratio", "gain", "sidechain", "ceiling_db", "threshold_db", "soft_clip_db", "cutoff_hz", "volume_db"]:
			if prop in fx:
				info += " %s=%s" % [prop, str(fx.get(prop))]
		say("MASTER fx %d %s enabled=%s%s" % [e, fx.get_class(), str(AudioServer.is_bus_effect_enabled(0, e)), info])
	say("door=%s dist=%.1f" % [str(door), (door as Node3D).global_position.distance_to(player.global_position) if door != null else -1.0])
	mark.call("sting")
	(load("res://scripts/fx/jumpscare_fx.gd") as GDScript).call("sting", sqd, 0.9)
	await get_tree().create_timer(3.0).timeout
	if beds != null:
		beds.call("set_rain", true)
	player.global_position = Vector3(4.0, 0.45, 9.5)
	await get_tree().create_timer(1.6).timeout
	mark.call("rain_outside")
	await get_tree().create_timer(6.0).timeout
	mark.call("end")
	get_tree().quit()


## Find what eats the level: meter a 0 dB step with all SFX/Master effects off, then enable them one by one.
func _meter_step(label: String) -> void:
	var cal := AudioStreamPlayer.new()
	cal.bus = "SFX"
	cal.stream = load("res://assets/audio/sfx/footsteps/footstep_wood_000.ogg")
	add_child(cal)
	cal.play()
	var ps := -200.0
	var pm := -200.0
	for k in 30:
		await get_tree().process_frame
		ps = maxf(ps, AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index("SFX"), 0))
		pm = maxf(pm, AudioServer.get_bus_peak_volume_left_db(0, 0))
	cal.queue_free()
	say("METER %-40s SFX=%6.1f Master=%6.1f" % [label, ps, pm])

func run_audiometer() -> void:
	await get_tree().create_timer(3.0).timeout
	var buses := [AudioServer.get_bus_index("SFX"), 0]
	for b in buses:
		for e in AudioServer.get_bus_effect_count(b):
			AudioServer.set_bus_effect_enabled(b, e, false)
	await _meter_step("all effects off")
	for b in buses:
		for e in AudioServer.get_bus_effect_count(b):
			AudioServer.set_bus_effect_enabled(b, e, true)
			await _meter_step("+%s fx%d %s" % [AudioServer.get_bus_name(b), e, AudioServer.get_bus_effect(b, e).get_class()])
	say("sfx bus vol=%.1f send=%s master vol=%.1f" % [AudioServer.get_bus_volume_db(buses[0]), AudioServer.get_bus_send(buses[0]), AudioServer.get_bus_volume_db(0)])
	get_tree().quit()


## Screenshots only: the main menu and the intro drive with the PS1 look.
func run_menushots() -> void:
	_shot_prefix = "menu_"
	var menu: Node = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	house.queue_free()
	add_child(menu)
	await get_tree().create_timer(5.0).timeout
	await shot("main_menu")
	menu.queue_free()
	var intro: Node = (load("res://scenes/cinematics/intro_embedded.tscn") as PackedScene).instantiate()
	add_child(intro)
	await get_tree().create_timer(8.0).timeout
	await shot("intro_drive")
	await get_tree().create_timer(6.0).timeout
	await shot("intro_drive_2")
	var fx: Node = intro.find_child("PSXEffects", true, false)
	if fx != null:
		fx.set("enabled", false)
	await get_tree().create_timer(0.5).timeout
	await shot("intro_drive_plain")
	var PM = load("res://scripts/fx/psx_materials.gd")
	PM.apply_tree(get_tree().root)
	for g in intro.find_children("*", "GeometryInstance3D", true, false):
		if g.has_meta("psx_orig_mats"):
			var bb: AABB = (g as GeometryInstance3D).global_transform * (g as GeometryInstance3D).get_aabb()
			if bb.size.length() > 3.0:
				say("CONVERTED %s size=%s pos=%s" % [str(g.get_path()).right(60), str(bb.size), str(bb.position)])
	await get_tree().create_timer(0.3).timeout
	await shot("intro_part_materials")
	PM.revert_tree(get_tree().root)
	get_tree().root.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
	get_tree().root.scaling_3d_scale = 0.5
	await get_tree().create_timer(0.3).timeout
	await shot("intro_part_lowres")
	get_tree().quit()


## Screenshots only: pause menu and settings over the dining room.
func run_pauseshots() -> void:
	_shot_prefix = "pause_"
	player.set_physics_process(false)
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	await _place_and_shot(LOOK_ANGLES[2][1], LOOK_ANGLES[2][2], "game", 6)
	Game.call("_toggle_pause")
	await get_tree().create_timer(0.6).timeout
	await shot("pause")
	var pm: Control = Game.get("_pause_panel")
	say("PM size=%s pos=%s mod=%s vis=%s parent=%s" % [str(pm.size), str(pm.global_position), str(pm.modulate), str(pm.is_visible_in_tree()), str(pm.get_parent().get_path())])
	var cl := pm.get_parent()
	while cl != null and not (cl is CanvasLayer):
		cl = cl.get_parent()
	say("PM canvas layer=%s" % (str((cl as CanvasLayer).layer) if cl != null else "none"))
	for c in pm.get_children():
		if c is Control:
			say("  child %s size=%s vis=%s" % [c.get_class(), str((c as Control).size), str((c as Control).visible)])
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
		say("  layer %s = %d" % [n.name, (n as CanvasLayer).layer])
	Game.call("_open_settings")
	await get_tree().create_timer(0.6).timeout
	await shot("settings")
	get_tree().quit()


## Performance census: what is drawn, from a few fixed views.
func run_perfcensus() -> void:
	player.set_physics_process(false)
	await get_tree().create_timer(6.0).timeout
	var meshes := 0
	var visible_meshes := 0
	var surfaces := 0
	var mats := {}
	var by_parent := {}
	var shadow_casters := 0
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		meshes += 1
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		visible_meshes += 1
		var sc := mi.mesh.get_surface_count()
		surfaces += sc
		if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shadow_casters += 1
		for s in sc:
			var m := mi.get_active_material(s)
			if m != null:
				mats[m.get_instance_id()] = true
		if mi.layers == 0:
			continue
		var top := str(mi.get_path()).split("/")
		var key := "/".join(top.slice(0, mini(top.size(), 5)))
		by_parent[key] = int(by_parent.get(key, 0)) + 1
	say("PERF meshes=%d visible=%d surfaces=%d unique_materials=%d shadow_casters=%d" % [meshes, visible_meshes, surfaces, mats.size(), shadow_casters])
	var keys := by_parent.keys()
	keys.sort_custom(func(a, b): return by_parent[a] > by_parent[b])
	for k in keys.slice(0, 25):
		say("PERF  %4d  %s" % [by_parent[k], k])
	var lights := 0
	var shadow_lights := 0
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		if (l as Light3D).is_visible_in_tree():
			lights += 1
			if (l as Light3D).shadow_enabled:
				shadow_lights += 1
	say("PERF lights=%d shadow_lights=%d" % [lights, shadow_lights])
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		if (l as Light3D).shadow_enabled:
			say("PERF shadow light %s %s vis=%s energy=%.2f" % [l.get_class(), str(l.get_path()).right(70), (l as Light3D).is_visible_in_tree(), (l as Light3D).light_energy])
	var unb := {}
	var hm := get_tree().root.find_child("HouseModel", true, false)
	for n in hm.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.layers == 0 or not mi.is_visible_in_tree() or String(mi.get_parent().name) == "StaticBatches":
			continue
		var why := "name"
		var a := mi.get_parent()
		while a != null and a != hm:
			if a is CollisionObject3D:
				why = "body"
			elif a.get_script() != null:
				why = "script"
			a = a.get_parent()
		for sidx in mi.mesh.get_surface_count():
			var m := mi.get_active_material(sidx)
			if m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				why = "transp%d" % int((m as BaseMaterial3D).transparency)
			elif m is BaseMaterial3D and (m as BaseMaterial3D).emission_enabled:
				why = "emissive"
		var base_name := String(mi.name).rstrip("0123456789_.")
		var k := why + ":" + base_name.left(22)
		unb[why] = int(unb.get(why, 0)) + 1
		unb[k] = int(unb.get(k, 0)) + 1
	var mclass := {}
	var texpaths := {}
	var mat_ids := {}
	var shader_params := {}
	for n in hm.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for sidx in mi.mesh.get_surface_count():
			var m := mi.get_active_material(sidx)
			if m == null:
				continue
			mat_ids[m.get_instance_id()] = true
			mclass[m.get_class()] = int(mclass.get(m.get_class(), 0)) + 1
			if m is ShaderMaterial:
				var t: Variant = (m as ShaderMaterial).get_shader_parameter("albedo_tex")
				if t == null:
					t = (m as ShaderMaterial).get_shader_parameter("texture_albedo")
				texpaths[str(t.resource_path if t is Texture2D else "none")] = true
				shader_params[str((m as ShaderMaterial).shader.resource_path)] = true
			elif m is BaseMaterial3D:
				var t2 := (m as BaseMaterial3D).albedo_texture
				texpaths[t2.resource_path if t2 != null else "none"] = true
	say("PERF materials unique=%d classes=%s textures=%d shaders=%s" % [mat_ids.size(), str(mclass), texpaths.size(), str(shader_params.keys())])
	say("PERF tex sample " + str(texpaths.keys().slice(0, 6)))
	var uk := unb.keys()
	uk.sort_custom(func(x, y): return unb[x] > unb[y])
	for k in uk.slice(0, 30):
		say("PERF unbatched %4d %s" % [unb[k], k])
	for a in [LOOK_ANGLES[2], LOOK_ANGLES[3], LOOK_ANGLES[1]]:
		await _place_and_shot(a[1], a[2], "perf_" + a[0], 10)
		await get_tree().create_timer(0.5).timeout
		say("PERF view %s draw=%d objects=%d prims=%d fps=%.0f" % [a[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), Engine.get_frames_per_second()])
	# Experiment: same views with every shadow off, then with every omni/spot light off -> what each costs.
	for phase in ["nosun", "noflash", "noshadow"]:
		for l in get_tree().root.find_children("*", "Light3D", true, false):
			if phase == "nosun":
				if l is DirectionalLight3D:
					(l as Light3D).shadow_enabled = false
			elif phase == "noflash":
				if String(l.name) == "FlashlightSpot":
					(l as Light3D).shadow_enabled = false
			elif phase == "noshadow":
				(l as Light3D).shadow_enabled = false
			elif not (l is DirectionalLight3D):
				(l as Light3D).visible = false
		for a in [LOOK_ANGLES[2], LOOK_ANGLES[3], LOOK_ANGLES[1]]:
			await _place_and_shot(a[1], a[2], "perf_" + phase + "_" + a[0], 10)
			await get_tree().create_timer(0.5).timeout
			say("PERF %s view %s draw=%d objects=%d" % [phase, a[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
	get_tree().quit()


## Screenshots only: Uncle close-ups (hands), standing idle front/side, seated at the table, mid-gesture.
func run_uncleshots() -> void:
	_shot_prefix = "uncle_"
	player.set_physics_process(false)
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	var u: Node3D = sqd.uncle_actor
	var spot := Vector3(6.2, 0.65, -3.4)
	sqd.call("_reset_uncle_skeletal_pose", not ("nofade" in OS.get_cmdline_user_args()))
	sqd.set("_uncle_pose_hold", false)
	sqd.set("_uncle_is_seated", false)
	sqd.call("_play_uncle_anim", "guest_idle", 0.0)
	u.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), spot)   # facing -Z (north)
	u.visible = true
	await get_tree().create_timer(1.0).timeout
	await _place_and_shot(spot + Vector3(0.0, 0.0, -1.6), spot + Vector3(0, 1.0, 0), "idle_front", 6)
	await _place_and_shot(spot + Vector3(1.5, 0.0, 0.0), spot + Vector3(0, 1.0, 0), "idle_side", 6)
	await _place_and_shot(spot + Vector3(0.45, 0.2, -0.9), spot + Vector3(0, 0.95, 0), "idle_hands", 6)
	if sqd.has_method("_sit_uncle_at_table"):
		sqd.call("_sit_uncle_at_table")
		await get_tree().create_timer(1.5).timeout
		var us := u.global_position
		await _place_and_shot(us + Vector3(1.4, 0.0, 0.6), us + Vector3(0, 0.9, 0), "seated", 6)
	get_tree().quit()


## Lighting census (positions, energy, range, colour) + environment.
func run_lightcensus() -> void:
	await get_tree().create_timer(5.0).timeout
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		var L := l as Light3D
		if not L.is_visible_in_tree(): continue
		var extra := ""
		if L is OmniLight3D: extra = " range=%.1f" % (L as OmniLight3D).omni_range
		elif L is SpotLight3D: extra = " range=%.1f" % (L as SpotLight3D).spot_range
		say("LIGHT %-26s %s e=%.2f%s col=%s pos=%s sh=%s" % [str(L.name).left(26), L.get_class().left(5), L.light_energy, extra, L.light_color.to_html(false), str(L.global_position.snapped(Vector3(0.1,0.1,0.1))), str(L.shadow_enabled)])
	for we in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		var e: Environment = (we as WorldEnvironment).environment
		say("ENV %s ambient_src=%d ambient=%s e=%.2f fog=%s fog_density=%.3f tonemap=%d exposure=%.2f glow=%s" % [we.get_path(), e.ambient_light_source, e.ambient_light_color.to_html(false), e.ambient_light_energy, str(e.fog_enabled), e.fog_density, e.tonemap_mode, e.tonemap_exposure, str(e.glow_enabled)])
	get_tree().quit()

## Kitchen layout probe: free distance around the microwave / fridge, plus looks back toward the doorways.
func run_kitchenprobe() -> void:
	_shot_prefix = "kprobe_"
	player.set_physics_process(false)
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.uncle_actor.visible = false
	var space := player.get_world_3d().direct_space_state
	for p0 in [Vector3(8.2, 1.5, -10.6), Vector3(7.2, 1.5, -9.0), Vector3(6.4, 1.5, -11.0)]:
		for i in 16:
			var a := TAU * float(i) / 16.0
			var d := Vector3(cos(a), 0, sin(a))
			var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(p0, p0 + d * 12.0, 1))
			say("ray %s dir(%.2f,%.2f) -> %s" % [str(p0), d.x, d.z, ("%.2f" % p0.distance_to(r.position)) if not r.is_empty() else "free"])
	for zi in 13:
		var line := ""
		for xi in 11:
			var q := Vector3(3.0 + xi * 0.5, 3.2, -3.5 - zi * 0.5)
			var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(q, q + Vector3(0, -4.0, 0), 1))
			line += ("%5.2f " % r.position.y) if not r.is_empty() else "  -   "
		say("stairs z=%.1f x3..8: %s" % [-3.5 - zi * 0.5, line])
	get_tree().quit()

func run_stairsw() -> void:
	_shot_prefix = "stairsw_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.uncle_actor.visible = false
	sqd.current_stage = sqd.StoryStage.DOOR_LOCKED
	sqd.set("_stairs_w_lock_t", 0.01)
	await _place_and_shot(Vector3(8.2, 0.65, -10.6), Vector3(9.5, 1.6, -10.6), "0_back_turned", 6)
	say("state=%d vis=%s pos=%s" % [int(sqd.get("_stairs_w")), str(sqd.uncle_actor.visible), str(sqd.uncle_actor.global_position)])
	await _place_and_shot(Vector3(8.2, 0.65, -10.6), Vector3(3.8, 2.0, -6.75), "1_turned", 4)
	await get_tree().create_timer(0.62).timeout
	await shot("2_dark")
	await get_tree().create_timer(0.9).timeout
	await shot("3_after")
	say("after state=%d pos=%s" % [int(sqd.get("_stairs_w")), str(sqd.uncle_actor.global_position)])
	get_tree().quit()

## Captive house survey: mesh names (furniture / doors / vehicles), floors, cells, closets; a few screenshots.
func run_captivetour() -> void:
	_shot_prefix = "ctour_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(1.0).timeout
	var house: Node3D = cap.get("house")
	say("house_aabb=%s patio=%s lamps=%d" % [str(house.get("house_aabb")), str(house.get("patio_aabb")), (house.get("lamps") as Array).size()])
	var cells: Array = house.get("reachable")
	var ys := {}
	for c in cells:
		var k := snappedf((c as Vector3).y, 0.5)
		ys[k] = int(ys.get(k, 0)) + 1
	say("cells=%d floors=%s spawn=%s gate=%s" % [cells.size(), str(ys), str(cap.get("spawn_pos")), str(cap.get("gate_pos"))])
	var names := {}
	for n in house.find_children("*", "MeshInstance3D", true, false):
		var nm := String(n.name).to_lower()
		var base := nm.rstrip("0123456789_.")
		names[base] = int(names.get(base, 0)) + 1
	var keys := names.keys()
	keys.sort()
	var line := ""
	for k in keys:
		line += "%s:%d " % [k, names[k]]
	say("meshes: " + line)
	for n in house.find_children("*", "MeshInstance3D", true, false):
		var nm := String(n.name).to_lower()
		for k in ["rueda", "bolante", "guantera", "pedal", "generador", "mesa_trabajo", "caja_fusiles", "fusil", "cofre", "closet", "palanca", "tuberia", "refrigerador", "lavadora", "estanteria", "librero", "cama", "puerta", "garaje", "cochera", "carro", "auto", "porton", "reja", "escalera", "piso_sotano", "radio", "barril"]:
			if nm.begins_with(k):
				var bb: AABB = (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()
				say("OBJ %s pos=%s size=%s" % [n.name, str(bb.get_center().snapped(Vector3(0.1, 0.1, 0.1))), str(bb.size.snapped(Vector3(0.1, 0.1, 0.1)))])
				break
	for id in (cap.get("items") as Dictionary):
		say("item %s at %s" % [id, str(((cap.get("items") as Dictionary)[id]["mesh"] as Node3D).global_position)])
	sqd.guest_stalker.set_physics_process(false)
	sqd.guest_stalker.visible = false
	var sp: Vector3 = cap.get("spawn_pos")
	player.set_physics_process(false)
	await _place_and_shot(sp + Vector3(0, 0.6, 0), sp + Vector3(3, 1.4, 0), "spawn_e")
	await _place_and_shot(sp + Vector3(0, 0.6, 0), sp + Vector3(-3, 1.4, 0), "spawn_w")
	await _place_and_shot(sp + Vector3(0, 0.6, 0), sp + Vector3(0, 1.4, 3), "spawn_s")
	await _place_and_shot(sp + Vector3(0, 0.6, 0), sp + Vector3(0, 1.4, -3), "spawn_n")
	for v in [[Vector3(352, 0.2, -110), Vector3(350, 0.0, -100), "north_car"], [Vector3(341, 0.2, -127), Vector3(330, 0.8, -127), "west"], [Vector3(360, 0.2, -146), Vector3(360, 0.8, -160), "south"], [Vector3(376, 0.2, -112), Vector3(390, 0.8, -112), "east"]]:
		var cell: Vector3 = v[0]
		var best_d := 1e9
		for c in cells:
			var d := Vector2((c as Vector3).x - v[0].x, (c as Vector3).z - v[0].z).length()
			if d < best_d:
				best_d = d
				cell = c
		say("view %s cell=%s d=%.1f" % [v[2], str(cell), best_d])
		await _place_and_shot(cell + Vector3(0, 0.6, 0), v[1] + Vector3(0, cell.y + 1.0, 0), v[2])
	get_tree().quit()


## The intro drive as the player sees it: a frame every 1.5 s from the moment it starts (pop-in, road join, colony entry).
func run_introshots() -> void:
	_shot_prefix = "intro_"
	for i in 40:
		await get_tree().create_timer(1.5).timeout
		var cam := get_viewport().get_camera_3d()
		say("t=%.1f cam=%s" % [i * 1.5, str(cam.global_position) if cam != null else "-"])
		await shot("t%02d" % i)
	get_tree().quit()

## Big meshes in the colony: name, world AABB, material (texture or flat colour), visibility range.
func run_bigmeshes() -> void:
	await get_tree().create_timer(3.0).timeout
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var bb: AABB = gi.global_transform * gi.get_aabb()
		if maxf(bb.size.x, bb.size.z) < 25.0 and bb.size.y < 12.0:
			continue
		var mat := "-"
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			var m := (gi as MeshInstance3D).get_active_material(0)
			if m is StandardMaterial3D:
				mat = "tex" if (m as StandardMaterial3D).albedo_texture != null else "flat " + str((m as StandardMaterial3D).albedo_color)
			elif m != null:
				mat = m.get_class()
		say("BIG %s [%s] pos=%s size=%s mat=%s vis_end=%.0f" % [gi.name, gi.get_parent().name, str(bb.position.snapped(Vector3.ONE)), str(bb.size.snapped(Vector3.ONE)), mat, gi.visibility_range_end])
	get_tree().quit()


## Where the forest road meets the colony: top-down shots and what geometry is there.
func run_junction() -> void:
	_shot_prefix = "junc_"
	await get_tree().create_timer(2.0).timeout
	var path := get_tree().root.find_child("RoadPath", true, false) as Node3D
	say("roadpath xf=%s" % (str(path.global_transform) if path != null else "-"))
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.far = 900.0
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var bb: AABB = gi.global_transform * gi.get_aabb()
		var c := bb.get_center()
		if c.x > -260 and c.x < -110 and c.z > 30 and c.z < 320 and maxf(bb.size.x, bb.size.z) > 3.0:
			say("GEO %s [%s] pos=%s size=%s" % [gi.name, gi.get_parent().name, str(bb.position.snapped(Vector3.ONE)), str(bb.size.snapped(Vector3.ONE))])
	for spot in [Vector3(-180, 140, 230), Vector3(-180, 140, 100), Vector3(-180, 60, 250)]:
		cam.global_position = spot
		cam.look_at(spot + Vector3(0, -1, -0.001), Vector3(0, 0, -1))
		for i in 4:
			await get_tree().process_frame
		await shot("top_%d_%d" % [int(spot.z), int(spot.y)])
	get_tree().quit()

## Escape loop: layout, item spots, wall + side door, chest, inventory screen, combine, gate and door logic.
# ---- precomputed light bake (see scripts/systems/baked_light.gd); writes res://assets/baked/*_light.res -------------
func _bake_occluder_ok(mi: MeshInstance3D, region: AABB) -> bool:
	if mi.mesh == null or mi.skin != null or mi.layers == 0 or not mi.is_visible_in_tree():
		return false
	var a: Node = mi
	while a != null:
		if a is CharacterBody3D or a == player:
			return false
		a = a.get_parent()
	var m := mi.get_active_material(0) as BaseMaterial3D
	if m != null and m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and m.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		return false
	return region.intersects(mi.global_transform * mi.mesh.get_aabb())


func run_bakelight() -> void:
	var BL := load("res://scripts/systems/baked_light.gd") as GDScript
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	# 1) Nadeem's house: the merged static batches around the house
	var region := AABB(Vector3(-8, -2, -19), Vector3(23, 17, 25))
	var meshes := {}
	var batches := get_tree().root.find_child("StaticBatches", true, false)
	if batches != null:
		for b in batches.get_children():
			var mi := b as MeshInstance3D
			if mi != null and mi.mesh != null and region.intersects(mi.global_transform * mi.mesh.get_aabb()):
				meshes[BL.call("mesh_key", mi, "house")] = mi
	var occ: Array = []
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		if _bake_occluder_ok(n as MeshInstance3D, region.grow(1.5)):
			occ.append(n)
	var bodies: Array = BL.call("make_occluders", occ)
	for i in 3:
		await get_tree().physics_frame
	say("BAKE house meshes=%d occluders=%d" % [meshes.size(), bodies.size()])
	BL.call("bake", "house", meshes, player.get_world_3d().direct_space_state)
	for b in bodies:
		(b as Node).free()
	# 2) the captive house: its own meshes only (the escape props are random every game)
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.call("_build_house")
	await get_tree().physics_frame
	var house: Node = cap.get("house")
	var cm := {}
	var cocc: Array = []
	for mi in (house.get("baked_meshes") as Array):
		var m := mi as MeshInstance3D
		if m == null or not is_instance_valid(m) or m.mesh == null:
			continue
		cm[BL.call("mesh_key", m, "cap/" + String(m.name))] = m
		if m.is_visible_in_tree():
			cocc.append(m)
	var cbodies: Array = BL.call("make_occluders", cocc)
	for i in 3:
		await get_tree().physics_frame
	say("BAKE captive meshes=%d occluders=%d" % [cm.size(), cbodies.size()])
	BL.call("bake", "captive", cm, player.get_world_3d().direct_space_state)
	for b in cbodies:
		(b as Node).free()
	say("[C1-RESULT] failures=0 bake=done")
	get_tree().quit(0)


## Top-down wall map of the captive house, one per storey (# = solid at 1.0 m, . = reachable cell, space = air).
func run_housemap() -> void:
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(1.5).timeout
	var house: Node3D = cap.get("house")
	var hb: AABB = house.get("house_aabb")
	var lo: Vector3 = house.call("to_world", hb.position)
	var space := house.get_world_3d().direct_space_state
	var cells: Array = house.get("reachable")
	var occ := {}
	for c in cells:
		occ[Vector3i(roundi(c.x / 0.3), roundi(c.z / 0.3), roundi(c.y / 2.0))] = true
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.08
	q.shape = sph
	q.collision_mask = 1
	for fy in [-3.8, -0.19, 3.83]:
		say("MAP floor y=%.2f  x %.1f..%.1f  z %.1f..%.1f (rows = z, step 0.3)" % [fy, lo.x, lo.x + hb.size.x, lo.z, lo.z + hb.size.z])
		var z := lo.z
		while z <= lo.z + hb.size.z:
			var line := ""
			var x := lo.x
			while x <= lo.x + hb.size.x:
				q.transform = Transform3D(Basis.IDENTITY, Vector3(x, fy + 1.0, z))
				if not space.intersect_shape(q, 1).is_empty():
					line += "#"
				elif occ.has(Vector3i(roundi(x / 0.3), roundi(z / 0.3), roundi(fy / 2.0))):
					line += "."
				else:
					line += " "
				x += 0.3
			say("M " + line)
			z += 0.3
	say("[C1-RESULT] failures=0 housemap")
	get_tree().quit(0)


## The same eight views on any quality tier (args: looks low|medium|high|ultra): sky, fog, post, interiors.
var _bilal_shot_at := Vector3.ZERO

func run_looks2() -> void:
	var tag := "x"
	for t in ["low", "medium", "high", "ultra"]:
		if t in OS.get_cmdline_user_args():
			tag = t
	_shot_prefix = "look_%s_" % tag
	say("LOOKS renderer=%s tier=%s" % [RenderingServer.get_current_rendering_method(), tag])
	var st: Node = null
	for i in 400:
		await get_tree().process_frame
		st = get_tree().root.find_child("StationOpening", true, false)
		if st != null and i > 60:
			break
	await get_tree().create_timer(5.0).timeout
	await shot("drive_a")
	# inside the cabin (no rain may fall in here; wipers and water on the windscreen) and the car from the front
	var eye: Node3D = null
	for e in get_tree().root.find_children("DriverEye", "Node3D", true, false):
		if (e as Node3D).is_visible_in_tree():
			eye = e
	say("cabin eye=%s" % (str(eye.get_path()) if eye != null else "none"))
	if eye != null:
		var prev := get_viewport().get_camera_3d()
		var cc := Camera3D.new()
		cc.fov = 70.0
		eye.add_child(cc)
		cc.current = true
		await get_tree().create_timer(1.5).timeout
		await shot("drive_cabin")
		var car := eye.get_parent() as Node3D
		while car != null and not car.has_method("set_speed_kmh"):
			car = car.get_parent() as Node3D
		if car != null:
			cc.top_level = true
			var fwd := car.global_transform.basis.z.normalized()
			cc.global_position = car.global_position + fwd * 4.2 + Vector3(0, 1.7, 0)
			cc.look_at(car.global_position + Vector3(0, 1.0, 0), Vector3.UP)
			await get_tree().create_timer(0.6).timeout
			await shot("drive_car_front")
		cc.queue_free()
		if prev != null:
			prev.current = true
	await get_tree().create_timer(4.0).timeout
	await shot("drive_b")
	var idir: Node = null
	for nd in get_tree().root.find_children("*", "Node3D", true, false):
		if nd.get("_bilal_s") != null:
			idir = nd
			break
	if idir != null:
		idir.set("station_mode", true)
		idir.call("_build_bilal_beat")
		var bb := get_tree().root.find_child("BilalBeat", true, false) as Node3D
		say("BILAL built=%s at %s" % [str(bb != null), str(bb.global_position) if bb != null else "-"])
		if bb != null:
			_bilal_shot_at = bb.global_position
	for k in 12:
		await get_tree().create_timer(3.0).timeout
		if player.is_physics_processing():
			break
	await get_tree().create_timer(2.0).timeout
	if st != null:
		var fr: Transform3D = st.get("frame")
		await _place_and_shot(fr * Vector3(-6.0, 1.4, 9.0), fr * Vector3(4.0, 2.5, -8.0), "station", 10)
	for t in get_tree().get_processed_tweens():
		t.kill()
	if _bilal_shot_at != Vector3.ZERO:
		var bp := _bilal_shot_at
		await _place_and_shot(bp + Vector3(0, 1.4, 0) + (Vector3(6.0, 0, 3.0)), bp + Vector3(0, 0.2, 0), "bilal", 14)
	await _place_and_shot(Vector3(5.0, 1.6, 22.0), Vector3(5.0, 3.0, 0.0), "street", 12)
	await _place_and_shot(Vector3(5.0, 1.6, 26.0), Vector3(5.0, 1.6, 26.0) + Vector3(0.369, 0.45, 0.69) * 50.0, "sky", 12)
	# a forced close strike: the visible bolt
	for st2 in get_tree().root.find_children("Storm", "Node3D", true, false):
		st2.call("_strike", true)
		break
	await get_tree().create_timer(0.07).timeout
	await shot("bolt")
	# the colony's edges: looking out along the street both ways and over the back gardens
	# rig check: Chachu and the attendant, front and side (shoulders, hands)
	for actor_name in ["uncle", "StationAttendant"]:
		var a: Node3D = (sqd.get("uncle_actor") as Node3D) if actor_name == "uncle" else (get_tree().root.find_child(actor_name, true, false) as Node3D)
		if a == null or not is_instance_valid(a):
			continue
		var was_vis := a.visible
		a.visible = true
		var fwd := a.global_transform.basis.x.normalized()   # the rigs face +X
		var chest := a.global_position + Vector3(0, 1.35, 0)
		await _place_and_shot(chest + fwd * 2.0, chest, "rig_%s_front" % actor_name, 8)
		var side := fwd.cross(Vector3.UP).normalized()
		await _place_and_shot(chest + side * 2.0, chest, "rig_%s_side" % actor_name, 8)
		a.visible = was_vis
	await _place_and_shot(Vector3(5.0, 1.6, 22.0), Vector3(60.0, 1.8, 22.0), "edge_east", 10)
	await _place_and_shot(Vector3(5.0, 1.6, 22.0), Vector3(-50.0, 1.8, 22.0), "edge_west", 10)
	await _place_and_shot(Vector3(5.0, 1.6, 22.0), Vector3(5.0, 1.8, 80.0), "edge_south", 10)
	await _place_and_shot(Vector3(5.6, 0.65, -4.0), Vector3(8.0, 1.2, -7.0), "living", 10)
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(2.5).timeout
	var gp: Vector3 = cap.get("gate_pos")
	var sp: Vector3 = cap.get("spawn_pos")
	await _place_and_shot(gp + Vector3(0, 1.6, 0) - (cap.get("gate_outward") as Vector3) * 2.0, sp + Vector3(0, 3.0, 0), "captive_yard", 12)
	await _place_and_shot(sp + Vector3(0, 0.1, 0), sp + Vector3(3.0, 0.9, 2.0), "captive_room", 12)
	var p := get_tree().root.find_child("PerfTuner", true, false)
	say("[C1-RESULT] failures=0 looks")
	get_tree().quit(0)


## Every escape item: a lit line-up screenshot (model quality) + a reachability check of every hidden spot.
func run_itemaudit() -> void:
	_shot_prefix = "items_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(2.5).timeout
	var esc: Node = cap.get("escape")
	var items := load("res://scripts/systems/escape_items.gd") as GDScript
	# line-up in the lit yard: a lamp above, the camera looking down at a row
	var sp: Vector3 = cap.get("spawn_pos")
	var base := sp + Vector3(0, 40.0, 0)   # high above the house: nothing behind the row but the night sky
	var ids: Array = (items.get_script_constant_map()["ITEMS"] as Dictionary).keys()
	var lamp := OmniLight3D.new()
	lamp.light_energy = 2.5
	lamp.omni_range = 4.0
	add_child(lamp)
	lamp.global_position = base + Vector3(0, 1.2, 0.3)
	var row := Node3D.new()
	add_child(row)
	for i in ids.size():
		var m: Node3D = items.call("make_model", String(ids[i]), sqd)
		row.add_child(m)
		m.global_position = base + Vector3((float(i % 6) - 2.5) * 0.17, 0.0, float(i / 6) * 0.2 - 0.2)
		m.rotation.y = 0.4
		var lbl := Label3D.new()
		lbl.text = String(ids[i])
		lbl.pixel_size = 0.0006
		lbl.font_size = 40
		lbl.no_depth_test = true
		lbl.modulate = Color(1, 1, 0.4)
		row.add_child(lbl)
		lbl.global_position = m.global_position + Vector3(0, 0.0, 0.075)
	var floor_card := MeshInstance3D.new()   # a neutral grey board under them
	var fb := BoxMesh.new()
	fb.size = Vector3(1.2, 0.01, 0.75)
	floor_card.mesh = fb
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.32, 0.32, 0.32)
	floor_card.material_override = fm
	row.add_child(floor_card)
	floor_card.global_position = base + Vector3(0, -0.03, 0.0)
	lamp.global_position = base + Vector3(0, 0.6, 0.2)
	await _place_and_shot(base + Vector3(0, 0.62, 0.38), base + Vector3(0, -0.02, 0.02), "lineup", 14)
	row.queue_free()
	lamp.queue_free()
	# reachability: every placed item / container
	var placed: Dictionary = esc.get("placed")
	var spots: Array = esc.get("spots")
	var bad := 0
	for id in placed:
		var p: Dictionary = placed[id]
		var target: Node = p.ia
		if (spots[int(p.spot)] as Dictionary).type == "search":
			target = ((esc.get("containers") as Dictionary)[int(p.spot)] as Dictionary).ia
		if target == null or not is_instance_valid(target):
			say("ITEM %s: no interactable" % id)
			bad += 1
			continue
		var was: bool = target.get_meta("enabled", false)
		target.call("set_enabled", true)
		var cell := find_reach_cell(target, 2.4)
		target.call("set_enabled", was)
		var ok := not cell.is_empty()
		if not ok:
			bad += 1
		say("ITEM %s at %s %s" % [id, str((target as Node3D).global_position.snapped(Vector3.ONE * 0.1)), "ok" if ok else "UNREACHABLE"])
	say("[C1-RESULT] failures=%d itemaudit" % bad)
	get_tree().quit(0)


## Dadi's room + the doors: report, shots of the bookcase (closed / open), a door, the cabinet code.
## [100x plan, item 4] the real Chachu's room: found, locked, key dormant -> first catch -> key in the house -> use it
## at the door -> safe room. Plus the second-night hiding rule (HunterMemory). Two shots: the locked door, inside.
func run_nadeem() -> void:
	_shot_prefix = "nad_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(2.0).timeout
	var bad := 0
	var esc: Node = cap.get("escape")
	var nr: Node = esc.get("nadeem")
	if nr == null:
		say("NADEEM none this layout")
		say("[C1-RESULT] failures=1 nadeem")
		get_tree().quit(0)
		return
	var dc: Vector3 = nr.get("door_center")
	var cells: Array = nr.get("region_cells")
	var cen := Vector3.ZERO
	for c in cells:
		cen += c
	cen /= float(cells.size())
	var into := Vector3(cen.x - dc.x, 0, cen.z - dc.z).normalized()
	var door: Node = nr.get("door")
	var placed: Dictionary = esc.get("placed")
	var kp: Dictionary = placed.get("key_nadeem", {})
	say("NADEEM door=%s into=%s cells=%d locked=%s never=%s key_spot=%s dormant=%s node=%s" % [str(dc.snapped(Vector3.ONE * 0.1)), str(into.snapped(Vector3.ONE * 0.01)), cells.size(), str(door.get("locked")), str(door.has_meta("hunter_never")), str(kp.get("spot", -1)), str(kp.get("dormant", "-")), str(kp.get("node") != null)])
	if kp.is_empty() or not bool(door.get("locked")):
		bad += 1
	var spots: Array = esc.get("spots")
	var inside_items := 0
	for id in placed:
		if bool(nr.call("contains", spots[int(placed[id].spot)].stand)):
			inside_items += 1
	say("NADEEM items inside the room=%d (must be 0)" % inside_items)
	bad += inside_items
	if not bool(player.get("flashlight_on")):
		player.call("_toggle_flashlight")
	await _place_and_shot(dc - into * 1.8 + Vector3(0, 0.3, 0), dc + Vector3(0, 1.45, 0), "locked_door", 10)
	door.call("interact")
	await get_tree().create_timer(0.3).timeout
	say("NADEEM after a try: locked=%s open=%s" % [str(door.get("locked")), str(door.get("is_open"))])
	# the first catch: the key wakes
	sqd.set("_captive_catches", int(sqd.get("_captive_catches")) + 1)
	esc.call("on_caught")
	await get_tree().create_timer(0.5).timeout
	var ksp := int(kp.spot)
	var cont: Dictionary = (esc.get("containers") as Dictionary).get(ksp, {})
	say("NADEEM after catch: dormant=%s node=%s container_item=%s type=%s" % [str(kp.get("dormant")), str(kp.get("node") != null), str(cont.get("item", "-")), String(spots[ksp].type)])
	if bool(kp.get("dormant")) or (kp.get("node") == null and String(cont.get("item", "")) != "key_nadeem"):
		bad += 1
	# the key in hand, at the door
	var inv: Node = sqd.get("inventory")
	inv.call("add", "key_nadeem", 1)
	kp.taken = true
	player.global_position = dc - into * 1.0 + Vector3(0, 0.3, 0)
	look_at_point(dc + Vector3(0, 1.2, 0))
	await get_tree().create_timer(1.0).timeout
	say("NADEEM at the door with the key: opened=%s locked=%s key_left=%s" % [str(nr.get("opened")), str(door.get("locked")), str(inv.call("has", "key_nadeem"))])
	if not bool(nr.get("opened")):
		bad += 1
	await get_tree().create_timer(1.5).timeout
	var note: Node3D = null
	for c in nr.get_children():
		if c.has_method("set_available"):
			note = c
	var look_at := note.global_position if note != null else cen + Vector3(0, 0.8, 0)
	# from the room's middle, a step back from the notebook's table
	var stand: Vector3 = cells[0]
	var best_d := INF
	for c in cells:
		var d := absf((c as Vector3).distance_to(look_at) - 2.2)
		if d < best_d:
			best_d = d
			stand = c
	await _place_and_shot(stand + Vector3(0, 0.3, 0), look_at, "inside", 12)
	var g = sqd.guest_stalker
	var sc: Dictionary = g.get("safe_cells") if g != null else {}
	var rk: Array = (nr.get("region") as Dictionary).keys()
	say("NADEEM safe_cells=%d has_room=%s note=%s" % [sc.size(), str(sc.has(rk[0])), str(note != null)])
	if not sc.has(rk[0]):
		bad += 1
	# the second-night hiding rule: three places used, one a favourite
	var mem: Node = cap.get("memory")
	var hs := get_tree().get_nodes_in_group("hiding_spot")
	if mem != null and hs.size() >= 3:
		var ht: Dictionary = mem.get("hide_time")
		ht[String(hs[0].name)] = 9.0
		ht[String(hs[1].name)] = 3.0
		ht[String(hs[2].name)] = 2.5
		mem.call("on_night", 1)
		var sus := 0
		var rem := 0
		for n in hs:
			sus += 1 if n.has_meta("hunter_suspects") else 0
			rem += 1 if n.has_meta("hunter_remembers") else 0
		say("MEMORY suspected=%d remembered=%d hint=%s" % [sus, rem, String(mem.get("last_hint"))])
		if sus != 2 or rem != 1:
			bad += 1
	say("[C1-RESULT] failures=%d nadeem" % bad)
	get_tree().quit(0)

## [100x plan, item 4] the morning after (dawn_epilogue.gd): the gate ending with a one-line text, then the beats driven
## by teleports + the beat calls. Logs every subtitle / objective; shots: the street, the table, the man in the lane.
func run_dawn() -> void:
	_shot_prefix = "dawn_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(2.0).timeout
	sqd.call("select_escape_ending", "gate")
	sqd.set("_ending_lines", ["You reached the road."])
	sqd.call("_trigger_game_completion_ending")
	var dawn: Node = null
	var last_sub := ""
	var last_obj := ""
	var t := 0.0
	var shots := {}
	var steps := {}
	while t < 150.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
		if dawn == null:
			dawn = sqd.get_node_or_null("DawnEpilogue")
			if dawn == null:
				continue
		if not is_instance_valid(dawn):
			break
		var st: Label = sqd.get("_subtitle_text") as Label
		if st != null and st.text != last_sub:
			last_sub = st.text
			say("[DAWN] t=%.1f beat=%d %s: %s" % [t, int(dawn.get("beat")), (sqd.get("_subtitle_speaker") as Label).text, last_sub])
		var ob := String(sqd.get("_objective_source"))
		if ob != last_obj:
			last_obj = ob
			say("[DAWN] t=%.1f objective: %s" % [t, ob])
		var beat := int(dawn.get("beat"))
		if beat == 0 and ob == "Go inside with Farhan." and not shots.has("street"):
			shots["street"] = true
			await get_tree().create_timer(2.5).timeout
			var f: Node3D = dawn.get("farhan")
			say("[DAWN] street: player=%s farhan=%s dawn_meta=%.1f exposure=%.2f" % [str(player.global_position.snapped(Vector3.ONE * 0.1)), str(f.global_position.snapped(Vector3.ONE * 0.1)), float(Engine.get_meta("dawn", 0.0)), get_viewport().world_3d.environment.tonemap_exposure if get_viewport().world_3d.environment != null else -1.0])
			await shot("street")
			await get_tree().create_timer(5.0).timeout
			player.global_position = Vector3(2.04, 0.62, -3.2)
		elif beat == 1 and ob == "Look around." and not steps.has("table"):
			steps["table"] = true
			player.global_position = Vector3(7.5, 0.62, -5.2)
			look_at_point(Vector3(7.5, 1.0, -6.85))
			await get_tree().create_timer(0.6).timeout
			say("[DAWN] table target=%s" % str(player.call("_interact_target")))
			await shot("table")
			dawn.call("_look_table")
		elif beat == 2 and not steps.has("window") and ob.begins_with("Go upstairs"):
			steps["window"] = true
			await get_tree().create_timer(1.0).timeout
			var w: Node = sqd.get_node_or_null("DawnWindow")
			say("[DAWN] window ia=%s" % str(w != null))
			dawn.call("_look_window")
			await get_tree().create_timer(5.4).timeout
			var u: Node3D = sqd.get("uncle_actor")
			var cam := get_viewport().get_camera_3d()
			var hd := u.global_position + Vector3(0, 1.6, 0)
			var sp := cam.unproject_position(hd) / get_viewport().get_visible_rect().size
			var occ := cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, hd))
			say("[DAWN] figure vis=%s at=%s screen=(%.2f, %.2f) behind=%s occluded_by=%s" % [str(u.visible), str(u.global_position.snapped(Vector3.ONE * 0.1)), sp.x, sp.y, str(cam.is_position_behind(hd)), str(occ.collider.name) if not occ.is_empty() else "-"])
			var mv := 0
			var mt := 0
			for m in u.find_children("*", "MeshInstance3D", true, false):
				mt += 1
				mv += 1 if (m as MeshInstance3D).is_visible_in_tree() else 0
			say("[DAWN] figure in_tree=%s meshes %d/%d parent=%s scale=%s" % [str(u.is_visible_in_tree()), mv, mt, str(u.get_parent().name), str(u.scale)])
			await shot("window_figure")
		elif beat == 3 and not steps.has("down"):
			steps["down"] = true
			var f2: Node3D = dawn.get("farhan")
			player.global_position = f2.global_position + Vector3(-2.0, 0.05, 0)
		elif beat == 4 and not steps.has("end"):
			steps["end"] = true
	say("[DAWN] done t=%.1f beat=%d" % [t, int(dawn.get("beat")) if is_instance_valid(dawn) else -1])
	say("[C1-RESULT] failures=%d dawn" % (0 if steps.has("end") else 1))
	get_tree().quit(0)

func run_secretcheck() -> void:
	_shot_prefix = "sec_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(2.0).timeout
	var bad := 0
	var esc: Node = cap.get("escape")
	var cd: Node = cap.get("doors")
	var nd: int = (cd.get("doors") as Array).size() if cd != null else -1
	say("DOORS %d" % nd)
	if cd != null and nd > 0:
		var b0 := (cd.get("doors") as Array)[0] as Node3D
		var piv := b0.get_parent() as Node3D
		await _place_and_shot(piv.global_position + piv.global_basis.z * 2.2 + Vector3(0, 1.0, 0) + piv.global_basis.x * 0.5, piv.global_position + Vector3(0, 1.0, 0), "door0", 8)
	var sr: Node = esc.get("secret")
	if sr == null:
		say("SECRET none (padlocked chest instead)")
	else:
		var dc: Vector3 = sr.get("door_center")
		var dd: Vector3 = sr.get("door_dir")
		say("SECRET door=%s dir=%s cells=%d gun=%s code=%s" % [str(dc), str(dd), (sr.get("region") as Dictionary).size(), str(esc.get("secret_gun")), String(sr.get("code"))])
		await _place_and_shot(dc - dd * 2.4 + Vector3(0, 0.6, 0), dc + Vector3(0, 1.2, 0), "bookcase_closed", 10)
		sr.call("_pull_book")
		await get_tree().create_timer(3.5).timeout
		await _place_and_shot(dc - dd * 2.4 + Vector3(0, 0.6, 0), dc + dd * 2.0 + Vector3(0, 1.0, 0), "bookcase_open", 10)
		if bool(esc.get("secret_gun")):
			var cp: Vector3 = sr.get("cabinet_pos")
			await _place_and_shot(dc + dd * 0.8 + Vector3(0, 0.6, 0), cp + Vector3(0, 0.6, 0), "cabinet", 10)
			sr.call("_open_lock_ui")
			await get_tree().create_timer(0.5).timeout
			await shot("lock_ui")
			var code: String = sr.get("code")
			var wl: Array = sr.get("_wheels")   # typed Array[int]: fill it in place
			for wi in 3:
				wl[wi] = int(code[wi])
			sr.call("_try_code")
			await get_tree().create_timer(0.5).timeout
			var inv: Node = sqd.get("inventory")
			say("CABINET open=%s shotgun=%s shells=%d" % [str((esc.get("chest_state") as Dictionary).open), str(inv.call("has", "shotgun")), int(inv.call("count", "shells"))])
			if not inv.call("has", "shotgun"):
				bad += 1
		var g = sqd.guest_stalker
		say("GUEST safe_cells=%d" % ((g.get("safe_cells") as Dictionary).size() if g != null else -1))
	say("[C1-RESULT] failures=%d secretcheck" % bad)
	get_tree().quit(0)


## Collision holes: stand the real player on walkable spots of both houses, let physics run, and report every spot where
## he falls through the floor, sinks, or is stuck inside something. Chachu's house is flood-filled from the front door
## (0.6 m cells), the captive house uses its own reachable cells. Prints [HOLE] lines and a [HOLES] summary.
func run_holes() -> void:
	await get_tree().create_timer(5.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	var space := player.get_world_3d().direct_space_state
	# Chachu's house: flood fill on standable cells (ground floor and upstairs, via the stairs ramps)
	var cells: Array = []
	var seen := {}
	var queue: Array = [Vector3(2.05, 0.65, -2.5), Vector3(5.0, 4.0, -8.0)]
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.6
	while not queue.is_empty() and cells.size() < 900:
		var p: Vector3 = queue.pop_front()
		var key := Vector3i(roundi(p.x / 0.6), roundi(p.z / 0.6), roundi(p.y / 1.5))
		if seen.has(key):
			continue
		seen[key] = true
		if p.x < -5.0 or p.x > 10.5 or p.z < -15.0 or p.z > 1.0:
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.8, 0), p - Vector3(0, 1.2, 0), 1))
		if hit.is_empty():
			continue
		var fy := (hit.position as Vector3).y
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.collision_mask = 1
		q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, fy + 0.85, p.z))
		if not space.intersect_shape(q, 1).is_empty():
			continue
		var c := Vector3(p.x, fy, p.z)
		cells.append(c)
		for d in [Vector3(0.6, 0, 0), Vector3(-0.6, 0, 0), Vector3(0, 0, 0.6), Vector3(0, 0, -0.6)]:
			queue.append(c + d + Vector3(0, 0.25, 0))
	say("HOLES house cells=%d" % cells.size())
	var bad := await _hole_test(cells, "house")
	# the captive house
	sqd.call("_ensure_captive")
	var capc: Node = sqd.get("captive")
	capc.set("active", true)
	capc.call("_start_captive")
	await get_tree().create_timer(3.0).timeout
	if sqd.guest_stalker != null:
		sqd.guest_stalker.set_physics_process(false)
		sqd.guest_stalker.visible = false
	var reach: Array = (capc.get("house") as Node).get("reachable")
	var sample: Array = []
	for i in range(0, reach.size(), maxi(1, reach.size() / 500)):
		sample.append(reach[i])
	say("HOLES captive cells=%d (of %d)" % [sample.size(), reach.size()])
	bad += await _hole_test(sample, "captive")
	say("HOLES total bad=%d" % bad)
	_finish()


func _hole_test(cells: Array, tag: String) -> int:
	var bad := 0
	player.set_physics_process(true)
	for c in cells:
		var start: Vector3 = (c as Vector3) + Vector3(0, 0.05, 0)
		player.global_position = start
		player.velocity = Vector3.ZERO
		for k in 12:
			await get_tree().physics_frame
		var p := player.global_position
		var drop := start.y - p.y
		var moved := Vector2(p.x - start.x, p.z - start.z).length()
		if drop > 0.6:
			bad += 1
			say("HOLE %s fell %.2f m at %s" % [tag, drop, str(start.snapped(Vector3.ONE * 0.01))])
		elif moved > 0.6:
			bad += 1
			say("HOLE %s pushed %.2f m (inside something) at %s" % [tag, moved, str(start.snapped(Vector3.ONE * 0.01))])
	return bad


## Frame timing with no screenshots (screenshots stall a frame): the captive house with Chachu hunting, then outside by
## the car after the escape. Prints [PERFCAP] lines: average / worst frame per 5 s window.
## [20 Nov, phone performance] the phone path measured on a PC (run with `as_mobile` + --method gl_compatibility):
## the house at night in the rain (outside, inside), the rain off, the captive house. Per window: fps, draw calls,
## primitives, process / physics ms, visible lights.
func run_mobperf() -> void:
	await get_tree().create_timer(5.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	var GS := load("res://scripts/systems/graphics_settings.gd") as GDScript
	say("MOBPERF mobile=%s method=%s tier=%d scale=%.2f 3d_scale=%.2f psx=%s" % [str(GS.call("is_mobile")), RenderingServer.get_current_rendering_method(), int(GS.call("current_tier")), float(GS.call("render_scale")), get_tree().root.scaling_3d_scale, str(A11y.get("psx_effects_enabled"))])
	player.set_physics_process(false)
	player.global_position = Vector3(2.6, 0.45, 7.0)
	look_at_point(Vector3(2.0, 2.0, -2.0))
	await _mob_window("porch_rain", 5.0)
	for n in get_tree().root.find_children("Storm", "Node3D", true, false):
		n.call("set_raining", false)
	await _mob_window("porch_dry", 4.0)
	var hid: Array = []
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		if not (l is DirectionalLight3D) and (l as Light3D).visible:
			(l as Light3D).visible = false
			hid.append(l)
	await _mob_window("porch_no_lamps", 3.0)
	for l in hid:
		(l as Light3D).visible = true
	for n in get_tree().root.find_children("Storm", "Node3D", true, false):
		n.call("set_raining", true)
	player.global_position = Vector3(4.0, 0.62, -5.0)
	look_at_point(Vector3(7.5, 1.0, -7.0))
	await _mob_window("inside_rain", 5.0)
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(3.0).timeout
	player.set_physics_process(false)
	await _mob_window("captive_spawn", 6.0)
	get_tree().quit(0)

func _mob_window(tag: String, seconds: float) -> void:
	await get_tree().create_timer(0.8).timeout
	var t := 0.0
	var n := 0
	var draws := 0
	var prims := 0
	var proc := 0.0
	var phys := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()
		n += 1
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		prims += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		proc += Performance.get_monitor(Performance.TIME_PROCESS)
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	var lights := 0
	var cam := get_viewport().get_camera_3d()
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		var li := l as Light3D
		if li.is_visible_in_tree() and li.light_energy > 0.01 and not (li is DirectionalLight3D) and cam != null and li.global_position.distance_to(cam.global_position) < 25.0:
			lights += 1
	var lit := 0
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		if (l as Light3D).is_visible_in_tree() and (l as Light3D).light_energy > 0.01 and (l as Light3D).light_cull_mask != 0 and not (l is DirectionalLight3D):
			lit += 1
	say("MOBPERF lit by budget %d (budget %s)" % [lit, str(get_tree().root.get_node_or_null("LightBudget").get("budget") if get_tree().root.get_node_or_null("LightBudget") != null else "none")])
	say("MOBPERF %-14s fps %.0f draws %d prims %dk process %.1f ms physics %.1f ms lights<25m %d" % [tag, n / t, draws / n, prims / n / 1000, proc / n * 1000.0, phys / n * 1000.0, lights])

## [20 Nov] the stick in his fist: the cellar blow, two frames (turned, the swing).
func run_stick() -> void:
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	await _place_and_shot(Vector3(5.25, -2.35, -24.95), Vector3(5.25, -1.5, -25.7), "stick_00_box", 6)
	var cc: Node = (load("res://scripts/systems/captive_chapter.gd") as GDScript).new()
	sqd.add_child(cc)
	cc.call("setup", sqd)
	cc.call("prepare")
	await get_tree().create_timer(1.0).timeout
	player.set_physics_process(true)
	cc.call("cellar_trap")
	await get_tree().create_timer(0.55).timeout
	await shot("stick_01_turned")
	await get_tree().create_timer(0.22).timeout
	await shot("stick_02_swing")
	get_tree().quit()

## [20 Nov] knock from the side of the porch: the greeting camera must land on Chachu, not the wall.
func run_knockcam() -> void:
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	var fy := _floor_at(3.6, 0.0, 2.0)
	player.global_position = Vector3(3.6, (fy if not is_nan(fy) else 0.75) + 0.05, 0.0)
	look_at_point(Vector3(2.04, 1.5, -1.7))
	await get_tree().create_timer(0.5).timeout
	sqd.call("interact_front_door_knock")
	var t := 0.0
	while t < 30.0 and not bool(player.get("cine_lock")):
		await get_tree().create_timer(0.2).timeout
		t += 0.2
	await get_tree().create_timer(1.6).timeout
	var cam := get_viewport().get_camera_3d()
	var head: Vector3 = sqd.call("_uncle_head_pos")
	var to := (head - cam.global_position).normalized()
	say("KNOCKCAM t=%.1f cine=%s player=%s cam_to_head_deg=%.1f" % [t, str(player.get("cine_lock")), str(player.global_position.snapped(Vector3.ONE * 0.01)), rad_to_deg((-cam.global_basis.z).angle_to(to))])
	await shot("knockcam")
	get_tree().quit()

## [20 Nov] the blood in the captive house (drag trail by the hall stairs): counts, and one look, on either renderer.
func run_blood() -> void:
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(3.0).timeout
	player.set_physics_process(false)
	var decals := get_tree().root.find_children("*", "Decal", true, false)
	var quads := get_tree().root.find_children("DecalQuad", "MeshInstance3D", true, false)
	var hd: Array = decals.filter(func(d): return String(d.name).begins_with("HorrorDecal") or String(d.name) == "Blood")
	say("BLOOD method=%s decals=%d horror/blood=%d quads=%d" % [RenderingServer.get_current_rendering_method(), decals.size(), hd.size(), quads.size()])
	var first: Node3D = null
	for d in hd:
		if String(d.name).contains("drag") or first == null:
			first = d
	if first != null:
		say("BLOOD first=%s at=%s" % [first.name, str(first.global_position.snapped(Vector3.ONE * 0.01))])
		var bc := Camera3D.new()
		house.add_child(bc)
		bc.global_position = first.global_position + Vector3(0.4, 2.3, 1.4)
		bc.look_at(first.global_position, Vector3.UP)
		bc.make_current()
		var lamp := OmniLight3D.new()   # the torch's job, from the camera
		house.add_child(lamp)
		lamp.global_position = bc.global_position
		lamp.omni_range = 6.0
		lamp.light_energy = 1.6
		for i in 8: await get_tree().process_frame
		await shot("blood_" + RenderingServer.get_current_rendering_method())
	get_tree().quit()

## [20 Nov] the car escape ending: three cabin frames (the engine catching, the look back at him, the drive) + wheel spin.
func run_carend() -> void:
	_shot_prefix = "carend_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(2.5).timeout
	var esc: Node = cap.get("escape")
	var car: Node3D = esc.get("_car")
	if car == null:
		say("CAREND no car this layout")
		get_tree().quit(0)
		return
	var cs: Dictionary = esc.get("car_state")
	for k in ["wheel", "battery", "key"]:
		cs[k] = true
	var w := car.find_child("FLWheel", true, false) as Node3D
	var w0 := w.rotation.x if w != null else 0.0
	esc.call("_start_car")
	var t := 0.0
	var shots := {2.6: "engine", 7.2: "lookback", 10.6: "drive"}
	for at in [2.6, 7.2, 10.6]:
		await get_tree().create_timer(at - t).timeout
		t = at
		var g: Node3D = sqd.guest_stalker
		say("CAREND t=%.1f car=%s wheel_turn=%.1f rad guest=%s vis=%s" % [t, str(car.global_position.snapped(Vector3.ONE * 0.1)), (w.rotation.x - w0) if w != null else 0.0, str(g.global_position.snapped(Vector3.ONE * 0.1)) if g != null else "-", str(g.visible) if g != null else "-"])
		await shot(String(shots[at]))
	get_tree().quit(0)

## [20 Nov] the police ending: the patrol car pulls up and Farhan walks to the gate (one frame from inside the gate).
func run_policeend() -> void:
	_shot_prefix = "polend_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(3.0).timeout
	var esc: Node = cap.get("escape")
	var gp: Vector3 = cap.get("gate_pos")
	var out: Vector3 = cap.get("gate_outward")
	esc.call("_police_arrive")
	await get_tree().create_timer(9.5).timeout
	var f: Node3D = esc.get("_farhan")
	say("POLICEEND farhan=%s at=%s gate=%s" % [str(f != null), str(f.global_position.snapped(Vector3.ONE * 0.1)) if f != null else "-", str(gp.snapped(Vector3.ONE * 0.1))])
	var fy := _floor_at(gp.x - out.x * 3.0, gp.z - out.z * 3.0, gp.y + 1.0)
	await _place_and_shot(Vector3(gp.x - out.x * 3.0, (fy if not is_nan(fy) else gp.y) + 0.05, gp.z - out.z * 3.0), (f.global_position + Vector3(0, 1.4, 0)) if f != null else gp + out * 4.0, "farhan_at_gate", 10)
	get_tree().quit(0)

## [20 Nov] the on-foot escape: out through the gate, 60 m into the trees with him far behind -> the gate ending.
func run_footend() -> void:
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(3.0).timeout
	var esc: Node = cap.get("escape")
	var gp: Vector3 = cap.get("gate_pos")
	var out: Vector3 = cap.get("gate_outward")
	esc.call("player_left", "gate")
	var g: Node3D = sqd.guest_stalker
	if g != null:
		g.set_physics_process(false)
		g.global_position = gp - out * 20.0
	var spot := gp + out * 60.0
	var fy := _floor_at(spot.x, spot.z, gp.y + 3.0)
	player.global_position = Vector3(spot.x, (fy if not is_nan(fy) else gp.y) + 0.1, spot.z)
	await get_tree().create_timer(1.5).timeout
	say("FOOTEND outside=%s ended=%s route=%s dawn=%s" % [str(esc.get("outside")), str(sqd.get("game_ended")), String(sqd.get("_ending_route")), str(sqd.get_node_or_null("DawnEpilogue") != null)])
	say("[C1-RESULT] failures=%d footend" % (0 if bool(sqd.get("game_ended")) and String(sqd.get("_ending_route")) == "gate" else 1))
	get_tree().quit(0)

func run_perfcap() -> void:
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(3.0).timeout
	player.set_physics_process(false)
	player.call("equip_flashlight", true)
	await _perf_window("captive_spawn", 10.0)
	# find the periodic stall: switch candidates off one by one
	var g = sqd.guest_stalker
	if g != null:
		g.set_physics_process(false)
		g.set_process(false)
	await _perf_window("no_guest", 6.0)
	for n in get_tree().root.find_children("Storm", "Node3D", true, false):
		n.set_process(false)
	await _perf_window("no_guest_no_storm", 6.0)
	var pm := get_tree().root.find_child("PerfMonitor", true, false)
	if pm != null:
		pm.set_process(false)
	await _perf_window("no_guest_storm_perfmon", 6.0)
	var esc0: Node = cap.get("escape")
	esc0.set_process(false)
	cap.set_process(false)
	await _perf_window("no_escape_logic_too", 6.0)
	sqd.set_process(false)
	sqd.set_physics_process(false)
	await _perf_window("no_story_director_too", 6.0)
	sqd.set_process(true)
	sqd.set_physics_process(true)
	esc0.set_process(true)
	cap.set_process(true)
	for n in get_tree().root.find_children("Storm", "Node3D", true, false):
		n.set_process(true)
	if g != null:
		g.set_physics_process(true)
		g.set_process(true)
	var esc: Node = cap.get("escape")
	var cs: Vector3 = esc.get("_car_spot")
	if cs != Vector3.INF:
		player.global_position = cs + (esc.get("_car_dir") as Vector3) * -4.0 + Vector3(0, 0.2, 0)
		esc.call("player_left", "gate")
		look_at_point(cs + Vector3(0, 1.0, 0))
		await get_tree().create_timer(2.0).timeout
		await _perf_window("outside_car", 10.0)
		look_at_point(cs + (esc.get("_car_dir") as Vector3) * 30.0 + Vector3(0, 1.5, 0))
		await _perf_window("outside_forest", 8.0)
		await get_tree().create_timer(4.0).timeout   # he comes out after 9 s and hunts
		await _perf_window("outside_hunted", 8.0)
		if g != null:
			g.set_physics_process(false)
			g.set_process(false)
		await _perf_window("outside_no_guest", 6.0)
	_finish()


func _perf_window(tag: String, seconds: float) -> void:
	var t := 0.0
	var n := 0
	var worst := 0.0
	var spikes := 0
	while t < seconds:
		await get_tree().process_frame
		var d := get_process_delta_time()
		t += d
		n += 1
		worst = maxf(worst, d)
		if d > 0.05:
			spikes += 1
	say("PERFCAP %s: avg %.1f ms (%.0f fps) worst %.0f ms, %d frames over 50 ms, draws %d" % [tag, t / n * 1000.0, n / t, worst * 1000.0, spikes, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


## The car escape filmed: the car and track from outside, the get-in glide, the seat, the glance back, the drive, the fade.
func run_escdrive() -> void:
	_shot_prefix = "drv_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(1.5).timeout
	var esc: Node = cap.get("escape")
	sqd.guest_stalker.set_physics_process(false)
	sqd.guest_stalker.visible = false
	player.set_physics_process(false)
	var csp: Vector3 = esc.get("_car_spot")
	var cdir: Vector3 = esc.get("_car_dir")
	if csp == Vector3.INF:
		say("DRV no car")
		get_tree().quit()
		return
	var side := Vector3(-cdir.z, 0, cdir.x)
	var car: Node3D = esc.get("_car")
	say("DRV car spot=%s dir=%s car_y=%.3f" % [str(csp), str(cdir), car.global_position.y])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(csp + Vector3(0, 3, 0), csp - Vector3(0, 4, 0), 1))
	say("DRV ground under car: %s" % (str(hit.position) if not hit.is_empty() else "none"))
	for n in get_tree().root.find_children("ForestTrack", "MeshInstance3D", true, false):
		say("DRV track at y=%.3f" % (n as MeshInstance3D).global_position.y)
	var trees := 0
	var mmis := 0
	for n in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
		mmis += 1
		trees += (n as MultiMeshInstance3D).multimesh.instance_count
	say("DRV multimeshes=%d instances=%d" % [mmis, trees])
	player.call("equip_flashlight", true)
	await _place_and_shot(csp - cdir * 5.5 + side * 3.0 + Vector3(0, 0.6, 0), csp + Vector3(0, 0.6, 0), "car_side", 8)
	await _place_and_shot(csp + side * 1.4 + Vector3(0, 0.6, 0), csp + cdir * 2.0 + Vector3(0, 0.8, 0), "car_door", 8)
	await _place_and_shot(csp - cdir * 3.0 + Vector3(0, 0.6, 0), csp + cdir * 30.0 + Vector3(0, 1.0, 0), "track_ahead", 8)
	await _place_and_shot(csp + cdir * 2.0 + Vector3(0, 0.6, 0), csp - cdir * 30.0 + Vector3(0, 1.0, 0), "track_back", 8)
	var gp: Vector3 = cap.get("gate_pos")
	await _place_and_shot(gp + (cap.get("gate_outward") as Vector3) * 1.0 + Vector3(0, 0.6, 0), csp + Vector3(0, 0.8, 0), "gate_to_car", 8)
	# stand at the driver's door and start it
	player.global_position = csp + side * 1.35 + Vector3(0, 0.2, 0)
	look_at_point(csp + Vector3(0, 0.9, 0))
	await get_tree().process_frame
	(esc.get("car_state") as Dictionary).key = true
	sqd.guest_stalker.visible = true
	esc.call("_use_car")
	var marks := [[0.9, "glide_mid"], [2.4, "seated"], [4.6, "starter"], [7.2, "glance_back"], [9.0, "pull_off"], [11.0, "driving"], [12.6, "fading"]]
	var t0 := Time.get_ticks_msec()
	for m in marks:
		while (Time.get_ticks_msec() - t0) / 1000.0 < float(m[0]):
			await get_tree().process_frame
		var cam := get_viewport().get_camera_3d()
		var top := -1.0
		if car != null:
			top = (car.global_transform * AABB(Vector3(-1.2, 0, -3.1), Vector3(2.4, 2.0, 6.2))).end.y
		say("DRV %s cam=%s (%s) car=%s roof~%.2f glance=%.2f guest=%s" % [m[1], str(cam.global_position.snapped(Vector3(0.01, 0.01, 0.01))), cam.name, str(car.global_position.snapped(Vector3(0.01, 0.01, 0.01))), top, float(esc.get("_glance")), str(sqd.guest_stalker.global_position.snapped(Vector3(0.1, 0.1, 0.1)))])
		await shot(String(m[1]))
	await get_tree().create_timer(3.0).timeout
	say("DRV ended=%s" % str(sqd.game_ended))
	get_tree().quit()


## Hiding views (closet louvres, under the bed, held breath) and the figure in the lightning, in the captive house.
func run_peek() -> void:
	_shot_prefix = "peek_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(3.0).timeout
	var fade: ColorRect = sqd.get("_fade_rect")
	if fade != null:
		fade.color.a = 0.0
	sqd.guest_stalker.set_physics_process(false)
	sqd.guest_stalker.global_position += Vector3(0, -50, 0)
	player.set_physics_process(true)
	var done := {}
	for n in get_tree().get_nodes_in_group("hiding_spot"):
		if not n.has_method("enter_hide"):
			continue
		var kind := "bed" if float(n.get("eye_height")) < 0.5 else "closet"
		if done.has(kind):
			continue
		done[kind] = true
		var sp: Vector3 = n.call("get_search_point")
		player.global_position = sp + Vector3(0, 0.1, 0)
		await get_tree().create_timer(0.3).timeout
		n.call("enter_hide", player)
		await get_tree().create_timer(1.2).timeout
		await shot(kind)
		player.set("holding_breath", true)
		Input.action_press("hold_breath")
		await get_tree().create_timer(1.0).timeout
		await shot(kind + "_breath")
		Input.action_release("hold_breath")
		say("PEEK %s uses=%d suspects=%s" % [kind, int(n.get("uses_tonight")), str(n.has_meta("hunter_suspects"))])
		n.call("exit_hide")
		await get_tree().create_timer(0.8).timeout
		n.call("enter_hide", player)
		say("PEEK %s second use: suspects=%s" % [kind, str(n.has_meta("hunter_suspects"))])
		n.call("exit_hide")
		await get_tree().create_timer(0.8).timeout
	# the lightning figure: stand in a long room, force the timer
	var esc: Node = cap.get("escape")
	var cells: Array = (cap.get("house") as Node).get("reachable")
	var tried := 0
	for c in cells:
		tried += 1
		if tried % 37 != 0:
			continue
		player.global_position = (c as Vector3) + Vector3(0, 0.1, 0)
		for yaw in [0.0, 1.57, 3.14, 4.71]:
			player.rotation.y = yaw
			await get_tree().process_frame
			var cam := get_viewport().get_camera_3d()
			var spot: Vector3 = esc.call("_flash_spot", cam)
			if spot != Vector3.INF:
				esc.set("_fig_t", -1.0)
				esc.call("_flash_figure", spot, cam)
				await get_tree().create_timer(0.2).timeout
				await shot("flash_figure")
				await get_tree().create_timer(2.3).timeout
				await shot("flash_empty")
				say("PEEK flash figure at %s" % str(spot))
				get_tree().quit()
				return
	say("PEEK no flash spot found")
	get_tree().quit()


## Getting out of the car at the house: the exit, the hand-over and 8 s after, frame times and camera jumps logged.
## [priority 18 Nov, task 2] `handover` runs this same flow with no screenshots and logs the frames around the
## launcher freeing the station tree (`stn=` flips 1 -> 0), to measure the station -> house hand-over.
var _ho := false

## [21 Nov] the lazy ScareScheduler: after the scene starts it must become the real scheduler (script, methods,
## processing, its own children and groups).
func run_lazycheck() -> void:
	var expected := {
		"ScareScheduler": "res://scripts/systems/scare_scheduler.gd",
		"StoryDetails": "res://scripts/systems/story_details.gd",
		"DustMotes": "res://scripts/ambient/dust_motes.gd",
		"RandomDoorCreak": "res://scripts/ambient/random_door_creak.gd",
		"WaterDrip": "res://scripts/ambient/water_drip.gd",
	}
	var original := {}
	for name: String in expected:
		var node := house.get_node(name)
		original[name] = node.get_instance_id()
		var path: String = node.get_script().resource_path
		say("[LAZY] at start %s: %s" % [name, path])
		if not path.ends_with("/lazy_node.gd"):
			say("FAILED: eager script on " + name)
	await get_tree().create_timer(8.0).timeout
	for name: String in expected:
		var node := house.get_node(name)
		var path: String = node.get_script().resource_path
		say("[LAZY] after 8 s %s: %s same_node=%s processing=%s" % [
			name, path, str(original[name] == node.get_instance_id()), str(node.is_processing())])
		var should_process := name not in ["StoryDetails", "DustMotes"]
		if path != expected[name] or original[name] != node.get_instance_id() or node.is_processing() != should_process:
			say("FAILED: lazy swap incomplete for " + name)
	get_tree().quit(0 if failures.is_empty() else 1)


## [21 Nov] the footsteps behind her in the blackout: walk, check they play behind her and stop when she turns.
func run_follower() -> void:
	await get_tree().create_timer(1.5).timeout
	sqd.call("_set_house_lights_for_blackout")
	await get_tree().create_timer(0.5).timeout
	var f: Node = house.get_node_or_null("FollowerSteps")
	if f == null:
		say("[FOLLOW] FAILED: no FollowerSteps")
		get_tree().quit(1)
		return
	player.global_position = Vector3(6.6, 0.7, -2.6)
	player.rotation.y = deg_to_rad(0.0)   # across the living room toward the dining table
	for g in get_tree().get_nodes_in_group("guest"):
		(g as Node3D).visible = false   # the follower never plays while he is really near
	f.set("_cool", 0.3)
	var au: AudioStreamPlayer3D = f.get("_audio")
	var plays := 0
	var was := false
	player.set_physics_process(false)   # walk her along a straight line at 1.4 m/s (the follower reads movement, not input)
	for i in 240:   # 4 s of walking
		await get_tree().process_frame
		player.global_position += -player.global_basis.z * 1.4 * get_process_delta_time()
		if au.playing and not was:
			plays += 1
			var rel := player.to_local(au.global_position)
			say("[FOLLOW] step %d: active=%s left=%d behind=%.1f m (local %s)" % [plays, str(f.get("_active")), int(f.get("_steps_left")), au.global_position.distance_to(player.global_position), str(rel.snapped(Vector3.ONE * 0.1))])
		was = au.playing
	say("[FOLLOW] walked 2 s: %d steps, active=%s pos=%s phys=%s cine=%s seated=%s" % [plays, str(f.get("_active")), str(player.global_position.snapped(Vector3.ONE * 0.01)), str(player.is_physics_processing()), str(player.get("cine_lock")), str(player.get("seated"))])
	player.rotation.y = deg_to_rad(180.0)   # she turns round
	for i in 10: await get_tree().process_frame
	say("[FOLLOW] after turning: active=%s cool=%.0f" % [str(f.get("_active")), float(f.get("_cool"))])
	hold("ui_up", false)
	get_tree().quit()


## Exercise the production blackout nodes with a fixed camera and controllable story state.
func run_blackoutbeats() -> void:
	_shot_prefix = "blackout_phone_" if RenderingServer.get_current_rendering_method() == "gl_compatibility" else "blackout_pc_"
	await get_tree().create_timer(2.0).timeout
	player.set_physics_process(false)
	player.set("cine_lock", false)
	player.call("set_seated", false)
	A11y.reduce_jump_scares = false
	sqd.current_stage = sqd.StoryStage.STEALTH_SURVIVAL
	sqd.call("_set_house_lights_for_blackout")
	sqd.uncle_actor.hide()
	for guest in get_tree().get_nodes_in_group("guest"):
		guest.hide()
	var hum := sqd.get_node("WardrobeHum")
	var dinner := sqd.get_node("WarmDinner")
	var photos := sqd.get_node("TorchPhotos")
	var night_call := sqd.get_node("NightCall")
	var climax := sqd.get_node("LongHideScare")
	var closet: Node3D = sqd.get("closet_hide_spot")
	var fake_guest := Node3D.new()
	house.add_child(fake_guest)
	fake_guest.add_to_group("guest")
	fake_guest.global_position = player.global_position
	await get_tree().create_timer(0.35).timeout
	if dinner.get("fired"):
		say("FAILED: dinner fired while Chachu was close")
	fake_guest.hide()

	# The same entry point used by E at the wardrobe.
	player.global_position = closet.global_position
	sqd.call("toggle_hide_spot", closet, null)
	hum.set("_wait", 0.1)
	await get_tree().create_timer(0.45).timeout
	var hum_audio: AudioStreamPlayer3D = hum.get("_audio")
	say("[BEATS] wardrobe fired=%s playing=%s pitch=%.4f origin=%s" % [
		str(hum.get("fired")), str(hum_audio.playing), hum_audio.pitch_scale, str(hum_audio.global_position)])
	if not hum.get("fired") or not hum_audio.playing:
		say("FAILED: wardrobe hum did not start")
	await get_tree().create_timer(0.2).timeout
	sqd.call("toggle_hide_spot", closet, null)
	await get_tree().create_timer(0.55).timeout
	if hum_audio.playing:
		say("FAILED: wardrobe audio continued after leaving")
	var emitters := dinner.get_child_count()
	say("[BEATS] dinner fired=%s emitters=%d" % [str(dinner.get("fired")), emitters])
	if not dinner.get("fired") or emitters != 4:
		say("FAILED: dinner did not reveal both plates and both cups")
	get_window().size = Vector2i(1640, 720)
	sqd.call("set_objective", "")
	var caption := sqd.get("_subtitle_container") as Control
	caption.hide()
	player.set("_head_base_y", 1.63)
	player.call("equip_flashlight", true, true)
	await _place_and_shot(Vector3(8.6, 0.62, -5.8), Vector3(7.55, 1.68, -6.88), "warm_dinner")

	var photo_targets := get_tree().get_nodes_in_group("blackout_photos")
	var camera := player.get_node("Head/Camera3D") as Camera3D
	var eye_y := camera.global_position.y - player.global_position.y
	for photo: MeshInstance3D in photo_targets:
		var before := photo.material_override
		var pos := photo.global_position + photo.global_basis.z.normalized() * 1.15 - Vector3.UP * eye_y
		player.global_position = pos
		look_at_point(photo.global_position)
		# Capture the lit original without allowing the swap until the next frame.
		A11y.reduce_jump_scares = true
		await _place_and_shot(pos, photo.global_position, "%s_before" % photo.get_parent().name)
		A11y.reduce_jump_scares = false
		await get_tree().create_timer(0.4).timeout
		if photo.material_override == before:
			say("FAILED: photo did not swap at %s" % photo.global_position)
		await shot("%s_after" % photo.get_parent().name)
	say("[BEATS] photos registered=%d changed=%d" % [photo_targets.size(), int(photos.get("changed"))])
	if photo_targets.size() != 2 or int(photos.get("changed")) != 2:
		say("FAILED: expected both framed photos to change")

	# The supplied audio is intentionally absent. Start inside the trigger radius.
	player.global_position = Vector3(5.0, 0.62, -17.5)
	await get_tree().create_timer(0.3).timeout
	say("[BEATS] missing night call plays=%d children=%d" % [int(night_call.get("calls")), night_call.get_child_count()])
	if night_call.get("calls") != 0 or night_call.get_child_count() != 0:
		say("FAILED: missing night call produced a source")

	sqd.current_stage = sqd.StoryStage.CAPTIVE_ESCAPE
	player.global_position = closet.global_position
	# Simulate the timed portion after the real entry registers in the physics tick.
	sqd.call("toggle_hide_spot", closet, null)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not closet.call("is_player_inside"):
		say("FAILED: climax setup never entered the hiding spot")
	climax.set("_hidden_for", 18.0)
	await get_tree().create_timer(0.6).timeout
	if climax.get("fired"):
		say("FAILED: climax fired while hidden")
	sqd.call("toggle_hide_spot", closet, null)
	fake_guest.global_position = player.global_position
	fake_guest.show()
	await get_tree().create_timer(0.9).timeout
	if climax.get("fired"):
		say("FAILED: climax fired with Chachu in range")
	fake_guest.hide()
	for i in 30:
		await get_tree().physics_frame
		if climax.get("fired"):
			await shot("long_hide_climax")
			break
	if not climax.get("fired"):
		say("FAILED: climax did not fire after a safe long hide")
		say("[BEATS] climax stage=%s inside=%s hidden_for=%s after_exit=%s seated=%s cine=%s ui=%s" % [
			str(sqd.current_stage), str(closet.call("is_player_inside")), str(climax.get("_hidden_for")),
			str(climax.get("_after_exit")), str(player.get("seated")), str(player.get("cine_lock")), str(Game.is_ui_open())])
	get_tree().quit(0 if failures.is_empty() else 1)


## [21 Nov] heat step-down: feed the phone governor simulated frame rates (run with `as_mobile`).
func run_thermalcheck() -> void:
	(load("res://scripts/systems/graphics_settings.gd") as GDScript).call("apply_all", get_tree())
	await get_tree().create_timer(1.0).timeout
	var dr := get_tree().root.get_node_or_null("DynamicResolution")
	var lb := get_tree().root.get_node_or_null("LightBudget")
	if dr == null or lb == null:
		say("[THERM] FAILED: governor=%s budget=%s (run with as_mobile)" % [str(dr), str(lb)])
		get_tree().quit(1)
		return
	say("[THERM] start: level=%d lamps=%d max_fps=%d target=%d" % [int(dr.get("heat_level")), int(lb.get("budget")), Engine.max_fps, int(dr.get("target_fps"))])
	dr.set_process(false)
	for phase in [["hot", 0.65, 12.0, 45], ["cool", 1.0, 70.0, 130]]:
		dr.set("factor", phase[1])
		for i in int(phase[3]):
			dr.call("_thermal", float(phase[2]))
			if phase[0] == "cool":
				dr.set("factor", 1.0)
		say("[THERM] after %s x%d: level=%d lamps=%d max_fps=%d target=%d" % [phase[0], int(phase[3]), int(dr.get("heat_level")), int(lb.get("budget")), Engine.max_fps, int(dr.get("target_fps"))])
	get_tree().quit()


## [21 Nov] load-time profile: every direct dependency of house.tscn loaded on its own (cold), slowest first. Run in a
## fresh process with no other mode, so nothing is cached yet.
func run_loadprofile() -> void:
	var deps := ResourceLoader.get_dependencies("res://scenes/environment/house.tscn")
	var rows: Array = []
	var total := 0
	for d in deps:
		var path := String(d).get_slice("::", 2) if String(d).contains("::") else String(d)
		if path == "" or not ResourceLoader.exists(path):
			continue
		var t0 := Time.get_ticks_usec()
		var r := ResourceLoader.load(path)
		var ms := (Time.get_ticks_usec() - t0) / 1000
		total += ms
		rows.append([ms, path, r.get_class() if r != null else "null"])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	for row in rows.slice(0, 25):
		say("[LOADPROF] %5d ms  %s (%s)" % [row[0], row[1], row[2]])
	say("[LOADPROF] %d deps, %d ms total" % [rows.size(), total])
	get_tree().quit()


## [21 Nov] the new touch driving HUD and the drive-in steering: builds the HUD (touch-only in the game), drives with
## real touch events on the wheel and pedals, logs the car's lane offset / heading / wheel angles, shoots frames.
func run_drivehud() -> void:
	_shot_prefix = "drv_"
	var intro: Node = null
	for i in 600:
		await get_tree().process_frame
		for n in get_tree().root.find_children("*", "Node", true, false):
			if n.has_method("_seamless_exit"):
				intro = n
				break
		if intro != null and int(intro.get("_current_state")) == 1 and i > 60:
			break
	if intro == null:
		say("FAILED: no intro")
		get_tree().quit(1)
		return
	intro.set("_free_drive", true)
	intro.call("_build_touch_drive")
	var hud: Control = intro.get("_drive_hud")
	say("[DRV] hud=%s state=%d" % [str(hud), int(intro.get("_current_state"))])
	await get_tree().create_timer(3.0).timeout
	var vp := get_viewport().get_visible_rect().size
	var wheel: Vector2 = hud.get("_wheel_c")
	var gas: Rect2 = hud.get("_gas")
	var log_state := func(tag: String) -> void:
		say("[DRV] %s speed=%.1f lat=%.2f head=%.3f steer=%.3f show=%.3f hud_steer=%.2f right=%.2f left=%.2f up=%.2f" % [tag,
			float(intro.get("_speed")), float(intro.get("_arr_lat")), float(intro.get("_arr_head")), float(intro.get("_steer")),
			float(intro.get("_steer_show")), float(hud.get("_steer")), Input.get_action_strength("ui_right"),
			Input.get_action_strength("ui_left"), Input.get_action_strength("ui_up")])
	# gas: a real touch on the pedal (finger 1)
	_touch(1, gas.get_center(), true)
	await get_tree().process_frame
	say("[DRV] after gas press: pedal_touch=%s gas_on=%s visible=%s pedal_at=%s" % [str(hud.get("_pedal_touch")), str(hud.get("_gas_on")), str(hud.is_visible_in_tree()), str(hud.call("_pedal_at", gas.get_center()))])
	await get_tree().create_timer(2.5).timeout
	log_state.call("gas only")
	await shot("01_gas")
	# steer right: finger 0 on the wheel, drag 80 px right
	_touch(0, wheel, true)
	_drag(0, wheel + Vector2(80, 0))
	await get_tree().create_timer(1.2).timeout
	log_state.call("right 80px")
	await shot("02_right")
	_drag(0, wheel + Vector2(-140, 0))
	await get_tree().create_timer(1.5).timeout
	log_state.call("left 140px")
	await shot("03_left")
	_touch(0, wheel + Vector2(-140, 0), false)
	await get_tree().create_timer(1.0).timeout
	log_state.call("wheel released")
	_touch(1, gas.get_center(), false)
	var brake: Rect2 = hud.get("_brake")
	_touch(1, brake.get_center(), true)
	await get_tree().create_timer(1.5).timeout
	log_state.call("brake")
	await shot("04_brake")
	_touch(1, brake.get_center(), false)
	say("[DRV] viewport=%s wheel=%s gas=%s brake=%s" % [str(vp), str(wheel), str(gas), str(brake)])
	get_tree().quit()


func _touch(idx: int, pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = get_viewport().get_final_transform() * pos   # canvas -> window pixels (the stretch), as a phone sends
	e.pressed = pressed
	Input.parse_input_event(e)


func _drag(idx: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = get_viewport().get_final_transform() * pos
	Input.parse_input_event(e)


func run_arrival() -> void:
	_shot_prefix = "arr_"
	var intro: Node = null
	for i in 600:
		await get_tree().process_frame
		for n in get_tree().root.find_children("*", "Node", true, false):
			if n.has_method("_seamless_exit"):
				intro = n
				break
		if intro != null and i > 90:
			break
	if intro == null:
		say("FAILED: no intro")
		get_tree().quit(1)
		return
	await get_tree().create_timer(2.0).timeout
	var st := get_tree().root.find_child("StationOpening", true, false)
	if st != null and st.has_method("shut_down"):
		st.call("shut_down")
	player.set_physics_process(false)
	player.visible = false
	intro.set("_speed", 0.0)
	# park exactly where the house's parked copy stands (in front of Chachu's house); the intro stops posing the car
	var parked := house.find_child("CarModel", true, false) as Node3D
	var croot := intro.get("car_root") as Node3D
	var suv := intro.get("suv_model") as Node3D
	intro.set_process(false)
	intro.set("_speed", 0.0)
	intro.set("_drive", 3)
	croot.global_transform = parked.global_transform * suv.transform.affine_inverse()
	var eye := suv.get_node_or_null("DriverEye") as Node3D
	var ccam := intro.get("car_camera") as Camera3D
	var cf := -croot.global_basis.z
	cf.y = 0.0
	ccam.global_transform = Transform3D(Basis.looking_at(cf.normalized(), Vector3.UP), eye.global_position if eye != null else croot.global_position + Vector3(0, 1.2, 0))
	ccam.make_current()
	say("ARR car at %s parked at %s" % [str(croot.global_position.snapped(Vector3.ONE * 0.01)), str(parked.global_position.snapped(Vector3.ONE * 0.01))])
	await get_tree().create_timer(1.0).timeout
	if not _ho:
		await shot("seated")
	if "noperf" in OS.get_cmdline_user_args():
		get_node("/root/Perf").process_mode = Node.PROCESS_MODE_DISABLED
	intro.call("_start_beat_3")
	var t := 0.0
	var next_shot := 0.3
	var last_cam := Vector3.INF
	var n := 0
	var ho_max := 0.0
	var ho_n40 := 0
	var ho_n80 := 0
	var ho_tick := 0.0
	var ho_stn := get_tree().root.find_child("StationOpening", true, false) != null
	var winfig := "winfig" in OS.get_cmdline_user_args()
	var wf_t0 := -1.0
	var wf_next := 0.0
	var wf_shot := false
	var wf_done := false
	while t < 14.0:
		await get_tree().process_frame
		var d := get_process_delta_time()
		t += d
		n += 1
		var cam := get_viewport().get_camera_3d()
		var cp := cam.global_position
		var jump := 0.0 if last_cam == Vector3.INF else cp.distance_to(last_cam)
		last_cam = cp
		if d > 0.045 or jump > 0.12:
			say("ARR t=%.2f frame=%.0f ms proc=%.1f phys=%.1f nav=%.1f objs=%d draws=%d jump=%.2f m cam=%s (%s)" % [t, d * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), jump, str(cp.snapped(Vector3.ONE * 0.01)), cam.name])
		# [100x plan, item 1] the window figure: where it lands on screen each 0.1 s it is shown, one shot mid-way
		if winfig:
			var wu := sqd.get("uncle_actor") as Node3D
			if wu != null and wu.visible and wu.has_meta("at_window"):
				if wf_t0 < 0.0:
					wf_t0 = t
				if t >= wf_next:
					wf_next = t + 0.1
					var hd := wu.global_position + Vector3(0, 1.55, 0)
					var occ := cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cp, hd))
					var vp := get_viewport().get_visible_rect().size
					var sp := cam.unproject_position(hd)
					say("[WINFIG] t=%.2f in_view=%s screen=(%.2f, %.2f) dist=%.1f occluded_by=%s" % [t, str(not cam.is_position_behind(hd) and Rect2(Vector2.ZERO, vp).has_point(sp)), sp.x / vp.x, sp.y / vp.y, cp.distance_to(hd), str(occ.collider.name) if not occ.is_empty() else "-"])
				if not wf_shot and t - wf_t0 >= 0.5:
					wf_shot = true
					await shot("winfig")
					if "winprobe" in OS.get_cmdline_user_args():
						var vps := get_viewport().get_visible_rect().size
						for fp in [Vector2(0.06, 0.08), Vector2(0.1, 0.12), Vector2(0.73, 0.25), Vector2(0.75, 0.3)]:
							var o := cam.project_ray_origin(fp * vps)
							var hit := cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + cam.project_ray_normal(fp * vps) * 30.0))
							say("[WINPROBE] screen=%s hit=%s on=%s" % [str(fp), str((hit.position as Vector3).snapped(Vector3.ONE * 0.01)) if not hit.is_empty() else "-", str(hit.collider.name) if not hit.is_empty() else "-"])
						for mi in house.find_children("*", "MeshInstance3D", true, false):
							var nm := String(mi.name).to_lower()
							if ("window" in nm or "glass" in nm or "pane" in nm) and (mi as MeshInstance3D).is_visible_in_tree():
								var bb := (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
								if bb.get_center().y > 3.3:
									say("[WINPROBE] mesh %s center=%s size=%s" % [mi.name, str(bb.get_center().snapped(Vector3.ONE * 0.01)), str(bb.size.snapped(Vector3.ONE * 0.01))])
			elif wf_t0 >= 0.0 and not wf_done:
				wf_done = true
				say("[WINFIG] hidden at t=%.2f after %.2f s" % [t, t - wf_t0])
			continue
		if not _ho and t >= next_shot:
			next_shot += 0.45 if t < 6.0 else 1.5
			await shot("t%04.1f" % t)
		if _ho:
			ho_max = maxf(ho_max, d)
			if d > 0.04:
				ho_n40 += 1
			if d > 0.08:
				ho_n80 += 1
			var stn_now := get_tree().root.find_child("StationOpening", true, false) != null
			if ho_stn and not stn_now:
				ho_stn = false
				say("[HO] station tree freed at t=%.2f frame=%.0f ms draws=%d" % [t, d * 1000.0, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
			if t >= ho_tick:
				ho_tick += 1.0
				var arms_v := 0
				if is_instance_valid(player):
					var a: Variant = player.get("arms")
					if a is Node3D:
						arms_v = 1 if (a as Node3D).visible else 0
				say("[HO] t=%.0f max=%.0fms n>40=%d n>80=%d stn=%d arms=%d draws=%d" % [t, ho_max * 1000.0, ho_n40, ho_n80, 1 if stn_now else 0, arms_v, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	say("ARR done frames=%d player=%s" % [n, str(player.global_position.snapped(Vector3.ONE * 0.01))])
	if winfig:
		get_tree().quit()
		return
	if not _ho:
		# [priority 18 Nov, task 1] acceptance: the porch 0.5 s after the hand-over, and the darkest sample of the next 3 s
		await get_tree().create_timer(0.5).timeout
		await shot("porch_t05")
		var lo := 1.0
		var sum := 0.0
		var cnt := 0
		for i in 9:
			await get_tree().create_timer(0.3).timeout
			var bimg := get_viewport().get_texture().get_image()
			if bimg == null:
				continue
			bimg.resize(64, 36, Image.INTERPOLATE_BILINEAR)
			var l := 0.0
			for y in 36:
				for x in 64:
					var c := bimg.get_pixel(x, y)
					l += 0.2126 * float(c.r) + 0.7152 * float(c.g) + 0.0722 * float(c.b)
			l /= float(64 * 36)
			lo = minf(lo, l)
			sum += l
			cnt += 1
		say("[BRIGHTCHECK] after hand-over min=%.3f mean=%.3f over %d samples" % [lo, sum / maxf(float(cnt), 1.0), cnt])
	get_tree().quit()


## Made in Pakistan: the waving flag, the car's dash flag, the end credits roll.
func run_pkshots() -> void:
	_shot_prefix = "pk_"
	await get_tree().create_timer(4.0).timeout
	player.set_physics_process(false)
	var flag := MadeInPakistan.waving_flag(1.65, 1.1)
	house.add_child(flag)
	flag.global_position = player.global_position + Vector3(0, 1.6, -3.0)
	look_at_point(flag.global_position)
	await get_tree().create_timer(0.6).timeout
	await shot("flag")
	var car := house.find_child("CarModel", true, false) as Node3D
	var df := car.find_child("DashFlag", true, false) as Node3D if car != null else null
	if df != null:
		var eye := car.find_child("DriverEye", true, false) as Node3D
		var cam := Camera3D.new()
		house.add_child(cam)
		cam.global_position = eye.global_position
		cam.look_at(df.global_position, Vector3.UP)
		cam.make_current()
		await get_tree().create_timer(0.5).timeout
		await shot("dash_flag")
		player.get_node("Head/Camera3D").call("make_current")
	# the launch splash
	var sl := CanvasLayer.new()
	sl.layer = 130
	house.add_child(sl)
	var sc := Control.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sl.add_child(sc)
	MadeInPakistan.splash(sc)
	await get_tree().create_timer(2.6).timeout
	await shot("splash")
	await get_tree().create_timer(3.0).timeout
	sl.queue_free()
	# the end credits, card by card, then the roll
	var ec: GDScript = load("res://scripts/ui/end_credits.gd")
	var c: Node = ec.new()
	c.set("layer", 120)
	house.add_child(c)
	var t0 := Time.get_ticks_msec()
	for mark in [[3.2, "credits_title"], [8.6, "credits_creator"], [14.6, "credits_pakistan"], [26.0, "credits_roll_a"], [42.0, "credits_roll_b"], [62.0, "credits_roll_c"], [80.0, "credits_roll_d"]]:
		while (Time.get_ticks_msec() - t0) / 1000.0 < float(mark[0]):
			await get_tree().process_frame
		await shot(String(mark[1]))
	get_tree().quit()


## Find what makes the periodic 120-140 ms frame spikes: pause one system at a time and count spikes.
func _spikes(secs: float) -> Array:
	var n := 0
	var worst := 0.0
	var t0 := Time.get_ticks_usec()
	var last := t0
	while Time.get_ticks_usec() - t0 < int(secs * 1e6):
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var d := (now - last) / 1000.0
		last = now
		if d > 70.0:
			n += 1
		worst = maxf(worst, d)
	return [n, worst]


## Look at one escape spot (seed=... in the args replays a layout): what blocks the cutters' box on seed 41504827.
func run_lookspot() -> void:
	_shot_prefix = "ls_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(4.0).timeout
	var fade: ColorRect = sqd.get("_fade_rect")
	if fade != null:
		fade.color.a = 0.0
	sqd.guest_stalker.set_physics_process(false)
	sqd.guest_stalker.visible = false
	player.call("equip_flashlight", true)
	var box := Vector3(361.51, 3.61, -127.77)
	await _place_and_shot(Vector3(362.7, 3.45, -127.2), box, "near", 8)
	say("LS prompt=%s pos=%s" % [prompt_now(), str(player.global_position)])
	await _place_and_shot(Vector3(363.6, 3.45, -129.0), box, "wide", 8)
	get_tree().quit()


## [bug hunt 18 Nov] Item-reachability sweep: one seed per process (seed=<n> in the args). Builds the
## captive chapter exactly like run_lookspot, then for EVERY placed item runs the ground-truth reach
## check (find_reach_cell(proxy, 2.4): a standable cell whose interact ray really hits that item's
## proxy box) and logs SWEEP. game_reach= is the placement gate's own cached verdict for comparison.
## noshots skips screenshots; without it an unreachable item also gets a shot from its stand cell.
func run_seedsweep() -> void:
	_shot_prefix = "sw_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(4.0).timeout
	var fade: ColorRect = sqd.get("_fade_rect")
	if fade != null:
		fade.color.a = 0.0
	sqd.guest_stalker.set_physics_process(false)
	sqd.guest_stalker.visible = false
	player.call("equip_flashlight", true)   # lit diagnostic shots
	var esc: Node = cap.get("escape")
	# the real player opens doors as they go: plan the walk with them open, like _captive_items_gate does
	# (closed doors blocked plan_path's edge rays: 11 of 13 items looked unwalkable - bug hunt 18 Nov)
	if cap.get("doors") != null:
		(cap.get("doors") as Node).call("open_all")
	if esc != null:
		esc.call("_open_grille")
		esc.call("_open_planks", false)
	# the walk graph: the captive house's own flood from the player's spot (multi-storey ramps included);
	# keys at 0.6 m buckets, the walk gate scans the 3x3x3 neighbourhood of each candidate
	var flood_map := {}
	if cap.get("house") != null:
		for fc in (cap.get("house") as Node).call("flood", player.global_position):
			flood_map[Vector3i(roundi((fc as Vector3).x / 0.6), roundi((fc as Vector3).y / 0.6), roundi((fc as Vector3).z / 0.6))] = true
	say("SWEEP flood cells=%d" % flood_map.size())
	var placed: Dictionary = esc.get("placed")
	var spots: Array = esc.get("spots")
	var containers: Dictionary = esc.get("containers")
	var gcache: Dictionary = esc.get("_reach_cache")
	var sval: int = int(esc.get("seed_value"))
	var bad := 0
	var probe_log: Array = []
	for id: String in placed:
		var p: Dictionary = placed[id]
		var sp: Dictionary = spots[int(p.spot)]
		var target: Node = p.ia
		if sp.type == "search":
			target = (containers[int(p.spot)] as Dictionary).get("ia")
		var ok := false
		if target != null and is_instance_valid(target):
			target.call("set_enabled", true)   # the reach scan needs the proxy's collision present
			var surf := str(sp.type) == "surface"
			var cell: Dictionary = find_reach_cell(target, 2.4, 1e9, 0.3 if surf else 0.0, surf)
			# a cell the player cannot WALK to (the plan cannot climb onto a bench top) does not count: try the
			# 3 nearest aim-able candidates with the real walk planner, like reach_and_press does (bug hunt 18 Nov)
			var cands: Array = _reach_candidates.duplicate()
			cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.d) < float(b.d))
			# walk gate over ALL candidates: a cell the player cannot walk to (the plan cannot climb onto a bench
			# top) does not count. The house's own flood() is the real multi-storey walk graph (ramps included);
			# plan_path could not cross storeys here at all (bug hunt 18 Nov).
			for ci in cands.size():
				var cpos: Vector3 = (cands[ci] as Dictionary).pos
				var ck := Vector3i(roundi(cpos.x / 0.6), roundi(cpos.y / 0.6), roundi(cpos.z / 0.6))
				var found := false
				for ox in 3:
					for oy in 3:
						for oz in 3:
							if flood_map.has(ck + Vector3i(ox - 1, oy - 1, oz - 1)):
								found = true
								break
						if found: break
					if found: break
				if found:
					cell = cands[ci]
					break
			ok = not cell.is_empty()
		if not ok and target != null and is_instance_valid(target):
			# real-probe tiebreaker (bug hunt 18 Nov): the ray scan is an emulation - stand where the game's own
			# gate says to stand and ask the player's ACTUAL interact targeting (crosshair ray + sphere probe)
			# at several aim heights, highest first (the exposed part of a small item on a support is its top)
			var stand_pos: Vector3 = (sp.stand as Vector3) + Vector3(0, 1.0, 0)
			player.velocity = Vector3.ZERO
			for rw in 6:
				player.global_position = stand_pos
				await get_tree().process_frame
			for aim_h in [0.25, 0.2, 0.15, 0.0, -0.15]:
				look_at_point((target as Node3D).global_position + Vector3(0.0, aim_h, 0.0))
				await get_tree().physics_frame
				await get_tree().physics_frame
				var t: Object = player.call("_interact_target")
				var tname := "none"
				if t != null and is_instance_valid(t):
					tname = String((t as Node).name)
					if t == target:
						ok = true
						break
				probe_log.append("h%+.2f=%s" % [aim_h, tname])
			say("SWEEPPROBE item=%s stand=%s probe=%s" % [id, str(stand_pos.snapped(Vector3(0.1, 0.1, 0.1))), " ".join(probe_log)])
		probe_log.clear()
		if not ok:
			bad += 1
			if target != null and is_instance_valid(target):
				var eye2: Vector3 = (sp.stand as Vector3) + Vector3(0, 1.5, 0)
				var tgt2: Vector3 = (target as Node3D).global_position
				var rq2 := PhysicsRayQueryParameters3D.create(eye2, tgt2, 1 | 8)
				var h2: Dictionary = house.get_world_3d().direct_space_state.intersect_ray(rq2)
				var hit_txt := "miss"
				if not h2.is_empty():
					var hc: Object = h2.collider
					hit_txt = "%s(%s) at %s d_tgt=%.2f" % [hc.name if hc is Node else "?", hc.get_class(), str((h2.position as Vector3).snapped(Vector3(0.05, 0.05, 0.05))), (h2.position as Vector3).distance_to(tgt2)]
				var near := []
				for cid in containers:
					var cia: Node = (containers[cid] as Dictionary).get("ia")
					if cia != null and is_instance_valid(cia) and (cia as Node3D).global_position.distance_to(tgt2) < 1.5:
						near.append("%s@%s" % [str(cid), str((cia as Node3D).global_position.snapped(Vector3(0.1, 0.1, 0.1)))])
				say("SWEEPDIAG item=%s stand_ray=%s near=%s" % [id, hit_txt, ", ".join(near)])
				# dense cell scan (bug hunt 18 Nov): where exactly do the stand-cell candidates die
				var ss2: PhysicsDirectSpaceState3D = house.get_world_3d().direct_space_state
				var cc: Vector3 = (target as Node3D).global_position
				var half2: Vector3 = (target.get_child(0) as CollisionShape3D).shape.size * 0.5
				for dx2 in 9:
					for dz2 in 9:
						var x2: float = cc.x + (dx2 - 4) * 0.3
						var z2: float = cc.z + (dz2 - 4) * 0.3
						var fy2 := NAN
						for hh2 in [cc.y, cc.y - 0.9, cc.y - 1.8]:
							fy2 = _floor_at(x2, z2, hh2)
							if not is_nan(fy2): break
						var inb: bool = absf(x2 - cc.x) < half2.x + 0.3 and absf(z2 - cc.z) < half2.z + 0.3
						var cf2 := _cell_floor(x2, z2, fy2) if not is_nan(fy2) else NAN
						var rh := "none"
						if not is_nan(cf2):
							var eye3 := Vector3(x2, cf2 + 1.6, z2)
							var rq3 := PhysicsRayQueryParameters3D.create(eye3, eye3 + (cc - eye3).normalized() * 2.8, 1 | 8)
							var h3: Dictionary = ss2.intersect_ray(rq3)
							if not h3.is_empty():
								var hc3: Object = h3.collider
								rh = "%s d=%.2f" % [hc3.name if hc3 is Node else "?", (h3.position as Vector3).distance_to(cc)]
						say("SWEEPCELL item=%s x=%.1f z=%.1f fy=%s in=%s cf=%s ray=%s" % [id, x2, z2, "nan" if is_nan(fy2) else "%.1f" % fy2, str(inb), "nan" if is_nan(cf2) else "%.1f" % cf2, rh])
		var gok: String = "none" if not gcache.has(str(sp.pos)) else str(bool(gcache[str(sp.pos)]))
		say("SWEEP seed=%d item=%s reachable=%s game_reach=%s type=%s spot=%d pos=%s stand=%s%s" % [sval, id, str(ok), gok, str(sp.type), int(p.spot), str((sp.pos as Vector3).snapped(Vector3(0.1, 0.1, 0.1))), str((sp.stand as Vector3).snapped(Vector3(0.1, 0.1, 0.1))), "" if ok else " <- unreachable (no walkable aim cell; see SWEEPDIAG/SWEEPPROBE)"])
		if not ok and not ("noshots" in OS.get_cmdline_user_args()):
			await _place_and_shot((sp.stand as Vector3) + Vector3(0, 1.0, 0), sp.pos, "unreachable_" + id, 8)
	say("SWEEP seed=%d summary items=%d unreachable=%d" % [sval, placed.size(), bad])
	get_tree().quit()


## [bug hunt 18 Nov, task 4] Captive plot / ring / escape-track floor coverage. The player's own downward ray
## (mask 1, body excluded) is the test: a spot with no collider under it is a fall-through waiting to happen.
## Plot interior at 0.5 m, the 18 m ring band at 1.2 m, and the track corridor (25 m behind the car, 100 m
## ahead, 6 m wide) at 1.2 m. Holes are binned at 4x4 m so clusters are obvious without a flood fill.
func run_floorscan() -> void:
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(4.0).timeout
	var fade: ColorRect = sqd.get("_fade_rect")
	if fade != null:
		fade.color.a = 0.0
	sqd.guest_stalker.set_physics_process(false)
	sqd.guest_stalker.visible = false
	player.call("equip_flashlight", true)
	var esc: Node = cap.get("escape")
	var chouse: Node = cap.get("house")
	var pa: AABB = esc.call("_world_aabb", chouse.get("patio_aabb"))
	var gate_y: float = (cap.get("gate_pos") as Vector3).y
	var car: Vector3 = esc.get("_car_spot")
	var cdir: Vector3 = esc.get("_car_dir")
	say("FLOORSCAN plot=%s gate_y=%.2f car=%s dir=%s" % [str(pa), gate_y, str(car.snapped(Vector3(0.1, 0.1, 0.1))), str(cdir.snapped(Vector3(0.01, 0.01, 0.01)))])
	var space: PhysicsDirectSpaceState3D = (player as Node3D).get_world_3d().direct_space_state
	var ex: Array[RID] = []
	if player is CollisionObject3D:
		ex.append((player as CollisionObject3D).get_rid())
	_scan_floor_region("plot", space, ex, pa.position.x, pa.end.x, pa.position.z, pa.end.z, 0.5, gate_y + 1.5, gate_y - 1.2, false)
	_scan_floor_region("ring", space, ex, pa.position.x - 18.0, pa.end.x + 18.0, pa.position.z - 18.0, pa.end.z + 18.0, 1.2, gate_y + 1.5, gate_y - 1.2, true, pa)
	var t0: Vector3 = car - cdir * 25.0
	var t1: Vector3 = car + cdir * 100.0
	_scan_floor_region("track", space, ex, minf(t0.x, t1.x) - 3.0, maxf(t0.x, t1.x) + 3.0,
			minf(t0.z, t1.z) - 3.0, maxf(t0.z, t1.z) + 3.0, 1.2, gate_y + 1.5, gate_y - 1.2,
			false, AABB(), t0, t1, Vector3(-cdir.z, 0.0, cdir.x))
	get_tree().quit()


func _scan_floor_region(tag: String, space: PhysicsDirectSpaceState3D, ex: Array[RID], x0: float, x1: float,
		z0: float, z1: float, step: float, hi: float, lo: float, skip_plot: bool, plot := AABB(),
		t0 := Vector3.INF, t1 := Vector3.INF, side := Vector3.ZERO) -> void:
	var holes: Dictionary[Vector2i, Vector3] = {}
	var bins := {}
	var samples := 0
	var nx := int(ceil((x1 - x0) / step))
	var nz := int(ceil((z1 - z0) / step))
	var tdir: Vector3 = (t1 - t0).normalized() if t0 != Vector3.INF else Vector3.ZERO
	var tlen: float = t0.distance_to(t1) if t0 != Vector3.INF else 0.0
	for ix in nx + 1:
		for iz in nz + 1:
			var px: float = x0 + float(ix) * step
			var pz: float = z0 + float(iz) * step
			if skip_plot and px >= plot.position.x and px <= plot.end.x and pz >= plot.position.z and pz <= plot.end.z:
				continue
			if t0 != Vector3.INF:
				var rel := Vector3(px - t0.x, 0.0, pz - t0.z)
				var along: float = rel.dot(tdir)
				if along < 0.0 or along > tlen or absf(rel.dot(side)) > 3.0:
					continue
			samples += 1
			var rq := PhysicsRayQueryParameters3D.create(Vector3(px, hi, pz), Vector3(px, lo, pz), 1)
			rq.exclude = ex
			if space.intersect_ray(rq).is_empty():
				var hp := Vector3(px, 0.0, pz)
				holes[Vector2i(ix, iz)] = hp
				var bin := Vector2i(floori(px / 4.0), floori(pz / 4.0))
				bins[bin] = int(bins.get(bin, 0)) + 1
	say("FLOORSCAN %s samples=%d holes=%d bins=%d" % [tag, samples, holes.size(), bins.size()])
	# deep ray under a spread of holes: if a collider sits lower (pool bottom, cellar floor) it is a designed pit,
	# if there is nothing at all it is a real fall-through
	var hole_list: Array[Vector3] = holes.values()
	for i in hole_list.size():
		var hp: Vector3 = hole_list[i]
		var deep := PhysicsRayQueryParameters3D.create(Vector3(hp.x, hi, hp.z), Vector3(hp.x, lo - 5.0, hp.z), 1)
		deep.exclude = ex
		var dh := space.intersect_ray(deep)
		var info := "none"
		if not dh.is_empty():
			var co: Object = dh.collider
			info = "%s@y%.1f" % [co.name if co is Node else "?", (dh.position as Vector3).y]
		if info == "none":
			say("FLOORSCAN %s VOID at (%.1f,%.1f) - nothing below" % [tag, hp.x, hp.z])
	for b in bins:
		say("FLOORSCAN %s bin=%s n=%d" % [tag, str(b), int(bins[b])])


## Argon's dressing in the captive house: the bathroom curtains / clothes and the stair rail sections.
func run_argonshots() -> void:
	_shot_prefix = "arg_"
	await get_tree().create_timer(4.0).timeout
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(4.0).timeout
	var fade: ColorRect = sqd.get("_fade_rect")
	if fade != null:
		fade.color.a = 0.0
	sqd.guest_stalker.visible = false
	sqd.guest_stalker.set_physics_process(false)
	var cam := Camera3D.new()
	cam.fov = 80.0
	get_tree().root.add_child(cam)
	cam.make_current()
	var lamp := OmniLight3D.new()
	lamp.omni_range = 6.0
	lamp.light_energy = 1.2
	cam.add_child(lamp)
	var o := Vector3(400, 0, 0)
	for spec in [["gf_bath", Vector3(-46.5, 0.8, -130.3), [Vector3(1.6, 0.9, 1.4), Vector3(-1.4, 0.9, 1.4), Vector3(1.6, 0.9, -1.4)]],
			["uf_bath", Vector3(-30.3, 4.4, -136.8), [Vector3(1.4, 0.9, 1.2), Vector3(-1.4, 0.9, 1.2), Vector3(1.4, 0.9, -1.2)]],
			["gf_rail", Vector3(-30.46, 1.0, -127.47), [Vector3(0.0, 0.6, 2.2), Vector3(0.0, 0.6, -2.2)]],
			["cellar_rail", Vector3(-35.6, -1.0, -127.33), [Vector3(0.0, 0.5, 2.0), Vector3(0.0, 0.5, -2.0)]]]:
		var target: Vector3 = o + (spec[1] as Vector3)
		var k := 0
		for off in spec[2]:
			cam.global_position = target + (off as Vector3)
			cam.look_at(target, Vector3.UP)
			k += 1
			await get_tree().create_timer(0.3).timeout
			await shot("%s_%d" % [spec[0], k])
	get_tree().quit()


## Decal placement and basement baluster review with a free camera and no HUD.
func run_decalshots() -> void:
	_shot_prefix = "decal_"
	await get_tree().create_timer(4.0).timeout
	A11y.reduce_gore = false   # review every decal texture; production still honors the saved accessibility setting.
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(4.0).timeout
	var decal_house: Node3D = cap.get("house") as Node3D
	if decal_house != null:
		var decals: Array[Node] = decal_house.find_children("*", "Decal", true, false)
		say("DECAL REVIEW count=%d" % decals.size())
		for decal_node: Node in decals:
			var decal: Decal = decal_node as Decal
			say("DECAL %s at=%s texture=%s" % [decal.name, str(decal.global_position.snapped(Vector3.ONE * 0.01)), decal.texture_albedo.resource_path if decal.texture_albedo != null else "missing"])
		for mesh: MeshInstance3D in decal_house.find_children("*", "MeshInstance3D", true, false):
			if String(mesh.name).to_lower().contains("ventana"):
				var bounds: AABB = mesh.global_transform * mesh.get_aabb()
				say("WINDOW %s bounds=%s" % [mesh.name, str(bounds)])
	var fade: ColorRect = sqd.get("_fade_rect")
	if fade != null:
		fade.color.a = 0.0
	sqd.guest_stalker.visible = false
	sqd.guest_stalker.set_physics_process(false)
	player.set_physics_process(false)
	var voice: AudioStreamPlayer = sqd.get("_audio_dialogue") as AudioStreamPlayer
	if voice != null:
		voice.stop()
	for layer: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var cam := Camera3D.new()
	cam.fov = 68.0
	cam.near = 0.03
	get_tree().root.add_child(cam)
	cam.make_current()
	var lamp := OmniLight3D.new()
	lamp.omni_range = 6.0
	lamp.light_energy = 1.2
	cam.add_child(lamp)
	var shots: Array = [
		["trail", Vector3(365.4, 2.2, -128.3), Vector3(365.4, -0.16, -128.3)],
		["door_hand", Vector3(369.8, 0.94, -127.42), Vector3(368.85, 0.94, -127.42)],
		["rail_hand", Vector3(369.8, 0.18, -127.42), Vector3(368.85, 0.18, -127.42)],
		["grime_ground", Vector3(363.94, 2.3, -136.0), Vector3(363.94, -0.16, -136.0)],
		["grime_cellar", Vector3(367.0, -2.1, -130.5), Vector3(365.5, -3.75, -132.0)],
	]
	for spec in shots:
		var camera_position: Vector3 = spec[1]
		var target: Vector3 = spec[2]
		cam.global_position = camera_position
		var view_up: Vector3 = Vector3.FORWARD if absf((target - camera_position).normalized().dot(Vector3.UP)) > 0.98 else Vector3.UP
		cam.look_at(target, view_up)
		await get_tree().create_timer(0.3).timeout
		await shot(String(spec[0]))
	# Landing side, about 1.5 m back from the bars and at the player's eye height.
	cam.global_position = Vector3(364.4, 0.05, -125.83)
	cam.look_at(Vector3(364.4, -0.95, -127.33), Vector3.UP)
	await get_tree().create_timer(0.3).timeout
	await shot("cellar_rail_check")
	cam.global_position = Vector3(364.4, 0.05, -128.83)
	cam.look_at(Vector3(364.4, -0.98, -127.33), Vector3.UP)
	await get_tree().create_timer(0.3).timeout
	await shot("cellar_rail_reverse")
	get_tree().quit()


## The held-pose release: his left hand's path per frame when he stands up from the sofa (a snap = one big jump).
func run_posefade() -> void:
	await get_tree().create_timer(4.0).timeout
	sqd.call("_uncle_sit_on_sofa", false)
	await get_tree().create_timer(3.0).timeout
	var sk: Skeleton3D = sqd.get("_uncle_skeleton")
	var att := BoneAttachment3D.new()
	att.bone_name = "mixamorig_LeftHand"
	sk.add_child(att)
	await get_tree().process_frame
	await get_tree().process_frame
	var prev := att.global_position
	sqd.call("_reset_uncle_skeletal_pose", not ("nofade" in OS.get_cmdline_user_args()))
	sqd.call("_play_uncle_anim", "guest_idle", 0.2)
	var steps: Array[String] = []
	var worst := 0.0
	for i in 30:
		await get_tree().process_frame
		var p := att.global_position
		var d := p.distance_to(prev)
		worst = maxf(worst, d)
		steps.append("%.3f" % d)
		prev = p
	say("POSE hand moves per frame (m): %s  worst=%.3f" % [", ".join(steps), worst])
	get_tree().quit()


## Sleep → blackout → wake-up on its own (the full run stalled at the wake-up, 17 Nov).
func run_wake() -> void:
	await get_tree().create_timer(4.0).timeout
	var stages: Dictionary = (sqd.get_script() as GDScript).get_script_constant_map()["StoryStage"]
	sqd.set("current_stage", int(stages["UPSTAIRS_STARTLE"]))
	player.global_position = Vector3(4.55, 4.0, -2.8)
	sqd.call("_on_player_sleep")
	for i in 70:
		await get_tree().create_timer(1.0, true, false, true).timeout
		var seq: Node = sqd.get("_sleep_seq")
		var tw := get_tree().get_processed_tweens()
		say("WAKE t=%d paused=%s lock=%s pos=%s stage=%d seq=%s tweens=%d torch=%s" % [i, str(get_tree().paused), str(player.get("cine_lock")), str(player.global_position.snapped(Vector3.ONE * 0.01)), int(sqd.get("current_stage")), str(seq != null and is_instance_valid(seq)), tw.size(), str(sqd.flashlight_pickup_interactable.get_meta("enabled", false))])
		if bool(sqd.flashlight_pickup_interactable.get_meta("enabled", false)) and not bool(player.get("cine_lock")):
			say("WAKE done at t=%d" % i)
			break
	get_tree().quit()


## The upstairs hall before the blackout (it read as a flat white wash) and the cellar shoes.
func run_hallshots() -> void:
	_shot_prefix = "hall_"
	await get_tree().create_timer(5.0).timeout
	player.set_physics_process(false)
	await _place_and_shot(Vector3(4.6, 4.05, -3.2), Vector3(5.2, 5.4, -9.6), "hall_toward_uncle", 6)
	await _place_and_shot(Vector3(5.3, 4.05, -6.0), Vector3(4.2, 5.0, -1.8), "hall_toward_front", 6)
	get_tree().quit()


func run_printcost() -> void:
	await get_tree().create_timer(5.0).timeout
	var line := "x".repeat(200)
	for k in 5:
		var t0 := Time.get_ticks_usec()
		print("[PROBE] ", line)
		var t1 := Time.get_ticks_usec()
		await get_tree().process_frame
		var t2 := Time.get_ticks_usec()
		await get_tree().process_frame
		var t3 := Time.get_ticks_usec()
		await get_tree().process_frame
		var t4 := Time.get_ticks_usec()
		say("PRINT cost=%.2f ms frames after: %.1f %.1f %.1f ms" % [(t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0, (t4 - t3) / 1000.0])
		await get_tree().create_timer(0.7).timeout
	var r: Array = await _spikes(5.0)
	say("PRINT idle 5 s, no prints: spikes=%d worst=%.0f" % [r[0], r[1]])
	get_tree().quit()


func run_spikehunt() -> void:
	await get_tree().create_timer(6.0).timeout
	var base: Array = await _spikes(5.0)
	say("SPIKE baseline spikes=%d worst=%.0f ms" % [base[0], base[1]])
	var cands: Array[Node] = []
	for c in get_tree().root.get_children():
		if c != self and c.name != "C1Harness":
			cands.append(c)
	var house := get_tree().root.find_child("House", true, false)
	if house != null:
		for c in house.get_children():
			cands.append(c)
	for c in cands:
		if c == player:
			continue
		var pm := c.process_mode
		c.process_mode = Node.PROCESS_MODE_DISABLED
		var r: Array = await _spikes(3.0)
		c.process_mode = pm
		if int(r[0]) <= 1 or float(r[1]) < float(base[1]) * 0.6:
			say("SPIKE without %s: spikes=%d worst=%.0f ms  <-- suspect" % [c.get_path(), r[0], r[1]])
		else:
			say("SPIKE without %s: spikes=%d worst=%.0f" % [c.name, r[0], r[1]])
	get_tree().quit()


## Draw-call census outside the house (the arrival stutter): visible mesh surfaces grouped by their owner under the
## scene root, nearest first, and how many cast shadows.
func run_census() -> void:
	await get_tree().create_timer(6.0).timeout
	var cam := get_viewport().get_camera_3d()
	var groups := {}
	var total := 0
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var d := gi.global_position.distance_to(cam.global_position)
		if gi.visibility_range_end > 0.0 and d > gi.visibility_range_end:
			continue
		var surf := 1
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			surf = (gi as MeshInstance3D).mesh.get_surface_count()
		var key := ""
		var p: Node = gi
		var chain: Array[String] = []
		while p != null and p != get_tree().root:
			chain.push_front(String(p.name))
			p = p.get_parent()
		key = "/".join(chain.slice(0, mini(3, chain.size())))
		var g: Array = groups.get(key, [0, 0, 0])
		g[0] += surf
		g[1] += surf if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else 0
		g[2] += 1
		groups[key] = g
		total += surf
	var keys := groups.keys()
	keys.sort_custom(func(a, b) -> bool: return int(groups[a][0]) > int(groups[b][0]))
	say("CENSUS total surfaces=%d draws_now=%d" % [total, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	for k in keys.slice(0, 30):
		say("CENSUS %5d surf %5d shadow %4d nodes  %s" % [groups[k][0], groups[k][1], groups[k][2], k])
	for n in get_tree().root.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if l.is_visible_in_tree() and l.light_energy > 0.0 and l.shadow_enabled:
			say("CENSUS shadow light %s %s e=%.2f at %s dist=%.1f" % [l.get_class(), l.name, l.light_energy, str(l.global_position.snapped(Vector3.ONE * 0.1)), l.global_position.distance_to(cam.global_position)])
	var t0 := Time.get_ticks_usec()
	for i in 30:
		await get_tree().process_frame
	say("CENSUS 30 frames avg %.1f ms (cam %s)" % [(Time.get_ticks_usec() - t0) / 30000.0, str(cam.global_position.snapped(Vector3.ONE * 0.1))])
	for n in get_tree().root.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if not (l is DirectionalLight3D):
			l.set_meta("_cs", l.shadow_enabled)
			l.shadow_enabled = false
	t0 = Time.get_ticks_usec()
	for i in 30:
		await get_tree().process_frame
	say("CENSUS 30 frames, no local shadows: avg %.1f ms draws=%d" % [(Time.get_ticks_usec() - t0) / 30000.0, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	var hm := get_tree().root.find_child("HouseModel", true, false)
	var hidden := 0
	for n in hm.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		var bb := gi.get_aabb()
		if gi.visible and maxf(bb.size.x, maxf(bb.size.y, bb.size.z)) < 2.2:
			gi.visible = false
			hidden += 1
	t0 = Time.get_ticks_usec()
	for i in 30:
		await get_tree().process_frame
	say("CENSUS 30 frames, small props hidden (%d): avg %.1f ms draws=%d" % [hidden, (Time.get_ticks_usec() - t0) / 30000.0, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	get_tree().quit()


## [priority 18 Nov, task 3] the same census at the three places the review names, AFTER the async static batch and the
## perf tuner have both run (run_census waits 6 s and so only sees the pre-batch geometry). Draws and a timed average
## come from the renderer; surfaces/shadows counted are the in-tree, in-range ones the renderer can still pick.
func run_census3() -> void:
	await get_tree().create_timer(45.0).timeout
	say("CENSUS3 waited 45 s for static batch + perf tuner")
	player.set_physics_process(false)
	var spots: Array = [
		["driveway", Vector3(0.5, 0.5, 3.0), Vector3(2.0, 1.4, -1.5)],
		["dining", Vector3(6.4, 0.65, -4.6), Vector3(8.6, 1.0, -6.9)],
		["upstairs_hall", Vector3(5.48, 4.0, -8.13), Vector3(5.0, 4.6, -5.0)],
	]
	for s in spots:
		var pos: Vector3 = s[1]
		var look: Vector3 = s[2]
		for i in 16:
			player.global_position = pos
			player.velocity = Vector3.ZERO
			look_at_point(look)
			await get_tree().process_frame
		await get_tree().create_timer(0.6).timeout
		await _census3_spot(String(s[0]))
	get_tree().quit()


func _census3_spot(tag: String) -> void:
	var cam := get_viewport().get_camera_3d()
	var meshes := 0
	var surfaces := 0
	var shadow_meshes := 0
	var shadow_surfaces := 0
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var d := gi.global_position.distance_to(cam.global_position)
		if gi.visibility_range_end > 0.0 and d > gi.visibility_range_end:
			continue
		var surf := 1
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			surf = (gi as MeshInstance3D).mesh.get_surface_count()
		meshes += 1
		surfaces += surf
		if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shadow_meshes += 1
			shadow_surfaces += surf
	var lights := 0
	var in15 := 0
	var nearest := 999.0
	var nearest_name := "-"
	var near_lines: Array[String] = []
	for n in get_tree().root.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if not l.is_visible_in_tree() or l.light_energy <= 0.0 or not l.shadow_enabled:
			continue
		lights += 1
		var dl := l.global_position.distance_to(cam.global_position)
		if dl < nearest:
			nearest = dl
			nearest_name = String(l.name)
		if dl <= 15.0:
			in15 += 1
			near_lines.append("%s %.1fm e=%.2f" % [l.name, dl, l.light_energy])
	var t0 := Time.get_ticks_usec()
	var worst := 0.0
	var last := t0
	for i in 30:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
	var avg := (Time.get_ticks_usec() - t0) / 30000.0
	say("CENSUS3 %s draws=%d ms avg=%.1f worst=%.1f meshes=%d surfaces=%d shadow_meshes=%d shadow_surfaces=%d shadow_lights=%d within15m=%d nearest=%.1fm %s" % [tag, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), avg, worst, meshes, surfaces, shadow_meshes, shadow_surfaces, lights, in15, nearest, nearest_name])
	for l in near_lines:
		say("CENSUS3 %s shadow light %s" % [tag, l])
	await shot("c3_" + tag)



## The upstairs startle: Chachu's walk back to his room (the path, doors, never through a wall) and how he lies in bed.
func run_startle() -> void:
	_shot_prefix = "stl_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	var stages: Dictionary = (sqd.get_script() as GDScript).get_script_constant_map()["StoryStage"]
	sqd.set("current_stage", int(stages["OVEN_RETRIEVED"]))
	player.global_position = Vector3(5.48, 4.0, -8.13) if "inhall" in OS.get_cmdline_user_args() else Vector3(4.7, 4.1, -1.6)
	await get_tree().create_timer(0.5).timeout
	sqd.call("_trigger_upstairs_startle")
	await get_tree().create_timer(2.0).timeout
	await shot("face")
	await get_tree().create_timer(9.0).timeout   # the lines, then the walk starts
	var u: Node3D = sqd.get("uncle_actor")
	var cam := Camera3D.new()
	cam.fov = 95.0
	get_tree().root.add_child(cam)
	for i in 14:
		await get_tree().create_timer(1.0).timeout
		var cols: Array[String] = []
		for co in u.find_children("*", "CollisionObject3D", true, false):
			cols.append("%s:%d" % [co.name, (co as CollisionObject3D).collision_layer])
		say("STL t=%d uncle=%s player=%s cols=%s" % [i, str(u.global_position), str(player.global_position.snapped(Vector3.ONE * 0.01)), str(cols)])
		if i % 2 == 0:
			cam.make_current()
			cam.global_position = u.global_position + Vector3(0.0, 2.15, 0.6)
			cam.look_at(u.global_position + Vector3(0, 0.3, 0), Vector3.UP)
			await shot("walk_%d" % i)
	await get_tree().create_timer(2.0).timeout
	cam.global_position = Vector3(6.9, 6.1, -9.9)
	cam.look_at(Vector3(5.9, 4.6, -11.8), Vector3.UP)
	await shot("in_bed")
	say("STL end uncle=%s" % str(u.global_position))
	get_tree().quit()


## The pickup card (Wire cutters / Brass padlock key showed an empty black panel in the full run) and the dash flag.
func run_inspect() -> void:
	_shot_prefix = "ins_"
	await get_tree().create_timer(4.0).timeout
	for id in ["cutters", "key_padlock", "wrench"]:
		var card := (load("res://scripts/ui/item_inspect.gd") as GDScript).new() as CanvasLayer
		card.set("item_id", id)
		card.set("director", sqd)
		get_tree().root.add_child(card)
		await get_tree().create_timer(0.8, true, false, true).timeout
		var vp := card.find_children("*", "SubViewport", true, false)
		var info := "none"
		if not vp.is_empty():
			var sv := vp[0] as SubViewport
			var cam := sv.get_camera_3d()
			var meshes := sv.find_children("*", "MeshInstance3D", true, false)
			var aabb := AABB()
			for m in meshes:
				var mi := m as MeshInstance3D
				if mi.mesh != null:
					aabb = mi.global_transform * mi.get_aabb() if aabb.size == Vector3.ZERO else aabb.merge(mi.global_transform * mi.get_aabb())
			info = "size=%s cam=%s meshes=%d aabb=%s" % [str(sv.size), str(cam != null), meshes.size(), str(aabb)]
		say("INS %s %s" % [id, info])
		await shot("card_" + id)
		await get_tree().create_timer(2.0, true, false, true).timeout
	get_tree().quit()


## Voices off (the default): the words type out with ticks, per speaker; Urdu too; the Settings > Language page.
func run_typewriter() -> void:
	_shot_prefix = "tw_"
	A11y.voices_on = false
	await get_tree().create_timer(4.0).timeout
	var voice_bus := AudioServer.get_bus_index("Voice")
	say("TW voice bus muted=%s sub_lang(off)=%s" % [str(AudioServer.is_bus_mute(voice_bus)), I18N_PATH.sub_lang()])
	var lab: Label = sqd.get("_subtitle_text")
	for spec in [["en", "Chachu Nadeem", "Beta... you came. Come inside, quickly - the rain will soak you."],
			["en", "Noor", "Chachu? Is that you? Why is the door open?"],
			["ur", "Noor", "That door... was not there before."]]:
		A11y.subtitle_language = String(spec[0])
		A11y.ui_language = String(spec[0])
		sqd.call("show_subtitle", spec[1], spec[2], 4.5)
		var marks: Array[String] = []
		for t in [0.35, 0.9]:
			await get_tree().create_timer(t if marks.is_empty() else t - 0.35).timeout
			marks.append("%d/%d" % [lab.visible_characters, lab.get_total_character_count()])
			await shot("%s_%s_%d" % [spec[0], String(spec[1]).get_slice(" ", 0).to_lower(), marks.size()])
		await get_tree().create_timer(2.6).timeout
		var ticks := lab.get_node_or_null("TypeTicks") != null
		say("TW %s %s reveal=%s end=%d ticks=%s" % [spec[0], spec[1], ",".join(marks), lab.visible_characters, str(ticks)])
	A11y.subtitle_language = "en"
	A11y.ui_language = "en"
	var s: Control = (load("res://scripts/ui/settings_menu.gd") as GDScript).new()
	get_tree().root.add_child(s)
	s.call("show_menu")
	await get_tree().process_frame
	s.call("_select_tab", 5)
	await get_tree().create_timer(0.6).timeout
	await shot("settings_language")
	A11y.voices_on = true
	say("TW voices on: bus muted=%s" % str(AudioServer.is_bus_mute(voice_bus)))
	get_tree().quit()


## Polish batch 1: Chachu's head follows you, the torch beam (pattern + dust), the shared trauma shake.
func run_polish1() -> void:
	_shot_prefix = "pol_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(3.0).timeout
	var fade: ColorRect = sqd.get("_fade_rect")
	if fade != null:
		fade.color.a = 0.0
	var g: Node3D = sqd.guest_stalker
	g.set_physics_process(false)
	player.set_physics_process(false)
	player.call("equip_flashlight", true)
	# outside on the open track by the car: Chachu 3 m off, facing along the track; the player off his left shoulder
	var esc: Node = cap.get("escape")
	var cs: Vector3 = esc.get("_car_spot")
	var cdir: Vector3 = esc.get("_car_dir")
	var side := Vector3(-cdir.z, 0, cdir.x)
	var gpos := cs - cdir * 7.0
	var a := cs - cdir * 12.0
	g.global_position = gpos
	g.visible = true
	g.look_at(gpos + cdir, Vector3.UP)
	var fwd := cdir
	var ppos := gpos + cdir * 2.4 - side * 2.0
	var hl := g.find_child("HeadLook", true, false)
	say("POL headlook=%s guest=%s" % [str(hl != null), str(gpos)])
	await _place_and_shot(ppos + Vector3(0, 0.6, 0), gpos + Vector3(0, 1.5, 0), "head_off", 6)
	if hl != null:
		hl.set("target", player.get_node("Head/Camera3D").global_position)
		hl.set("want", 1.0)
	await get_tree().create_timer(1.2).timeout
	await _place_and_shot(ppos + Vector3(0, 0.6, 0), gpos + Vector3(0, 1.5, 0), "head_on", 6)
	# the torch on a wall in the dark
	g.visible = false
	await _place_and_shot(a + Vector3(0, 0.6, 0), a + fwd * 3.0 + Vector3(0, 1.0, 0), "torch", 8)
	await get_tree().create_timer(1.5).timeout
	await shot("torch_dust")
	# the shake
	var cam := get_viewport().get_camera_3d()
	CameraShake.add(player, 0.8)
	var mx := 0.0
	for i in 40:
		await get_tree().process_frame
		mx = maxf(mx, absf(cam.h_offset))
	await get_tree().create_timer(1.5).timeout
	say("POL shake max h_offset=%.4f after=%.4f roll=%.4f" % [mx, cam.h_offset, cam.rotation.z])
	get_tree().quit()


func run_escape() -> void:
	_shot_prefix = "esc_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(1.5).timeout
	var esc: Node = cap.get("escape")
	sqd.guest_stalker.set_physics_process(false)
	sqd.guest_stalker.visible = false
	player.set_physics_process(false)
	player.call("equip_flashlight", true)
	var spots: Array = esc.get("spots")
	var placed: Dictionary = esc.get("placed")
	var ys := {}
	for c in ((cap.get("house") as Node).get("reachable") as Array):
		var k := snappedf((c as Vector3).y, 1.0)
		ys[k] = int(ys.get(k, 0)) + 1
	say("ESC floors=%s" % str(ys))
	for n in (cap.get("house") as Node).find_children("Escalera*", "MeshInstance3D", true, false):
		var bb: AABB = (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()
		say("ESC stairs %s %s" % [n.name, str(bb)])
	say("ESC spots=%d containers=%d placed=%d" % [spots.size(), (esc.get("containers") as Dictionary).size(), placed.size()])
	var shown := 0
	for id in placed:
		var sp: Dictionary = spots[int(placed[id].spot)]
		say("ESC item %s -> %s %s at %s" % [id, sp.type, String((sp.mesh as Node).name), str((sp.pos as Vector3).snapped(Vector3(0.1, 0.1, 0.1)))])
		if sp.type == "surface" and shown < 3:
			shown += 1
			var st: Vector3 = sp.stand
			await _place_and_shot(st + Vector3(0, 0.6, 0), sp.pos, "item_" + id, 6)
	var dp: Vector3 = esc.get("_door_pos")
	var pl: Node3D = esc.get("_door_planks")
	for c in pl.get_children():
		say("ESC plank %s vis=%s" % [str((c as Node3D).global_position), str((c as Node3D).is_visible_in_tree())])
	var dl: Node3D = esc.get("_door_leaf")
	say("ESC door_pos=%s leaf=%s" % [str(dp), str(dl.global_position) if dl != null else "-"])
	await _place_and_shot(dp + Vector3(2.2, 0.6, 0.6), dp + Vector3(0, 1.0, 0), "side_door", 6)
	var gp: Vector3 = cap.get("gate_pos")
	await _place_and_shot(gp - (cap.get("gate_outward") as Vector3) * 4.0 + Vector3(0, 0.6, 0), gp + (cap.get("gate_outward") as Vector3) * 2.0 + Vector3(0, 1.2, 0), "gate_wall", 6)
	var csp: Vector3 = esc.get("_car_spot")
	say("ESC car spot=%s dir=%s" % [str(csp), str(esc.get("_car_dir"))])
	if csp != Vector3.INF:
		var cdir: Vector3 = esc.get("_car_dir")
		await _place_and_shot(csp - cdir * 4.5 + Vector3(-cdir.z, 0, cdir.x) * 2.5 + Vector3(0, 0.6, 0), csp + cdir * 4.0 + Vector3(0, 1.0, 0), "car", 6)
	var cs: int = int((esc.get("chest_state") as Dictionary).spot)
	if cs >= 0:
		await _place_and_shot((spots[cs].stand as Vector3) + Vector3(0, 0.6, 0), spots[cs].pos, "chest", 6)
	var inv: Node = sqd.get("inventory")
	for id in ["cutters", "wrench", "crowbar", "shotgun", "gunpowder", "casings", "key_iron", "key_padlock"]:
		inv.call("add", id, 2 if id == "casings" else 1)
	var menu: Node = sqd.get_node("InventoryMenu")
	await get_tree().create_timer(0.6).timeout
	menu.call("open")
	await get_tree().create_timer(0.8).timeout
	await shot("menu")
	say("ESC combine -> %s" % String(inv.call("combine", "gunpowder", "casings")))
	say("ESC inv=%s" % str(inv.call("ids")))
	menu.call("_refresh")
	await get_tree().create_timer(0.4).timeout
	await shot("menu_after_combine")
	menu.call("close")
	say("ESC gate opened=%s" % str(esc.call("try_gate")))
	esc.call("_use_door")
	say("ESC door=%s" % str(esc.get("door_state")))
	inv.call("add", "key_car")
	inv.call("add", "tire_iron")
	for k in 3:
		esc.call("_use_car")
	say("ESC car=%s" % str(esc.get("car_state")))
	esc.call("_use_car")
	await get_tree().create_timer(16.0).timeout
	say("ESC after start: gone=%s game_ended=%s" % [str((esc.get("car_state") as Dictionary).gone), str(sqd.game_ended)])
	var saved: Dictionary = esc.call("capture")
	say("ESC capture keys=%s seed=%d" % [str(saved.keys()), int(saved.seed)])
	get_tree().quit()

## Far-object artefacts: the street at Low (strong PSX) and Ultra, same views.
func run_farlines() -> void:
	_shot_prefix = "far_"
	player.set_physics_process(false)
	await get_tree().create_timer(4.0).timeout
	var G: GDScript = load("res://scripts/systems/graphics_settings.gd")
	for pr in [0, 3]:
		G.call("set_option", "preset", pr, get_tree())
		await get_tree().create_timer(0.5).timeout
		await _place_and_shot(Vector3(2.0, 0.6, 12.0), Vector3(-30.0, 3.0, 20.0), "p%d_street_w" % pr, 8)
		await _place_and_shot(Vector3(2.0, 0.6, 12.0), Vector3(40.0, 3.0, 20.0), "p%d_street_e" % pr, 8)
		await _place_and_shot(Vector3(6.0, 0.6, -2.0), Vector3(6.0, 2.0, -12.0), "p%d_house_near" % pr, 8)
	G.call("set_option", "preset", 2, get_tree())
	get_tree().quit()

## Height maps of the captive house between storeys, to find the staircases.
## Flood coverage per storey at the game's 0.6 m grid vs a fine 0.3 m grid (missed rooms show as a big ratio gap).
func run_floodcmp() -> void:
	await get_tree().create_timer(4.0).timeout
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.call("_build_house")
	for i in 3:
		await get_tree().physics_frame
	var house: Node = cap.get("house")
	var hint: Vector3 = house.call("spawn_point_world")
	var hb: AABB = house.get("house_aabb")
	var hw := AABB(house.call("to_world", hb.position), hb.size)
	for st in [0.6, 0.3]:
		var cells: Array = house.call("flood", hint, 60000, st)
		var per := {}
		for c in cells:
			var v: Vector3 = c
			if not hw.has_point(Vector3(v.x, hw.get_center().y, v.z)):
				continue
			var k := snappedf(v.y, 1.0)
			per[k] = float(per.get(k, 0.0)) + st * st
		say("FLOOD step=%.1f area m2 per storey (inside house) %s" % [st, str(per)])
		if st < 0.5:
			# where the fine grid reaches but the coarse does not: print clusters
			pass
	say("[C1-RESULT] failures=0")
	get_tree().quit()


func run_cstairs() -> void:
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	var house: Node3D = cap.get("house")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var hb: AABB = house.get("house_aabb")
	hb.position = house.call("to_world", hb.position)
	var space := player.get_world_3d().direct_space_state
	for zz in [-127.3, -126.7, -126.1]:
		var l1 := ""
		var l2 := ""
		var xx := 363.0
		while xx < 372.0:
			var r1 := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(xx, 3.6, zz), Vector3(xx, -0.8, zz), 1))
			var r2 := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(xx, -0.35, zz), Vector3(xx, -4.5, zz), 1))
			l1 += "%6.2f" % ((r1.position as Vector3).y if not r1.is_empty() else 99.0)
			l2 += "%6.2f" % ((r2.position as Vector3).y if not r2.is_empty() else 99.0)
			xx += 0.5
		say("PROFILE z=%.1f up  : %s" % [zz, l1])
		say("PROFILE z=%.1f down: %s" % [zz, l2])
	house.call("_build_stair_ramps") if house.get_node_or_null("StairRamps") == null else null
	await get_tree().physics_frame
	var bf: Array = house.call("flood", Vector3(369.6, -3.5, -125.6), 3000)
	var top := -99.0
	var near_ramp: Array = []
	for c in bf:
		top = maxf(top, (c as Vector3).y)
		if absf((c as Vector3).z + 126.7) < 1.0 and (c as Vector3).x > 363.0 and (c as Vector3).x < 371.0:
			near_ramp.append((c as Vector3).snapped(Vector3(0.1, 0.1, 0.1)))
	say("BASEMENT flood cells=%d top_y=%.2f ramp-side cells=%s" % [bf.size(), top, str(near_ramp.slice(0, 30))])
	for xx in [364.5, 365.5, 366.5, 367.5, 368.5, 369.5, 370.0]:
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(xx, 0.5, -126.7), Vector3(xx, -4.5, -126.7), 1))
		say("RAMP x=%.1f first hit y=%s col=%s" % [xx, str((r.position as Vector3).y) if not r.is_empty() else "-", str(r.collider.name) if not r.is_empty() else "-"])
	var sb := house.get_node_or_null("StairRamps")
	if sb != null:
		sb.free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var up := ""
	var dn := ""
	var x2 := 363.5
	while x2 < 371.6:
		var mx := -99.0
		var mx2 := -99.0
		for zz in [-127.2, -126.7, -126.2]:
			var r1 := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x2, 3.6, zz), Vector3(x2, -0.8, zz), 1))
			var r2 := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x2, -0.1, zz), Vector3(x2, -4.5, zz), 1))
			if not r1.is_empty(): mx = maxf(mx, (r1.position as Vector3).y)
			if not r2.is_empty(): mx2 = maxf(mx2, (r2.position as Vector3).y)
		up += "%.1f:%.2f " % [x2, mx]
		dn += "%.1f:%.2f " % [x2, mx2]
		x2 += 0.1
	say("FINE up %s" % up)
	say("FINE dn %s" % dn)
	if true:
		get_tree().quit()
		return
	player.set_physics_process(false)
	_shot_prefix = "cst_"
	await _place_and_shot(Vector3(363.4, -0.19 + 0.6, -126.7), Vector3(368.0, -2.0, -126.7), "basement_top", 8)
	await _place_and_shot(Vector3(366.0, -1.06 + 0.6, -126.7), Vector3(363.0, 0.4, -126.7), "basement_up", 8)
	for yy in [-0.6, -0.2, 0.3, 0.9, 1.5]:
		var hits := ""
		for xx in [364.6, 364.9, 365.2, 365.5, 365.8]:
			var pq := PhysicsShapeQueryParameters3D.new()
			var sp := SphereShape3D.new()
			sp.radius = 0.12
			pq.shape = sp
			pq.collision_mask = 1
			pq.transform = Transform3D(Basis.IDENTITY, Vector3(xx, yy, -126.7))
			var hh := space.intersect_shape(pq, 4)
			hits += " %.1f:%s" % [xx, ",".join(hh.map(func(h): return String((h.collider as Node).name)))]
		say("SOLID y=%.1f%s" % [yy, hits])
	if true:
		get_tree().quit()
		return
	for band in [[3.15, -0.6, 0.0, "UP"], [-0.45, -4.2, -3.9, "DOWN"]]:
		say("== %s  x %.1f..%.1f  z %.1f..%.1f" % [band[3], hb.position.x, hb.end.x, hb.position.z, hb.end.z])
		var z := hb.position.z
		while z < hb.end.z:
			var line := ""
			var x := hb.position.x
			while x < hb.end.x:
				var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, band[0], z), Vector3(x, band[1], z), 1))
				if r.is_empty():
					line += " "
				else:
					var h: float = (r.position as Vector3).y - float(band[2])
					line += "." if absf(h) < 0.25 else ("#" if absf(h) > 3.0 else str(clampi(int(absf(h) / 0.35), 1, 9)))
				x += 0.5
			say("%7.1f %s" % [z, line])
			z += 0.5
	get_tree().quit()

## Halloween pack pieces side by side (gate / fence / trees / stones) on the street, lit.
func run_kitpreview() -> void:
	_shot_prefix = "kit_"
	player.set_physics_process(false)
	await get_tree().create_timer(3.0).timeout
	var PK: GDScript = load("res://scripts/world/prop_kit.gd")
	var path := "res://assets/environment/halloween/halloween.fbx"
	var names := ["Fence_Metal", "Fence_Metal_01", "Fence_Metal_03", "Fence_Metal_04", "Fence_Metal_05", "Wall", "Fence", "Tree", "Tree_01", "Tree_02", "Tree_03", "Tree_04", "Stone", "Stone_03"]
	var x := -26.0
	for nm in names:
		var p: Node3D = PK.call("piece", path, [nm], 2.5 if not nm.begins_with("Tree") else 6.0)
		house.add_child(p)
		p.global_position = Vector3(x, 0.4, 30.0)
		var sz: Vector3 = p.get_meta("size", Vector3.ZERO)
		say("KIT %s size=%s" % [nm, str(sz.snapped(Vector3(0.01, 0.01, 0.01)))])
		x += 4.0
	var l := OmniLight3D.new()
	l.omni_range = 60.0
	l.light_energy = 3.0
	house.add_child(l)
	l.global_position = Vector3(0, 12, 22)
	await _place_and_shot(Vector3(-12.0, 1.0, 16.0), Vector3(-12.0, 1.5, 30.0), "left", 6)
	await _place_and_shot(Vector3(14.0, 1.0, 14.0), Vector3(14.0, 2.0, 30.0), "right", 6)
	get_tree().quit()

## Where the player gets out of the car: the lawn from standing height, several directions (grass must stay).
func run_lawn() -> void:
	_shot_prefix = "lawn_"
	player.set_physics_process(false)
	await get_tree().create_timer(5.0).timeout
	var car := house.get_node_or_null("CarModel") as Node3D
	var at := (car.global_position if car != null else Vector3(0, 0.4, 6)) + Vector3(-2.2, 0.6, 0)
	say("LAWN car=%s stand=%s" % [str(car.global_position if car != null else "-"), str(at)])
	var k := 0
	for d in [Vector3(1, -0.45, 0), Vector3(0, -0.45, -1), Vector3(-1, -0.45, 0), Vector3(0, -0.45, 1)]:
		await _place_and_shot(at, at + d * 4.0, "dir%d" % k, 8)
		k += 1
	get_tree().quit()


## The end of the intro drive: the colony road, the turn into the driveway, parking, getting out.
## The new opening at the petrol station: spawn, fuel, phone, pay (attendant), get in, pull out. Shots st_*.png
func run_station() -> void:
	_shot_prefix = "st_"
	var house := get_tree().root.find_child("House", true, false)
	var st: Node = null
	for i in 400:
		await get_tree().process_frame
		st = get_tree().root.find_child("StationOpening", true, false)
		if st != null and i > 60:
			break
	if st == null:
		say("FAILED: no StationOpening")
		get_tree().quit(1)
		return
	await shot("arrival_title")
	for k in 8:
		await get_tree().create_timer(4.0).timeout
		await shot("arrival_%d" % k)
		if player.is_physics_processing():
			break
	await get_tree().create_timer(3.0).timeout
	say("ST player=%s objective=%s" % [str(player.global_position.snapped(Vector3.ONE * 0.1)), sqd.get("_objective_source")])
	var vc := get_viewport().get_camera_3d()
	say("ST cam=%s at %s phys=%s input=%s player=%s" % [vc.get_path() if vc != null else "-", str(vc.global_position.snapped(Vector3.ONE * 0.1)) if vc != null else "-", str(player.is_physics_processing()), str(player.is_processing_input()), player.get_path()])
	await shot("spawn")
	# real-input check at the pump: what does the crosshair ray hit?
	var frq: Transform3D = st.get("frame")
	await walk_to(frq * Vector3(-2.3, 0.3, 1.2), 0.3)
	face(frq * Vector3(-1.2, 1.2, 1.2))
	await get_tree().physics_frame
	var ray := player.get("interact_ray") as RayCast3D
	ray.force_raycast_update()
	var col: Object = ray.get_collider()
	say("ST pump ray hit=%s at=%s prompt=%s player=%s" % [str(col.get("name") if col != null else "-"), str(ray.get_collision_point().snapped(Vector3.ONE * 0.01)) if col != null else "-", prompt_now(), str((frq.affine_inverse() * player.global_position).snapped(Vector3.ONE * 0.01))])
	var cam3 := player.get_node("Head/Camera3D") as Camera3D
	say("ST cam local=%s fwd=%s pump_ia local=%s" % [str((frq.affine_inverse() * cam3.global_position).snapped(Vector3.ONE * 0.01)), str((frq.basis.inverse() * -cam3.global_basis.z).snapped(Vector3.ONE * 0.01)), str((frq.affine_inverse() * (st.get("_pump_ia") as Node3D).global_position).snapped(Vector3.ONE * 0.01))])
	await shot("at_pump_real")
	player.rotation.y += PI * 0.5
	await shot("look_canopy")
	player.rotation.y += PI * 0.5
	await shot("look_shop")
	player.rotation.y -= PI
	st.call("_on_pump")
	await get_tree().create_timer(3.0).timeout
	await shot("filling")
	for mk in sqd.get_children():
		if mk.get_script() != null and String((mk.get_script() as Script).resource_path).ends_with("objective_marker.gd"):
			var tg = mk.get("_target")
			say("ST marker during fill -> %s at %s (player %s)" % [str(tg.get("name")) if tg != null else "-", str((tg as Node3D).global_position.snapped(Vector3.ONE * 0.1)) if tg != null else "-", str(player.global_position.snapped(Vector3.ONE * 0.1))])
	await get_tree().create_timer(9.0).timeout
	say("ST after fuel objective=%s" % sqd.get("_objective_source"))
	await shot("phone_banner")
	var phone := get_tree().root.find_child("PhoneUI", true, false)
	if phone != null:
		phone.call("open_app", "messages")
		await get_tree().create_timer(0.5).timeout
		await shot("phone_messages")
		phone.call("open_app", "map")
		await get_tree().create_timer(0.5).timeout
		await shot("phone_map")
		# a reply to Chacha, the real way (open the thread, tap a choice)
		phone.call("_open_thread", "chacha")
		await get_tree().create_timer(0.4).timeout
		var offers: Dictionary = phone.get("_reply_offers")
		if offers.has("chacha"):
			phone.call("_on_reply", "chacha", 0, int((offers["chacha"] as Dictionary)["version"]))
		await get_tree().create_timer(1.6).timeout
		await shot("phone_reply")
		var th: Dictionary = (phone.get("_threads") as Dictionary).get("chacha", {})
		var msgs: Array = th.get("msgs", [])
		say("ST phone chacha thread: %d messages, last=%s" % [msgs.size(), str(msgs[msgs.size() - 1]) if not msgs.is_empty() else "-"])
		phone.call("open_app", "map")
		await get_tree().create_timer(0.4).timeout
		await shot("phone_map2")
		phone.call("close_phone")
		phone.emit_signal("thread_read", "chacha")
		phone.emit_signal("thread_read", "ammi")
	else:
		say("ST no phone yet")
	await get_tree().create_timer(1.0).timeout
	say("ST objective=%s" % sqd.get("_objective_source"))
	# walk into the shop (teleport in front of the counter, facing it)
	var fr: Transform3D = st.get("frame")
	player.global_position = fr * Vector3(6.4, 0.3, -17.3)
	var look := fr.basis * Vector3(1, 0, 0)
	player.rotation.y = atan2(-look.x, -look.z)
	await get_tree().create_timer(1.0).timeout
	var vc2 := get_viewport().get_camera_3d()
	say("ST at counter player=%s cam=%s %s" % [str(player.global_position.snapped(Vector3.ONE * 0.1)), vc2.get_path() if vc2 != null else "-", str(vc2.global_position.snapped(Vector3.ONE * 0.1)) if vc2 != null else "-"])
	await shot("counter")
	var att := st.find_child("StationAttendant", true, false) as Node3D
	if att != null:
		say("ST attendant at %s vis=%s local=%s" % [str(att.global_position.snapped(Vector3.ONE * 0.01)), str(att.is_visible_in_tree()), str((fr.affine_inverse() * att.global_position).snapped(Vector3.ONE * 0.01))])
	else:
		say("ST attendant missing")
	st.call("_on_pay")
	await get_tree().create_timer(4.0).timeout
	await shot("attendant_talk")
	for i in 140:
		await get_tree().create_timer(0.5).timeout
		if bool(st.get("_paid")):
			break
	say("ST paid=%s objective=%s" % [str(st.get("_paid")), sqd.get("_objective_source")])
	player.global_position = fr * Vector3(-2.4, 0.3, -1.0)
	await get_tree().create_timer(0.6).timeout
	var okd: bool = await walk_to(fr * Vector3(-2.4, 0.3, 3.4), 0.35, 12.0)
	var dr := (house.find_child("IntroSequence", true, false) as Node).get("_ldoor") as Node3D
	face(dr.global_position + Vector3(0, 0.6, 0))
	await get_tree().physics_frame
	var ray2 := player.get("interact_ray") as RayCast3D
	ray2.force_raycast_update()
	var col2: Object = ray2.get_collider()
	var dia := st.get("_door_ia") as Node3D
	say("ST door walk ok=%s player=%s door=%s door_ia=%s enabled=%s ray=%s prompt=%s" % [str(okd), str((fr.affine_inverse() * player.global_position).snapped(Vector3.ONE * 0.01)), str((fr.affine_inverse() * dr.global_position).snapped(Vector3.ONE * 0.01)), str((fr.affine_inverse() * dia.global_position).snapped(Vector3.ONE * 0.01)), str(dia.get_meta("enabled", false)), str(col2.get("name") if col2 != null else "-"), prompt_now()])
	await shot("at_door")
	await press_interact()
	await get_tree().create_timer(0.5).timeout
	say("ST after E busy=%s" % str(st.get("_busy")))
	if not bool(st.get("_busy")):
		st.call("_on_get_in")
	await get_tree().create_timer(1.0).timeout
	await shot("glide")
	await get_tree().create_timer(3.5).timeout
	await shot("seated")
	for i in 6:
		await get_tree().create_timer(2.0).timeout
		await shot("drive_%d" % i)
	say("[C1-RESULT] failures=0 station=done")
	get_tree().quit()


## Compile check of scripts that load on demand (with the autoloads present). Quits at once.
func run_parsecheck() -> void:
	var bad := 0
	for p in ["res://scripts/ai/hunter_memory.gd", "res://scripts/systems/captive_chapter.gd", "res://scripts/enemy/guest_ai.gd", "res://scripts/systems/story_quest_director.gd", "res://scripts/systems/abandoned_house.gd", "res://scripts/cinematics/station_opening.gd", "res://scripts/systems/occluder_builder.gd", "res://scripts/ui/phone_ui.gd", "res://scripts/systems/escape_house.gd", "res://scripts/ai/hunter_body.gd", "res://scripts/ai/hunter_breath.gd", "res://scripts/fx/shader_warmup.gd", "res://scripts/ambient/captive_ambience.gd", "res://scripts/systems/baked_light.gd", "res://scripts/vehicles/wagon_model.gd", "res://scripts/cinematics/intro_director.gd", "res://scripts/cinematics/intro_launcher.gd", "res://scripts/ui/settings_menu.gd", "res://scripts/systems/graphics_settings.gd", "res://scripts/systems/phone_story.gd", "res://scripts/systems/captive_story_rooms.gd", "res://scripts/systems/i18n.gd", "res://scripts/player/fear_breath.gd", "res://scripts/audio/recorded_sfx.gd", "res://scripts/audio/recorded_sfx_loader.gd", "res://scripts/systems/audio_manager.gd", "res://scripts/player/player_controller.gd", "res://scripts/fx/jumpscare_fx.gd", "res://scripts/systems/reflection_probes.gd", "res://scripts/ai/hunter_director.gd", "res://scripts/systems/secret_room.gd", "res://scripts/systems/captive_doors.gd", "res://scripts/systems/atmosphere.gd", "res://scripts/world/street_lights.gd", "res://scripts/world/storm.gd", "res://scripts/systems/graphics_settings.gd", "res://scripts/systems/house_model_setup.gd", "res://scripts/interactables/map.gd", "res://scripts/interactables/compass.gd", "res://scripts/interactables/watch.gd", "res://scripts/visual/cutscenes.gd", "res://scripts/visual/dream_sequences.gd", "res://scripts/systems/inventory.gd", "res://scripts/ui/inventory_menu.gd", "res://scripts/systems/escape_items.gd"]:
		var sc := load(p) as GDScript
		if sc == null or not sc.can_instantiate():
			say("FAILED: parse %s" % p)
			bad += 1
	say("[C1-RESULT] failures=%d parsecheck" % bad)
	get_tree().quit()


## Screenshots of the captive story rooms (family wall upstairs, basement workshop) and the fuse box.
func run_storyrooms() -> void:
	_shot_prefix = "sr_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(2.0).timeout
	sqd.guest_stalker.set_physics_process(false)
	sqd.guest_stalker.visible = false
	player.set_physics_process(false)
	player.call("equip_flashlight", true)
	var rooms := cap.get_node_or_null("CaptiveStoryRooms")
	var targets: Array = []
	if rooms != null:
		for c in rooms.get_children():
			if c is Node3D and String(c.name).begins_with("Note_family"):
				targets.append([(c as Node3D).global_position, (c as Node3D).global_basis.z, "family"])
	var fb := get_tree().root.find_child("FuseBox", true, false) as Node3D
	if fb != null:
		targets.append([fb.global_position, fb.global_basis.z, "fusebox"])
	if rooms != null:
		for c in rooms.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh is QuadMesh and ((c as MeshInstance3D).mesh as QuadMesh).orientation == PlaneMesh.FACE_Y:
				targets.append([(c as Node3D).global_position + Vector3(0, 0.8, 0), Vector3.FORWARD, "workshop"])
	for tg in targets:
		var at: Vector3 = tg[0]
		var outv: Vector3 = tg[1]
		outv.y = 0.0
		outv = outv.normalized() if outv.length() > 0.01 else Vector3.FORWARD
		player.global_position = Vector3(at.x, at.y - 1.1, at.z) + outv * 1.4
		face(at)
		(player.get("head") as Node3D).rotation.x = -0.12
		await get_tree().create_timer(0.6).timeout
		say("SR %s at %s" % [String(tg[2]), str(at.snapped(Vector3.ONE * 0.1))])
		await shot(String(tg[2]))
	say("[C1-RESULT] failures=0 storyrooms=%d" % targets.size())
	get_tree().quit()


func run_introend() -> void:
	_shot_prefix = "iend_"
	for k in 6:
		await get_tree().create_timer(2.0).timeout
		say("UNCLE t=%d pos=%s vis=%s" % [k * 2 + 2, str(sqd.uncle_actor.global_position.snapped(Vector3(0.01, 0.01, 0.01))), str(sqd.uncle_actor.is_visible_in_tree())])
	if OS.get_cmdline_user_args().has("quick"):
		get_tree().quit()
		return
	await get_tree().create_timer(64.0).timeout
	for i in 28:
		var cam := get_viewport().get_camera_3d()
		say("t=%.1f cam=%s cur=%s" % [76.0 + i * 0.5, str(cam.global_position.snapped(Vector3(0.1, 0.1, 0.1))) if cam != null else "-", cam.get_path() if cam != null else "-"])
		await shot("t%02d" % i)
		await get_tree().create_timer(0.5).timeout
	# which interactables are live (the objective marker points at the newest)
	for n in sqd.find_children("*", "StaticBody3D", true, false):
		if n.has_meta("enabled_at") and bool(n.get_meta("enabled", false)):
			say("LIVE %s at=%d prompt=%s pos=%s" % [n.name, int(n.get_meta("enabled_at")), str(n.get_meta("prompt", "")), str((n as Node3D).global_position.snapped(Vector3.ONE * 0.1))])
	get_tree().quit()

## Front upstairs windows: rays from the street into the house at window height (long hits = openings).
func run_frontwin() -> void:
	await get_tree().create_timer(3.0).timeout
	var space := player.get_world_3d().direct_space_state
	for y in [4.4, 4.9]:
		var line := ""
		var x := -5.0
		while x < 11.0:
			var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y, 14.0), Vector3(x, y, -12.0), 1))
			line += " %.1f:%s" % [x, ("%.1f" % (r.position as Vector3).z) if not r.is_empty() else "-"]
			x += 0.5
		say("WIN y=%.1f%s" % [y, line])
	say("uncle at %s" % str(sqd.uncle_actor.global_transform.origin))
	get_tree().quit()

## TV evening: he waits standing by the sofa, the player sits, then he sits.
func run_tvsofa() -> void:
	_shot_prefix = "tv_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	player.global_position = Vector3(6.4, 0.6114, -2.4)
	sqd.call("_advance_to_living_room")
	await get_tree().create_timer(6.0).timeout
	await _place_and_shot(Vector3(6.4, 0.6114, -2.0), Vector3(8.2, 1.4, -3.6), "uncle_waits", 4)
	say("TV waiting: seated=%s uncle=%s prompt_enabled=%s" % [str(sqd.get("_uncle_is_seated")), str(sqd.uncle_actor.global_position.snapped(Vector3(0.01, 0.01, 0.01))), str((sqd.get("sofa_interactable") as Node).get_meta("enabled", false) if sqd.get("sofa_interactable") != null else "-")])
	sqd.call("_on_player_sit_sofa")
	await get_tree().create_timer(0.9).timeout
	await shot("sitting_down")
	await get_tree().create_timer(1.6).timeout
	var cam: Camera3D = player.get_node("Head/Camera3D")
	cam.look_at(sqd.uncle_actor.global_position + Vector3(0, 1.0, 0))
	await shot("both_seated")
	say("TV seated: uncle seated=%s pos=%s" % [str(sqd.get("_uncle_is_seated")), str(sqd.uncle_actor.global_position.snapped(Vector3(0.01, 0.01, 0.01)))])
	get_tree().quit()

## The catch jump scare, frame by frame.
func run_catchshot() -> void:
	_shot_prefix = "catch_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(6.0).timeout
	player.call("set_seated", false)
	player.call("equip_flashlight", true)
	var g = sqd.guest_stalker
	g.set("state", 0)
	g.set("_state_timer", 9999.0)
	var sp: Vector3 = cap.get("spawn_pos")
	player.global_position = sp + Vector3(0, 0.05, 0)
	look_at_point(sp + Vector3(3.0, 1.4, 0))
	g.global_position = sp + Vector3(2.2, 0.05, 0.4)
	await get_tree().create_timer(0.5).timeout
	await shot("before")
	sqd.call("_trigger_uncle_catch_jumpscare")
	for k in [0.12, 0.12, 0.15, 0.2, 0.3]:
		await get_tree().create_timer(k).timeout
		await shot("t")
	get_tree().quit()


## Can a real player body walk the captive house stair ramps? Hold forward up the stairs, then down to the basement.
func run_rampwalk() -> void:
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(1.5).timeout
	sqd.guest_stalker.set_physics_process(false)
	sqd.guest_stalker.visible = false
	var esc: Node = cap.get("escape")
	esc.call("_open_grille")
	esc.call("_open_planks", false)
	var house: Node3D = cap.get("house")
	player.call("set_seated", false)
	for leg in [[Vector3(-28.6, -0.1, -126.7), Vector3(-40.0, 3.5, -126.7), "UP"], [Vector3(-35.9, -0.1, -126.7), Vector3(-20.0, -3.8, -126.7), "DOWN"]]:
		player.global_position = house.call("to_world", leg[0])
		player.velocity = Vector3.ZERO
		await get_tree().create_timer(0.4).timeout
		look_at_point(house.call("to_world", leg[1]))
		hold("ui_up", true)
		var t := 0.0
		var ymax := -99.0
		var ymin := 99.0
		while t < 7.0:
			await get_tree().create_timer(0.25).timeout
			t += 0.25
			look_at_point(house.call("to_world", leg[1]))
			ymax = maxf(ymax, player.global_position.y)
			ymin = minf(ymin, player.global_position.y)
		hold("ui_up", false)
		say("RAMP %s end=%s ymax=%.2f ymin=%.2f" % [leg[2], str(player.global_position.snapped(Vector3(0.01, 0.01, 0.01))), ymax, ymin])
	get_tree().quit()

## Chacha's hunting voice: force chase / search / hidden-nearby and log what he says.
func run_barkcheck() -> void:
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(7.0).timeout
	var g = sqd.guest_stalker
	say("BARK voice node=%s" % str(g.get_node_or_null("ChachaVoice") != null))
	g.set_physics_process(false)
	g.set("state", 2)
	await get_tree().create_timer(3.0).timeout
	g.set("state", 3)
	var v: Node = g.get_node("ChachaVoice")
	v.set("_cool", 0.0)
	await get_tree().create_timer(3.0).timeout
	g.global_position = player.global_position + Vector3(2.0, 0, 0)
	sqd.set("is_hiding", true)
	v.set("_cool", 0.0)
	await get_tree().create_timer(4.0).timeout
	g.set("_stagger_t", 5.0)
	await get_tree().create_timer(1.0).timeout
	get_tree().quit()

## Noise traps + the English voice switch.
func run_trapcheck() -> void:
	await get_tree().create_timer(4.0).timeout
	A11y.voice_language = "en"
	A11y.set("voice_set", "deepgram")
	say("VOICE deepgram path=%s" % I18N_PATH.voice_path("res://assets/audio/voice/uncle_tv_react.wav"))
	A11y.set("voice_set", "original")
	say("VOICE original path=%s" % I18N_PATH.voice_path("res://assets/audio/voice/uncle_tv_react.wav"))
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(7.0).timeout
	player.call("set_seated", false)
	var heard := []
	Game.noise_emitted.connect(func(p: Vector3, l: float) -> void: heard.append(l))
	var tr: Node = (cap.get("escape") as Node).get("traps")
	var glass: Dictionary = {}
	for t in tr.get("traps"):
		if t.type == "glass":
			glass = t
			break
	var gp: Vector3 = glass.pos
	player.global_position = gp + Vector3(-1.2, 0.05, 0)
	await get_tree().create_timer(0.5).timeout
	look_at_point(gp + Vector3(2.0, 1.4, 0))
	hold("ui_up", true)
	await get_tree().create_timer(1.2).timeout
	hold("ui_up", false)
	say("TRAP walked over glass at %s: noises=%s" % [str(gp.snapped(Vector3(0.1, 0.1, 0.1))), str(heard)])
	get_tree().quit()

## Where can a car stand in the captive yard? Flat, clear 5.4 x 2.6 m rectangles near a plot wall.
func run_carspot() -> void:
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(2.0).timeout
	var house: Node3D = cap.get("house")
	var cells: Array = house.get("reachable")
	var keys := {}
	for c in cells:
		keys[Vector2i(roundi(c.x / 0.6), roundi(c.z / 0.6))] = c.y
	var hb: AABB = house.get("house_aabb")
	hb.position = house.call("to_world", hb.position)
	var pa: AABB = house.get("patio_aabb")
	pa.position = house.call("to_world", pa.position)
	say("PATIO x %.1f..%.1f z %.1f..%.1f  HOUSE x %.1f..%.1f z %.1f..%.1f gate=%s" % [pa.position.x, pa.end.x, pa.position.z, pa.end.z, hb.position.x, hb.end.x, hb.position.z, hb.end.z, str(cap.get("gate_pos"))])
	var found := 0
	for c in cells:
		var cc: Vector3 = c
		if Rect2(hb.position.x - 0.5, hb.position.z - 0.5, hb.size.x + 1, hb.size.z + 1).has_point(Vector2(cc.x, cc.z)):
			continue
		for along_x in [true, false]:
			var ok := true
			var hl := 4 if along_x else 2   # half extents in 0.6 m cells
			var hw := 2 if along_x else 4
			for dx in range(-hl, hl + 1):
				for dz in range(-hw, hw + 1):
					var k := Vector2i(roundi(cc.x / 0.6) + dx, roundi(cc.z / 0.6) + dz)
					if not keys.has(k) or absf(float(keys[k]) - cc.y) > 0.25:
						ok = false
						break
				if not ok:
					break
			if not ok:
				continue
			var dwall := minf(minf(absf(cc.x - pa.position.x), absf(cc.x - pa.end.x)), minf(absf(cc.z - pa.position.z), absf(cc.z - pa.end.z)))
			if dwall < 6.0 and found < 40:
				found += 1
				say("CARSPOT %s along_x=%s wall_dist=%.1f" % [str(cc.snapped(Vector3(0.1, 0.1, 0.1))), str(along_x), dwall])
	get_tree().quit()

## Natural ground speed of each hunter locomotion clip (from the feet), to drive playback speed by real velocity.
func run_clipspeed() -> void:
	await get_tree().create_timer(2.0).timeout
	var g = (load("res://scenes/enemy/Guest.tscn") as PackedScene).instantiate()
	add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	await get_tree().process_frame
	var ap: AnimationPlayer = g.find_children("*", "AnimationPlayer", true, false)[0]
	var sk: Skeleton3D = g.find_children("*", "Skeleton3D", true, false)[0]
	var lf := sk.find_bone("mixamorig_LeftFoot")
	var hips := sk.find_bone("mixamorig_Hips")
	say("CLIPS %s" % str(ap.get_animation_list()))
	for cn in ap.get_animation_list():
		var a := ap.get_animation(cn)
		ap.play(cn)
		var xs: Array = []
		var n := 40
		for i in n + 1:
			ap.seek(a.length * float(i) / float(n), true)
			sk.force_update_all_bone_transforms()
			var f := sk.get_bone_global_pose(lf).origin - sk.get_bone_global_pose(hips).origin
			xs.append(f)
		var rx := 0.0
		var rz := 0.0
		var mnx := 1e9
		var mxx := -1e9
		var mnz := 1e9
		var mxz := -1e9
		for v in xs:
			mnx = minf(mnx, v.x); mxx = maxf(mxx, v.x); mnz = minf(mnz, v.z); mxz = maxf(mxz, v.z)
		var stride := maxf(mxx - mnx, mxz - mnz) * (g.find_children("*", "Skeleton3D", true, false)[0] as Node3D).global_transform.basis.get_scale().x
		say("CLIP %s len=%.2fs foot_range=%.2fm est_speed=%.2f m/s" % [cn, a.length, stride, 2.0 * stride / maxf(a.length, 0.01)])
	get_tree().quit()

## Hunter body language: patrol, search sweep, chase head-tracking; frames + anim speed log.
func run_huntanim() -> void:
	_shot_prefix = "hunt_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(7.0).timeout
	player.call("set_seated", false)
	var g = sqd.guest_stalker
	g.set("_state_timer", 0.0)
	var ap: AnimationPlayer = g.find_children("*", "AnimationPlayer", true, false)[0]
	var sp: Vector3 = cap.get("spawn_pos")
	# let him patrol for a while, watch him from a corner (hidden from his sight: crouched behind the player's spot)
	for k in 10:
		await get_tree().create_timer(1.0).timeout
		say("HUNT t=%d state=%d anim=%s speed_scale=%.2f vel=%.2f" % [k, int(g.get("state")), str(g.get("_anim_current")), ap.speed_scale, Vector2(g.velocity.x, g.velocity.z).length()])
		if k % 3 == 0:
			player.global_position = g.global_position + (-g.global_basis.z) * 6.0 + Vector3(0, 0.3, 0)
			look_at_point(g.global_position + Vector3(0, 1.4, 0))
			await shot("t%d" % k)
	get_tree().quit()

## Close look at the head sweep (search) and tracking (chase), hunter frozen in a lit room.
func run_headlook() -> void:
	_shot_prefix = "head_"
	await get_tree().create_timer(4.0).timeout
	for t in get_tree().get_processed_tweens():
		t.kill()
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	await get_tree().create_timer(7.0).timeout
	player.call("set_seated", false)
	player.set_physics_process(false)
	var g = sqd.guest_stalker
	g.set_physics_process(false)
	var sp: Vector3 = cap.get("spawn_pos")
	g.global_position = sp + Vector3(2.4, 0.05, 0)
	g.rotation.y = atan2(-(-1.0), -0.0)   # face -X (toward the player)
	player.global_position = sp + Vector3(-0.2, 0.05, 1.2)
	player.call("equip_flashlight", true)
	g.set("state", 3)
	for k in 4:
		await get_tree().create_timer(0.9).timeout
		look_at_point(g.global_position + Vector3(0, 1.5, 0))
		await shot("search_%d" % k)
	g.set("state", 2)
	player.global_position = sp + Vector3(0.6, 0.05, -1.6)
	await get_tree().create_timer(1.2).timeout
	look_at_point(g.global_position + Vector3(0, 1.5, 0))
	await shot("chase_track")
	get_tree().quit()

## [20 Nov] stutter hunt: phone simulation sweep. Every frame over 40 ms is logged with what changed in it (resources
## loaded, objects / nodes made, texture memory) and where the sweep was; each place is swept twice so a first-use
## cost (shader compile, a load) shows as a spike on pass 1 that is gone on pass 2.
var _hp_tag := "boot"
var _hp_last := 0
var _hp_mon := {}
var _hp_count := {}
var _hp_worst := {}

func _hp_snap() -> Dictionary:
	return {"res": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), "obj": Performance.get_monitor(Performance.OBJECT_COUNT),
		"node": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "tex": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
		"draw": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)}

func _hp_tick() -> void:
	var now := Time.get_ticks_usec()
	var snap := _hp_snap()
	if _hp_last > 0:
		var ms := (now - _hp_last) / 1000.0
		if ms > 40.0 and not _hp_tag.begins_with("-"):
			_hp_count[_hp_tag] = int(_hp_count.get(_hp_tag, 0)) + 1
			_hp_worst[_hp_tag] = maxf(float(_hp_worst.get(_hp_tag, 0.0)), ms)
			var vp := get_viewport().get_viewport_rid()
			say("[HITCH] %5.0f ms  %-18s proc %.0f phys %.0f rcpu %.0f rgpu %.0f setup %.0f | res %+d obj %+d node %+d tex %+.1fMB draws %d t=%.1f" % [ms, _hp_tag,
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				RenderingServer.viewport_get_measured_render_time_cpu(vp), RenderingServer.viewport_get_measured_render_time_gpu(vp), RenderingServer.get_frame_setup_time_cpu(),
				int(snap.res - _hp_mon.get("res", 0)), int(snap.obj - _hp_mon.get("obj", 0)), int(snap.node - _hp_mon.get("node", 0)),
				(snap.tex - _hp_mon.get("tex", 0)) / 1048576.0, int(snap.draw), Time.get_ticks_msec() / 1000.0])
	_hp_last = now
	_hp_mon = snap

func _hp_spin(tag: String, seconds: float, pitch := 0.0) -> void:
	_hp_tag = tag
	var t := 0.0
	var y0: float = player.rotation.y
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()
		player.rotation.y = y0 + TAU * t / seconds
		player.set("_pitch", pitch)
		player.get("head").rotation.x = pitch

func _hp_place(tag: String, at: Vector3, torch: bool) -> void:
	_hp_tag = "-move"
	player.global_position = at
	if torch:
		player.call("equip_flashlight", true, true)
	else:
		player.call("equip_flashlight", false, true)
	await get_tree().process_frame
	for pass_i in 2:
		await _hp_spin("%s#%d" % [tag, pass_i + 1], 4.0, -0.15)

func run_hitch() -> void:
	_hp_tag = "-boot"
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	await get_tree().create_timer(6.0).timeout
	for tw in get_tree().get_processed_tweens():
		tw.kill()
	var GS := load("res://scripts/systems/graphics_settings.gd") as GDScript
	say("HITCH mobile=%s method=%s tier=%d" % [str(GS.call("is_mobile")), RenderingServer.get_current_rendering_method(), int(GS.call("current_tier"))])
	player.set_physics_process(false)
	await _hp_place("porch", Vector3(2.6, 0.45, 7.0), false)
	await _hp_place("porch_torch", Vector3(2.6, 0.45, 7.0), true)
	await _hp_place("hall", Vector3(2.04, 0.75, 1.0), true)
	await _hp_place("living", Vector3(4.0, 0.62, -5.0), true)
	await _hp_place("kitchen", Vector3(7.845, 0.645, -9.345), true)
	await _hp_place("upstairs", Vector3(4.7, 3.97, -5.4), true)
	await _hp_place("upstairs_dark", Vector3(4.7, 3.97, -5.4), false)
	_hp_tag = "idle_house"
	await get_tree().create_timer(12.0).timeout
	_hp_tag = "-captive"
	sqd.call("_ensure_captive")
	var cap: Node = sqd.get("captive")
	cap.set("active", true)
	cap.call("_start_captive")
	_hp_tag = "captive_build"
	await get_tree().create_timer(6.0).timeout
	player.set_physics_process(false)
	for pass_i in 2:
		await _hp_spin("captive#%d" % (pass_i + 1), 4.0, -0.15)
	player.call("equip_flashlight", true, true)
	for pass_i in 2:
		await _hp_spin("captive_torch#%d" % (pass_i + 1), 4.0, -0.15)
	_hp_tag = "idle_captive"
	await get_tree().create_timer(12.0).timeout
	_hp_tag = "-end"
	var keys := _hp_count.keys()
	keys.sort()
	for k in keys:
		say("HITCHSUM %-18s spikes %3d worst %4.0f ms" % [k, _hp_count[k], _hp_worst[k]])
	get_tree().quit(0)

## [20 Nov] CPU knockout profile (phone simulation): which scripts cost the frame. Baseline, then every script that
## processes is switched off for a while and the drop in average / worst process+physics time is its cost.
func _cp_measure(seconds: float) -> Vector2:
	var t := 0.0
	var n := 0
	var sum := 0.0
	var worst := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()
		var c := (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
		sum += c
		worst = maxf(worst, c)
		n += 1
	return Vector2(sum / maxf(1.0, n), worst)

func run_cpuprof() -> void:
	await get_tree().create_timer(8.0).timeout
	for tw in get_tree().get_processed_tweens():
		tw.kill()
	var spot := "living"
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("at="):
			spot = String(a).substr(3)
	if spot == "captive":
		sqd.call("_ensure_captive")
		var cap: Node = sqd.get("captive")
		cap.set("active", true)
		cap.call("_start_captive")
		await get_tree().create_timer(10.0).timeout
	elif spot == "porch":
		player.global_position = Vector3(2.6, 0.45, 7.0)
		look_at_point(Vector3(2.0, 2.0, -2.0))
	else:
		player.global_position = Vector3(4.0, 0.62, -5.0)
		look_at_point(Vector3(7.5, 1.0, -7.0))
	player.call("equip_flashlight", true, true)
	await get_tree().create_timer(2.0).timeout
	var groups := {}
	for n in get_tree().root.find_children("*", "Node", true, false):
		if n == self or n.get_script() == null:
			continue
		if not (n.is_processing() or n.is_physics_processing()):
			continue
		var key := String((n.get_script() as Script).resource_path).get_file()
		if key == "":
			key = "(builtin)" + n.name
		if not groups.has(key):
			groups[key] = []
		groups[key].append(n)
	var base := await _cp_measure(4.0)
	say("CPUPROF %s baseline avg %.2f ms worst %.1f ms, %d processing scripts" % [spot, base.x, base.y, groups.size()])
	var rows: Array = []
	for key in groups:
		var nodes: Array = groups[key]
		var was: Array = []
		for n in nodes:
			if is_instance_valid(n):
				was.append([n, n.is_processing(), n.is_physics_processing()])
				n.set_process(false)
				n.set_physics_process(false)
		var m := await _cp_measure(1.6)
		for w in was:
			if is_instance_valid(w[0]):
				w[0].set_process(w[1])
				w[0].set_physics_process(w[2])
		rows.append([base.x - m.x, base.y - m.y, key, nodes.size()])
		await get_tree().process_frame
	rows.sort_custom(func(a, b) -> bool: return a[0] > b[0])
	for r in rows.slice(0, 30):
		say("CPUPROF %-34s x%-3d saves avg %6.2f ms  worst %6.1f ms" % [r[2], r[3], r[0], r[1]])
	get_tree().quit(0)

## [20 Nov] PC torch report ("not turning on, glitches"): press the real F key (an InputEventKey through the input
## map), log the torch's state, energy and visibility each frame for a second after each press, plus a picture.
func _tk_key(down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F
	ev.keycode = KEY_F
	ev.pressed = down
	Input.parse_input_event(ev)

func run_torchkey() -> void:
	await get_tree().create_timer(5.0).timeout
	for tw in get_tree().get_processed_tweens():
		tw.kill()
	player.set("owns_flashlight", true)
	player.global_position = Vector3(4.0, 0.62, -5.0)
	look_at_point(Vector3(7.5, 1.0, -7.0))
	say("TORCHKEY toggle_mode=%s owns=%s on=%s cine=%s ui=%s" % [str(player.get("_accessibility_flashlight_toggle")), str(player.get("owns_flashlight")), str(player.get("flashlight_on")), str(player.get("cine_lock")), str(Game.is_ui_open())])
	sqd.call("_set_house_lights_for_blackout")
	await get_tree().create_timer(1.0).timeout
	await shot("torchkey_off")
	var fl: SpotLight3D = player.get("flashlight")
	for press in 3:
		_tk_key(true)
		var log := PackedStringArray()
		for f in 40:
			await get_tree().process_frame
			if f == 6:
				_tk_key(false)
			if f % 3 == 0:
				log.append("%d:%s/%.2f/%s" % [f, "on" if bool(player.get("flashlight_on")) else "off", fl.light_energy, "v" if fl.is_visible_in_tree() else "h"])
		say("TORCHKEY press %d: %s" % [press + 1, " ".join(log)])
		if press == 0:
			await shot("torchkey_on")
			say("TORCHKEY light pos %s fwd %s range %.1f angle %.1f energy %.2f shadow %s cam %s" % [str(fl.global_position), str(-fl.global_basis.z), fl.spot_range, fl.spot_angle, fl.light_energy, str(fl.shadow_enabled), str(get_viewport().get_camera_3d().global_position)])
		await get_tree().create_timer(0.5).timeout
	get_tree().quit(0)

## [20 Nov] stutter bisection: freeze one subtree at a time (process_mode DISABLED stops scripts, animation, everything
## in it) and time real frames; a baseline window runs between every test so drift does not read as a saving.
func _tp_window(seconds: float) -> Vector3:
	var t := 0.0
	var last := Time.get_ticks_usec()
	var arr: Array[float] = []
	while t < seconds:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		t += ms / 1000.0
		arr.append(ms)
	arr.sort()
	var avg := 0.0
	for v in arr:
		avg += v
	return Vector3(avg / arr.size(), arr[int(arr.size() * 0.95)], arr[arr.size() - 1])

func run_treeprof() -> void:
	await get_tree().create_timer(8.0).timeout
	for tw in get_tree().get_processed_tweens():
		tw.kill()
	player.global_position = Vector3(4.0, 0.62, -5.0)
	look_at_point(Vector3(7.5, 1.0, -7.0))
	player.call("equip_flashlight", true, true)
	await get_tree().create_timer(2.0).timeout
	var cands: Array[Node] = []
	var depth := 3
	var stack: Array = [[get_tree().root, 0]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		var nd: Node = e[0]
		for c in nd.get_children():
			if c == self or c == player or c.is_ancestor_of(player) or c.is_ancestor_of(self):
				if int(e[1]) + 1 < depth:
					stack.append([c, int(e[1]) + 1])
				continue
			cands.append(c)
	var rows: Array = []
	for c in cands:
		if not is_instance_valid(c) or c.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		var b := await _tp_window(2.0)
		var was := c.process_mode
		c.process_mode = Node.PROCESS_MODE_DISABLED
		var m := await _tp_window(2.0)
		if is_instance_valid(c):
			c.process_mode = was
		rows.append([b.z - m.z, b.y - m.y, b.x - m.x, str(c.get_path()).replace("/root/", ""), c.find_children("*", "", true, false).size(), b.z, m.z])
	rows.sort_custom(func(a, b) -> bool: return a[0] > b[0])
	for r in rows.slice(0, 25):
		say("TREEPROF max -%5.1f p95 -%5.1f avg -%5.1f  (%.0f->%.0f ms)  %s [%d nodes]" % [r[0], r[1], r[2], r[5], r[6], r[3], r[4]])
	get_tree().quit(0)

## [20 Nov] per-frame main-thread cost, measured directly: a node that processes first stamps the time, one that
## processes last reads it, so the gap is every script + animation in the frame (same for the physics step).
class _Stamp extends Node:
	var h: Object
	var first := true
	func _process(_d: float) -> void:
		if first:
			h.set("_cs_p0", Time.get_ticks_usec())
		else:
			var us := Time.get_ticks_usec() - int(h.get("_cs_p0"))
			h.call("_cs_add", "p", us)
			if us > 40000:
				print("[C1] CPUSPIKE process %.0f ms at t=%.2f frame %d" % [us / 1000.0, Time.get_ticks_msec() / 1000.0, Engine.get_process_frames()])
	func _physics_process(_d: float) -> void:
		if first:
			h.set("_cs_f0", Time.get_ticks_usec())
		else:
			h.call("_cs_add", "f", Time.get_ticks_usec() - int(h.get("_cs_f0")))

var _cs_p0 := 0
var _cs_f0 := 0
var _cs_p: Array[float] = []
var _cs_f: Array[float] = []

func _cs_add(kind: String, us: int) -> void:
	if kind == "p":
		_cs_p.append(us / 1000.0)
	else:
		_cs_f.append(us / 1000.0)

func _cs_stats(a: Array[float]) -> Vector3:
	if a.is_empty():
		return Vector3.ZERO
	var b := a.duplicate()
	b.sort()
	var sum := 0.0
	for v in b:
		sum += v
	return Vector3(sum / b.size(), b[b.size() / 2], b[int(b.size() * 0.97)])

func _cs_window(seconds: float) -> Array:
	_cs_p.clear()
	_cs_f.clear()
	await get_tree().create_timer(seconds).timeout
	return [_cs_stats(_cs_p), _cs_stats(_cs_f)]

func run_cpuavg() -> void:
	for first in [true, false]:
		var st := _Stamp.new()
		st.h = self
		st.first = first
		st.process_priority = -100000 if first else 100000
		st.process_physics_priority = -100000 if first else 100000
		st.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child.call_deferred(st)
	await get_tree().create_timer(8.0).timeout
	for tw in get_tree().get_processed_tweens():
		tw.kill()
	var spot := "living"
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("at="):
			spot = String(a).substr(3)
	if spot == "captive":
		sqd.call("_ensure_captive")
		var cap: Node = sqd.get("captive")
		cap.set("active", true)
		cap.call("_start_captive")
		await get_tree().create_timer(12.0).timeout
		player.set_physics_process(false)
	else:
		player.global_position = Vector3(4.0, 0.62, -5.0)
		look_at_point(Vector3(7.5, 1.0, -7.0))
	player.call("equip_flashlight", true, true)
	await get_tree().create_timer(2.0).timeout
	var base: Array = await _cs_window(4.0)
	say("CPUAVG %s process avg %.2f med %.2f p97 %.2f | physics avg %.2f med %.2f p97 %.2f ms" % [spot, base[0].x, base[0].y, base[0].z, base[1].x, base[1].y, base[1].z])
	var cands: Array[Node] = []
	var stack: Array = [[get_tree().root, 0]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		for c in (e[0] as Node).get_children():
			if c is _Stamp:
				continue
			if c == self or c.is_ancestor_of(self) or c.is_ancestor_of(player) or c.find_children("*", "", true, false).size() > 300:
				if int(e[1]) < 4:
					stack.append([c, int(e[1]) + 1])
				if not (c == self or c.is_ancestor_of(self) or c.is_ancestor_of(player)):
					cands.append(c)
				continue
			cands.append(c)
	var rows: Array = []
	for c in cands:
		if not is_instance_valid(c) or c.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		var b: Array = await _cs_window(2.0)
		var was := c.process_mode
		c.process_mode = Node.PROCESS_MODE_DISABLED
		var m: Array = await _cs_window(2.0)
		if is_instance_valid(c):
			c.process_mode = was
		var sav: float = (b[0].x - m[0].x) + (b[1].x - m[1].x)
		rows.append([sav, b[0].x - m[0].x, b[1].x - m[1].x, b[0].z - m[0].z, str(c.get_path()).replace("/root/", "")])
		say("CPUAVG test %-60s base %.2f off %.2f" % [str(c.get_path()).replace("/root/", ""), b[0].x, m[0].x])
	rows.sort_custom(func(a, b) -> bool: return a[0] > b[0])
	for r in rows.slice(0, 25):
		say("CPUAVG saves %5.2f ms (process %5.2f physics %5.2f, p97 %5.1f)  %s" % [r[0], r[1], r[2], r[3], r[4]])
	get_tree().quit(0)

## [20 Nov] is the 60-frame spike the debug-only Perf monitor? 10 s with it, 10 s frozen, 10 s with the harness's
## own CPU stamps only; CPUSPIKE lines carry the times.
func run_spikeperf() -> void:
	for first in [true, false]:
		var st := _Stamp.new()
		st.h = self
		st.first = first
		st.process_priority = -100000 if first else 100000
		st.process_physics_priority = -100000 if first else 100000
		get_tree().root.add_child.call_deferred(st)
	await get_tree().create_timer(8.0).timeout
	player.global_position = Vector3(4.0, 0.62, -5.0)
	look_at_point(Vector3(7.5, 1.0, -7.0))
	var pm := get_tree().root.get_node_or_null("Perf")
	say("SPIKEPERF phase perf_on t=%.1f" % (Time.get_ticks_msec() / 1000.0))
	var a: Array = await _cs_window(10.0)
	pm.process_mode = Node.PROCESS_MODE_DISABLED
	say("SPIKEPERF phase perf_off t=%.1f" % (Time.get_ticks_msec() / 1000.0))
	var b: Array = await _cs_window(10.0)
	say("SPIKEPERF on: avg %.2f p97 %.1f | off: avg %.2f p97 %.1f" % [a[0].x, a[0].z, b[0].x, b[0].z])
	get_tree().quit(0)

## [20 Nov] GPU knockout (phone path): what each rendering feature costs the GPU. Baseline GPU time, then one feature
## at a time switched off for 2 s (shadows per light kind, lights, glow / fog, the sky, every CanvasLayer pass,
## transparent things, rain, render scale), restored, next.
func _gp_window(seconds: float) -> float:
	var vp := get_viewport().get_viewport_rid()
	var t := 0.0
	var n := 0
	var sum := 0.0
	await get_tree().create_timer(0.4).timeout
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()
		sum += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		n += 1
	return sum / maxf(1.0, n)

func _gp_try(tag: String, base: float, on_fn: Callable, off_fn: Callable) -> void:
	base = await _gp_window(1.6)
	on_fn.call()
	var m := await _gp_window(1.6)
	off_fn.call()
	say("GPUPROF %-34s %6.2f ms -> %6.2f ms  (saves %5.2f, %3.0f%%)" % [tag, base, m, base - m, 100.0 * (base - m) / maxf(0.01, base)])

func run_gpuprof() -> void:
	await get_tree().create_timer(8.0).timeout
	for tw in get_tree().get_processed_tweens():
		tw.kill()
	var pm := get_tree().root.get_node_or_null("Perf")
	if pm != null:
		pm.process_mode = Node.PROCESS_MODE_DISABLED
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var spot := "living"
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("at="):
			spot = String(a).substr(3)
	if spot == "porch":
		player.global_position = Vector3(2.6, 0.45, 7.0)
		look_at_point(Vector3(2.0, 2.0, -2.0))
	elif spot == "captive":
		sqd.call("_ensure_captive")
		var cap: Node = sqd.get("captive")
		cap.set("active", true)
		cap.call("_start_captive")
		await get_tree().create_timer(12.0).timeout
		player.set_physics_process(false)
	else:
		player.global_position = Vector3(4.0, 0.62, -5.0)
		look_at_point(Vector3(7.5, 1.0, -7.0))
	player.call("equip_flashlight", true, true)
	await _gp_window(4.0)   # the desktop GPU clocks up under load first
	var base := await _gp_window(3.0)
	var root := get_tree().root
	var cam := get_viewport().get_camera_3d()
	var lights: Array = root.find_children("*", "Light3D", true, false).filter(func(l) -> bool: return (l as Light3D).is_visible_in_tree())
	var shadowed: Array = lights.filter(func(l) -> bool: return (l as Light3D).shadow_enabled)
	say("GPUPROF %s baseline GPU %.2f ms, render CPU %.2f ms, 3D scale %.2f, lights visible %d (shadowed %d), draws %d" % [spot, base,
		RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()), root.scaling_3d_scale, lights.size(), shadowed.size(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	for l in shadowed:
		say("GPUPROF   shadowed %s %s d=%.1f" % [l.get_class(), l.name, (l as Node3D).global_position.distance_to(cam.global_position)])
	await _gp_try("all shadows off", base, func() -> void:
		for l in shadowed: (l as Light3D).shadow_enabled = false,
		func() -> void:
		for l in shadowed: (l as Light3D).shadow_enabled = true)
	for kind in ["DirectionalLight3D", "OmniLight3D", "SpotLight3D"]:
		var ks: Array = shadowed.filter(func(l) -> bool: return l.get_class() == kind)
		if not ks.is_empty():
			await _gp_try("shadows off: " + kind, base, func() -> void:
				for l in ks: (l as Light3D).shadow_enabled = false,
				func() -> void:
				for l in ks: (l as Light3D).shadow_enabled = true)
			await get_tree().create_timer(0.1).timeout
	for kind in ["OmniLight3D", "SpotLight3D", "DirectionalLight3D"]:
		var kl: Array = lights.filter(func(l) -> bool: return l.get_class() == kind)
		if not kl.is_empty():
			await _gp_try("lights off: %s x%d" % [kind, kl.size()], base, func() -> void:
				for l in kl: (l as Light3D).visible = false,
				func() -> void:
				for l in kl: (l as Light3D).visible = true)
	var envs: Array = []
	for we in root.find_children("*", "WorldEnvironment", true, false):
		if (we as WorldEnvironment).environment != null:
			envs.append((we as WorldEnvironment).environment)
	if cam != null and cam.environment != null:
		envs.append(cam.environment)
	for prop in ["glow_enabled", "fog_enabled", "volumetric_fog_enabled", "ssao_enabled", "ssr_enabled", "sdfgi_enabled", "ssil_enabled", "adjustment_enabled"]:
		var had: Array = envs.filter(func(e) -> bool: return bool((e as Environment).get(prop)))
		if not had.is_empty():
			await _gp_try("env " + prop + " off", base, func() -> void:
				for e in had: (e as Environment).set(prop, false),
				func() -> void:
				for e in had: (e as Environment).set(prop, true))
	var sky_envs: Array = envs.filter(func(e) -> bool: return (e as Environment).background_mode == Environment.BG_SKY)
	if not sky_envs.is_empty():
		await _gp_try("sky -> flat colour", base, func() -> void:
			for e in sky_envs: (e as Environment).background_mode = Environment.BG_COLOR,
			func() -> void:
			for e in sky_envs: (e as Environment).background_mode = Environment.BG_SKY)
	for cl in root.find_children("*", "CanvasLayer", true, false):
		var c := cl as CanvasLayer
		if c.visible and c.get_child_count() > 0:
			await _gp_try("canvas hidden: " + str(c.get_path()).replace("/root/", "").right(40), base, func() -> void: c.visible = false, func() -> void: c.visible = true)
	var trans: Array = []
	for gi in root.find_children("*", "GeometryInstance3D", true, false):
		var g := gi as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var mat: Material = g.material_override
		if mat == null and g is MeshInstance3D and (g as MeshInstance3D).mesh != null and (g as MeshInstance3D).mesh.get_surface_count() > 0:
			mat = (g as MeshInstance3D).get_active_material(0)
		if (mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED) or (mat is ShaderMaterial and (mat as ShaderMaterial).shader != null and "blend_" in (mat as ShaderMaterial).shader.code):
			trans.append(g)
	await _gp_try("transparent things hidden x%d" % trans.size(), base, func() -> void:
		for g in trans: (g as Node3D).visible = false,
		func() -> void:
		for g in trans: (g as Node3D).visible = true)
	for nm in ["Storm", "RainSheets", "Weather"]:
		for n in root.find_children(nm, "Node3D", true, false):
			var nn := n as Node3D
			await _gp_try("hidden: " + nm, base, func() -> void: nn.visible = false, func() -> void: nn.visible = true)
	var sc := root.scaling_3d_scale
	await _gp_try("3D scale 0.5", base, func() -> void: root.scaling_3d_scale = 0.5, func() -> void: root.scaling_3d_scale = sc)
	await _gp_try("3D scale 0.5 + no shadows", base, func() -> void:
		root.scaling_3d_scale = 0.5
		for l in shadowed: (l as Light3D).shadow_enabled = false,
		func() -> void:
		root.scaling_3d_scale = sc
		for l in shadowed: (l as Light3D).shadow_enabled = true)
	get_tree().quit(0)

## [20 Nov] braided forest roads: drive both forks taking one side (fork=L / fork=R; default L) with the real driving
## code (free drive forced on: the harness's own args switch it off), gas held. Logs the route lengths around each
## splice and every scare stage, shots at the fork mouth / the scare / the merge, a top view of each fork, and checks
## the car still arrives at the pump and reaches the colony.
func _fk_topview(intro: Node, fork: Dictionary, tag: String) -> void:
	var path := (intro.get("path_follow") as Node).get_parent() as Node3D
	var a := int(fork["a"])
	var b := int(fork["b"])
	var pts: PackedVector3Array = fork["L"]
	var mid := path.to_global(pts[pts.size() / 2])
	var cam := Camera3D.new()
	add_child(cam)
	cam.far = 900.0
	cam.fov = 70.0
	cam.global_position = mid + Vector3(0, 175.0, 0)
	cam.look_at(mid, Vector3(0, 0, -1))
	var was := get_viewport().get_camera_3d()
	cam.current = true
	var hidden: Array = []
	for n in get_tree().root.find_children("*", "Node3D", true, false):
		if String(n.name) in ["Storm", "RainSheets"] or (n.get_script() != null and String((n.get_script() as Script).resource_path).ends_with("rain_sheets.gd")):
			if (n as Node3D).visible:
				(n as Node3D).visible = false
				hidden.append(n)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 2.5
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, Vector3(0.2, -1, 0.1))
	for i in 4:
		await get_tree().process_frame
	await shot("fk_top_%s" % tag)
	sun.queue_free()
	for n in hidden:
		(n as Node3D).visible = true
	say("FORKS %s top: a=%d b=%d L=%d pts R=%d pts" % [tag, a, b, pts.size(), (fork["R"] as PackedVector3Array).size()])
	if was != null:
		was.current = true
	cam.queue_free()

func _fk_scare_state(intro: Node) -> String:
	var fk: Node = intro.get("_forks")
	if fk == null:
		return "-"
	var sc: Dictionary = fk.get("_scare")
	return "none" if sc.is_empty() else "%s stage %d" % [sc.get("kind"), int(sc.get("stage", 0))]

var _fk_last_close := -10.0
func _fk_close_shot(intro: Node, tag: String) -> void:
	var fk: Node = intro.get("_forks")
	if fk == null:
		return
	var u: Variant = fk.get("_uncle")
	if u == null or not is_instance_valid(u) or not (u as Node3D).visible:
		return
	var d := (u as Node3D).global_position.distance_to((intro.get("car_root") as Node3D).global_position)
	var now := Time.get_ticks_msec() / 1000.0
	if d < 25.0 and now - _fk_last_close > 1.2:
		_fk_last_close = now
		say("FORKS man %.1f m from the car (%s)" % [d, tag])
		await shot("close_%s_%d" % [tag, int(d)])

func run_forks() -> void:
	_shot_prefix = "fk_"
	var side := 1.0
	for a in OS.get_cmdline_user_args():
		if String(a) == "fork=R":
			side = -1.0
	var tag := "L" if side > 0.0 else "R"
	var intro: Node = null
	for i in 600:
		await get_tree().process_frame
		intro = get_tree().root.find_child("IntroSequence", true, false)
		if intro != null and (intro.get("_route") as PackedVector3Array).size() > 10:
			break
	if intro == null:
		say("FAILED: no IntroSequence")
		get_tree().quit(1)
		return
	intro.set("_free_drive", true)
	var af: Dictionary = intro.get("_arr_fork")
	var df: Dictionary = intro.get("_dep_fork")
	say("FORKS planned arr=%s dep=%s arr_len=%d turn=%.0f route=%.0f jungle=%.0f prefix=%.0f" % [str(not af.is_empty()), str(not df.is_empty()), (intro.get("_arr") as PackedVector3Array).size(), float(intro.get("_arr_turn_s")), float(intro.get("_route_len")), float(intro.get("_jungle_len")), float(intro.get("_prefix_m"))])

	# ---- the drive in
	Input.action_press("ui_up")
	var t := 0.0
	var shots := {}
	var last_state := ""
	while t < 90.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		var s := float(intro.get("_arr_s"))
		if not af.is_empty():
			var a := int(af["a"])
			if s > a - 2.0 and s < a + float(RoadForksScriptH.DECIDE_AT) and not bool((intro.get("_arr_fork") as Dictionary).get("done", false)):
				intro.set("_arr_lat", 1.9 * side)   # steer toward the side road
			if s > a - 14.0 and not shots.has("arr_mouth"):
				shots["arr_mouth"] = true
				await shot("arr_mouth_%s" % tag)
			if s > a + 60.0 and not shots.has("arr_in"):
				shots["arr_in"] = true
				say("FORKS arr after choice: arr_len=%d turn=%.0f lat=%.2f" % [(intro.get("_arr") as PackedVector3Array).size(), float(intro.get("_arr_turn_s")), float(intro.get("_arr_lat"))])
				await shot("arr_branch_%s" % tag)
		await _fk_close_shot(intro, "arr")
		var st := _fk_scare_state(intro)
		if st != last_state:
			say("FORKS t=%.1f arr_s=%.0f scare: %s" % [t, s, st])
			last_state = st
			if st.contains("stage 1") or st == "none" and shots.has("arr_in") and not shots.has("arr_scare"):
				shots["arr_scare"] = true
				await shot("arr_scare_%s_%.0f" % [tag, t])
		if int(intro.get("_current_state")) != 1 and t > 3.0:   # 1 = BEAT0_ARRIVAL (enum State order)
			break
	Input.action_release("ui_up")
	say("FORKS arrival ended t=%.1f state=%d car=%s" % [t, int(intro.get("_current_state")), str((intro.get("car_root") as Node3D).global_position.snapped(Vector3.ONE * 0.1))])
	await shot("arr_end_%s" % tag)
	# ---- the drive out
	await get_tree().create_timer(1.0).timeout
	intro.set("_free_drive", false)   # the autopilot follows the road; the harness takes the wheel only at the fork
	intro.call("begin_drive")
	Input.action_press("ui_up")
	t = 0.0
	last_state = ""
	var next_log := 0.0
	var ccam := intro.get("car_camera") as Camera3D
	while t < 200.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		if ccam != null and get_viewport().get_camera_3d() != ccam:
			ccam.make_current()   # the harness skips the station walk, whose camera would stay current
		var s2 := float(intro.get("_s"))
		if t > next_log:
			next_log = t + 5.0
			var fk: Node = intro.get("_forks")
			var sc: Dictionary = fk.get("_scare") if fk != null else {}
			say("FORKS dep t=%.0f s=%.0f speed=%.1f drive=%d jungle=%.0f route=%.0f shown=%s uncle=%s" % [t, s2, float(intro.get("_speed")), int(intro.get("_drive")), float(intro.get("_jungle_len")), float(intro.get("_route_len")), str(sc.get("shown", "-")), str(fk.get("_uncle") != null) if fk != null else "-"])
		if not df.is_empty():
			var a2 := int(df["a"])
			var dep_done := bool((intro.get("_dep_fork") as Dictionary).get("done", false))
			if s2 > a2 - 8.0 and not dep_done and not bool(intro.get("_free_drive")):
				intro.set("_free_drive", true)   # manual at the fork: the choice is read from the lane offset
			if dep_done and bool(intro.get("_free_drive")):
				intro.set("_free_drive", false)
				intro.set("_drive", 0)           # back to the road-following autopilot (gas still held = quicker)
				say("FORKS dep decided at s=%.0f, autopilot on" % s2)
			if s2 > a2 - 3.0 and s2 < a2 + float(RoadForksScriptH.DECIDE_AT) and not dep_done:
				var route: PackedVector3Array = intro.get("_route")
				var i := clampi(int(s2), 1, route.size() - 2)
				var dir := Vector3(route[i + 1].x - route[i - 1].x, 0, route[i + 1].z - route[i - 1].z).normalized()
				var c: Vector3 = route[i]
				var left := Vector3.UP.cross(dir).normalized()
				var pos: Vector3 = intro.get("_pos")
				var lat := (pos - c).dot(left)
				intro.set("_pos", pos + left * (2.4 * side - lat))
			if s2 > a2 - 18.0 and not shots.has("dep_mouth"):
				shots["dep_mouth"] = true
				await shot("dep_mouth_%s" % tag)
			if s2 > a2 + 70.0 and not shots.has("dep_in"):
				shots["dep_in"] = true
				say("FORKS dep after choice: route=%.0f jungle=%.0f bilal=%.0f" % [float(intro.get("_route_len")), float(intro.get("_jungle_len")), float(intro.get("_bilal_s"))])
				await shot("dep_branch_%s" % tag)
		await _fk_close_shot(intro, "dep")
		var st2 := _fk_scare_state(intro)
		if st2 != last_state:
			say("FORKS t=%.1f s=%.0f scare: %s speed=%.1f" % [t, s2, st2, float(intro.get("_speed"))])
			last_state = st2
			if shots.has("dep_in"):
				await shot("dep_scare_%s_%.0f" % [tag, t])
		if s2 > float(intro.get("_jungle_len")) + 5.0:
			say("FORKS reached the colony t=%.1f s=%.0f jungle=%.0f" % [t, s2, float(intro.get("_jungle_len"))])
			break
	Input.action_release("ui_up")
	await shot("dep_end_%s" % tag)
	get_tree().quit(0)

## [21 Nov] load time: New Game from the real main menu, to the moment the intro hands the screen to the player.
func run_loadtime() -> void:
	house.queue_free()
	await get_tree().process_frame
	var menu: Node = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	await get_tree().create_timer(4.0).timeout
	var t0 := Time.get_ticks_msec()
	_press_menu_button("", "Btn_new_game")
	await get_tree().create_timer(0.8).timeout
	_press_menu_button("Normal")
	await get_tree().create_timer(0.3).timeout
	_press_menu_button("Enter House")
	var t_press := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_press < 240000:
		await get_tree().process_frame
		if get_tree().root.get_node_or_null("LoadingScreen") == null and get_tree().root.find_child("IntroSequence", true, false) != null and Time.get_ticks_msec() - t_press > 2000:
			break
	say("LOADTIME New Game -> loading screen gone: %d ms" % (Time.get_ticks_msec() - t_press))
	get_tree().quit(0)

## [21 Nov] the camera walking into Chachu: he must fade inside ~0.4 m (no back-of-head view), and stay solid at 1 m.
func run_uncleclip() -> void:
	await get_tree().create_timer(4.0).timeout
	for tw in get_tree().get_processed_tweens():
		tw.kill()
	var u: Node3D = sqd.uncle_actor
	u.visible = true
	u.global_position = Vector3(3.2, 0.678, -4.6)
	u.rotation_degrees = Vector3(0, -90, 0)
	player.set_physics_process(false)
	var cam := player.get_node("Head/Camera3D") as Camera3D
	for d in [1.2, 0.15]:
		player.global_position = Vector3(u.global_position.x + d, 0.64, u.global_position.z)
		look_at_point(u.global_position + Vector3(0, 1.45, 0))
		for i in 8:
			await get_tree().process_frame
		say("UNCLECLIP camera %.2f m from his head, fade %.2f" % [cam.global_position.distance_to(u.global_position + Vector3(0, 1.55, 0)), float(sqd.get("_uncle_fade"))])
		await shot("uncleclip_%d" % int(d * 100))
	get_tree().quit(0)
