extends CanvasLayer
## Loading screen for every heavy scene switch (menu -> house, house -> menu). The next scene loads on a background thread
## while the logo, a progress bar and a tip are on screen; after the switch the screen stays up a few seconds more so the
## house's own start-up work (collision, static batching, set dressing, occluder) happens behind it instead of as a freeze.
##   preload("res://scripts/ui/loading_screen.gd").go(get_tree(), "res://scenes/environment/house.tscn")

const UI := preload("res://scripts/ui/chilla_ui.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
const LOGO := "res://assets/ui/logo/the_uncle_logo.png"
const HOLD_AFTER := {"res://scenes/environment/house.tscn": 1.4}   # [21 Nov load time] was 3.2: the house start-up pass now runs at 0.8 s
## [Enter House stutter] what the scene's start-up load()s at run time (house_preload_list.gd), read on the loader's
## threads beside the scene. Not speculative: every entry is a file that start-up reads anyway, on the main thread
## otherwise. No sub-threads, nothing kept past this screen, and the switch never waits more than WARM_WAIT_S for them.
const WARM_LIST := {"res://scenes/environment/house.tscn": "res://scripts/systems/house_preload_list.gd"}
const WARM_WAIT_S := 8.0
## [P1-03] the New Game opening scene: its own threaded request (not in the warm list), taken by IntroLauncher in its _begin
const INTRO_SCENE := "res://scenes/cinematics/intro_embedded.tscn"
static var last_load_s := 0.0
const TIPS := [
	"Headphones help. He is quieter than you think.",
	"If something feels wrong, stop and listen.",
	"The torch shows you. It also shows you to him.",
	"Not every door needs to be opened.",
]

var _path := ""
var _bar: ColorRect
var _bar_back: ColorRect
var _shown := 0.0
var _switched := false
var _hold := 0.0
var _root: Control
var _presentation: Panel
var _rule: ColorRect
var _mark: Control
var _status: Label
var _tip: Label
var _display_progress := 0.0
var _warm: PackedStringArray = []
var _warm_total := 0
var _warm_refs: Array[Resource] = []   # held until this screen leaves, so the start-up load() calls find them cached
var _scene_ready_at := -1.0


static func go(tree: SceneTree, path: String) -> void:
	if tree == null:
		return
	var old := tree.root.get_node_or_null("LoadingScreen")
	if old != null:
		return   # already loading something
	var dr := tree.root.get_node_or_null("DynamicResolution")
	if dr != null:
		dr.call("settle")   # load spikes are not the game's frame rate
	var ls: CanvasLayer = (load("res://scripts/ui/loading_screen.gd") as GDScript).new()
	ls.name = "LoadingScreen"
	ls.set("_path", path)
	tree.root.add_child(ls)


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_mem_old = _mem_now()
	_mem_peak = _mem_old
	# [P0-02] free before load: the screen covers the old scene for one drawn frame, then the old scene is freed and only
	# then does the next one start loading, so the two are never in memory together (old + new was the peak lmkd killed at)
	var tree := get_tree()
	await tree.process_frame
	if tree.current_scene != null:
		tree.unload_current_scene.call_deferred()   # at the end of this frame, not inside the frame signal
		await tree.process_frame
		if not is_inside_tree():
			return
	_mem_freed = _mem_now()
	_requested = true
	var err := ResourceLoader.load_threaded_request(_path, "PackedScene", false)
	if err != OK:
		push_warning("LoadingScreen: threaded load failed (%d), loading directly" % err)
		_switch(load(_path) as PackedScene)
		return
	_request_warm()


# --- [P0-02] static memory over the transition: [LoadMem] old / freed / peak / new, and peak against the larger scene ---
var _requested := false
var _mem_old := 0.0
var _mem_freed := 0.0
var _mem_peak := 0.0


static func _mem_now() -> float:
	return Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0


func _print_mem() -> void:
	var now := _mem_now()
	var larger := maxf(_mem_old, now)
	print("[LoadMem] %s: old scene %.0f MB, after free %.0f MB, peak %.0f MB, new scene %.0f MB; peak / larger = %.2f" % [
			_path.get_file(), _mem_old, _mem_freed, _mem_peak, now, _mem_peak / larger if larger > 0.0 else 0.0])


## [Enter House stutter] the house's _ready chain, its staged builders, the intro and the petrol station load() ~390
## models, sounds, textures and scripts on the main thread: each a file read inside a frame. Request them here instead.
func _request_warm() -> void:
	# [P1-03] the intro scene loads on its own thread while the house starts; a request already made (or cached) is left alone
	var g0 := get_node_or_null("/root/Game")
	if g0 != null and bool(g0.get("play_intro")) and not ResourceLoader.has_cached(INTRO_SCENE) \
			and ResourceLoader.load_threaded_get_status(INTRO_SCENE) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(INTRO_SCENE, "PackedScene", false)
	var list_path := String(WARM_LIST.get(_path, ""))
	if list_path.is_empty() or not ResourceLoader.exists(list_path):
		return
	var lists := load(list_path) as GDScript
	if lists == null:
		return
	var paths: Array = []
	paths.append_array(lists.get("BASE") as Array)
	var g := get_node_or_null("/root/Game")
	if g != null and bool(g.get("play_intro")):
		paths.append_array(lists.get("NEW_GAME") as Array)
	for p in paths:
		var rp := String(p)
		if rp == _path or ResourceLoader.has_cached(rp) or not ResourceLoader.exists(rp):
			continue
		if ResourceLoader.load_threaded_request(rp, "", false) == OK:
			_warm.append(rp)
	_warm_total = _warm.size()


## Fraction of the warm list done; takes each finished one (load_threaded_get) so it stays cached.
func _warm_progress() -> float:
	if _warm_total == 0:
		return 1.0
	var left: PackedStringArray = []
	for rp in _warm:
		var st := ResourceLoader.load_threaded_get_status(rp)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			left.append(rp)
		elif st == ResourceLoader.THREAD_LOAD_LOADED:
			var r := ResourceLoader.load_threaded_get(rp)
			if r != null:
				_warm_refs.append(r)
	_warm = left
	return 1.0 - float(left.size()) / float(_warm_total)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP   # nothing underneath reacts while loading
	add_child(_root)

	var bg := _loading_color(Color("#110e11"))
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	_presentation = Panel.new()
	_presentation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#191419")
	surface.border_color = Color("#47352d")
	surface.set_border_width_all(1)
	surface.set_corner_radius_all(12)
	_presentation.add_theme_stylebox_override("panel", surface)
	_root.add_child(_presentation)

	_rule = _loading_color(Color("#daa377"))
	_presentation.add_child(_rule)
	if ResourceLoader.exists(LOGO):
		var tr := TextureRect.new()
		tr.texture = load(LOGO) as Texture2D
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_mark = tr
	else:
		var title := UI.label("THE UNCLE", 64, UI.BONE, true)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_mark = title
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_presentation.add_child(_mark)

	_tip = UI.label(I18N.sub_str(TIPS[randi() % TIPS.size()]), 28, Color("#cabeaf"))
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.max_lines_visible = 2
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_presentation.add_child(_tip)

	_status = Label.new()
	_status.text = "لوڈ ہو رہا ہے" if I18N.is_ur_ui() else "LOADING"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.add_theme_font_override("font", _tip.get_theme_font("font"))
	_status.add_theme_color_override("font_color", Color("#efe3ce"))
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_presentation.add_child(_status)

	_bar_back = _loading_color(Color("#483732"))
	_presentation.add_child(_bar_back)
	_bar = _loading_color(Color("#daa377"))
	_presentation.add_child(_bar)

	_refresh_presentation()
	get_viewport().size_changed.connect(_refresh_presentation)


func _loading_color(color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _refresh_presentation() -> void:
	var safe := get_viewport().get_visible_rect()
	if OS.has_feature("mobile"):
		var display_safe := DisplayServer.get_display_safe_area()
		if display_safe.has_area():
			var mapped := get_viewport().get_screen_transform().affine_inverse() * Rect2(display_safe)
			var overlap := safe.intersection(mapped)
			if overlap.has_area():
				safe = overlap
	if not safe.has_area():
		return

	var ui_scale := clampf(safe.size.y / 720.0, 0.55, 1.25)
	var extent := Vector2(minf(safe.size.x * 0.86, 850.0 * ui_scale), minf(safe.size.y * 0.84, 456.0 * ui_scale))
	_presentation.position = safe.get_center() - extent * 0.5
	_presentation.size = extent

	var inset_x := extent.x * 0.10
	var copy_w := extent.x - 2.0 * inset_x
	_rule.size = Vector2(44.0 * ui_scale, maxf(2.0, 3.0 * ui_scale))
	_rule.position = Vector2((extent.x - _rule.size.x) * 0.5, extent.y * 0.075)
	_mark.position = Vector2(inset_x, extent.y * 0.12)
	_mark.size = Vector2(copy_w, extent.y * 0.37)
	if _mark is Label:
		_mark.add_theme_font_size_override("font_size", roundi(60.0 * ui_scale))
	_status.position = Vector2(inset_x, extent.y * 0.50)
	_status.size = Vector2(copy_w, extent.y * 0.13)
	_status.add_theme_font_size_override("font_size", roundi(30.0 * ui_scale))
	_tip.position = Vector2(inset_x, extent.y * 0.73)
	_tip.size = Vector2(copy_w, extent.y * 0.23)
	_tip.add_theme_font_size_override("font_size", roundi(28.0 * ui_scale))

	_bar_back.position = Vector2(inset_x, extent.y * 0.66)
	_bar_back.size = Vector2(copy_w, maxf(4.0, 8.0 * ui_scale))
	_layout_bar(_display_progress)


func _layout_bar(p: float) -> void:
	_display_progress = clampf(p, 0.0, 1.0)
	_bar.position = _bar_back.position
	_bar.size = Vector2(_bar_back.size.x * _display_progress, _bar_back.size.y)


var _t0 := 0
var _t_switch := 0
var _frames_after := 0
var _last_us := 0
var _settled := 0
var _scene_in := false
const SETTLE_MS := 33.0
const SETTLE_MAX_S := 6.0

func _process(delta: float) -> void:
	_shown += delta
	_mem_peak = maxf(_mem_peak, _mem_now())
	var now_us := Time.get_ticks_usec()
	var frame_ms := (now_us - _last_us) / 1000.0 if _last_us > 0 else 1000.0
	_last_us = now_us
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	if not _requested:
		return
	if _switched:
		if not _scene_in:
			_layout_bar(1.0)
			return
		_frames_after += 1
		if _frames_after == 1 or _frames_after == 3:
			# [21 Nov load time] the frame after change_scene carries the whole scene's _ready chain; the next ones its
			# first draw (shader compiles, texture uploads)
			print("[LoadTime] +%d ms after the switch (frame %d)" % [Time.get_ticks_msec() - _t_switch, _frames_after])
		# the house builds its props and the opening over the next frames (group "load_pending"); stay up until done
		if not get_tree().get_nodes_in_group("load_pending").is_empty() and _shown < 60.0:
			_layout_bar(1.0)
			return
		_hold -= delta
		_layout_bar(1.0)
		# [P0-01] and the frames have settled: two in a row under 33 ms (never more than SETTLE_MAX_S past the hold)
		# (a capped frame rate, a phone's 30 fps cap at 33.3 ms, settles at its own frame time plus 8 ms)
		var settle_ms := maxf(SETTLE_MS, 1000.0 / Engine.max_fps + 8.0) if Engine.max_fps > 0 else SETTLE_MS
		_settled = _settled + 1 if frame_ms < settle_ms else 0
		if _hold <= 0.0 and (_settled >= 2 or _hold < -SETTLE_MAX_S):
			set_process(false)
			if _t0 > 0:
				last_load_s = (Time.get_ticks_msec() - _t0) / 1000.0
				print("[LoadTime] total %.1f s (%s)%s" % [last_load_s, _path.get_file(),
						"" if _settled >= 2 else ", frames still over %d ms" % SETTLE_MS])
			_print_mem()
			# [P0-03] from here on every shader compile is a visible stall: log each one ("[SPIKE] shader ...")
			(load("res://scripts/fx/shader_warmup.gd") as GDScript).call("watch", get_tree())
			# [priority 18 Nov, task 1] a scene that opens on its own black overlay (the intro's title card) must not
			# keep it after this screen leaves, or the player gets a second, redundant black screen. Reveal any
			# intro overlay here (it sits under the loader) so this screen's own fade uncovers the lit world.
			_clear_intro_black(0.5)
			var tw := create_tween()
			tw.tween_property(_root, "modulate:a", 0.0, 0.6)
			tw.tween_callback(queue_free)
		return
	var prog: Array = []
	var st := ResourceLoader.load_threaded_get_status(_path, prog)
	var main_p := float(prog[0]) if not prog.is_empty() else 0.0
	var warm_p := _warm_progress()
	_layout_bar(0.9 * (main_p if _warm_total == 0 else 0.7 * main_p + 0.3 * warm_p))
	if st == ResourceLoader.THREAD_LOAD_LOADED and _scene_ready_at < 0.0:
		_scene_ready_at = _shown
	var warm_done := _warm.is_empty() or (_scene_ready_at >= 0.0 and _shown - _scene_ready_at > WARM_WAIT_S)
	if st == ResourceLoader.THREAD_LOAD_LOADED and _shown > 0.4 and warm_done:
		_switch(ResourceLoader.load_threaded_get(_path) as PackedScene)
	elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		push_warning("LoadingScreen: background load failed, loading directly")
		_switch(load(_path) as PackedScene)


## [priority 18 Nov, task 1] see the call in _process.
func _clear_intro_black(secs: float) -> void:
	var intro := get_tree().root.find_child("IntroSequence", true, false)
	if intro == null or not is_instance_valid(intro):
		return
	var bo: Variant = intro.get("_black_overlay")
	if bo is ColorRect and (bo as ColorRect).color.a > 0.05:
		var tw := create_tween()
		tw.tween_property(bo as ColorRect, "color:a", 0.0, secs)


func _switch(packed: PackedScene) -> void:
	_t_switch = Time.get_ticks_msec()
	print("[LoadTime] t=%d background load %d ms (%s), warmed %d of %d start-up files" % [_t_switch, _t_switch - _t0,
			_path.get_file(), _warm_refs.size(), _warm_total])
	_switched = true
	_hold = float(HOLD_AFTER.get(_path, 0.8))
	# [Enter House stutter] the old scene is freed in a frame of its own, never in the new one's (since P0-02 it is
	# normally gone already: _ready frees it before the load starts)
	var tree := get_tree()
	if tree.current_scene != null:
		tree.unload_current_scene.call_deferred()
		await tree.process_frame
		if not is_inside_tree():
			return
	if packed == null:
		packed = load(_path) as PackedScene
	if packed == null:
		get_tree().change_scene_to_file(_path)
		_scene_in = true
		return
	var ti := Time.get_ticks_usec()
	var scene := packed.instantiate()
	if _profile:
		print("[LoadProfile] instantiate %d ms" % ((Time.get_ticks_usec() - ti) / 1000))
	# [P0-01] nodes whose start-up has parts that only touch their own subtree do those here, outside the tree, over a
	# few frames (house_model_setup.gd prepare_off_tree), so they leave the scene's first frame
	var prep: Array[Node] = []
	for c in scene.get_children():
		if c.has_method("prepare_off_tree"):
			c.call("prepare_off_tree", tree)
			prep.append(c)
	var waited := 0
	while waited < 300 and prep.any(func(n: Node) -> bool: return not n.has_meta("prepared_off_tree")):
		await tree.process_frame
		waited += 1
		if not is_inside_tree():
			scene.free()
			return
	if not prep.is_empty():
		# [P0-01] the switch gets a frame of its own (the last off-tree pass may have run in this one)
		await tree.process_frame
		if not is_inside_tree():
			scene.free()
			return
	if _profile:
		_profile_ready(scene)
	(load("res://scripts/systems/load_slice.gd") as GDScript).call("quiet_next_frame")
	tree.change_scene_to_node(scene)
	_scene_in = true


# --- [P0-01] per-call timing of the switch frame (user arg --load-profile): every node's _ready, in the order it ran ---
var _profile := "--load-profile" in OS.get_cmdline_user_args()
var _prof: Array = []   # [usec, label]


func _profile_ready(scene: Node) -> void:
	scene.tree_entered.connect(func() -> void: _prof.append([Time.get_ticks_usec(), "<enter tree>"]), CONNECT_ONE_SHOT)
	var nodes: Array[Node] = [scene]
	nodes.append_array(scene.find_children("*", "", true, false))
	for n in nodes:
		var label := String(scene.get_path_to(n)) if n != scene else String(scene.name)
		var scr: Script = n.get_script() as Script
		if scr != null:
			label += " (%s)" % scr.resource_path.get_file()
		n.ready.connect(func() -> void: _prof.append([Time.get_ticks_usec(), label]), CONNECT_ONE_SHOT)
	scene.ready.connect(func() -> void:
		await get_tree().process_frame
		_prof.append([Time.get_ticks_usec(), "<deferred calls, rest of the frame>"])
		_print_profile(), CONNECT_ONE_SHOT)


func _print_profile() -> void:
	if _prof.size() < 2:
		return
	var rows: Array = []
	for i in range(1, _prof.size()):
		rows.append([int(_prof[i][0]) - int(_prof[i - 1][0]), String(_prof[i][1])])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	print("[LoadProfile] add + _ready chain %d ms over %d nodes" % [(int(_prof[-1][0]) - int(_prof[0][0])) / 1000, _prof.size()])
	for r in rows.slice(0, 20):
		if int(r[0]) < 1000:
			break
		print("[LoadProfile]   %5.1f ms  %s" % [int(r[0]) / 1000.0, r[1]])
	_prof.clear()
