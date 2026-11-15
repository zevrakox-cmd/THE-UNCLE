extends Node3D
## RainFX: streaks of rain around a follow point (the camera, via storm.gd) + ripple rings where they land.
##
## Each drop belongs to a world column (x, z). The first time a column is used, a ray is cast down from above the roofline and
## the height of the first solid surface it meets is cached: that is where drops in that column END. Under a roof, porch cover,
## corridor ceiling or any overhang the drops therefore stop on the roof and never appear underneath it, and nothing is
## emitted inside the house. Heights are relative to the follow point, so the rain also falls on the hills of the forest road.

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


func setup(p: Node3D) -> void:
	player = p
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	var m := BoxMesh.new()
	m.size = STREAK
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.78, 0.95, 0.30)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mat
	_mm.mesh = m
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
		q.collision_mask = 1
		var pl := get_tree().get_first_node_in_group("player")
		if pl is CollisionObject3D:
			q.exclude = [(pl as CollisionObject3D).get_rid()]
		var h := world.direct_space_state.intersect_ray(q)
		if not h.is_empty():
			y = float(h["position"].y)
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
	if player == null or not is_instance_valid(player) or _mm == null:
		return
	var c := player.global_position
	# a cut / teleport to somewhere else entirely: the old column heights mean nothing there
	if _anchor == Vector3.INF or _anchor.distance_to(c) > 60.0:
		_cache.clear()
		_anchor = c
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
