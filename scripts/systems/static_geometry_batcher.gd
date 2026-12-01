extends RefCounted
## Batch immutable imported geometry by material and spatial cell for GL Compatibility.
## Source nodes and collision remain intact; doors, glass, emissives and moving props
## stay independent. Cell-sized batches retain room/colony frustum culling.
const CELL := 8.0
const CELL_OUTER := 40.0
const HOUSE_AABB := AABB(Vector3(-8.0, -3.0, -19.0), Vector3(23.0, 17.0, 25.0))
const COLONY_NEAR_AABB := AABB(Vector3(-90.0, -20.0, -90.0), Vector3(180.0, 80.0, 180.0))
const MOVING := ["door", "drawer", "window", "glass", "light", "lamp", "chandelier", "flower", "cereal", "refrigerator", "oven", "stove", "clock", "picture", "photo", "tv", "screen", "control", "microwave", "plate_food", "dish_00"]   # microwave / plate_food: swapped for the CC0 microwave at runtime

## Names that contain a MOVING word but never move (door/window frames, wall switches, street lamps).
const STATIC_OK := ["frame", "switch", "lamppost"]
const Slice := preload("res://scripts/systems/load_slice.gd")

static func material_key(material: Material) -> String:
	if material == null:
		return "none"
	# Imported duplicates can have different RIDs despite identical rendering
	# properties. Compare all stored properties, including texture/uniform IDs;
	# names and resource bookkeeping do not affect a material's appearance.
	var values: Array = [material.get_class()]
	for property: Dictionary in material.get_property_list():
		var name: String = property.name
		if (int(property.usage) & PROPERTY_USAGE_STORAGE) == 0 or name.begins_with("resource_") or name.begins_with("metadata/") or name == "script":
			continue
		var value: Variant = material.get(name)
		if value is Resource:
			value = (value as Resource).get_rid().get_id()
		values.append([name, value])
	return var_to_str(values).sha256_text()

static func bake_surface(source: Mesh, surface: int, transform: Transform3D) -> ArrayMesh:
	# Render instances compensate for mirrored bases; a baked batch has an
	# identity basis and must explicitly preserve face winding and normals.
	var arrays := source.surface_get_arrays(surface)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for index in vertices.size(): vertices[index] = transform*vertices[index]
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var normal_basis := transform.basis.inverse().transposed()
	for index in normals.size(): normals[index] = (normal_basis*normals[index]).normalized()
	if not normals.is_empty(): arrays[Mesh.ARRAY_NORMAL] = normals
	var mirrored := transform.basis.determinant() < 0.0
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	for index in range(0,tangents.size(),4):
		var tangent := transform.basis*Vector3(tangents[index],tangents[index+1],tangents[index+2])
		if index/4 < normals.size():
			var normal := normals[index/4]
			tangent -= normal*normal.dot(tangent)
		tangent = tangent.normalized()
		tangents[index] = tangent.x
		tangents[index+1] = tangent.y
		tangents[index+2] = tangent.z
		if mirrored: tangents[index+3] *= -1.0
	if not tangents.is_empty(): arrays[Mesh.ARRAY_TANGENT] = tangents
	if mirrored:
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if indices.is_empty():
			indices.resize(vertices.size())
			for index in vertices.size(): indices[index] = index
		for index in range(0,indices.size(),3):
			var temp := indices[index+1]
			indices[index+1] = indices[index+2]
			indices[index+2] = temp
		arrays[Mesh.ARRAY_INDEX] = indices
	var baked := ArrayMesh.new()
	baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return baked

static func _should_skip(mi: MeshInstance3D, root: Node3D, extra_exclude: Array) -> bool:
	# only ArrayMesh can be merged (a PlaneMesh - the decal quads on phones - has no surface_get_primitive_type: it errored)
	if mi.mesh == null or not (mi.mesh is ArrayMesh) or mi.skin != null or not mi.is_visible_in_tree():
		return true
	if mi.has_meta("static_batch_exclude") or mi.is_in_group("static_batch_exclude"):
		return true
	var nm := String(mi.name).to_lower()
	var skip := false
	for word in MOVING:
		if word in nm:
			skip = true
			break
	if skip:
		for word in STATIC_OK:
			if word in nm:
				skip = false
				break
	if skip:
		return true
	for word in extra_exclude:
		if String(word).to_lower() in nm:
			return true
	var ancestor := mi.get_parent()
	while ancestor != null and ancestor != root:
		if ancestor.get_script() != null or ancestor is CollisionObject3D or ancestor.is_in_group("static_batch_exclude") or ancestor.has_meta("static_batch_exclude"):
			return true
		ancestor = ancestor.get_parent()
	for surf in mi.mesh.get_surface_count():
		var mat := mi.get_active_material(surf)
		if mi.mesh.surface_get_primitive_type(surf) != Mesh.PRIMITIVE_TRIANGLES:
			return true
		if mat is BaseMaterial3D:
			var base := mat as BaseMaterial3D
			var glows := base.emission_enabled and (base.emission.r + base.emission.g + base.emission.b > 0.03 or base.emission_texture != null)
			var cutout := base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
			if (base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and not cutout) or glows:
				return true
	return false

## [priority 18 Nov, task 3] a prop's largest world-space side: small ones (cups, books, plates) cast no shadow that
## can be seen at this size, but their shadow passes are not occlusion-culled and cost real time.
static func _small_prop(mi: MeshInstance3D) -> bool:
	var bb := mi.mesh.get_aabb()
	var sc := mi.global_transform.basis.get_scale()
	var side := maxf(bb.size.x * sc.x, maxf(bb.size.y * sc.y, bb.size.z * sc.z))
	return side > 0.0 and side < 0.6

static func _collect_jobs(root: Node3D, use_colony_zones: bool, cell_size: float, extra_exclude: Array) -> Dictionary:
	var state := _collect_state()
	for node in root.find_children("*", "MeshInstance3D", true, false):
		_collect_one(node, root, use_colony_zones, cell_size, extra_exclude, state)
	return state


## [Enter House stutter] _collect_jobs over several frames (load_slice.gd budget) for build(): the house's ~800 meshes
## and their material keys took ~100 ms in one frame under the loading screen.
static func _collect_jobs_sliced(root: Node3D, use_colony_zones: bool, cell_size: float, extra_exclude: Array, tree: SceneTree, slice_us: int = Slice.BUDGET_US) -> Dictionary:
	var state := _collect_state()
	for node in root.find_children("*", "MeshInstance3D", true, false):
		if tree != null and Slice.due(slice_us):
			await tree.process_frame
			if root == null or not is_instance_valid(root):
				return {}
		_collect_one(node, root, use_colony_zones, cell_size, extra_exclude, state)
	return state


static func _collect_state() -> Dictionary:
	var sources: Array[MeshInstance3D] = []
	# jobs: [group key, mesh, surface, transform]
	return {"groups": {}, "material_keys": {}, "sources": sources, "jobs": [], "small_off": 0}


static func _collect_one(node: Node, root: Node3D, use_colony_zones: bool, cell_size: float, extra_exclude: Array, state: Dictionary) -> void:
	var snap := _snapshot_one(node, root, use_colony_zones, extra_exclude)
	if not snap.is_empty():
		_group_one(snap, use_colony_zones, cell_size, state)


## [P0-01] what a mesh brings to the grouping and the start-up passes may still change (visibility, shadow flag, layers,
## metas, transform, materials), read at one moment: [mesh instance, transform, centre, shadow, small prop, materials,
## layers, flat]. Empty when the mesh is skipped. _group_one turns it into groups and jobs (the material keys, the costly
## part) and may run frames later with the same result.
static func _snapshot_one(node: Node, root: Node3D, use_colony_zones: bool, extra_exclude: Array) -> Array:
	if not is_instance_valid(node):
		return []   # freed while the batcher was waiting a frame
	var mi := node as MeshInstance3D
	if _should_skip(mi, root, extra_exclude):
		return []
	var xf := root.global_transform.affine_inverse() * mi.global_transform
	var center := xf * mi.mesh.get_aabb().get_center()
	var small := use_colony_zones and HOUSE_AABB.has_point(center) and _small_prop(mi)
	var mats: Array = []
	for surf in mi.mesh.get_surface_count():
		mats.append(mi.get_active_material(surf))
	return [mi, xf, center, mi.cast_shadow, small, mats, mi.layers, mi.has_meta("psx_disable")]


static func _group_one(snap: Array, use_colony_zones: bool, cell_size: float, state: Dictionary) -> void:
	var groups: Dictionary = state["groups"]
	var material_keys: Dictionary = state["material_keys"]
	var sources: Array[MeshInstance3D] = state["sources"]
	var jobs: Array = state["jobs"]
	var mi: MeshInstance3D = snap[0]
	var xf: Transform3D = snap[1]
	var center: Vector3 = snap[2]
	var is_outer := false
	var cell_tag := ""
	if use_colony_zones:
		if HOUSE_AABB.has_point(center):
			var c := Vector3i(floori(center.x / CELL), floori(center.y / CELL), floori(center.z / CELL))
			cell_tag = "H_%s" % c
		else:
			is_outer = true
			var c := Vector3i(floori(center.x / CELL_OUTER), floori(center.y / CELL_OUTER), floori(center.z / CELL_OUTER))
			cell_tag = "O_%s" % c
	else:
		var cs := maxf(cell_size, 1.0)
		var c := Vector3i(floori(center.x / cs), floori(center.y / cs), floori(center.z / cs))
		cell_tag = str(c)
	# [priority 18 Nov, task 3] bake small house props into the no-shadow batch: the normal path merges them by
	# cast_shadow with the big house surfaces, so their shadow-pass cost rode along in the big batches.
	var cast: int = snap[3]
	if bool(snap[4]):
		if cast != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			state["small_off"] = int(state["small_off"]) + 1
		cast = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mats: Array = snap[5]
	var layers: int = snap[6]
	for surf in mats.size():
		var mat: Material = mats[surf]
		var material_id: int = mat.get_instance_id() if mat != null else 0
		if not material_keys.has(material_id):
			material_keys[material_id] = material_key(mat)
		var flat: bool = snap[7]   # flat ground (house_model_setup) batches apart and never fades out
		var key := "%s/%s/%s/%s/%s" % [cell_tag, material_keys[material_id], layers, cast, flat]
		if not groups.has(key):
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			tool.set_material(mat)
			groups[key] = {
				"tool": tool,
				"layers": layers,
				"shadow": cast,
				"flat": flat,
				"is_outer": is_outer,
				"center_sum": Vector3.ZERO,
				"count": 0,
			}
		var grp: Dictionary = groups[key]
		grp["center_sum"] = (grp["center_sum"] as Vector3) + center
		grp["count"] = int(grp["count"]) + 1
		jobs.append([key, mi.mesh, surf, xf])
	sources.append(mi)

static func _append_job(groups: Dictionary, j: Array) -> void:
	var st := groups[j[0]]["tool"] as SurfaceTool
	var xf := j[3] as Transform3D
	if xf.basis.determinant() > 0.0:
		st.append_from(j[1] as Mesh, int(j[2]), xf)
	else:
		st.append_from(bake_surface(j[1] as Mesh, int(j[2]), xf), 0, Transform3D.IDENTITY)

static func _commit_batches(root: Node3D, collected: Dictionary, apply_outer_fade: bool) -> Dictionary:
	var groups: Dictionary = collected["groups"]
	var sources: Array = collected["sources"]
	var container := Node3D.new()
	container.name = "StaticBatches"
	root.add_child(container)
	for key in groups:
		var info: Dictionary = groups[key]
		var committed := (info["tool"] as SurfaceTool).commit()
		if committed == null or committed.get_surface_count() == 0:
			continue
		var batch := MeshInstance3D.new()
		batch.mesh = committed
		batch.layers = info["layers"]
		batch.cast_shadow = info["shadow"]
		var is_flat := bool(info.get("flat", false))
		if is_flat:
			batch.set_meta("psx_disable", true)
		var cnt := maxi(int(info.get("count", 1)), 1)
		var avg_center := (info.get("center_sum", Vector3.ZERO) as Vector3) / float(cnt)
		if apply_outer_fade and bool(info.get("is_outer", false)) and not is_flat and not COLONY_NEAR_AABB.has_point(avg_center):
			# past the colony fog (105 m x view_scale), so far roofs dissolve inside the fog instead of popping
			batch.visibility_range_end = 125.0 * float((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("view_scale")) + 15.0
			batch.visibility_range_end_margin = 15.0
			batch.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		container.add_child(batch)
	for mi in sources:
		if is_instance_valid(mi):
			(mi as MeshInstance3D).visible = false
	return {"sources": sources.size(), "batches": container.get_child_count()}

## A coroutine: it works in slices of ~10 ms and lets frames through in between, so a phone (5-10x slower than the dev
## PC, where this took 0.6-1.3 s in one frame) keeps drawing the loading screen instead of freezing for seconds.
static func build(root: Node3D) -> Dictionary:
	if root == null or not is_instance_valid(root):
		return {}
	if root.has_node("StaticBatches") or root.has_meta("static_batching"):
		return {}
	root.set_meta("static_batching", true)
	var tree := root.get_tree()
	# [21 Nov emulator test] it runs under the intro drive (59 s of slices on the emulator): 10 ms of every frame was a
	# visible fps drop on a phone's ~25 ms budget. Phones work in 4 ms slices - longer, but never a dent in the frame.
	# [Enter House stutter] every pass is sliced now (the grouping and the commit each took ~60-100 ms in one frame), on
	# the shared start-up budget (load_slice.gd) on PC.
	var slice_us := 4000 if bool((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("is_mobile")) else Slice.BUDGET_US
	# pass 1: group the meshes by cell / material / layers / shadow
	var collected: Dictionary = await _collect_jobs_sliced(root, true, CELL_OUTER, [], tree, slice_us)
	if collected.is_empty() or root == null or not is_instance_valid(root):
		return {}
	# the grouping is fixed from here (story_quest_director._late_passes waits for this: it ran after it before)
	root.set_meta("static_batch_grouped", true)
	var groups: Dictionary = collected["groups"]
	# pass 2 (the heavy part): merge the geometry in slices
	for j in collected["jobs"]:
		if tree != null and Slice.due(slice_us):
			await tree.process_frame
			# [bug hunt 18 Nov] the main menu's preview house is freed by the New Game scene change while this static
			# coroutine is between slices; resuming with the freed root crashed _commit_batches (full run v3).
			# Drop the rest of the work as soon as the root is gone - it is no longer on screen anyway.
			if root == null or not is_instance_valid(root):
				return {}
		var tj := Time.get_ticks_usec()
		_append_job(groups, j)
		Slice.lap("batch merge %s" % (j[1] as Mesh).resource_name, tj)
	if root == null or not is_instance_valid(root):
		return {}
	# start-up passes that must still see the source meshes (not the batches) hold the commit with meta
	# "static_batch_hold" (house_model_setup.gd / story_quest_director._late_passes); never longer than ~15 s
	var held := 0
	while tree != null and root.has_meta("static_batch_hold") and held < 900:
		await tree.process_frame
		held += 1
		if root == null or not is_instance_valid(root):
			return {}
	var result: Dictionary = await _commit_batches_sliced(root, collected, true, tree, slice_us)
	if result.is_empty() or root == null or not is_instance_valid(root):
		return {}
	result["small_off"] = int(collected.get("small_off", 0))
	var container := root.get_node_or_null("StaticBatches")
	# precomputed light for the merged house (see baked_light.gd)
	if container != null:
		if tree != null:
			await tree.process_frame   # a frame of its own
			if root == null or not is_instance_valid(root) or not is_instance_valid(container):
				return {}
		var bl := {}
		var bl_script := load("res://scripts/systems/baked_light.gd") as GDScript
		for b in container.get_children():
			var k: String = bl_script.call("mesh_key", b, "house")
			if k != "":
				bl[k] = b
		var tl := Time.get_ticks_usec()
		await bl_script.call("apply_sliced", "house", bl, tree)   # [P0-01] on the start-up budget (was ~15 ms in one frame)
		Slice.lap("baked light apply", tl)
	root.remove_meta("static_batching")
	print("[StaticBatch] ", result)
	return result


## [Enter House stutter] awaitable: returns once build(root) has grouped the meshes (at once when root has no batch
## pending, meta "static_batch_pending"); never waits longer than ~15 s. The start-up passes that change materials or
## shadow flags ran after the grouping when it took one frame; they wait for it now that it is time-sliced.
static func until_grouped(root: Node) -> void:
	var n := 0
	while root != null and is_instance_valid(root) and root.is_inside_tree() and root.has_meta("static_batch_pending") \
			and not root.has_meta("static_batch_grouped") and n < 900:
		await root.get_tree().process_frame
		n += 1


## [Enter House stutter] _commit_batches over several frames: each SurfaceTool is committed and its MeshInstance3D made
## in slices, outside the tree; then, in one frame, the batches go in and the sources are hidden (never both or neither
## drawn).
static func _commit_batches_sliced(root: Node3D, collected: Dictionary, apply_outer_fade: bool, tree: SceneTree, slice_us: int) -> Dictionary:
	var groups: Dictionary = collected["groups"]
	var sources: Array = collected["sources"]
	var container := Node3D.new()
	container.name = "StaticBatches"
	var outer_end := 125.0 * float((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("view_scale")) + 15.0
	for key in groups:
		if tree != null and Slice.due(slice_us):
			await tree.process_frame
			if root == null or not is_instance_valid(root):
				container.free()
				return {}
		var info: Dictionary = groups[key]
		var tc := Time.get_ticks_usec()
		var committed := (info["tool"] as SurfaceTool).commit()
		Slice.lap("batch commit %s" % str(key), tc)
		if committed == null or committed.get_surface_count() == 0:
			continue
		var batch := MeshInstance3D.new()
		batch.mesh = committed
		batch.layers = info["layers"]
		batch.cast_shadow = info["shadow"]
		var is_flat := bool(info.get("flat", false))
		if is_flat:
			batch.set_meta("psx_disable", true)
		var cnt := maxi(int(info.get("count", 1)), 1)
		var avg_center := (info.get("center_sum", Vector3.ZERO) as Vector3) / float(cnt)
		if apply_outer_fade and bool(info.get("is_outer", false)) and not is_flat and not COLONY_NEAR_AABB.has_point(avg_center):
			# past the colony fog (105 m x view_scale), so far roofs dissolve inside the fog instead of popping
			batch.visibility_range_end = outer_end
			batch.visibility_range_end_margin = 15.0
			batch.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		container.add_child(batch)
	if tree != null:
		await tree.process_frame
	if root == null or not is_instance_valid(root):
		container.free()
		return {}
	var tw := Time.get_ticks_usec()
	root.add_child(container)
	for mi in sources:
		if is_instance_valid(mi):
			(mi as MeshInstance3D).visible = false
	Slice.lap("batch swap-in (%d batches)" % container.get_child_count(), tw)
	return {"sources": sources.size(), "batches": container.get_child_count()}

## Synchronous batcher used for spawned sub-scenes (Captive House, Petrol Station) once their dynamic props are split.
static func build_sync(root: Node3D, cell_size: float = 20.0, extra_exclude: Array = []) -> Dictionary:
	if root == null or not is_instance_valid(root) or root.has_node("StaticBatches") or root.has_meta("static_batching"):
		return {}
	root.set_meta("static_batching", true)
	var collected := _collect_jobs(root, false, cell_size, extra_exclude)
	var groups: Dictionary = collected["groups"]
	for j in collected["jobs"]:
		_append_job(groups, j)
	var result := _commit_batches(root, collected, false)
	root.remove_meta("static_batching")
	print("[StaticBatchSync] ", result)
	return result


## [21 Nov load time] build_sync's result, built in ~4 ms slices (a coroutine): for a sub-scene that is out of sight
## when it is created (the petrol station, 400 m down the road behind fog), so its merge leaves the first frame.
static func build_sliced(root: Node3D, cell_size: float = 20.0, extra_exclude: Array = []) -> Dictionary:
	if root == null or not is_instance_valid(root) or root.has_node("StaticBatches") or root.has_meta("static_batching"):
		return {}
	root.set_meta("static_batching", true)
	var tree := root.get_tree()
	await tree.process_frame
	if not is_instance_valid(root):
		return {}
	# (the meshes are read in one frame, as before: the start-up passes running meanwhile change shadow flags, and a
	# grouping spread over their frames came out different. [P0-01] the material keys and the groups are then made from
	# that snapshot over the next frames, ~50 ms in one frame before; same snapshot, same order, same groups.)
	var snaps: Array = []
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var snap := _snapshot_one(node, root, false, extra_exclude)
		if not snap.is_empty():
			snaps.append(snap)
	var collected := _collect_state()
	var slice_t := Time.get_ticks_usec()
	for snap in snaps:
		if Time.get_ticks_usec() - slice_t > 4000:
			await tree.process_frame
			if not is_instance_valid(root):
				return {}
			slice_t = Time.get_ticks_usec()
		if is_instance_valid(snap[0]):
			_group_one(snap, false, cell_size, collected)
	var groups: Dictionary = collected["groups"]
	for j in collected["jobs"]:
		if Time.get_ticks_usec() - slice_t > 4000:
			await tree.process_frame
			if not is_instance_valid(root):
				return {}
			slice_t = Time.get_ticks_usec()
		_append_job(groups, j)
	# [P0-01] the commit is sliced (51 SurfaceTool commits and their nodes were one frame), at the phone slice of 4 ms
	var result: Dictionary = await _commit_batches_sliced(root, collected, false, tree, 4000)
	if result.is_empty() or not is_instance_valid(root):
		return {}
	root.remove_meta("static_batching")
	print("[StaticBatchSliced] ", result)
	return result
