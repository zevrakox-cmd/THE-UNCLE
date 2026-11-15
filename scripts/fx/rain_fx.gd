extends Node3D
## RainFX: streaks of rain around a follow point (the camera, via storm.gd) + ripple rings where they land.
##
## Each drop belongs to a world column (x, z). The first time a column is used, a ray is cast down from above the roofline and
## the height of the first solid surface it meets is cached: that is where drops in that column END. Under a roof, porch cover,
## corridor ceiling or any overhang the drops therefore stop on the roof and never appear underneath it, and nothing is
## emitted inside the house. Heights are relative to the follow point, so the rain also falls on the hills of the forest road.
##
## Forward+ (PC) uses Godot's own GPU rain instead: GPUParticles3D streaks plus a GPUParticlesCollisionHeightField3D that
## follows the camera. The heightfield is rendered from the VISIBLE geometry seen from above, so drops die on every real
## roof, balcony, tree and on the car's roof (also while it drives), whatever its physics layer, and each impact spawns a
## ripple through a sub-emitter. The CPU columns below are the GL Compatibility (phone) path.

var drops := 1600
var splashes := 120
var density := 1.0            # 0..1 of the drops are visible (drizzle .. downpour)
const RADIUS := 12.0
const TOP_ABOVE := 12.0       # spawn height above the follow point
const CELL := 0.6             # column cache resolution (m)
const FALL_SPEED := 22.0
const STREAK := Vector3(0.011, 0.7, 0.011)
const SPLASH_LIFE := 0.32

var player: Node3D
var _mm: MultiMesh
var _mmi: MultiMeshInstance3D
var _pos := PackedVector3Array()
var _end_y := PackedFloat32Array()
var _cache: Dictionary = {}
var _basis := Basis.IDENTITY
var _anchor := Vector3.INF
# ripples
var _sm: MultiMesh
var _smi: MultiMeshInstance3D
var _s_pos := PackedVector3Array()
var _s_age := PackedFloat32Array()
var _s_next := 0


var _gpu: GPUParticles3D = null
var _hf: GPUParticlesCollisionHeightField3D = null
const RAIN_LAYER := 1 << 19   # the rain itself is never baked into the heightfield
const SHELL_LAYER := 1 << 20  # physics layer 21: rain-only roof shells (nothing else collides with it)
const SHELL_TRI_BUDGET := 140000   # phone memory: enough for every roof of one area
const SKIP_NAMES := ["arbol", "tree", "planta", "plant", "leaf", "hoja", "grass", "pasto", "flor", "bush", "rain", "ripple",
	"wagon", "suv", "car", "police", "chachu", "uncle", "arm", "hand", "glass", "window", "cortina", "telara", "cable"]
var _shell_tris := 0
var _drop_mats: Array[ShaderMaterial] = []
var _curtains: Array[MeshInstance3D] = []
var _curtain_amt := 1.0


func setup(p: Node3D) -> void:
	player = p
	_build_curtain()
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		_setup_gpu()
		return
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = _drop_mesh(0.26)
	_mm.instance_count = drops
	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = _mm
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mmi.top_level = true
	_mmi.set_meta("psx_disable", true)
	add_child(_mmi)
	_mmi.global_transform = Transform3D.IDENTITY
	_basis = Basis(Vector3.FORWARD, deg_to_rad(4.0))   # a hair off vertical, like wind-driven rain
	_pos.resize(drops)
	_end_y.resize(drops)
	_build_ripples()
	_update_bounds()
	for i in drops:
		_respawn(i, true)
	# roofs that exist only as visuals get a rain-only collision shell (after the scene has batched its meshes)
	get_tree().create_timer(2.0).timeout.connect(_build_roof_shells)


func _build_ripples() -> void:
	_sm = MultiMesh.new()
	_sm.transform_format = MultiMesh.TRANSFORM_3D
	_sm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.orientation = PlaneMesh.FACE_Y
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _ring_tex()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = mat
	_sm.mesh = q
	_sm.instance_count = splashes
	_smi = MultiMeshInstance3D.new()
	_smi.multimesh = _sm
	_smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_smi.top_level = true
	_smi.set_meta("psx_disable", true)
	add_child(_smi)
	_smi.global_transform = Transform3D.IDENTITY
	_s_pos.resize(splashes)
	_s_age.resize(splashes)
	for i in splashes:
		_s_age[i] = SPLASH_LIFE
		_sm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3(0, -500, 0)))
		_sm.set_instance_color(i, Color(1, 1, 1, 0))


func _ring_tex() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var r := Vector2(x - 31.5, y - 31.5).length() / 31.5
			var a := clampf(1.0 - absf(r - 0.78) / 0.12, 0.0, 1.0) * (1.0 if r < 1.0 else 0.0)
			img.set_pixel(x, y, Color(0.8, 0.85, 0.95, a * 0.8))
	return ImageTexture.create_from_image(img)


func _end_height(x: float, z: float, ref_y: float) -> float:
	var key := Vector2i(floori(x / CELL), floori(z / CELL))
	if _cache.has(key):
		return _cache[key]
	if _cache.size() > 9000:
		_cache.clear()
	var y := ref_y - 8.0
	var world := get_world_3d()
	if world != null:
		var q := PhysicsRayQueryParameters3D.create(Vector3((key.x + 0.5) * CELL, ref_y + TOP_ABOVE + 8.0, (key.y + 0.5) * CELL), Vector3((key.x + 0.5) * CELL, ref_y - 8.0, (key.y + 0.5) * CELL))
		q.collision_mask = (0x1FFFFF & ~(1 << 3) & ~(1 << 19)) | SHELL_LAYER   # every solid layer + the roof shells; not interact boxes (8) or bake colliders (20)
		var pl := get_tree().get_first_node_in_group("player")
		if pl is CollisionObject3D:
			q.exclude = [(pl as CollisionObject3D).get_rid()]
		var h := world.direct_space_state.intersect_ray(q)
		if not h.is_empty():
			y = float(h["position"].y)
			# ceilings and roofs are often one-sided faces looking DOWN: a ray from above slips through their back.
			# Look up from the ground as well; anything overhead shelters this column (the drop ends up there, hidden
			# inside the roof, so from indoors no drop is ever seen).
			var top := Vector3((key.x + 0.5) * CELL, ref_y + TOP_ABOVE + 8.0, (key.y + 0.5) * CELL)
			var up := PhysicsRayQueryParameters3D.create(Vector3(top.x, y + 0.3, top.z), top)
			up.collision_mask = q.collision_mask
			up.exclude = q.exclude
			var hu := world.direct_space_state.intersect_ray(up)
			if not hu.is_empty():
				y = maxf(y, float(hu["position"].y))
	_cache[key] = y
	return y


func _respawn(i: int, scatter: bool) -> void:
	var c := player.global_position if player != null else Vector3.ZERO
	var x := c.x + randf_range(-RADIUS, RADIUS)
	var z := c.z + randf_range(-RADIUS, RADIUS)
	var e := _end_height(x, z, c.y)
	var top := c.y + TOP_ABOVE
	if scatter:
		top = randf_range(minf(e, top - 1.0), top)
	_pos[i] = Vector3(x, top, z)
	_end_y[i] = e


func _splash(p: Vector3) -> void:
	_s_pos[_s_next] = p + Vector3(0, 0.02, 0)
	_s_age[_s_next] = 0.0
	_s_next = (_s_next + 1) % splashes


func _process(delta: float) -> void:
	_update_curtain(delta)
	if _gpu != null:
		_process_gpu()
		return
	if player == null or not is_instance_valid(player) or _mm == null:
		return
	var c := player.global_position
	# the car moves under cached columns: keep its cabin dry (and forget columns it has driven over)
	var in_car := bool(Engine.get_meta("storm_in_car", false))
	if in_car and _anchor != Vector3.INF and _anchor.distance_to(c) > 1.5:
		_cache.clear()
	# a cut / teleport to somewhere else entirely: the old column heights mean nothing there
	if _anchor == Vector3.INF or _anchor.distance_to(c) > 60.0:
		_cache.clear()
		_anchor = c
		get_tree().create_timer(1.5).timeout.connect(_build_roof_shells)   # a new area (the captive house) may have new roofs
		for i in drops:
			_respawn(i, true)
	elif _anchor.distance_to(c) > 6.0:
		_anchor = c
	_update_bounds()
	var step := FALL_SPEED * delta
	var shown := int(drops * clampf(density, 0.0, 1.0))
	var top := c.y + TOP_ABOVE
	for i in drops:
		var p := _pos[i]
		p.y -= step
		if p.y <= _end_y[i] + 0.05 or absf(p.x - c.x) > RADIUS + 1.0 or absf(p.z - c.z) > RADIUS + 1.0:
			if p.y <= _end_y[i] + 0.05 and i < shown and (i & 3) == 0 and Vector2(p.x - c.x, p.z - c.z).length() < 8.0:
				_splash(Vector3(p.x, _end_y[i], p.z))
			_respawn(i, false)
			p = _pos[i]
		else:
			_pos[i] = p
		# drops whose column ends above the spawn height (a roof higher than the top) are parked out of sight
		var vis := i < shown and _end_y[i] < top - 0.5
		if vis and in_car and absf(p.x - c.x) < 1.6 and absf(p.z - c.z) < 2.6 and p.y < c.y + 0.6:
			vis = false
		_mm.set_instance_transform(i, Transform3D(_basis, p if vis else Vector3(0, -500, 0)))
	for i in splashes:
		if _s_age[i] >= SPLASH_LIFE:
			continue
		_s_age[i] += delta
		var k := clampf(_s_age[i] / SPLASH_LIFE, 0.0, 1.0)
		var sc := lerpf(0.04, 0.22, k)
		_sm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(sc, 1.0, sc)), _s_pos[i]))
		_sm.set_instance_color(i, Color(1, 1, 1, (1.0 - k) * 0.7))


func _update_bounds() -> void:
	if _mmi == null or not is_instance_valid(player): return
	# vertices are world-space: a bound around the follow point keeps the rain from being culled anywhere in the world
	var c := player.global_position
	var bb := AABB(Vector3(c.x - RADIUS - 2, c.y - 10, c.z - RADIUS - 2), Vector3((RADIUS + 2) * 2, TOP_ABOVE + 12, (RADIUS + 2) * 2))
	_mmi.custom_aabb = bb
	if _smi != null:
		_smi.custom_aabb = bb


# ---- Forward+: GPU rain with heightfield collision --------------------------------------------------------------------
func _setup_gpu() -> void:
	var life := (TOP_ABOVE + 14.0) / FALL_SPEED
	_gpu = GPUParticles3D.new()
	_gpu.name = "GpuRain"
	_gpu.top_level = true
	_gpu.local_coords = false
	_gpu.amount = drops   # thin soft streaks + the far curtain read as a downpour; more particles only cost frames
	_gpu.lifetime = life
	_gpu.preprocess = life
	_gpu.fixed_fps = 0
	_gpu.interpolate = true
	_gpu.visibility_aabb = AABB(Vector3(-RADIUS - 4, -30, -RADIUS - 4), Vector3((RADIUS + 4) * 2, 46, (RADIUS + 4) * 2))
	_gpu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gpu.layers = RAIN_LAYER | 1
	_gpu.collision_base_size = 0.02
	_gpu.set_meta("psx_disable", true)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(RADIUS, 0.5, RADIUS)
	pm.direction = Vector3(0.07, -1.0, 0.0)     # a hair off vertical, wind-driven
	pm.spread = 2.0
	pm.initial_velocity_min = FALL_SPEED * 0.9
	pm.initial_velocity_max = FALL_SPEED * 1.1
	pm.gravity = Vector3(0, -2.0, 0)
	pm.particle_flag_align_y = true
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	pm.collision_use_scale = false
	pm.sub_emitter_mode = ParticleProcessMaterial.SUB_EMITTER_AT_COLLISION
	pm.sub_emitter_amount_at_collision = 1
	_gpu.process_material = pm
	_gpu.draw_pass_1 = _drop_mesh(0.22)
	add_child(_gpu)
	# splash rings where a drop dies (sub-emitter)
	var sp := GPUParticles3D.new()
	sp.name = "GpuRipples"
	sp.top_level = true
	sp.local_coords = false
	sp.amount = maxi(splashes * 2, 96)
	sp.lifetime = SPLASH_LIFE
	sp.emitting = false   # driven by the rain's collisions only
	sp.layers = RAIN_LAYER | 1
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.visibility_aabb = _gpu.visibility_aabb
	sp.set_meta("psx_disable", true)
	var spm := ParticleProcessMaterial.new()
	spm.gravity = Vector3.ZERO
	spm.initial_velocity_min = 0.0
	spm.initial_velocity_max = 0.0
	spm.scale_min = 0.05
	spm.scale_max = 0.08
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.25))
	sc.add_point(Vector2(1, 1.0))
	var sct := CurveTexture.new()
	sct.curve = sc
	spm.scale_curve = sct
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.75))
	g.set_color(1, Color(1, 1, 1, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	spm.color_ramp = gt
	sp.process_material = spm
	var q := QuadMesh.new()
	q.size = Vector2(4, 4)
	q.orientation = PlaneMesh.FACE_Y
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.vertex_color_use_as_albedo = true
	rm.albedo_texture = _ring_tex()
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = rm
	sp.draw_pass_1 = q
	add_child(sp)
	_gpu.sub_emitter = _gpu.get_path_to(sp)
	# the collider: a top-down depth map of everything visible around the camera, re-rendered as it moves
	_hf = GPUParticlesCollisionHeightField3D.new()
	_hf.name = "RainRoofs"
	_hf.size = Vector3(RADIUS * 2 + 6, 44, RADIUS * 2 + 6)
	var tier := 2
	var gs := load("res://scripts/systems/graphics_settings.gd")
	if gs != null:
		tier = int(gs.call("current_tier"))
	_hf.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_256 if tier <= 2 else GPUParticlesCollisionHeightField3D.RESOLUTION_512
	# re-rendered only when the camera moves to new ground (it re-drew the whole scene every frame: the 0-2 FPS);
	# the moving car has its own particle collider (wagon_model.gd RainShield)
	_hf.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	_hf.follow_camera_enabled = true
	_hf.heightfield_mask = 0xFFFFF & ~RAIN_LAYER
	add_child(_hf)


func _process_gpu() -> void:
	if player == null or not is_instance_valid(player):
		return
	var c := player.global_position
	_gpu.global_position = Vector3(c.x, c.y + TOP_ABOVE, c.z)
	# indoors only the rain beyond the windows is seen, in the cellar none: emit less (the far curtain does the rest)
	var area := String(Engine.get_meta("storm_area", "outside"))
	var k := 1.0 if area == "outside" else (0.6 if area == "car" else (0.35 if area == "inside" else 0.0))
	_gpu.amount_ratio = clampf(density * k, 0.0, 1.0)
	_gpu.emitting = k > 0.0
	if _hf != null:
		_hf.global_position = Vector3(c.x, c.y + 4.0, c.z)


## GL Compatibility: the CPU columns stop on physics. Many roofs, porch covers and canopies are visual meshes only, so the
## rain fell straight through them into rooms. Give every overhead static mesh without collision a trimesh shell on a
## layer that only the rain's rays query (the player, the AI and the interaction probe never see it).
func _build_roof_shells() -> void:
	if not is_inside_tree() or _gpu != null:
		return
	var c := player.global_position if player != null and is_instance_valid(player) else Vector3.ZERO
	var made := 0
	for n in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.has_meta("rain_shell") or not mi.is_visible_in_tree() or mi.skeleton != NodePath(""):
			continue
		mi.set_meta("rain_shell", true)
		var nm := String(mi.name).to_lower()
		var skip := false
		for k in SKIP_NAMES:
			if nm.contains(k):
				skip = true
				break
		if skip or _has_body_above(mi):
			continue
		var ab := mi.global_transform * mi.get_aabb()
		if ab.size.x * ab.size.z < 1.5 or ab.end.y < c.y - 6.0:
			continue   # too small to shelter anyone, or far below (a cellar floor)
		var sh := mi.mesh.create_trimesh_shape()
		if sh == null:
			continue
		var tris := sh.get_faces().size() / 3
		if _shell_tris + tris > SHELL_TRI_BUDGET:
			continue
		_shell_tris += tris
		var body := StaticBody3D.new()
		body.name = "RainShell"
		body.collision_layer = SHELL_LAYER
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		if sh is ConcavePolygonShape3D:
			(sh as ConcavePolygonShape3D).backface_collision = true
		cs.shape = sh
		body.add_child(cs)
		mi.add_child(body)
		made += 1
	if made > 0:
		_cache.clear()
		print("[RainFX] roof shells: +%d meshes (%d tris)" % [made, _shell_tris])


func _has_body_above(n: Node) -> bool:
	var p := n
	while p != null:
		if p is CollisionObject3D:
			return true
		p = p.get_parent()
	for ch in n.get_children():
		if ch is CollisionObject3D:
			return true
	return false



# ---- the look of a drop and the far rain (shared by both renderers) ---------------------------------------------------
func _drop_mesh(opacity: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/rain_drop.gdshader")
	m.set_shader_parameter("opacity", opacity)
	m.set_shader_parameter("length_m", 0.75)
	_drop_mats.append(m)
	q.material = m
	return q


## Two thin cylinders of scrolling streaks around the camera (7 m and 15 m): the depth of a downpour for one draw each.
func _build_curtain() -> void:
	var sh := load("res://assets/shaders/rain_curtain.gdshader") as Shader
	var layers := [[7.0, 520.0, 0.10, 1.9], [15.0, 900.0, 0.075, 1.5]]
	for i in layers.size():
		var L: Array = layers[i]
		var cy := CylinderMesh.new()
		cy.top_radius = float(L[0])
		cy.bottom_radius = float(L[0])
		cy.height = 26.0
		cy.radial_segments = 48
		cy.rings = 1
		cy.cap_top = false
		cy.cap_bottom = false
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("columns", float(L[1]))
		m.set_shader_parameter("opacity", float(L[2]))
		m.set_shader_parameter("speed", float(L[3]))
		m.set_shader_parameter("seed", float(i) * 3.3)
		cy.material = m
		var mi := MeshInstance3D.new()
		mi.name = "RainCurtain%d" % i
		mi.mesh = cy
		mi.top_level = true
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = RAIN_LAYER | 1
		mi.set_meta("psx_disable", true)
		mi.extra_cull_margin = 4.0
		add_child(mi)
		_curtains.append(mi)


func _update_curtain(delta: float) -> void:
	if _curtains.is_empty() or player == null or not is_instance_valid(player):
		return
	# indoors the far rain lives behind the windows only (the near drops show through the glass): fade the curtain out
	var area := String(Engine.get_meta("storm_area", "outside"))
	var want := clampf(density, 0.0, 1.0) * (1.0 if area == "outside" else (0.6 if area == "car" else 0.0))
	_curtain_amt = move_toward(_curtain_amt, want, delta * 1.5)
	var flash := float(Engine.get_meta("storm_flash", 0.0))
	var c := player.global_position
	for mi in _curtains:
		mi.global_position = Vector3(c.x, c.y + 4.0, c.z)
		mi.visible = _curtain_amt > 0.01
		var m := (mi.mesh as CylinderMesh).material as ShaderMaterial
		m.set_shader_parameter("amount", _curtain_amt)
		m.set_shader_parameter("flash", flash)
	for m in _drop_mats:
		m.set_shader_parameter("flash", flash)
