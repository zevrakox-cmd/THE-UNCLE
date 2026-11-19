extends RefCounted

## C.3: drop-in replacement for NavigationAgent3D used by GuestNavigation.
##
## The runtime-baked NavigationMesh was unusable (238 polygons for the whole map, nearly all on furniture
## tops at y 1.0-1.5, the interior floors missing), so every wander/chase target reported "unreachable" and
## the Guest jittered in place. This agent plans on a lazily-built walkability grid over the REAL collision
## world (floor ray + capsule overlap test, per-cell floor height, so stairs/ramps work) with A* and string
## pulling. It exposes the small NavigationAgent3D surface GuestNavigation already uses.

const CELL := 0.3
const MAX_STEP := 0.45            # max floor-height change between neighbouring cells (stairs ~0.22 / cell)
const NODE_BUDGET := 6000
const PATH_DESIRED := 0.45
const PLAN_BUDGET_USEC := 18000

var target_desired_distance: float = 0.8
var _body: CharacterBody3D
var _target: Vector3 = Vector3.INF
var _path: Array[Vector3] = []
var _idx: int = 0
var _reachable: bool = false
var _partial := false
var _cache: Dictionary = {}
var _temp_block: Dictionary = {}   # (ix,iz) -> expiry msec; wedge recovery blocks cells only briefly
var _cap: CapsuleShape3D

var target_position: Vector3:
	get:
		return _target
	set(v):
		_target = v
		_replan()

func _init(body: CharacterBody3D) -> void:
	_body = body
	_cap = CapsuleShape3D.new()
	_cap.radius = 0.29   # stairs are only ~1.2 m wide; wedge recovery handles tight corners
	_cap.height = 1.5

func is_target_reachable() -> bool:
	return _reachable

func has_traversable_path() -> bool:
	return _path.size() > 1

func get_current_navigation_path() -> PackedVector3Array:
	return PackedVector3Array(_path)

func is_navigation_finished() -> bool:
	if _partial:
		return false
	if _path.is_empty():
		return true
	var last: Vector3 = _path[_path.size() - 1]
	return _idx >= _path.size() - 1 and _flat_dist(_body.global_position, last) < target_desired_distance

func get_next_path_position() -> Vector3:
	# [20 Nov perf] through the same 5-a-second cap as _replan: standing at a partial path's end replanned every tick
	if _partial and not _path.is_empty() and _flat_dist(_body.global_position, _path[-1]) < target_desired_distance 			and Time.get_ticks_msec() - _plan_ms >= 200:
		_plan(_target)
	_check_stall()
	if _path.is_empty():
		return _body.global_position
	var p := _body.global_position
	while _idx < _path.size() - 1 and _flat_dist(p, _path[_idx]) < PATH_DESIRED:
		_idx += 1
	return _path[_idx]

func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# --- walkability grid ------------------------------------------------------------------------------
func _key(ix: int, iz: int, level: int) -> int:
	return ((ix + 4096) * 8192 + (iz + 4096)) * 64 + clampi(level + 8, 0, 63)

## Floor height of cell (ix,iz) near `hint`, or NAN when not standable by a Guest-sized capsule.
func _cell_y(ix: int, iz: int, hint: float) -> float:
	var xz := ix * 100003 + iz
	if _temp_block.has(xz):
		if Time.get_ticks_msec() < int(_temp_block[xz]):
			return NAN
		_temp_block.erase(xz)
	var level := int(round(hint / 0.5))
	var k := _key(ix, iz, level)
	if _cache.has(k):
		return _cache[k]
	var x := ix * CELL
	var z := iz * CELL
	var space := _body.get_world_3d().direct_space_state
	var result := NAN
	var rq := PhysicsRayQueryParameters3D.create(Vector3(x, hint + 0.7, z), Vector3(x, hint - 0.9, z), 1)
	var hit := space.intersect_ray(rq)
	if not hit.is_empty():
		var fy: float = hit["position"].y
		if absf(fy - hint) <= MAX_STEP + 0.1:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = _cap
			q.collision_mask = 1
			q.transform = Transform3D(Basis.IDENTITY, Vector3(x, fy + 0.34 + 0.75, z))  # lifted so the capsule bottom clears the uphill side of a ramp
			if space.intersect_shape(q, 1).is_empty():
				result = fy
	_cache[k] = result
	return result

var last_expanded: int = 0
var last_start := Vector3.ZERO
var _plan_ms: int = 0
var _plan_target := Vector3.INF
var _stall_ref_pos := Vector3.INF
var _stall_ref_ms: int = 0

## Wedge recovery (time based): no real progress for 1.2 s while a path is active means the body is stuck on
## something the grid thinks is clear. Mark the cells of the first path segment blocked and plan around them.
func _note_wedge_and_block() -> void:
	if _path.size() < 2:
		return
	var p0 := _body.global_position
	var nxt: Vector3 = _path[mini(_idx, _path.size() - 1)]
	var dir := Vector3(nxt.x - p0.x, 0, nxt.z - p0.z)
	if dir.length() < 0.01:
		return
	dir = dir.normalized()
	for i in range(1, 4):
		var q := p0 + dir * (CELL * i)
		var ix := roundi(q.x / CELL)
		var iz := roundi(q.z / CELL)
		_temp_block[ix * 100003 + iz] = Time.get_ticks_msec() + 6000

func _check_stall() -> void:
	if _path.is_empty() or is_navigation_finished():
		_stall_ref_pos = Vector3.INF
		return
	var now := Time.get_ticks_msec()
	var p := _body.global_position
	if _stall_ref_pos == Vector3.INF or p.distance_to(_stall_ref_pos) > 0.25:
		_stall_ref_pos = p
		_stall_ref_ms = now
		return
	if now - _stall_ref_ms > 1200:
		_note_wedge_and_block()
		_stall_ref_pos = Vector3.INF
		var t := _target
		_plan(t)

func _floor_under(p: Vector3) -> float:
	var space := _body.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.7, 0), p + Vector3(0, -0.9, 0), 1))
	return NAN if hit.is_empty() else float(hit["position"].y)

func _replan() -> void:
	# Throttle: a moving target (the player) re-sets target_position every frame; replanning at that rate
	# is wasteful and made paths flap. Keep the current path unless the target moved >1.2 m or 250 ms passed.
	var now := Time.get_ticks_msec()
	if not _path.is_empty() and _plan_target != Vector3.INF and _target.distance_to(_plan_target) < 1.2 and now - _plan_ms < 250 and not is_navigation_finished():
		return
	# never more than 5 plans a second: a partial path (the target off the grid, e.g. outside after the escape) finished
	# at once and replanned EVERY frame - 18+ ms each, the game fell to 7-30 fps outside (perfcap, 16 Nov)
	if _plan_ms > 0 and now - _plan_ms < 200 and not _path.is_empty():
		return
	# open ground with a clear straight line to the target: walk straight at it, no search at all
	if _direct_line_ok():
		_plan_ms = now
		_plan_target = _target
		_path = [_target]
		_idx = 0
		_reachable = true
		_partial = false
		return
	_plan(_target)


## A clear straight walk: close enough, about level, and nothing solid at knee or chest height on the way.
func _direct_line_ok() -> bool:
	if _target == Vector3.INF or _body == null or not _body.is_inside_tree():
		return false
	var a := _body.global_position
	var b := _target
	if absf(a.y - b.y) > 0.7 or a.distance_to(b) > 45.0:
		return false
	var space := _body.get_world_3d().direct_space_state
	for hgt in [0.35, 1.1]:
		var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, hgt, 0), b + Vector3(0, hgt, 0), 1)
		q.exclude = [_body.get_rid()]
		if not space.intersect_ray(q).is_empty():
			return false
	# the ground must carry him the whole way (no stairwell or ditch in between): sample the floor every 2 m
	var steps := int(a.distance_to(b) / 2.0)
	for i in range(1, steps + 1):
		var p := a.lerp(b, float(i) / float(steps + 1))
		var f := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), p - Vector3(0, 1.0, 0), 1))
		if f.is_empty() or absf((f.position as Vector3).y - p.y) > 0.5:
			return false
	return true

func _plan(_t: Vector3) -> void:
	var began := Time.get_ticks_usec()
	_plan_ms = Time.get_ticks_msec()
	_plan_target = _target
	_path.clear()
	_idx = 0
	_reachable = false
	_partial = false
	if _target == Vector3.INF or _body == null or not _body.is_inside_tree() or _target.y > 500.0:
		return
	var start_h := _body.global_position.y
	var sx := roundi(_body.global_position.x / CELL)
	var sz := roundi(_body.global_position.z / CELL)
	var sy := _cell_y(sx, sz, start_h)
	if is_nan(sy):
		# Body may overlap geometry slightly: accept the nearest standable neighbour as the start.
		var found := false
		var bx := sx
		var bz := sz
		for r in range(1, 5):
			for dx in range(-r, r + 1):
				for dz in range(-r, r + 1):
					if found:
						break
					var y := _cell_y(bx + dx, bz + dz, start_h)
					if is_nan(y):
						continue
					# prefer a cell that is part of open space (>= 4 standable neighbours), not an isolated pocket
					var open_n := 0
					for ddx in range(-1, 2):
						for ddz in range(-1, 2):
							if (ddx != 0 or ddz != 0) and not is_nan(_cell_y(bx + dx + ddx, bz + dz + ddz, y)):
								open_n += 1
					if open_n >= 4:
						sx = bx + dx
						sz = bz + dz
						sy = y
						found = true
		if not found:
			# Wedged in a tight spot (doorway/corner): accept the real floor under the body and let the
			# first path segments pull it out; the neighbour cells are searched with a slim capsule.
			var fy0 := _floor_under(_body.global_position)
			if is_nan(fy0):
				return
			sy = fy0
			var slim := false
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					if slim:
						break
					var y := _cell_y(bx + dx, bz + dz, start_h)
					if not is_nan(y):
						slim = true
			# keep (sx, sz) as the body cell; neighbours are validated normally during A*
			_cache[_key(sx, sz, int(round(sy / 0.5)))] = sy
	var gx := roundi(_target.x / CELL)
	var gz := roundi(_target.z / CELL)
	var gy := _cell_y(gx, gz, _target.y)
	var goal_exact := not is_nan(gy)
	if is_nan(gy):
		var best_d := 1e9
		var ok := false
		var cx := gx
		var cz := gz
		for dx in range(-4, 5):
			for dz in range(-4, 5):
				var y := _cell_y(cx + dx, cz + dz, _target.y)
				if not is_nan(y) and float(dx * dx + dz * dz) < best_d:
					best_d = dx * dx + dz * dz
					gx = cx + dx
					gz = cz + dz
					gy = y
					ok = true
		if not ok:
			return
	# A*
	var skey := _key(sx, sz, int(round(sy / 0.5)))
	var open: Array = [[0.0, skey]]
	var nodes := {}   # key -> [ix, iz, y, g, parent_key]
	nodes[skey] = [sx, sz, sy, 0.0, -1]
	var best_key := skey
	var best_h := 1e9
	var goal_key := -1
	var expanded := 0
	var closed := {}
	while not open.is_empty() and expanded < NODE_BUDGET:
		# On the larger captive plot, unbounded collision queries froze the
		# main thread for seconds. Follow the best safe prefix, then continue.
		if expanded > 4 and expanded % 8 == 0 and Time.get_ticks_usec() - began > PLAN_BUDGET_USEC:
			break
		var mi := 0
		for i in range(1, open.size()):
			if open[i][0] < open[mi][0]:
				mi = i
		var cur: Array = open[mi]
		open.remove_at(mi)
		var ck: int = cur[1]
		if closed.has(ck):
			continue
		closed[ck] = true
		expanded += 1
		var n: Array = nodes[ck]
		var h := Vector2(n[0] - gx, n[1] - gz).length() + absf(float(n[2]) - gy) * 2.0
		if h < best_h:
			best_h = h
			best_key = ck
		if n[0] == gx and n[1] == gz and absf(float(n[2]) - gy) < 0.6:
			goal_key = ck
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var nx: int = n[0] + d.x
			var nz: int = n[1] + d.y
			var ny := _cell_y(nx, nz, n[2])
			if is_nan(ny):
				continue
			if absf(ny - float(n[2])) > MAX_STEP:
				continue
			if d.x != 0 and d.y != 0:
				if is_nan(_cell_y(n[0] + d.x, n[1], n[2])) or is_nan(_cell_y(n[0], n[1] + d.y, n[2])):
					continue
			var nk := _key(nx, nz, int(round(ny / 0.5)))
			if closed.has(nk):
				continue
			# A CharacterBody3D cannot climb ledges (the player has a step-up routine, the Guest does not):
			# the floor must change smoothly along the edge, i.e. a ramp is fine but a 0.3 m lip is not.
			if not _edge_ok(n[0] * CELL, float(n[2]), n[1] * CELL, nx * CELL, nz * CELL):
				continue
			var step_cost := 1.414 if (d.x != 0 and d.y != 0) else 1.0
			var g: float = float(n[3]) + step_cost
			if nodes.has(nk) and float(nodes[nk][3]) <= g:
				continue
			nodes[nk] = [nx, nz, ny, g, ck]
			open.append([g + Vector2(nx - gx, nz - gz).length(), nk])
	last_expanded = expanded
	last_start = Vector3(sx * CELL, sy, sz * CELL)
	var end_key := goal_key if goal_key != -1 else best_key
	_reachable = goal_key != -1
	_partial = goal_key == -1 and best_key != skey
	var cells: Array = []
	var k := end_key
	while k != -1:
		var nd: Array = nodes[k]
		cells.append(Vector3(nd[0] * CELL, nd[2], nd[1] * CELL))
		k = nd[4]
	cells.reverse()
	_path = _string_pull(cells)
	if _reachable and goal_exact and not _path.is_empty() and _flat_dist(_path[_path.size() - 1], _target) < 1.5:
		_path[_path.size() - 1] = Vector3(_target.x, gy, _target.z)

## [20 Nov perf] the houses do not move: every edge's answer is kept (3 rays each, hundreds per plan on a phone CPU).
var _edge_cache := {}

func _edge_ok(ax: float, ay: float, az: float, bx: float, bz: float) -> bool:
	var key := [roundi(ax * 4.0), roundi(ay * 10.0), roundi(az * 4.0), roundi(bx * 4.0), roundi(bz * 4.0)]
	if _edge_cache.has(key):
		return bool(_edge_cache[key])
	var ok := _edge_ok_rays(ax, ay, az, bx, bz)
	if _edge_cache.size() > 60000:
		_edge_cache.clear()
	_edge_cache[key] = ok
	return ok


func _edge_ok_rays(ax: float, ay: float, az: float, bx: float, bz: float) -> bool:
	var space := _body.get_world_3d().direct_space_state
	var prev := ay
	for i in range(1, 4):
		var t := float(i) / 3.0
		var x := lerpf(ax, bx, t)
		var z := lerpf(az, bz, t)
		var rq := PhysicsRayQueryParameters3D.create(Vector3(x, prev + 0.6, z), Vector3(x, prev - 0.6, z), 1)
		var hit := space.intersect_ray(rq)
		if hit.is_empty():
			return false
		var fy: float = hit["position"].y
		if absf(fy - prev) > 0.16:
			return false
		prev = fy
	return true

## Remove waypoints that can be skipped because the straight segment stays on standable cells at a
## consistent height.
func _string_pull(cells: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if cells.is_empty():
		return out
	var i := 0
	out.append(cells[0])
	while i < cells.size() - 1:
		var j := mini(cells.size() - 1, i + 20)
		while j > i + 1 and not _segment_clear(cells[i], cells[j]):
			j -= 1
		out.append(cells[j])
		i = j
	return out

func _segment_clear(a: Vector3, b: Vector3) -> bool:
	var dist := Vector2(b.x - a.x, b.z - a.z).length()
	var steps := int(ceil(dist / (CELL * 0.5)))
	var prev_y := a.y
	for s in range(1, steps + 1):
		var t := float(s) / float(steps)
		var x := lerpf(a.x, b.x, t)
		var z := lerpf(a.z, b.z, t)
		var expected := lerpf(a.y, b.y, t)   # the floor must follow the straight line: no skipping over stairs/lips
		var y := _cell_y(roundi(x / CELL), roundi(z / CELL), expected)
		if is_nan(y) or absf(y - expected) > 0.22 or absf(y - prev_y) > 0.16:
			return false
		prev_y = y
	return true
