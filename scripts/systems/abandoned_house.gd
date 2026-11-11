extends Node3D
## AbandonedHouse: the "other house" for the captive chapter. The asset pack's GLB is a whole street of 19 plots with one
## detailed house plot (3 storeys + basement + pool + patio); we load it, keep only that plot (region box in model space),
## build trimesh collision for the structure, add dim lamps, walls around the patio, and flood-fill the walkable floor so the
## chapter can place items / the gate / the Guest on cells that are really reachable.
##   var ah := AbandonedHouse.new(); parent.add_child(ah); ah.position = OFFSET; ah.build()

const MODEL := "res://assets/environment/abandoned/Abandoned_House.glb"
const REGION_MIN := Vector3(-62.0, -8.0, -152.0)   # model space
const REGION_MAX := Vector3(-14.0, 16.0, -94.0)
const SPAWN_HINT := Vector3(-39.4, 0.15, -127.2)   # inside the ground floor of "Casa"
## Pieces that never get collision (cobwebs, curtains, cables, lamps, rugs, pictures, grass, paper ...)
const NO_COLLISION := ["telara", "cortina", "cable", "foco", "lampara", "papel", "grass", "cuadro", "alfombra", "planta", "plane",
	"bolante", "luz", "flor", "pasto", "poste", "marco_p", "marco_v", "ventana", "vidrio", "espejo", "tapa", "conector", "antena", "reseptor"]
const LAMP_PREFIXES := ["foco", "lampara"]
const FLOORLIKE := ["piso", "patio", "casa", "escal", "pisina", "muro", "carretera", "acera", "banqueta", "rampa"]

var ready_ok: bool = false
var patio_aabb: AABB = AABB()
var house_aabb: AABB = AABB()
var lamps: Array[OmniLight3D] = []
var kept_meshes: int = 0
var reachable: Array[Vector3] = []    # world-space floor points


static func _rel_xf(node: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


func _starts(name: String, list: Array) -> bool:
	for p in list:
		if name.begins_with(p):
			return true
	return false


func build() -> bool:
	if not ResourceLoader.exists(MODEL):
		push_warning("[AbandonedHouse] model missing: " + MODEL)
		return false
	var inst := (load(MODEL) as PackedScene).instantiate() as Node3D
	add_child(inst)
	var region := AABB(REGION_MIN, REGION_MAX - REGION_MIN)
	var to_free: Array[Node] = []
	var keep: Array[MeshInstance3D] = []
	for node in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var wb: AABB = _rel_xf(mi, inst) * mi.mesh.get_aabb()
		var lname := String(mi.name).to_lower()
		if not region.has_point(wb.get_center()) or wb.size.length() > 80.0:
			to_free.append(mi)
		elif lname.begins_with("puerta") or lname.begins_with("p_") or lname == "p":
			to_free.append(mi)   # the pack's doors are closed, non-opening panels: the abandoned house has no doors (open doorways)
		else:
			keep.append(mi)
			var nm := String(mi.name).to_lower()
			if nm.begins_with("patio"):
				patio_aabb = wb
			elif nm == "casa":
				house_aabb = wb
	for n in to_free:
		n.free()
	for mi in keep:
		var nm := String(mi.name).to_lower()
		# low clutter (rubbish piles, bottles, papers: measured stuck on Basura_023) is walked over: visual only
		var cb: AABB = _rel_xf(mi, inst) * mi.mesh.get_aabb()
		var low_clutter: bool = cb.size.y < 0.5 and not _starts(nm, FLOORLIKE)
		if not _starts(nm, NO_COLLISION) and not low_clutter:
			mi.create_trimesh_collision()
			for c in mi.get_children():
				if c is StaticBody3D:
					for s in c.get_children():
						if s is CollisionShape3D and (s as CollisionShape3D).shape is ConcavePolygonShape3D:
							((s as CollisionShape3D).shape as ConcavePolygonShape3D).backface_collision = true
		if _starts(nm, LAMP_PREFIXES) and lamps.size() < 14:
			var wb2: AABB = _rel_xf(mi, inst) * mi.mesh.get_aabb()
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.78, 0.5)
			l.light_energy = 0.9
			l.omni_range = 7.0
			l.shadow_enabled = false
			add_child(l)
			l.position = wb2.get_center() + Vector3(0, -0.2, 0)
			lamps.append(l)
	kept_meshes = keep.size()
	_build_patio_walls()
	ready_ok = true
	return true


## Invisible walls around the patio so the player can never walk off the plot.
func _build_patio_walls() -> void:
	var a := patio_aabb
	if a.size.x < 5.0:
		a = AABB(Vector3(-62, -1, -150), Vector3(48, 1, 55))
	var sb := StaticBody3D.new()
	sb.name = "PlotWalls"
	add_child(sb)
	var c := a.get_center()
	var h := 14.0
	for w in [
		[Vector3(c.x, 0, a.position.z - 0.5), Vector3(a.size.x + 2.0, h * 2.0, 1.0)],
		[Vector3(c.x, 0, a.end.z + 0.5), Vector3(a.size.x + 2.0, h * 2.0, 1.0)],
		[Vector3(a.position.x - 0.5, 0, c.z), Vector3(1.0, h * 2.0, a.size.z + 2.0)],
		[Vector3(a.end.x + 0.5, 0, c.z), Vector3(1.0, h * 2.0, a.size.z + 2.0)],
	]:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = w[1]
		cs.shape = bx
		cs.position = w[0]
		sb.add_child(cs)


func to_world(model_pos: Vector3) -> Vector3:
	return global_transform * model_pos


func spawn_point_world() -> Vector3:
	return to_world(SPAWN_HINT)


## Flood-fill the walkable floor from `start` (world space) on a 0.6 m grid using the same capsule/floor tests as the
## Guest's grid agent. Returns floor points. Must be called once the collision exists (after physics has processed it).
func flood(start: Vector3, max_cells: int = 5000) -> Array[Vector3]:
	var step := 0.6
	var space := get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75   # the real player capsule is 1.8 m: a lower test let beams / door headers at ~1.5 m pass (measured: player stuck against Casa_col)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1
	var free_cell := func(x: float, z: float, y_ref: float) -> float:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(x, y_ref + 0.8, z), Vector3(x, y_ref - 0.9, z), 1)
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			return NAN
		var fy: float = hit["position"].y
		if absf(fy - y_ref) > 0.6:
			return NAN
		q.transform = Transform3D(Basis.IDENTITY, Vector3(x, fy + 0.97, z))
		return fy if space.intersect_shape(q, 1).is_empty() else NAN
	# pick the lowest free floor cell within 3 m of the hint, so the flood never starts on a bed / table top
	var sy := start.y
	var best := Vector3.ZERO
	var best_found := false
	for dx in range(-5, 6):
		for dz in range(-5, 6):
			var cx := start.x + float(dx) * 0.6
			var cz := start.z + float(dz) * 0.6
			var f: float = free_cell.call(cx, cz, sy)
			if is_nan(f):
				continue
			if not best_found or f < best.y - 0.05:
				best = Vector3(cx, f, cz)
				best_found = true
	if not best_found:
		return []
	start = best
	var s0: float = best.y
	var seen := {}
	var out: Array[Vector3] = []
	var queue: Array[Vector3] = [Vector3(start.x, s0, start.z)]
	seen[Vector2i(roundi(start.x / step), roundi(start.z / step)).x * 100000 + Vector2i(roundi(start.x / step), roundi(start.z / step)).y] = true
	var qi := 0
	while qi < queue.size() and out.size() < max_cells:
		var cur: Vector3 = queue[qi]
		qi += 1
		out.append(cur)
		for d in [Vector2(step, 0), Vector2(-step, 0), Vector2(0, step), Vector2(0, -step)]:
			var nx: float = cur.x + d.x
			var nz: float = cur.z + d.y
			var key := roundi(nx / step) * 100000 + roundi(nz / step)
			if seen.has(key):
				continue
			seen[key] = true
			var fy: float = free_cell.call(nx, nz, cur.y)
			if not is_nan(fy):
				# a 0.6 m grid can hop over a thin wall between two free cells: also require a clear line at knee,
				# hip and head height between the cells (measured: the first flood leaked through room walls)
				var blocked := false
				for h in [0.35, 0.95, 1.55]:
					var rq := PhysicsRayQueryParameters3D.create(Vector3(cur.x, cur.y + h, cur.z), Vector3(nx, fy + h, nz), 1)
					if not space.intersect_ray(rq).is_empty():
						blocked = true
						break
				if not blocked:
					queue.append(Vector3(nx, fy, nz))
	reachable = out
	return out


## Farthest-point sampling of `count` cells, each at least `min_sep` from each other and from `avoid` points.
func pick_spread(cells: Array[Vector3], count: int, min_sep: float, avoid: Array[Vector3]) -> Array[Vector3]:
	var chosen: Array[Vector3] = []
	var pool: Array[Vector3] = []
	for c in cells:
		var ok := true
		for a in avoid:
			if Vector2(c.x - a.x, c.z - a.z).length() < min_sep:
				ok = false
				break
		if ok:
			pool.append(c)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	for i in count:
		if pool.is_empty():
			break
		var best: Vector3 = pool[0]
		var best_d := -1.0
		# sample up to 400 candidates, keep the one farthest from everything chosen / avoided
		for j in mini(pool.size(), 400):
			var c: Vector3 = pool[rng.randi() % pool.size()]
			var dmin := 1e9
			for a in chosen + avoid:
				dmin = minf(dmin, Vector2(c.x - a.x, c.z - a.z).length())
			if dmin > best_d:
				best_d = dmin
				best = c
		chosen.append(best)
		pool = pool.filter(func(c: Vector3) -> bool: return Vector2(c.x - best.x, c.z - best.z).length() >= min_sep)
	return chosen


## Cells whose 8 neighbours at 0.6 m are also reachable (open floor, not corridors/corners): safe spots for items and the gate.
func roomy(cells: Array[Vector3]) -> Array[Vector3]:
	var set := {}
	for c in cells:
		set[roundi(c.x / 0.6) * 100000 + roundi(c.z / 0.6)] = true
	var out: Array[Vector3] = []
	for c in cells:
		var kx := roundi(c.x / 0.6)
		var kz := roundi(c.z / 0.6)
		var ok := true
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				if not set.has((kx + dx) * 100000 + (kz + dz)):
					ok = false
		if ok:
			out.append(c)
	return out
