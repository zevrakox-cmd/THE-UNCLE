extends Node
## ShaderWarmup: no first-use hitches on phones.
## GL Compatibility compiles a material's shader the first time it is drawn under a new light setup (the torch's shadowed
## spot, a shadowed lamp, the moonlight). On a Mali that is a visible stall right when it matters (the torch coming on,
## the blackout, a scare). This draws every material in the scene once, under every light type, in an off-screen
## SubViewport with its own world - nothing is ever visible - for a few frames, then frees itself.
##   ShaderWarmup.run(root)   # after a scene / a chapter's geometry is built (call again for content added later)

const FRAMES := 2            # frames each batch stays on screen
const PER_FRAME := 12        # materials added per batch: never hundreds of compiles in one frame (a Mali watchdog risk)
const CAP := 110             # phones (GL Compatibility): [20 Nov] was 36 - every other material compiled the first time it
                             # was seen, a stall on a Mali in the middle of play ("stutters like something loading");
                             # still 12 per batch (no compile storm in one frame), ~19 frames under the loading / fade
const CAP_PC := 160          # PC: the whole scene (the captive house + forest is ~120 unique materials); ~27 frames

var _sv: SubViewport = null
var _n := 0
var _mats: Array[Material] = []
var _next := 0
var _quad: QuadMesh = null
var _side := 1


static func run(root: Node) -> void:
	if root == null or not root.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var w: Node = (load("res://scripts/fx/shader_warmup.gd") as GDScript).new()
	w.name = "ShaderWarmup"
	root.add_child(w)
	w.call("build", root)


func build(root: Node) -> void:
	var mats: Array[Material] = []
	var seen := {}
	for n in root.get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if gi.material_override != null:
			_take(gi.material_override, mats, seen)
		var mi := gi as MeshInstance3D
		if mi != null and mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				_take(mi.get_active_material(s), mats, seen)
		# the instanced forest / props (MultiMesh): the materials live on the mesh
		var mmi := gi as MultiMeshInstance3D
		if mmi != null and mmi.multimesh != null and mmi.multimesh.mesh != null:
			for s2 in mmi.multimesh.mesh.get_surface_count():
				_take(mmi.multimesh.mesh.surface_get_material(s2), mats, seen)
		var cp := gi as CPUParticles3D
		if cp != null and cp.mesh != null and cp.mesh.get_surface_count() > 0:
			_take(cp.mesh.surface_get_material(0), mats, seen)
		if mats.size() >= (CAP if OS.has_feature("mobile") else CAP_PC):
			break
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
	_side = int(ceil(sqrt(float(PER_FRAME))))
	print("[ShaderWarmup] %d materials" % mats.size())


func _mat_sig(m: Material) -> String:
	if m is ShaderMaterial:
		var sm := m as ShaderMaterial
		var sh := sm.shader.resource_path if sm.shader != null else "null"
		return "sh:%s" % sh
	if m is BaseMaterial3D:
		var bm := m as BaseMaterial3D
		return "std:%d:%d:%d:%s:%s:%s:%s" % [
			bm.shading_mode, bm.transparency, bm.cull_mode,
			bm.albedo_texture != null, bm.normal_enabled, bm.roughness_texture != null, bm.emission_enabled
		]
	return str(m.get_class())


func _take(m: Material, mats: Array[Material], seen: Dictionary) -> void:
	if m == null:
		return
	var sig := _mat_sig(m)
	if seen.has(sig):
		return
	seen[sig] = true
	mats.append(m)


func _process(_delta: float) -> void:
	if _sv == null:
		return
	_n += 1
	if _n % FRAMES != 1:
		return
	# swap in the next batch of materials
	for c in _sv.get_children():
		if c is MeshInstance3D:
			c.queue_free()
	if _next >= _mats.size():
		_sv = null
		queue_free()
		return
	for k in PER_FRAME:
		if _next >= _mats.size():
			break
		var q := MeshInstance3D.new()
		q.mesh = _quad
		q.material_override = _mats[_next]
		q.position = Vector3((k % _side - _side * 0.5) * 0.1, (k / _side - _side * 0.5) * 0.1, 0.0)
		_sv.add_child(q)
		_next += 1
