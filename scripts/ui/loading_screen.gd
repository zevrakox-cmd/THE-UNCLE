extends CanvasLayer
## Loading screen for every heavy scene switch (menu -> house, house -> menu). The next scene loads on a background thread
## while the logo, a progress bar and a tip are on screen; after the switch the screen stays up a few seconds more so the
## house's own start-up work (collision, static batching, set dressing, occluder) happens behind it instead of as a freeze.
##   preload("res://scripts/ui/loading_screen.gd").go(get_tree(), "res://scenes/environment/house.tscn")

const UI := preload("res://scripts/ui/chilla_ui.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
const LOGO := "res://assets/ui/logo/the_uncle_logo.png"
const HOLD_AFTER := {"res://scenes/environment/house.tscn": 1.4}   # [21 Nov load time] was 3.2: the house start-up pass now runs at 0.8 s
## [21 Nov load time] files the scene's own setup load()s in its first frame (the intro, the station, the officer, the
## forest, the roadside dressing): read on background threads alongside the scene, held in memory, so those load()
## calls return at once instead of reading from disk inside the one long frame that builds the scene.
const RS := "res://assets/props/roadside/"
const WARM := {"res://scenes/environment/house.tscn": [
	"res://scenes/cinematics/intro_embedded.tscn",
	"res://assets/environment/gas_station/Models/Gas_station.fbx",
	"res://assets/characters/police/Character_17_Police.fbx",
	"res://assets/shaders/foliage_wind.gdshader",
	"res://assets/props/trees/slr/tree_rt_2.glb", "res://assets/props/trees/slr/tree_rt_2_1.glb",
	"res://assets/props/trees/slr/tree_rt_3.glb", "res://assets/props/trees/slr/tree_rt_1.glb",
	"res://assets/props/trees/slr/dead_tree_rt_2.glb", "res://assets/props/trees/slr/small_tree_rt_1.glb",
	RS + "fern_02/fern_02_1k.gltf", RS + "shrub_03/shrub_03_1k.gltf", RS + "shrub_04/shrub_04_1k.gltf",
	RS + "tree_stump_01/tree_stump_01_1k.gltf", RS + "dead_tree_trunk/dead_tree_trunk_1k.gltf",
	RS + "old_tyre/old_tyre_1k.gltf", RS + "can_rusted/can_rusted_1k.gltf", RS + "bleach_bottle/bleach_bottle_1k.gltf",
	RS + "plastic_bottle_gallon/plastic_bottle_gallon_1k.gltf", RS + "cardboard_box_01/cardboard_box_01_1k.gltf",
	RS + "modular_electricity_poles/modular_electricity_poles_1k.gltf",
]}
static var _kept: Array = []
static var last_load_s := 0.0   # [21 Nov] New Game -> the screen lifts, shown in the fps readout for testers        # the warmed resources stay referenced (else the cache would drop them)
var _warm: Array = []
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
	var err := ResourceLoader.load_threaded_request(_path, "PackedScene", false)
	_kept.clear()
	for wp in WARM.get(_path, []):
		if ResourceLoader.exists(wp) and ResourceLoader.load_threaded_request(wp, "", true) == OK:
			_warm.append(wp)
	if err != OK:
		push_warning("LoadingScreen: threaded load failed (%d), loading directly" % err)
		_switch(load(_path) as PackedScene)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP   # nothing underneath reacts while loading
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 18)
	_root.add_child(col)
	if ResourceLoader.exists(LOGO):
		var tr := TextureRect.new()
		tr.texture = load(LOGO) as Texture2D
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(0, 260)
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		col.add_child(tr)
	else:
		var title := UI.label("THE UNCLE", 64, UI.BONE, true)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(title)
	var tip := UI.label(I18N.sub_str(TIPS[randi() % TIPS.size()]), 18, UI.DIM)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(tip)
	# thin progress line along the bottom
	_bar_back = ColorRect.new()
	_bar_back.color = Color(0.12, 0.10, 0.10)
	_root.add_child(_bar_back)
	_bar = ColorRect.new()
	_bar.color = UI.BLOOD_HI
	_root.add_child(_bar)
	_layout_bar(0.0)


func _layout_bar(p: float) -> void:
	var vs := get_viewport().get_visible_rect().size
	var w := vs.x * 0.5
	var y := vs.y * 0.86
	_bar_back.position = Vector2((vs.x - w) * 0.5, y)
	_bar_back.size = Vector2(w, 3)
	_bar.position = _bar_back.position
	_bar.size = Vector2(w * clampf(p, 0.0, 1.0), 3)


var _t0 := 0
var _t_switch := 0
var _frames_after := 0

func _process(delta: float) -> void:
	_shown += delta
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	if _switched:
		_frames_after += 1
		if _frames_after == 1 or _frames_after == 3:
			# [21 Nov load time] the frame after change_scene carries the whole scene's _ready chain; the next ones its
			# first draw (shader compiles, texture uploads)
			print("[LoadTime] +%d ms after the switch (frame %d)" % [Time.get_ticks_msec() - _t_switch, _frames_after])
		_hold -= delta
		_layout_bar(1.0)
		if _hold <= 0.0:
			set_process(false)
			if _t0 > 0:
				last_load_s = (Time.get_ticks_msec() - _t0) / 1000.0
				print("[LoadTime] total %.1f s (%s)" % [last_load_s, _path.get_file()])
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
	# the warm files: collect the finished ones; the switch waits for them (they run in parallel with the scene)
	var warm_done := 0
	var wi := _warm.size() - 1
	while wi >= 0:
		var ws := ResourceLoader.load_threaded_get_status(_warm[wi])
		if ws == ResourceLoader.THREAD_LOAD_LOADED:
			_kept.append(ResourceLoader.load_threaded_get(_warm[wi]))
			_warm.remove_at(wi)
		elif ws != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_warm.remove_at(wi)   # failed / invalid: the scene loads it itself, as before
		wi -= 1
	var main_p := float(prog[0]) if not prog.is_empty() else 0.0
	_layout_bar(0.9 * (main_p * 0.8 + (0.2 if _warm.is_empty() else 0.0)))
	if st == ResourceLoader.THREAD_LOAD_LOADED and _shown > 0.4 and (_warm.is_empty() or _shown > 25.0):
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
	print("[LoadTime] t=%d background load %d ms (%s)" % [_t_switch, _t_switch - _t0, _path.get_file()])
	_switched = true
	_hold = float(HOLD_AFTER.get(_path, 0.8))
	if packed == null:
		get_tree().change_scene_to_file(_path)
	else:
		get_tree().change_scene_to_packed(packed)
