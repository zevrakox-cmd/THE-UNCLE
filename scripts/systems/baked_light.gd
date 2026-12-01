extends RefCounted
## BakedLight: precomputed light for the two houses, the Resident Evil way (calculated once, stored, free at runtime),
## sized for phones.
##
## Offline (debug harness mode "bakelight", run on a PC): each static house mesh is subdivided to ~0.5 m and every
## vertex gets baked ambient occlusion / contact shadow - a fan of rays against the real visual geometry (corners, the
## floor under a bed, the wall behind a wardrobe, the inside of a doorway go dark). The result is saved as meshes in
## res://assets/baked/<set>_light.res.
## At runtime the stored meshes replace the originals and the material multiplies the vertex colour into the albedo:
## no lights, no lightmap textures, no shader cost. It bakes occlusion, not lamps, so it stays right when the story
## changes the lights (the blackout, switches, flicker); the real-time lamps keep doing the direct light.
## Every mesh is keyed by its vertex count and bounds; if the house changes, that mesh just stays unbaked until the
## next bake (never a wrong one).

const SetScript := preload("res://scripts/systems/baked_light_set.gd")
const BAKE_LAYER := 1 << 19          # temporary bake colliders only
const MAX_EDGE := 1.0                # subdivide until no edge is longer (metres); 0.5 = ~5x vertices, 0.8 = ~4x per frame
const RAYS := 24
const RANGE := 1.3                   # occlusion reach (metres)
const STRENGTH := 0.9
const FLOOR := 0.24
const MAX_MESH_SIZE := 45.0          # bigger meshes (street, terrain) are not baked
const MAX_SURFACE_VERTS := 90000


static func path_for(set_name: String) -> String:
	return "res://assets/baked/%s_light.res" % set_name


static func baking() -> bool:
	return "bakelight" in OS.get_cmdline_user_args()


## A stable key for a mesh instance (the batcher's own keys use runtime RIDs, so they differ every run).
static func mesh_key(mi: MeshInstance3D, tag: String) -> String:
	var m := mi.mesh as ArrayMesh
	if m == null:
		return ""
	var vc := 0
	for s in m.get_surface_count():
		vc += m.surface_get_array_len(s)
	var bb := mi.global_transform * m.get_aabb()
	# no material in the key: scripts may swap materials after the bake, so it could differ between bake and play
	return "%s|%d|%s|%s" % [tag, vc, str(bb.position.snapped(Vector3.ONE * 0.05)), str(bb.size.snapped(Vector3.ONE * 0.05))]


# ---- runtime -----------------------------------------------------------------------------------------------------------
## meshes: key -> MeshInstance3D. Returns how many were swapped for their baked version.
static func apply(set_name: String, meshes: Dictionary) -> int:
	var stored := _stored_for(set_name, meshes)
	if stored.is_empty():
		return 0
	var lookup := _offset_lookup(meshes, stored)
	var mat_cache := {}
	var n := 0
	for key in meshes:
		if _swap_one(meshes[key] as MeshInstance3D, stored, String(lookup.get(key, "")), mat_cache):
			n += 1
	return _report(set_name, n, meshes, stored)


## [P0-01] apply() over several frames on the shared start-up budget (load_slice.gd): the same meshes in the same order
## get the same baked meshes and materials; the lookup is made in the first frame. For the house batcher.
static func apply_sliced(set_name: String, meshes: Dictionary, tree: SceneTree) -> int:
	var Slice := preload("res://scripts/systems/load_slice.gd")
	var stored := _stored_for(set_name, meshes)
	if stored.is_empty():
		return 0
	var lookup := _offset_lookup(meshes, stored)
	var mat_cache := {}
	var n := 0
	for key in meshes:
		if tree != null and Slice.due():
			await tree.process_frame
		var mi: MeshInstance3D = meshes[key] as MeshInstance3D if is_instance_valid(meshes[key]) else null
		if _swap_one(mi, stored, String(lookup.get(key, "")), mat_cache):
			n += 1
	return _report(set_name, n, meshes, stored)


## The stored meshes for a set, or {} when nothing is to be applied (baking, Low preset, phones, no data).
static func _stored_for(set_name: String, meshes: Dictionary) -> Dictionary:
	if baking() or meshes.is_empty():
		return {}
	# the Low preset keeps the original (lighter) meshes: ~2.5x the vertices is too much for the weakest phones.
	# Read at load time; a preset change takes effect at the next load.
	# [20 Nov] and on every phone: the subdivided meshes put the house at 350-520k triangles a frame (POCO C75: 5-10 fps)
	var gs := load("res://scripts/systems/graphics_settings.gd") as GDScript
	var cfg: Dictionary = gs.call("load_cfg")
	if int(cfg.get("preset", 2)) <= 0 or bool(gs.call("is_mobile")):
		return {}
	var p := path_for(set_name)
	if not ResourceLoader.exists(p):
		return {}
	var res: Resource = load(p)
	if res == null:
		return {}
	var stored: Dictionary = res.get("meshes")
	return stored if stored != null else {}


static func _swap_one(mi: MeshInstance3D, stored: Dictionary, skey: String, mat_cache: Dictionary) -> bool:
	if skey == "" or mi == null:
		return false
	var baked := stored[skey] as ArrayMesh
	if baked == null or baked.get_surface_count() != mi.mesh.get_surface_count():
		return false
	var mats: Array = []
	for s in mi.mesh.get_surface_count():
		mats.append(mi.get_active_material(s))
	mi.mesh = baked
	if mi.material_override != null:
		mi.material_override = _vc_material(mi.material_override, mat_cache)
	else:
		for s in mats.size():
			mi.set_surface_override_material(s, _vc_material(mats[s], mat_cache))
	mi.set_meta("baked_light", true)
	return true


static func _report(set_name: String, n: int, meshes: Dictionary, stored: Dictionary) -> int:
	print("[BakedLight] %s: %d / %d meshes baked" % [set_name, n, meshes.size()])
	if n == 0 and OS.is_debug_build():
		var have: Array = meshes.keys()
		have.sort()
		var want: Array = stored.keys()
		want.sort()
		print("[BakedLight] no match; e.g. here %s / stored %s" % [str(have.slice(0, 2)), str(want.slice(0, 2))])
	return n


## live key -> stored key. Exact keys first; when the whole set was moved since the bake (the captive house sits 100 m
## further west than when it was baked: 0 of 477 meshes matched), the common translation is found by a vote over meshes
## with the same tag, vertex count and size, and keys are matched with that offset.
static func _offset_lookup(meshes: Dictionary, stored: Dictionary) -> Dictionary:
	var out := {}
	for key in meshes:
		if stored.has(key):
			out[key] = key
	if out.size() * 10 >= meshes.size():
		return out   # the set is where it was baked (some meshes just changed): no offset search
	var by_shape := {}   # "tag|vc|size" -> [[pos, key], ...]
	for sk: String in stored:
		var parts := sk.split("|")
		if parts.size() != 4:
			continue
		var shape := "%s|%s|%s" % [parts[0], parts[1], parts[3]]
		if not by_shape.has(shape):
			by_shape[shape] = []
		(by_shape[shape] as Array).append([_vec(parts[2]), sk])
	var votes := {}
	for key: String in meshes:
		var parts := key.split("|")
		if parts.size() != 4:
			continue
		var shape := "%s|%s|%s" % [parts[0], parts[1], parts[3]]
		var cands: Array = by_shape.get(shape, [])
		if cands.size() > 4:
			continue   # too common a shape to say anything
		var here := _vec(parts[2])
		for c: Array in cands:
			var d: Vector3 = (here - (c[0] as Vector3)).snapped(Vector3.ONE * 0.05)
			votes[d] = int(votes.get(d, 0)) + 1
	var best := Vector3.ZERO
	var best_n := 0
	for d: Vector3 in votes:
		if int(votes[d]) > best_n:
			best_n = int(votes[d])
			best = d
	if best_n < maxi(5, meshes.size() / 4) or best.is_zero_approx():
		return out   # no clear single move of the whole set
	for key: String in meshes:
		if out.has(key):
			continue
		var parts := key.split("|")
		if parts.size() != 4:
			continue
		var shape := "%s|%s|%s" % [parts[0], parts[1], parts[3]]
		var here := _vec(parts[2]) - best
		for c: Array in by_shape.get(shape, []):
			if ((c[0] as Vector3) - here).length() < 0.08:
				out[key] = c[1]
				break
	print("[BakedLight] the set moved by %s since the bake; matched %d meshes with that offset" % [str(best), out.size()])
	return out


static func _vec(t: String) -> Vector3:
	var nums := t.replace("(", "").replace(")", "").split(",")
	if nums.size() != 3:
		return Vector3.ZERO
	return Vector3(float(nums[0]), float(nums[1]), float(nums[2]))


static func _vc_material(m: Material, cache: Dictionary) -> Material:
	var sm := m as StandardMaterial3D
	if sm == null:
		return m
	var id := sm.get_instance_id()
	if not cache.has(id):
		var d := sm.duplicate() as StandardMaterial3D
		d.vertex_color_use_as_albedo = true
		cache[id] = d
	return cache[id]


# ---- offline bake ------------------------------------------------------------------------------------------------------
## Temporary trimesh colliders (their own layer) from the meshes that should cast occlusion. Free them after the bake.
static func make_occluders(occluders: Array) -> Array:
	var bodies: Array = []
	for o in occluders:
		var mi := o as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var shape := mi.mesh.create_trimesh_shape()
		if shape == null:
			continue
		var faces := shape.get_faces()
		var has_tri := false
		for fi in range(0, faces.size() - 2, 3):
			if (faces[fi + 1] - faces[fi]).cross(faces[fi + 2] - faces[fi]).length_squared() > 1e-8:
				has_tri = true
				break
		if not has_tri:
			continue
		var sb := StaticBody3D.new()
		sb.collision_layer = BAKE_LAYER
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = shape
		sb.add_child(cs)
		mi.add_child(sb)
		bodies.append(sb)
	return bodies


## Bakes meshes (key -> MeshInstance3D) against the occluder colliders and saves the set. Returns stats.
static func bake(set_name: String, meshes: Dictionary, space: PhysicsDirectSpaceState3D) -> Dictionary:
	var out := {}
	var dirs := _hemisphere(RAYS)
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = BAKE_LAYER
	q.hit_back_faces = false
	q.hit_from_inside = false
	var verts_in := 0
	var verts_out := 0
	var t0 := Time.get_ticks_msec()
	for key in meshes:
		var mi := meshes[key] as MeshInstance3D
		var src := mi.mesh as ArrayMesh
		if src == null:
			continue
		var bb := mi.global_transform * src.get_aabb()
		if bb.size.length() > MAX_MESH_SIZE:
			continue
		var xf := mi.global_transform
		var nb := xf.basis.inverse().transposed()
		var baked := ArrayMesh.new()
		var ok := true
		for s in src.get_surface_count():
			if src.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				ok = false
				break
			var arr := src.surface_get_arrays(s)
			if arr[Mesh.ARRAY_NORMAL] == null or (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array).is_empty():
				ok = false
				break
			var mat := mi.get_active_material(s) as BaseMaterial3D
			var keep_col := mat != null and mat.vertex_color_use_as_albedo
			var tess := Tess.new(arr, xf, keep_col)
			verts_in += tess.V.size()
			tess.run(MAX_EDGE * MAX_EDGE, MAX_SURFACE_VERTS)
			var cols := PackedColorArray()
			cols.resize(tess.V.size())
			for i in tess.V.size():
				var p: Vector3 = xf * tess.V[i]
				var nrm: Vector3 = (nb * tess.N[i]).normalized()
				var ao := _occlusion(space, q, p, nrm, dirs)
				var v := clampf(lerpf(1.0, ao, STRENGTH), FLOOR, 1.0)
				v = pow(v, 1.15)
				var c := Color(v, v * 0.985, v * 0.96, 1.0)
				if keep_col and tess.has_c:
					c = c * tess.C[i]
				cols[i] = c
			verts_out += tess.V.size()
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = tess.V
			a[Mesh.ARRAY_NORMAL] = tess.N
			if tess.has_t:
				a[Mesh.ARRAY_TANGENT] = tess.T
			a[Mesh.ARRAY_COLOR] = cols
			if tess.has_u:
				a[Mesh.ARRAY_TEX_UV] = tess.U
			if tess.has_u2:
				a[Mesh.ARRAY_TEX_UV2] = tess.U2
			a[Mesh.ARRAY_INDEX] = tess.I
			baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		if ok:
			out[key] = baked
	var err := ERR_SKIP
	if not out.is_empty():
		var res: Resource = SetScript.new()
		res.set("meshes", out)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/baked"))
		err = ResourceSaver.save(res, path_for(set_name), ResourceSaver.FLAG_COMPRESS)
	var stats := {"set": set_name, "meshes": out.size(), "of": meshes.size(), "verts_in": verts_in, "verts_out": verts_out, "ms": Time.get_ticks_msec() - t0, "save": err}
	print("[BakedLight] bake ", stats)
	return stats


static func _occlusion(space: PhysicsDirectSpaceState3D, q: PhysicsRayQueryParameters3D, p: Vector3, n: Vector3, dirs: Array) -> float:
	var t := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := n.cross(t)
	var from := p + n * 0.025
	q.from = from
	var occ := 0.0
	for d in dirs:
		var dv: Vector3 = d
		var w := t * dv.x + b * dv.y + n * dv.z
		q.to = from + w * RANGE
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var dist := from.distance_to(hit.position)
			occ += 1.0 - smoothstep(0.0, RANGE, dist)
	return 1.0 - occ / float(dirs.size())


## Cosine-weighted directions around +Z (Fibonacci spiral): even coverage, the same every bake.
static func _hemisphere(count: int) -> Array:
	var r: Array = []
	for i in count:
		var u := (float(i) + 0.5) / float(count)
		var rad := sqrt(u)
		var phi := float(i) * 2.399963
		r.append(Vector3(rad * cos(phi), rad * sin(phi), sqrt(1.0 - u)))
	return r


## Edge-split subdivision. Decisions are per edge (world length), so two triangles that share an edge - by index or
## just by position - split it at the same midpoint: no cracks.
class Tess:
	var V: PackedVector3Array
	var N: PackedVector3Array
	var T: PackedFloat32Array
	var C: PackedColorArray
	var U: PackedVector2Array
	var U2: PackedVector2Array
	var I: PackedInt32Array
	var has_t := false
	var has_c := false
	var has_u := false
	var has_u2 := false
	var basis: Basis
	var _mids := {}

	func _init(arr: Array, xf: Transform3D, keep_col: bool) -> void:
		basis = xf.basis
		V = arr[Mesh.ARRAY_VERTEX]
		N = arr[Mesh.ARRAY_NORMAL]
		if arr[Mesh.ARRAY_TANGENT] != null and not (arr[Mesh.ARRAY_TANGENT] as PackedFloat32Array).is_empty():
			T = arr[Mesh.ARRAY_TANGENT]
			has_t = true
		if keep_col and arr[Mesh.ARRAY_COLOR] != null and not (arr[Mesh.ARRAY_COLOR] as PackedColorArray).is_empty():
			C = arr[Mesh.ARRAY_COLOR]
			has_c = true
		if arr[Mesh.ARRAY_TEX_UV] != null and not (arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array).is_empty():
			U = arr[Mesh.ARRAY_TEX_UV]
			has_u = true
		if arr[Mesh.ARRAY_TEX_UV2] != null and not (arr[Mesh.ARRAY_TEX_UV2] as PackedVector2Array).is_empty():
			U2 = arr[Mesh.ARRAY_TEX_UV2]
			has_u2 = true
		if arr[Mesh.ARRAY_INDEX] != null and not (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			I = arr[Mesh.ARRAY_INDEX]
		else:
			I = PackedInt32Array()
			I.resize(V.size())
			for i in V.size():
				I[i] = i

	func _long(a: int, b: int, lim2: float) -> bool:
		return (basis * (V[a] - V[b])).length_squared() > lim2

	func _mid(a: int, b: int) -> int:
		var k := Vector2i(mini(a, b), maxi(a, b))
		if _mids.has(k):
			return _mids[k]
		V.append((V[a] + V[b]) * 0.5)
		var nn := N[a] + N[b]
		N.append(nn.normalized() if nn.length_squared() > 0.000001 else N[a])
		if has_t:
			var tv := Vector3(T[a * 4] + T[b * 4], T[a * 4 + 1] + T[b * 4 + 1], T[a * 4 + 2] + T[b * 4 + 2])
			tv = tv.normalized() if tv.length_squared() > 0.000001 else Vector3(T[a * 4], T[a * 4 + 1], T[a * 4 + 2])
			T.append(tv.x)
			T.append(tv.y)
			T.append(tv.z)
			T.append(T[a * 4 + 3])
		if has_c:
			C.append(C[a].lerp(C[b], 0.5))
		if has_u:
			U.append((U[a] + U[b]) * 0.5)
		if has_u2:
			U2.append((U2[a] + U2[b]) * 0.5)
		var idx := V.size() - 1
		_mids[k] = idx
		return idx

	func run(lim2: float, cap: int) -> void:
		for _pass in 7:
			if V.size() > cap:
				return
			_mids.clear()
			var out := PackedInt32Array()
			var changed := false
			for t in range(0, I.size(), 3):
				var a := I[t]
				var b := I[t + 1]
				var c := I[t + 2]
				var l0 := _long(a, b, lim2)
				var l1 := _long(b, c, lim2)
				var l2 := _long(c, a, lim2)
				var cnt := int(l0) + int(l1) + int(l2)
				if cnt == 0:
					out.append(a); out.append(b); out.append(c)
					continue
				changed = true
				if cnt == 3:
					var m0 := _mid(a, b)
					var m1 := _mid(b, c)
					var m2 := _mid(c, a)
					out.append_array(PackedInt32Array([a, m0, m2, m0, b, m1, m2, m1, c, m0, m1, m2]))
				elif cnt == 1:
					if l1:
						var x := a; a = b; b = c; c = x
					elif l2:
						var x := c; c = b; b = a; a = x
					var m := _mid(a, b)
					out.append_array(PackedInt32Array([a, m, c, m, b, c]))
				else:
					if not l0:
						var x := a; a = b; b = c; c = x
					elif not l1:
						var x := c; c = b; b = a; a = x
					var m0 := _mid(a, b)
					var m1 := _mid(b, c)
					out.append_array(PackedInt32Array([m0, b, m1, a, m0, m1, a, m1, c]))
			I = out
			if not changed:
				return
