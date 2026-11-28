extends Node
## ShaderWarmup: no first-use hitches on phones.
## GL Compatibility compiles a material's shader the first time it is drawn under a new light setup (the torch's shadowed
## spot, a shadowed lamp, the moonlight). On a Mali that is a visible stall right when it matters (the torch coming on,
## the blackout, a scare). This draws every material in the scene once, under every light type, in an off-screen
## SubViewport with its own world - nothing is ever visible - for a few frames, then frees itself.
##   ShaderWarmup.run(root)   # after a scene / a chapter's geometry is built (call again for content added later)
## [P0-03] Materials are warmed by type, not by instance: one per shader variant (a ShaderMaterial's shader, or a
## BaseMaterial3D's full feature key: every flag, feature, mode and which texture slots are used, the inputs the engine
## builds its StandardMaterial3D shader from) and per draw path (a plain mesh, or a MultiMesh / CPUParticles3D, which
## compiles an instancing variant). A hundred copies of the same brick material take one slot.
##   ShaderWarmup.watch(tree)  # once the loading screen has lifted: logs "[SPIKE] shader ..." for every late compile

const FRAMES := 2            # frames each batch stays on screen
const PER_FRAME := 12        # materials added per batch: never hundreds of compiles in one frame (a Mali watchdog risk)
const CAP := 110             # phones (GL Compatibility): [20 Nov] was 36 - every other material compiled the first time it
                             # was seen, a stall on a Mali in the middle of play ("stutters like something loading");
                             # still 12 per batch (no compile storm in one frame), ~19 frames under the loading / fade
const CAP_PC := 160          # PC: the whole scene (the captive house + forest is ~120 unique materials); ~27 frames

var _sv: SubViewport = null
var _n := 0
var _mats: Array[Material] = []
var _multi: Array[bool] = []   # [P0-03] true: drawn through a MultiMesh (the instancing variant)
var _next := 0
var _quad: QuadMesh = null
var _side := 1
var _t0 := 0


static func run(root: Node) -> void:
	if root == null or not root.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var w: Node = (load("res://scripts/fx/shader_warmup.gd") as GDScript).new()
	w.name = "ShaderWarmup"
	root.add_child(w)
	w.call("build", root)


func build(root: Node) -> void:
	var mats: Array[Material] = []
	var multi: Array[bool] = []
	var seen := {}
	var slots := 0
	var cap := CAP if OS.has_feature("mobile") else CAP_PC
	for n in root.get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		var mmi := gi as MultiMeshInstance3D
		var cp := gi as CPUParticles3D
		var instanced := mmi != null or cp != null   # CPUParticles3D draws through a MultiMesh too
		if gi.material_override != null:
			slots += 1
			_take(gi.material_override, instanced, mats, multi, seen)
		var mi := gi as MeshInstance3D
		if mi != null and mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				slots += 1
				_take(mi.get_active_material(s), false, mats, multi, seen)
		# the instanced forest / props (MultiMesh): the materials live on the mesh
		if mmi != null and mmi.multimesh != null and mmi.multimesh.mesh != null:
			for s2 in mmi.multimesh.mesh.get_surface_count():
				slots += 1
				_take(mmi.multimesh.mesh.surface_get_material(s2), true, mats, multi, seen)
		if cp != null and cp.mesh != null and cp.mesh.get_surface_count() > 0:
			slots += 1
			_take(cp.mesh.surface_get_material(0), true, mats, multi, seen)
	var total := mats.size()
	if mats.size() > cap:
		mats.resize(cap)
		multi.resize(cap)
	print("[ShaderWarmup] %d shader types from %d material slots (%d warmed, cap %d)" % [total, slots, mats.size(), cap])
	if mats.is_empty():
		queue_free()
		return
	_sv = SubViewport.new()
	_sv.size = Vector2i(96, 96)
	_sv.own_world_3d = true
	_sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_sv)
	var main_world := (root as Node3D).get_world_3d() if root is Node3D else root.get_viewport().world_3d
	if main_world != null and main_world.environment != null:
		var we := WorldEnvironment.new()
		we.environment = main_world.environment
		_sv.add_child(we)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0, 3.0)
	cam.fov = 70.0
	_sv.add_child(cam)
	cam.current = true
	# every light kind the game uses: shadowed spot (the torch), plain spot (its spill), shadowed + plain omni, the moon
	var spot := SpotLight3D.new()
	spot.shadow_enabled = true
	spot.spot_range = 8.0
	spot.position = Vector3(0, 0, 2.0)
	_sv.add_child(spot)
	var spot2 := SpotLight3D.new()
	spot2.spot_range = 8.0
	spot2.position = Vector3(0.3, 0, 2.0)
	_sv.add_child(spot2)
	var omni := OmniLight3D.new()
	omni.shadow_enabled = true
	omni.omni_range = 6.0
	omni.position = Vector3(0, 1, 1.5)
	_sv.add_child(omni)
	var omni2 := OmniLight3D.new()
	omni2.omni_range = 6.0
	omni2.position = Vector3(1, -1, 1.5)
	_sv.add_child(omni2)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-50, 20, 0)
	_sv.add_child(sun)
	# a grid of small quads, a few materials at a time (see _process)
	_quad = QuadMesh.new()
	_quad.size = Vector2(0.09, 0.09)
	_mats = mats
	_multi = multi
	_side = int(ceil(sqrt(float(PER_FRAME))))
	_t0 = Time.get_ticks_msec()


## [P0-03] the BaseMaterial3D properties its generated shader depends on, besides the flags, features and texture slots
const _STD_MODES := ["shading_mode", "transparency", "blend_mode", "cull_mode", "depth_draw_mode", "diffuse_mode",
		"specular_mode", "billboard_mode", "texture_filter", "alpha_antialiasing_mode", "emission_operator",
		"distance_fade_mode", "detail_uv_layer", "detail_blend_mode", "roughness_texture_channel",
		"metallic_texture_channel", "ao_texture_channel", "refraction_texture_channel", "heightmap_deep_parallax",
		"proximity_fade_enabled", "vertex_color_use_as_albedo", "vertex_color_is_srgb", "use_point_size",
		"stencil_mode"]


## One string per shader variant: materials with the same signature compile the same shader.
static func signature(m: Material, instanced: bool = false) -> String:
	var draw := ":mm" if instanced else ""
	if m is ShaderMaterial:
		var sh := (m as ShaderMaterial).shader
		if sh == null:
			return "sh:null" + draw
		return "sh:%s%s" % [sh.resource_path if not sh.resource_path.is_empty() else str(sh.get_instance_id()), draw]
	if m is BaseMaterial3D:
		var bm := m as BaseMaterial3D
		var flags := 0
		for f in BaseMaterial3D.FLAG_MAX:
			if bm.get_flag(f):
				flags |= 1 << f
		var feats := 0
		for f2 in BaseMaterial3D.FEATURE_MAX:
			if bm.get_feature(f2):
				feats |= 1 << f2
		var texs := 0
		for t in BaseMaterial3D.TEXTURE_MAX:
			if bm.get_texture(t) != null:
				texs |= 1 << t
		var modes := PackedStringArray()
		for p in _STD_MODES:
			var v: Variant = bm.get(p)
			modes.append(str(v) if v != null else "-")
		return "std:%x:%x:%x:%s%s" % [flags, feats, texs, ",".join(modes), draw]
	return str(m.get_class()) + draw


func _take(m: Material, instanced: bool, mats: Array[Material], multi: Array[bool], seen: Dictionary) -> void:
	if m == null:
		return
	var sig := signature(m, instanced)
	if seen.has(sig):
		return
	seen[sig] = true
	mats.append(m)
	multi.append(instanced)
	# a next_pass material (outlines, a second pass) is a shader of its own
	if m.next_pass != null:
		_take(m.next_pass, instanced, mats, multi, seen)


func _process(_delta: float) -> void:
	if _watching:
		_watch_frame()
		return
	if _sv == null:
		return
	_n += 1
	if _n % FRAMES != 1:
		return
	# swap in the next batch of materials
	for c in _sv.get_children():
		if c is MeshInstance3D or c is MultiMeshInstance3D:
			c.queue_free()
	if _next >= _mats.size():
		print("[ShaderWarmup] done: %d shader types in %d ms" % [_mats.size(), Time.get_ticks_msec() - _t0])
		_sv = null
		queue_free()
		return
	for k in PER_FRAME:
		if _next >= _mats.size():
			break
		var pos := Vector3((k % _side - _side * 0.5) * 0.1, (k / _side - _side * 0.5) * 0.1, 0.0)
		if _multi[_next]:
			# the instancing variant: one quad through a MultiMesh
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _quad
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D(Basis(), pos))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = _mats[_next]
			_sv.add_child(mmi)
		else:
			var q := MeshInstance3D.new()
			q.mesh = _quad
			q.material_override = _mats[_next]
			q.position = pos
			_sv.add_child(q)
		_next += 1


# --- [P0-03] late compiles. After the loading screen has lifted, every frame in which the renderer compiled pipelines
# (Performance PIPELINE_COMPILATIONS_*) logs "[SPIKE] shader ..." with the counts and the frame time. Where the renderer
# counts no compiles (the counters stay at 0), a frame over SPIKE_MS logs "[SPIKE] shader? ..." instead. For the session.
const _PIPE := [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH,
		Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW,
		Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]
const _PIPE_NAMES := ["canvas", "mesh", "surface", "draw", "specialization"]
const SPIKE_MS := 50.0

var _watching := false
var _pipe_last: Array = []
var _frame_us := 0


static func watch(tree: SceneTree) -> void:
	if tree == null or DisplayServer.get_name() == "headless" or tree.root.get_node_or_null("ShaderSpikeWatch") != null:
		return
	var w: Node = (load("res://scripts/fx/shader_warmup.gd") as GDScript).new()
	w.name = "ShaderSpikeWatch"
	w.set("_watching", true)
	w.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child(w)


func _ready() -> void:
	if _watching:
		_pipe_last = _pipe_counts()


func _pipe_counts() -> Array:
	var out: Array = []
	for m in _PIPE:
		out.append(int(Performance.get_monitor(m)))
	return out


func _watch_frame() -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _frame_us) / 1000.0 if _frame_us > 0 else 0.0
	_frame_us = now
	var counts := _pipe_counts()
	var parts := PackedStringArray()
	var total := 0
	for i in counts.size():
		var d := int(counts[i]) - (int(_pipe_last[i]) if i < _pipe_last.size() else 0)
		if d > 0:
			parts.append("%s %d" % [_PIPE_NAMES[i], d])
			total += d
	_pipe_last = counts
	if total > 0:
		print("[SPIKE] shader %d compiled (%s), frame %.1f ms, scene %s" % [total, ", ".join(parts), ms, _scene_name()])
	elif ms > SPIKE_MS:
		print("[SPIKE] shader? frame %.1f ms with no pipeline compile counted, scene %s" % [ms, _scene_name()])


func _scene_name() -> String:
	var cs := get_tree().current_scene if is_inside_tree() else null
	return String(cs.name) if cs != null else "-"
