extends Node3D
## RainFX: streaks of rain around the player from the blackout on (the audio layers come from audio_manager).
##
## Each drop belongs to a world column (x, z). The first time a column is used, a ray is cast down from above the roofline and
## the height of the first solid surface it meets is cached: that is where drops in that column END. Under a roof, porch cover,
## corridor ceiling or any overhang the drops therefore stop on the roof and never appear underneath it, and nothing is
## emitted inside the house. No particle-count tricks and no hard-coded footprint: the real level geometry decides.

const DROPS := 1600
const RADIUS := 12.0
const TOP_Y := 13.0           # spawn height (above the highest roof / tree)
const RAY_TOP := 20.0
const CELL := 0.6             # column cache resolution (m)
const FALL_SPEED := 22.0
const STREAK := Vector3(0.011, 0.7, 0.011)

var player: Node3D
var _mm: MultiMesh
var _mmi: MultiMeshInstance3D
var _pos := PackedVector3Array()
var _end_y := PackedFloat32Array()
var _cache: Dictionary = {}
var _basis := Basis.IDENTITY


func setup(p: Node3D) -> void:
	player = p
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	var m := BoxMesh.new()
	m.size = STREAK
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.78, 0.95, 0.32)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mat
	_mm.mesh = m
	_mm.instance_count = DROPS
	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = _mm
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mmi.top_level = true
	add_child(_mmi)
	_mmi.global_transform = Transform3D.IDENTITY
	_update_bounds()
	_basis = Basis(Vector3.FORWARD, deg_to_rad(4.0))   # a hair off vertical, like wind-driven rain
	_pos.resize(DROPS)
	_end_y.resize(DROPS)
	for i in DROPS:
		_respawn(i, true)


func _end_height(x: float, z: float) -> float:
	var key := Vector2i(floori(x / CELL), floori(z / CELL))
	if _cache.has(key):
		return _cache[key]
	if _cache.size() > 9000:
		_cache.clear()
	var y := -3.0
	var world := get_world_3d()
	if world != null:
		var q := PhysicsRayQueryParameters3D.create(Vector3((key.x + 0.5) * CELL, RAY_TOP, (key.y + 0.5) * CELL), Vector3((key.x + 0.5) * CELL, -6.0, (key.y + 0.5) * CELL))
		q.collision_mask = 1
		if player is CollisionObject3D:
			q.exclude = [(player as CollisionObject3D).get_rid()]
		var h := world.direct_space_state.intersect_ray(q)
		if not h.is_empty():
			y = float(h["position"].y)
	_cache[key] = y
	return y


func _respawn(i: int, scatter: bool) -> void:
	var c := player.global_position if player != null else Vector3.ZERO
	var x := c.x + randf_range(-RADIUS, RADIUS)
	var z := c.z + randf_range(-RADIUS, RADIUS)
	var e := _end_height(x, z)
	var top := TOP_Y
	if scatter:
		top = randf_range(minf(e, TOP_Y - 1.0), TOP_Y)
	_pos[i] = Vector3(x, top, z)
	_end_y[i] = e


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or _mm == null:
		return
	_update_bounds()
	var step := FALL_SPEED * delta
	for i in DROPS:
		var p := _pos[i]
		p.y -= step
		if p.y <= _end_y[i] + 0.05 or absf(p.x - player.global_position.x) > RADIUS + 1.0 or absf(p.z - player.global_position.z) > RADIUS + 1.0:
			_respawn(i, false)
			p = _pos[i]
		else:
			_pos[i] = p
		# Drops whose column ends above the spawn height (a roof higher than TOP_Y) are simply parked out of sight
		var vis := _end_y[i] < TOP_Y - 0.5
		_mm.set_instance_transform(i, Transform3D(_basis, p if vis else Vector3(0, -500, 0)))

func _update_bounds() -> void:
	if _mmi == null or not is_instance_valid(player): return
	# Vertices are world-space. The captive house lies beyond x300, outside
	# the old fixed box; a player-centred bound keeps rain visible there too.
	var c := player.global_position
	_mmi.custom_aabb = AABB(Vector3(c.x-RADIUS-2,-6,c.z-RADIUS-2),Vector3((RADIUS+2)*2,TOP_Y+7,(RADIUS+2)*2))
