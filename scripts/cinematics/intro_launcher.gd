extends Node
## IntroLauncher (child of house.tscn). When the main menu starts a NEW game it sets Game.play_intro = true; this node then
## plays the car-arrival cinematic inside the same scene (no second scene, no loading screen, colony loaded once).
## For every other start (Continue, tests, direct launches) it frees itself immediately and costs nothing.

const INTRO_SCENE := "res://scenes/cinematics/intro_embedded.tscn"
const Slice := preload("res://scripts/systems/load_slice.gd")
## The new opening: on foot at the petrol station first (scripts/cinematics/station_opening.gd), then the drive.
const STATION_PACK := "res://assets/environment/gas_station/Models/Gas_station.fbx"
var _station: Node = null
var _saved_objective := ""

var _player: Node = null
var _intro: Node = null
var _hidden_uis: Array = []
var _car: Node3D = null
var _uncle_saved := {}
## Chacha waits behind the upstairs gable window left of the porch, hidden on the drive in. The intro shows him for about a
## second while Noor turns to the house after stepping out (intro_director._window_figure); gone when the view settles.
const WINDOW_WATCH := Vector3(-1.62, 0.0, -2.25)   # behind the upstairs gable window left of the porch (glass z -1.79); the porch roof hides the one over the porch from the drive


func _ready() -> void:
	var g := get_node_or_null("/root/Game")
	if g == null or not bool(g.get("play_intro")):
		queue_free()
		return
	g.set("play_intro", false)
	if not ResourceLoader.exists(INTRO_SCENE):
		queue_free()
		return
	add_to_group("load_pending")   # the loading screen stays up until the opening is built (_begin, over several frames)
	call_deferred("_begin")


func _begin() -> void:
	print("[LoadPart] t=%d intro begin" % Time.get_ticks_msec())
	var house := get_parent()
	_player = house.get_node_or_null("Player")
	var sqd := house.get_node_or_null("StoryQuestDirector")
	var station := ResourceLoader.exists(STATION_PACK) and sqd != null and _player != null
	# freeze the player and hide the HUD while the car drives in (station: no walking until Arham steps out at the pump).
	# This stays in the scene's first frame, before the house collision's _build (it decides from it whether to hand
	# the player's physics back), as before.
	if _player != null:
		_player.set_physics_process(false)
		_player.set_process_input(false)
	_hide_hud(sqd)
	# the parked SUV would overlap the cinematic car; it comes back at the end under the black overlay
	_car = house.get_node_or_null("CarModel") as Node3D
	if _car != null:
		_car.visible = false
	# [P0-01] the intro scene is instanced in the frame after the scene's first one (its whole _ready chain runs there),
	# or the one after that when the loading screen keeps it quiet (load_slice.gd quiet_next_frame)
	await get_tree().process_frame
	await Slice.step(get_tree())
	if not is_inside_tree():
		return
	# [P1-03] the scene comes from the loader's own threaded request (loading_screen.gd), made while the house started
	var packed := await _take_intro_scene()
	var lt0 := Time.get_ticks_msec()
	var candidate: Node = null
	if packed != null and packed.can_instantiate():
		# [P0-01] instanced on a worker thread, outside the tree (~30-80 ms on the main thread headless), as the station
		# pack is; it only holds lights, a camera, a path and the wagon's script root, and goes into the tree below
		var made: Array = [null]
		var task := WorkerThreadPool.add_task(func() -> void:
			made[0] = packed.instantiate()
			# [P0-01] its car's body (model instance and materials) too, so the intro's add leaves it out (wagon_model.gd)
			if made[0] is Node:
				for n in (made[0] as Node).find_children("*", "Node3D", true, false):
					if n.has_method("build_body_off_tree"):
						n.call("build_body_off_tree"))
		while not WorkerThreadPool.is_task_completed(task):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(task)
		candidate = made[0] as Node
		if not is_inside_tree():
			if candidate != null:
				candidate.free()
			return
	if candidate == null or not candidate.has_signal("finished"):
		if candidate != null:
			candidate.free()
		push_warning("[Intro] Embedded scene unavailable; continuing at the house: %s" % INTRO_SCENE)
		if _player != null and is_instance_valid(_player):
			_player.set_physics_process(true)
			_player.set_process_input(true)
		_show_hud()
		if _car != null and is_instance_valid(_car):
			_car.visible = true
		queue_free()
		return
	_intro = candidate
	print("[LoadPart] intro scene load+instantiate %d ms" % (Time.get_ticks_msec() - lt0))
	if station:
		_intro.set("station_mode", true)
	_uncle_to_window(sqd)
	# [Enter House freeze] one heavy step per frame under the loading screen instead of all in one frame
	await get_tree().process_frame
	var lt1 := Time.get_ticks_msec()
	var lu := Time.get_ticks_usec()
	house.add_child(_intro)
	Slice.lap("intro add_child (its nodes' _ready)", lu)
	_intro.connect("finished", _on_finished)
	# [Enter House stutter] the intro builds its route, forest road and UI over several frames (time-sliced)
	if _intro.is_in_group("load_pending") and _intro.has_signal("built"):
		await _intro.built
	if not is_instance_valid(_intro) or not is_inside_tree():
		remove_from_group("load_pending")
		return
	print("[LoadPart] intro _ready (route, forest road, UI) %d ms over frames" % (Time.get_ticks_msec() - lt1))
	# [P1-03] static memory with the intro in the house: the "before" side of the intro's release
	print("[LoadMem] intro start: %.0f MB with the intro's route, forest road and car resident" % _mem_mb())
	# phones: the light / shadow budget from the very first frame (not after the 2.5 s tuner)
	var GS := load("res://scripts/systems/graphics_settings.gd") as GDScript
	if bool(GS.call("is_mobile")):
		print("[Intro] phone light budget: %d shadows off" % int(GS.call("mobile_light_budget", house)))
	await get_tree().process_frame
	# the station hooks into the house props, which the story director builds over these same frames
	while sqd != null and is_instance_valid(sqd) and not sqd.has_meta("setup_done"):
		await get_tree().process_frame
	if station:
		# on foot at the pump with the normal HUD / touch controls; the HUD goes when Arham sits in the car
		_saved_objective = String(sqd.get("_objective_source"))
		var lt2 := Time.get_ticks_msec()
		_station = (load("res://scripts/cinematics/station_opening.gd") as GDScript).new()
		house.add_child(_station)
		await _station.call("setup", sqd, _intro, _player)   # [Enter House stutter] time-sliced over several frames
		if not is_instance_valid(_station) or not is_inside_tree():
			remove_from_group("load_pending")
			return
		print("[LoadPart] petrol station build %d ms over frames" % (Time.get_ticks_msec() - lt2))
		_station.connect("entered_car", _hide_hud.bind(sqd))
		_station.connect("on_foot", _show_hud)
	# [priority 18 Nov, task 2] the first-person arms are drawn for the first time when control comes back at the house.
	# Warm the scene's (and the arms') materials now, behind the loading screen / the opening drive, instead of compiling
	# them in front of the player at the station -> house hand-over (the warm-up viewport is off-screen).
	await get_tree().process_frame
	(load("res://scripts/fx/shader_warmup.gd") as GDScript).call("run", house)
	remove_from_group("load_pending")


func _show_hud() -> void:
	for u in _hidden_uis:
		if is_instance_valid(u):
			u.visible = true
	_hidden_uis.clear()


func _hide_hud(sqd: Node) -> void:
	var g := get_node_or_null("/root/Game")
	if g != null:
		var ui = g.get("_ui")
		if ui != null and "visible" in ui and ui.visible:
			ui.visible = false
			_hidden_uis.append(ui)
	if sqd != null:
		for c in sqd.get_children():
			if c is CanvasLayer and (c as CanvasLayer).visible:
				(c as CanvasLayer).visible = false
				_hidden_uis.append(c)


func _uncle_to_window(sqd: Node) -> void:
	if sqd == null:
		return
	# the director builds him a moment after the scene starts and poses him for the porch scene: wait for that, then move him
	var u: Node3D = null
	for i in 240:
		u = sqd.get("uncle_actor") as Node3D
		if u != null and i > 30:
			break
		await get_tree().process_frame
	if u == null or not is_instance_valid(_intro):
		return
	# his floor height below comes from a ray: the time-sliced house collision must be in first
	await preload("res://scripts/systems/house_collision_builder.gd").until_built(get_parent())
	if not is_instance_valid(u) or not is_instance_valid(_intro):
		return
	_uncle_saved = {"node": u, "xf": u.global_transform, "vis": u.visible, "snap": sqd.get("_uncle_snap_ground")}
	if sqd.has_method("_reset_uncle_skeletal_pose"):
		sqd.call("_reset_uncle_skeletal_pose")
	if sqd.has_method("_play_uncle_anim"):
		sqd.call("_play_uncle_anim", "guest_idle", 0.0)
	var anim = sqd.get("_uncle_anim")
	if anim != null:
		(anim as AnimationPlayer).pause()   # not even breathing
	sqd.set("_uncle_snap_ground", false)
	var p := WINDOW_WATCH
	p.y = float(sqd.call("_floor_y_at", p.x, p.z, 4.6, 3.37)) if sqd.has_method("_floor_y_at") else 3.37
	u.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-90.0)), p)   # the rig faces +X at yaw 0; -90 = toward the street
	u.visible = false
	u.set_meta("at_window", true)


func _restore_uncle() -> void:
	if _uncle_saved.is_empty():
		return
	var u := _uncle_saved.node as Node3D
	if is_instance_valid(u):
		u.remove_meta("at_window")
		u.global_transform = _uncle_saved.xf
		u.visible = bool(_uncle_saved.vis)
		var sqd := get_parent().get_node_or_null("StoryQuestDirector")
		if sqd != null:
			sqd.set("_uncle_snap_ground", _uncle_saved.snap)
			var anim = sqd.get("_uncle_anim")
			if anim != null:
				(anim as AnimationPlayer).play()
	_uncle_saved = {}


## [P1-03] static memory in MB (Performance.MEMORY_STATIC), for the [LoadMem] lines around the intro's release.
static func _mem_mb() -> float:
	return Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0


## [P1-03] the intro scene: the loader requested it on its own thread while the house started (loading_screen.gd). Every
## request is taken with exactly one load_threaded_get, so nothing stays resident un-collected. A direct launch (tests,
## no loader) has no request and loads it here.
func _take_intro_scene() -> PackedScene:
	var st := ResourceLoader.load_threaded_get_status(INTRO_SCENE)
	if st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		return load(INTRO_SCENE) as PackedScene
	while st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		st = ResourceLoader.load_threaded_get_status(INTRO_SCENE)
	var res := ResourceLoader.load_threaded_get(INTRO_SCENE) as PackedScene
	if res == null:
		push_warning("[Intro] threaded load failed (%d); loading it directly" % st)
		return load(INTRO_SCENE) as PackedScene
	return res


func _on_finished() -> void:
	# [P1-03] the intro's road, forest, car and headlights are freed by the intro node itself, at the end of its own
	# tween (after the night card and the place card); the station in chunks below. The lines log the memory at the
	# intro's end and once the intro node has actually left the tree.
	var mem_end := _mem_mb()
	print("[LoadMem] intro end: %.0f MB before the intro's release" % mem_end)
	_restore_uncle()
	if _car != null and is_instance_valid(_car):
		# the player parks where they like now (free driving): the parked copy takes the cinematic car's exact pose
		var suv := _intro.get("suv_model") as Node3D if _intro != null and is_instance_valid(_intro) else null
		if suv != null and is_instance_valid(suv):   # always: even a few cm or degrees read as the car "popping"
			_car.global_transform = suv.global_transform
		_car.visible = true
	for u in _hidden_uis:
		if is_instance_valid(u):
			u.visible = true
	if _station != null and is_instance_valid(_station):
		_station.call("shut_down")
		var sqd := get_parent().get_node_or_null("StoryQuestDirector")
		if sqd != null:
			sqd.call("set_objective", _saved_objective)
		var phone := get_parent().get_node_or_null("PhoneUI")
		if phone != null:
			phone.set("available", true)
			phone.call("set_tracker", _player)
	if _player != null and is_instance_valid(_player):
		_player.visible = true
		_player.set_physics_process(true)
		_player.set_process_input(true)
		var cam := _player.get_node_or_null("Head/Camera3D") as Camera3D
		if cam != null:
			cam.make_current()
	# [priority 18 Nov, task 2] chunked free: the one-frame teardown was the station -> house hitch. Awaited here so this
	# node outlives the batches (a coroutine of a freed node stops, leaving the station in the tree).
	if _station != null and is_instance_valid(_station):
		await _free_in_chunks(_station)
		print("[LoadMem] station freed: %.0f MB" % _mem_mb())
	# [P1-03] stay until the intro has left the tree (its own tween frees it at the end of the place card), then log the
	# memory once it is gone. This node waits for the intro's release; it does not free it.
	if _intro != null and is_instance_valid(_intro) and is_inside_tree():
		await _intro.tree_exited
		if is_inside_tree():   # quitting mid-intro: the tree is already gone, nothing to log
			await get_tree().process_frame
		if is_inside_tree():
			print("[LoadMem] intro released: %.0f MB (%.0f MB at the intro end)" % [_mem_mb(), mem_end])
	queue_free()

## [priority 18 Nov, task 2] the station is hundreds of nodes (its own models, lights, colliders): freeing it whole put
## the entire teardown in one frame, exactly as control came back (the station -> house hitch). Its processing is
## disabled (scripts, timers and tweens stop) and its leaves go a batch per frame; everything stays in the tree until
## it is freed, so a quit mid-way still cleans up.
func _free_in_chunks(node: Node, per_frame: int = 48) -> void:
	if not is_instance_valid(node):
		return
	node.process_mode = Node.PROCESS_MODE_DISABLED
	var stack: Array[Node] = []
	for c in node.get_children():
		stack.append(c)
	var leaves: Array[Node] = []
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.get_child_count() == 0:
			leaves.append(n)
		else:
			for c in n.get_children():
				stack.append(c)
	print("[Handover] station free: %d leaves, %d per frame" % [leaves.size(), per_frame])
	var tree := get_tree()
	var i := 0
	while i < leaves.size():
		for k in mini(per_frame, leaves.size() - i):
			var lf: Node = leaves[i + k]
			if is_instance_valid(lf) and not lf.is_queued_for_deletion():
				lf.queue_free()
		i += per_frame
		if tree != null:
			await tree.process_frame
	if is_instance_valid(node):
		node.queue_free()
