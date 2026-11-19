extends Node3D
## AbandonedHouse: the "other house" for the captive chapter. The asset pack's GLB is a whole street of 19 plots with one
## detailed house plot (3 storeys + basement + pool + patio); we load it, keep only that plot (region box in model space),
## build trimesh collision for the structure, add dim lamps, walls around the patio, and flood-fill the walkable floor so the
## chapter can place items / the gate / the Guest on cells that are really reachable.
##   var ah := AbandonedHouse.new(); parent.add_child(ah); ah.position = OFFSET; ah.build()

const MODEL := "res://assets/environment/abandoned/Abandoned_House.glb"
const BakedLight := preload("res://scripts/systems/baked_light.gd")
var baked_meshes: Array[MeshInstance3D] = []   # the house's own meshes (what the light bake works on)
const REGION_MIN := Vector3(-62.0, -8.0, -152.0)   # model space
const REGION_MAX := Vector3(-14.0, 16.0, -94.0)
const SPAWN_HINT := Vector3(-39.4, 0.15, -127.2)   # inside the ground floor of "Casa"
## Pieces that never get collision (cobwebs, curtains, cables, lamps, rugs, pictures, grass, paper ...)
const NO_COLLISION := ["telara", "cortina", "cable", "foco", "lampara", "papel", "grass", "cuadro", "alfombra", "planta", "plane",
	"bolante", "luz", "flor", "pasto", "poste", "marco_p", "marco_v", "ventana", "vidrio", "espejo", "tapa", "conector", "antena", "reseptor"]
const LAMP_PREFIXES := ["foco", "lampara"]
## low pieces that still get a (box) collider: furniture, not rubbish
const LOW_SOLID := ["silla", "tele", "cesta", "caja", "radio", "monitor"]
const FLOORLIKE := ["piso", "patio", "casa", "escal", "pisina", "muro", "carretera", "acera", "banqueta", "rampa"]
const FOLIAGE_PREFIXES := ["arbol", "planta", "pasto", "grass", "flor"]
const FOLIAGE_SHADER := preload("res://assets/shaders/foliage_wind.gdshader")

var ready_ok: bool = false
var patio_aabb: AABB = AABB()
var house_aabb: AABB = AABB()
var _pool_meshes: Array[MeshInstance3D] = []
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
		elif lname.begins_with("cortina"):
			to_free.append(mi)   # developer, 16 Nov: the shower curtain planes cut through the middle of the bathtub
		else:
			keep.append(mi)
			var nm := String(mi.name).to_lower()
			if nm.begins_with("patio"):
				patio_aabb = wb
			elif nm == "casa":
				house_aabb = wb
			elif nm.begins_with("pisina"):
				_pool_meshes.append(mi)
	for n in to_free:
		if n is Node3D:
			(n as Node3D).visible = false
		n.free()
	# the rain (GPU particles) dies on this house: its roof is open from above in places / single-sided, so the camera
	# heightfield let drops fall into the rooms. A collider the size of the house body stops them on top and removes any
	# drop inside it.
	if false and house_aabb.size.length() > 1.0:   # 16 Nov: the rain is shader sheets now - no particles to stop
		var shield := GPUParticlesCollisionBox3D.new()
		shield.name = "RainShield"
		shield.size = house_aabb.size + Vector3(0.2, 0.3, 0.2)
		shield.position = house_aabb.get_center() + Vector3(0, 0.15, 0)
		inst.add_child(shield)
	var foliage_mat_cache := {}
	for mi in keep:
		var nm := String(mi.name).to_lower()
		# low clutter (rubbish piles, bottles, papers: measured stuck on Basura_023) is walked over: visual only
		var cb: AABB = _rel_xf(mi, inst) * mi.mesh.get_aabb()
		var low_clutter: bool = cb.size.y < 0.5 and not _starts(nm, FLOORLIKE)
		var is_foliage: bool = _starts(nm, FOLIAGE_PREFIXES)
		if not _starts(nm, NO_COLLISION) and not low_clutter:
			mi.create_trimesh_collision()
		elif low_clutter and _starts(nm, LOW_SOLID) and cb.size.y >= 0.2:
			# low furniture you must not walk through (a fallen chair, the TV on the floor, baskets, boxes): one smooth
			# box, never a trimesh (the jagged rubbish trimesh is what used to snag the player)
			var sb := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			var la: AABB = mi.mesh.get_aabb()
			bs.size = Vector3(maxf(la.size.x, 0.05), maxf(la.size.y, 0.05), maxf(la.size.z, 0.05))
			cs.shape = bs
			cs.position = la.get_center()
			sb.add_child(cs)
			mi.add_child(sb)
			for c in mi.get_children():
				if c is StaticBody3D:
					for s in c.get_children():
						if s is CollisionShape3D and (s as CollisionShape3D).shape is ConcavePolygonShape3D:
							((s as CollisionShape3D).shape as ConcavePolygonShape3D).backface_collision = true
		if is_foliage or low_clutter:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_foliage:
			for surf in mi.mesh.get_surface_count():
				var cur_mat := mi.get_active_material(surf)
				var wind_mat := _to_wind_material(cur_mat, foliage_mat_cache)
				if wind_mat != null and wind_mat != cur_mat:
					mi.set_surface_override_material(surf, wind_mat)
			# trees were cut at 38 m inside an 82 m fog: they visibly appeared out of nothing. Trees now outlast the fog
			# (captive fog end 82 m x view_scale); low plants fade at a distance where they are a few pixels tall.
			var vs := float((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("view_scale"))
			mi.visibility_range_end = (90.0 * vs) if nm.begins_with("arbol") else (40.0 * vs if nm.begins_with("planta") else 30.0 * vs)
			mi.visibility_range_end_margin = 10.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		elif low_clutter and _starts(nm, ["pasto", "grass", "papel", "bolante", "basura", "telara"]):
			mi.visibility_range_end = 26.0 * float((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("view_scale"))
			mi.visibility_range_end_margin = 6.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if _starts(nm, LAMP_PREFIXES) and lamps.size() < 10:
			var wb2: AABB = _rel_xf(mi, inst) * mi.mesh.get_aabb()
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.78, 0.5)
			l.light_energy = 0.9
			l.omni_range = 5.2
			l.shadow_enabled = false
			l.distance_fade_enabled = true
			l.distance_fade_begin = 14.0
			l.distance_fade_length = 4.0
			add_child(l)
			l.position = wb2.get_center() + Vector3(0, -0.2, 0)
			lamps.append(l)
	var mm_hidden := _build_clutter_multimeshes(inst, keep)
	kept_meshes = keep.size()
	baked_meshes = keep
	# precomputed light (corners, under furniture, doorways): swaps in the baked meshes, see baked_light.gd
	var bl := {}
	for mi in keep:
		if mm_hidden.has(mi):
			continue
		var k := BakedLight.mesh_key(mi, "cap/" + String(mi.name))
		if k != "":
			bl[k] = mi
	BakedLight.apply("captive", bl)
	(load("res://scripts/systems/lightmap_setup.gd") as GDScript).call("apply_captive", self)
	_build_patio_walls()
	_build_stair_ramps()
	_dress_washrooms_and_rails()
	call_deferred("_add_horror_decals")
	ready_ok = true
	return true


func _to_wind_material(mat: Material, cache: Dictionary) -> Material:
	if not (mat is BaseMaterial3D):
		return mat
	var bm := mat as BaseMaterial3D
	var is_cutout := (
		bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		or bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
		or bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		or bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
	)
	if not is_cutout:
		return mat
	var id := bm.get_instance_id()
	if cache.has(id):
		return cache[id]
	var sm := ShaderMaterial.new()
	sm.shader = FOLIAGE_SHADER
	sm.set_shader_parameter("albedo_tex", bm.albedo_texture)
	sm.set_shader_parameter("has_albedo_tex", bm.albedo_texture != null)
	sm.set_shader_parameter("albedo_color", bm.albedo_color)
	sm.set_shader_parameter("use_vertex_color", bm.vertex_color_use_as_albedo)
	sm.set_shader_parameter("uv_scale", bm.uv1_scale)
	sm.set_shader_parameter("uv_offset", bm.uv1_offset)
	sm.set_shader_parameter("roughness_v", clampf(bm.roughness, 0.35, 0.98))
	sm.set_shader_parameter("alpha_cut", bm.alpha_scissor_threshold if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.42)
	cache[id] = sm
	return sm


func _build_clutter_multimeshes(inst: Node3D, keep: Array[MeshInstance3D]) -> Dictionary:
	var groups := {}
	for mi in keep:
		if not is_instance_valid(mi) or mi.mesh == null or mi.mesh.get_surface_count() != 1:
			continue
		var nm := String(mi.name).to_lower()
		if not _starts(nm, ["pasto", "grass", "planta", "flor", "papel", "bolante", "telara", "basura"]):
			continue
		if _starts(nm, LAMP_PREFIXES) or _starts(nm, LOW_SOLID) or _starts(nm, FLOORLIKE):
			continue
		# Never absorb a mesh that already owns a collider child
		var has_col := false
		for ch in mi.get_children():
			if ch is CollisionObject3D:
				has_col = true
				break
		if has_col:
			continue
		var mat := mi.get_active_material(0)
		var gkey := "%d:%d" % [mi.mesh.get_instance_id(), mat.get_instance_id() if mat != null else 0]
		if not groups.has(gkey):
			groups[gkey] = []
		(groups[gkey] as Array).append(mi)
	var hidden := {}
	for gkey in groups:
		var list: Array = groups[gkey]
		if list.size() < 3:
			continue
		var rep := list[0] as MeshInstance3D
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = rep.mesh
		mm.instance_count = list.size()
		for i in list.size():
			var src := list[i] as MeshInstance3D
			mm.set_instance_transform(i, _rel_xf(src, inst))
			src.visible = false
			src.set_meta("static_batch_exclude", true)
			hidden[src] = true
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "ClutterMM_" + String(rep.name)
		mmi.multimesh = mm
		mmi.material_override = rep.get_active_material(0)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = rep.visibility_range_end if rep.visibility_range_end > 0.0 else 30.0
		mmi.visibility_range_end_margin = 4.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mmi.set_meta("static_batch_exclude", true)
		inst.add_child(mmi)
	return hidden


## Invisible walls around the patio so the player can never walk off the plot.
## The pack's staircases are real steps (35-40 cm risers): too tall for a capsule body to climb, so the upper floor and
## the basement were cut off. One invisible ramp over each flight (measured with the c1 harness "cstairs" profile, in this
## node's local = model space; the house sits at HOUSE_OFFSET), like the main house's StairRamp colliders.
const STAIR_RAMPS := [
	# [low end, high end]; each line sits 6 cm above every tread edge (25.5 cm risers, 35 cm treads; 10 cm samples)
	[Vector3(-29.51, -0.19, -126.7), Vector3(-34.28, 3.38, -126.7)],   # ground -> upper floor
	[Vector3(-30.25, -3.8, -126.7), Vector3(-35.07, -0.19, -126.7)],   # basement -> ground
]
const STAIR_WIDTH := 1.25


func _build_stair_ramps() -> void:
	var sb := StaticBody3D.new()
	sb.name = "StairRamps"
	add_child(sb)
	for r in STAIR_RAMPS:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var d := b - a
		var run := Vector2(d.x, d.z).length()
		var length := sqrt(run * run + d.y * d.y)
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		var thick := 0.2
		bx.size = Vector3(length + 0.2, thick, STAIR_WIDTH)   # runs 0.2 m on past the LOW end only (buried); flush at the top
		cs.shape = bx
		var dir := d.normalized()
		var side := Vector3(-d.z, 0, d.x).normalized() if run > 0.01 else Vector3(0, 0, 1)
		var up := side.cross(dir).normalized()
		if up.y < 0.0:
			up = -up
			side = -side
		cs.transform = Transform3D(Basis(dir, up, side), (a + b) * 0.5 - dir * 0.1 - up * (thick * 0.5))
		sb.add_child(cs)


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
func flood(start: Vector3, max_cells: int = 12000, step: float = 0.6, min_y: float = -INF) -> Array[Vector3]:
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
	# cells are keyed per storey (y in 2 m bands) so the floors above / below the same spot are all found
	seen[Vector3i(roundi(start.x / step), roundi(start.z / step), roundi(s0 / 2.0))] = true
	var qi := 0
	while qi < queue.size() and out.size() < max_cells:
		var cur: Vector3 = queue[qi]
		qi += 1
		out.append(cur)
		for d in [Vector2(step, 0), Vector2(-step, 0), Vector2(0, step), Vector2(0, -step)]:
			var nx: float = cur.x + d.x
			var nz: float = cur.z + d.y
			var fy: float = free_cell.call(nx, nz, cur.y)
			if not is_nan(fy) and fy >= min_y:
				var key := Vector3i(roundi(nx / step), roundi(nz / step), roundi(fy / 2.0))
				if seen.has(key):
					continue
				seen[key] = true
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
	# the 0.6 m grid cannot pass doorways narrower than ~0.8 m unless a cell happens to line up with them (measured: about
	# 27 m2 of the upper floor was never reached). A 0.3 m pass over the upper storey only adds what the coarse grid missed.
	if step >= 0.5 and min_y == -INF:
		var have := {}
		var upper_start := Vector3.INF
		for c in out:
			have[Vector3i(roundi(c.x / step), roundi(c.z / step), roundi(c.y / 2.0))] = true
			if c.y > 2.0 and upper_start == Vector3.INF:
				upper_start = c
		if upper_start != Vector3.INF:
			var added := 0
			for c in flood(upper_start, 20000, 0.3, 2.0):
				var k := Vector3i(roundi(c.x / step), roundi(c.z / step), roundi(c.y / 2.0))
				if not have.has(k):
					have[k] = true
					out.append(c)
					added += 1
			print("[AbandonedHouse] upper-floor fine pass added %d cells" % added)
	reachable = out
	return out


## Farthest-point sampling of `count` cells, each at least `min_sep` from each other and from `avoid` points.
func pick_spread(cells: Array[Vector3], count: int, min_sep: float, avoid: Array[Vector3], seed_v: int = 5150) -> Array[Vector3]:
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
	rng.seed = seed_v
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


## flood() from the spawn, plus floods started on the other storeys (upstairs bedrooms, the basement). A storey is merged only
## if its flood runs into the main one (it walks down the stairs to a cell that is already reachable), so nothing placed
## there can be out of reach.
func flood_all(start: Vector3) -> Array[Vector3]:
	var main: Array[Vector3] = flood(start)
	var keys := {}
	for c in main:
		keys[Vector3i(roundi(c.x / 0.6), roundi(c.z / 0.6), roundi(c.y / 2.0))] = true
	var hints: Array[Vector3] = []
	for n in find_children("*", "MeshInstance3D", true, false):
		var nm := String(n.name).to_lower()
		if nm.begins_with("cama") or nm.begins_with("piso_sotano") or nm.begins_with("closet") or nm.begins_with("lavadora"):
			var bb: AABB = (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()
			hints.append(Vector3(bb.get_center().x, bb.position.y + 0.3, bb.get_center().z))
	var merged: Array[Vector3] = main.duplicate()
	for h in hints:
		if keys.has(Vector3i(roundi(h.x / 0.6), roundi(h.z / 0.6), roundi((h.y - 0.3) / 2.0))):
			continue
		var extra: Array[Vector3] = flood(h, 6000)
		var joined := false
		for c in extra:
			if keys.has(Vector3i(roundi(c.x / 0.6), roundi(c.z / 0.6), roundi(c.y / 2.0))):
				joined = true
				break
		print("[AbandonedHouse] storey flood from %s: %d cells, joined=%s" % [str(h.snapped(Vector3(0.1, 0.1, 0.1))), extra.size(), str(joined)])
		if not joined:
			continue
		for c in extra:
			var k := Vector3i(roundi(c.x / 0.6), roundi(c.z / 0.6), roundi(c.y / 2.0))
			if not keys.has(k):
				keys[k] = true
				merged.append(c)
	reachable = merged
	return merged


## Cells whose 8 neighbours at 0.6 m are also reachable (open floor, not corridors/corners): safe spots for items and the gate.
func roomy(cells: Array[Vector3]) -> Array[Vector3]:
	var set := {}
	for c in cells:
		set[Vector3i(roundi(c.x / 0.6), roundi(c.z / 0.6), roundi(c.y / 2.0))] = true
	var out: Array[Vector3] = []
	for c in cells:
		var kx := roundi(c.x / 0.6)
		var kz := roundi(c.z / 0.6)
		var ky := roundi(c.y / 2.0)
		var ok := true
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				if not set.has(Vector3i(kx + dx, kz + dz, ky)):
					ok = false
		if ok:
			out.append(c)
	return out



## The empty pool has been taking the monsoon all night: a body of dark rainwater in its deep end, rings opening all
## over it (assets/shaders/rain_pond.gdshader). Placed from the pool shell's real floor (raycast), never floating.
func fill_pool_with_rain() -> void:
	if _pool_meshes.is_empty() or not is_inside_tree():
		return
	var ab := AABB()
	var first := true
	for mi in _pool_meshes:
		if not is_instance_valid(mi):
			continue
		var w := mi.global_transform * mi.get_aabb()
		ab = w if first else ab.merge(w)
		first = false
	if first or ab.size.x < 2.0 or ab.size.z < 2.0:
		return
	var space := get_world_3d().direct_space_state
	# the deepest floor point on a coarse grid = the deep end; water fills to 0.55 m above it
	var deepest := INF
	var steps := 8
	for i in steps + 1:
		for j in steps + 1:
			var x := ab.position.x + ab.size.x * (0.1 + 0.8 * float(i) / steps)
			var z := ab.position.z + ab.size.z * (0.1 + 0.8 * float(j) / steps)
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, ab.end.y + 1.0, z), Vector3(x, ab.position.y - 1.0, z), 1))
			if not h.is_empty():
				deepest = minf(deepest, float(h["position"].y))
	if deepest == INF or deepest > ab.end.y - 0.6:
		return   # no real basin found
	var level := minf(deepest + 0.95, ab.end.y - 0.45)   # a deep end holding most of a metre of rain
	var plane := PlaneMesh.new()
	plane.size = Vector2(ab.size.x - 0.1, ab.size.z - 0.1)   # the pool walls hide the edges (it sits inside the basin)
	if bool((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("is_mobile")):
		# [20 Nov perf] phones: still dark water, no ripple shader (54 noise cells per pixel)
		var still := StandardMaterial3D.new()
		still.albedo_color = Color(0.05, 0.07, 0.08)
		still.roughness = 0.08
		still.metallic_specular = 0.8
		plane.material = still
	else:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://assets/shaders/rain_pond.gdshader")
		plane.material = mat
	var water := MeshInstance3D.new()
	water.name = "PoolRainwater"
	water.mesh = plane
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.set_meta("psx_disable", true)
	water.set_meta("static_batch_exclude", true)
	add_child(water)
	water.global_position = Vector3(ab.get_center().x, level, ab.get_center().z)
	print("[AbandonedHouse] pool rainwater at y=%.2f (floor %.2f) box=%s meshes=%d" % [level, deepest, str(ab), _pool_meshes.size()])


## Argon, 18 Nov (docs/ARGON_ART_REPORT.md 7 and 9): the shower curtains were removed because they cut through the tubs -
## a bunched curtain hangs at the wall end of each tub instead, a pile of clothes lies on each bathroom floor, and the two
## stair rail gaps (ground-floor stair under the sloped handrail, the basement landing) get balusters. Model space.
const DRESSING := [
	["res://assets/props/laundry/bath_curtain_bunched.glb", Vector3(-46.18, 0.22, -130.85), 0.0, Vector3.ONE],
	["res://assets/props/laundry/bath_curtain_bunched.glb", Vector3(-30.40, 3.81, -136.28), 0.0, Vector3.ONE],
	["res://assets/props/laundry/washroom_clothes_pile.glb", Vector3(-46.10, -0.19, -129.45), 25.0, Vector3.ONE],
	["res://assets/props/laundry/washroom_clothes_pile.glb", Vector3(-31.20, 3.381, -136.60), -40.0, Vector3.ONE],
]
const RAIL := "res://assets/props/rail/stair_rail_section.glb"

func _dress_washrooms_and_rails() -> void:
	for d in DRESSING:
		_prop(String(d[0]), d[1], Basis(Vector3.UP, deg_to_rad(float(d[2]))), d[3])
	# ground floor: under the sloped handrail from the newel post (-29.70, 0.99) to (-31.23, 1.99)
	_prop(RAIL, Vector3(-30.46, 0.45, -127.47), Basis(Vector3.BACK, deg_to_rad(-33.1)), Vector3(1.55, 1.0, 1.0))
	# basement landing: balusters between the two bare bars (y -1.237..-0.829), three sections along the 2.72 m span
	for x in [-36.51, -35.61, -34.70]:
		_prop(RAIL, Vector3(x, -1.237, -127.33), Basis(), Vector3(0.905, 0.39, 1.0))


func _add_horror_decals() -> void:
	await get_tree().physics_frame   # wait until the house collision created above is queryable
	var a11y: Node = get_node_or_null("/root/A11y")
	var reduce_gore: bool = a11y != null and bool(a11y.get("reduce_gore"))
	if not reduce_gore:
		# Six marks follow the main hall floor to the stair treads beginning at model (-29.83, 0.04, -127.38).
		var trail_start := Vector3(-39.2, 0.0, -129.5)
		var trail_end := Vector3(-29.9, 0.0, -127.38)
		var trail_direction := trail_end - trail_start
		var trail_yaw := atan2(-trail_direction.z, trail_direction.x)
		for index in 6:
			var t: float = float(index) / 5.0
			var mark: Vector3 = trail_start.lerp(trail_end, t)
			# [20 Nov] wider and darker: the bright thin streak read as a red scribble, players missed it
			_add_floor_decal("drag_smear", mark, Vector3(1.6, 0.38, 0.8), trail_yaw + randf_range(-0.08, 0.08), Color(0.62, 0.2, 0.17, 1.0), 0.25)
		# Project each handprint from the room side onto its actual stair-door/rail wall.
		_add_wall_decal("handprint", Vector3(-30.0, 0.94, -127.42), Vector3.LEFT, Vector3(0.55, 0.45, 0.44), 0.0, Color(0.7, 0.24, 0.2, 1.0), 0.35)
		_add_wall_decal("handprint", Vector3(-30.0, 0.18, -127.42), Vector3.LEFT, Vector3(0.55, 0.45, 0.44), 0.0, Color(0.7, 0.24, 0.2, 1.0), 0.35)
	# Five patches sit on the floor below surveyed windows; two more cover basement corners.
	_add_floor_decal("grime", Vector3(-36.06, 0.0, -136.0), Vector3(1.2, 0.85, 0.42), 0.0, Color(1.0, 1.0, 1.0, 1.0), 0.25)
	_add_floor_decal("grime", Vector3(-32.93, -0.6, -136.0), Vector3(1.2, 0.85, 0.42), 0.0, Color(1.0, 1.0, 1.0, 1.0), 0.25)
	_add_floor_decal("grime", Vector3(-28.67, 0.0, -130.0), Vector3(1.2, 0.85, 0.42), 0.0, Color(1.0, 1.0, 1.0, 1.0), 0.25)
	_add_floor_decal("grime", Vector3(-26.05, 0.0, -130.0), Vector3(1.2, 0.85, 0.42), 0.0, Color(1.0, 1.0, 1.0, 1.0), 0.25)
	_add_floor_decal("grime", Vector3(-39.14, 0.0, -123.0), Vector3(1.2, 0.85, 0.42), 0.0, Color(1.0, 1.0, 1.0, 1.0), 0.25)
	_add_floor_decal("grime", Vector3(-34.5, -3.8, -132.0), Vector3(1.2, 0.42, 1.0), 0.2, Color(1.0, 1.0, 1.0, 1.0), 0.25)
	_add_floor_decal("grime", Vector3(-29.0, -3.8, -123.8), Vector3(1.2, 0.42, 1.0), -0.4, Color(1.0, 1.0, 1.0, 1.0), 0.25)


func _add_floor_decal(texture_name: String, floor_hint: Vector3, decal_size: Vector3, yaw: float, tint: Color, fade: float) -> void:
	var ray_from: Vector3 = to_global(floor_hint + Vector3.UP * 1.2)
	var ray_to: Vector3 = to_global(floor_hint - Vector3.UP * 1.8)
	var query := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		push_warning("[AbandonedHouse] decal floor ray missed at %s" % str(floor_hint))
		return
	var normal: Vector3 = hit.normal.normalized()
	var tangent: Vector3 = Vector3(cos(yaw), 0.0, -sin(yaw))
	tangent = (tangent - normal * tangent.dot(normal)).normalized()
	var depth_axis: Vector3 = tangent.cross(normal).normalized()
	_add_oriented_decal(texture_name, hit.position + normal * 0.025, Basis(tangent, normal, depth_axis), decal_size, tint, fade)


func _add_wall_decal(texture_name: String, ray_from_local: Vector3, direction_local: Vector3, decal_size: Vector3, roll: float, tint: Color, fade: float) -> void:
	var ray_from: Vector3 = to_global(ray_from_local)
	var ray_to: Vector3 = to_global(ray_from_local + direction_local.normalized() * 4.0)
	var query := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		push_warning("[AbandonedHouse] decal wall ray missed from %s" % str(ray_from_local))
		return
	var normal: Vector3 = hit.normal.normalized()
	var x_axis: Vector3 = normal.cross(Vector3.UP)
	if x_axis.length_squared() < 0.001:
		x_axis = Vector3.FORWARD
	else:
		x_axis = x_axis.normalized()
	var depth_axis: Vector3 = x_axis.cross(normal).normalized()
	var decal_basis: Basis = Basis(x_axis, normal, depth_axis).rotated(normal, roll)
	_add_oriented_decal(texture_name, hit.position + normal * 0.025, decal_basis, decal_size, tint, fade)
	print("[AbandonedHouse] wall decal %s on %s at %s" % [texture_name, String(hit.collider.name) if hit.collider is Node else "surface", str((hit.position + normal * 0.025).snapped(Vector3.ONE * 0.01))])


func _add_oriented_decal(texture_name: String, world_position: Vector3, world_basis: Basis, decal_size: Vector3, tint: Color, fade: float) -> void:
	var decal := _new_decal(texture_name, decal_size, tint, fade)
	add_child(decal)
	decal.global_position = world_position
	decal.global_basis = world_basis


func _new_decal(texture_name: String, decal_size: Vector3, tint: Color, fade: float) -> Decal:
	var decal := Decal.new()
	decal.name = "HorrorDecal_" + texture_name
	decal.texture_albedo = load("res://assets/textures/decals/" + texture_name + ".png") as Texture2D
	decal.size = decal_size
	decal.modulate = tint
	decal.normal_fade = fade
	decal.upper_fade = 0.0
	decal.lower_fade = 0.0
	preload("res://scripts/fx/decal_fallback.gd").attach(decal)   # phones (Compatibility) draw no decals: a flat quad too
	return decal


func _prop(path: String, at: Vector3, basis: Basis, scale_v: Vector3) -> void:
	if not ResourceLoader.exists(path):
		return
	var n := (load(path) as PackedScene).instantiate() as Node3D
	add_child(n)
	n.transform = Transform3D(basis * Basis.from_scale(scale_v), at)   # scaled along its own axes (the sloped rail runs along its X)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
