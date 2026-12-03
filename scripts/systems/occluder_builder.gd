extends RefCounted
## Occlusion culling for the house (roadmap M4). Godot only skips objects hidden behind an Occluder, and the imported
## house had none, so every room was drawn from everywhere (600-1700 draw calls). This builds ONE ArrayOccluder3D at
## runtime from the house's own large opaque shells (walls, floors, ceilings, roof): the real triangles, so window and
## door openings stay open and nothing can be wrongly hidden through them. Moving parts (doors) and glass are left out.
##   OccluderBuilder.apply(house_model)   # after the house is in the tree; harmless to call twice

const MIN_SPAN := 2.2          # metres: only big shells (a wall, a floor slab) - small props would only add cost
const MAX_TRIS_PER_MESH := 4000
## Only Nadeem's own house occludes (its rooms hide each other). The rest of the colony is left out: a neighbour's walls or the
## flat ground baked into an occluder hid the very batches they belong to for a frame at a time (houses blinking out during the
## intro drive, the grass vanishing at the start). House-local box: x -6..13, z -17..4.
const HOUSE_REGION := AABB(Vector3(-6.0, -1.0, -17.0), Vector3(19.0, 14.0, 21.0))
const SKIP := ["door", "window", "glass", "curtain", "plant", "tree", "leaf", "fence", "rail", "stair", "grass", "lamp", "light"]


static func apply(house: Node3D) -> Dictionary:
	# P2-01: the phone stand-in for occlusion (room_visibility.gd). Attached before the mobile early return below, so
	# phones get it; idempotent, and it decides on its own whether to hide anything.
	if house != null:
		(load("res://scripts/systems/room_visibility.gd") as GDScript).call("attach", house)
	# Android: the engine crashed (SIGSEGV on the GL thread) on the frame after this occluder was built - reproduced on
	# the MuMu emulator 2026-11-14, the same "crash after Start" the POCO C75 had. Occlusion culling stays PC-only.
	if OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS":
		return {"skipped": "mobile"}
	var st := {"meshes": 0, "triangles": 0}
	if house == null or house.get_node_or_null("HouseOccluder") != null:
		return st
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var inv := house.global_transform.affine_inverse()
	for n in house.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.skin != null or mi.get_parent() != null and String(mi.get_parent().name) == "StaticBatches":
			continue
		var nm := (String(mi.name) + " " + String(mi.get_parent().name)).to_lower()
		var skip := false
		for w in SKIP:
			if nm.contains(w):
				skip = true
		if skip:
			continue
		var xf := inv * mi.global_transform
		var bb := xf * mi.mesh.get_aabb()
		var span := maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
		if span < MIN_SPAN:
			continue
		if not HOUSE_REGION.has_point(bb.get_center()):
			continue
		if bb.size.y < 0.5 and bb.position.y < 0.8:
			continue   # ground-level slabs (lawn, path, ground floor): nothing worth hiding is below them
		for s in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES or not _opaque(mi.get_active_material(s)):
				continue
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if ix.is_empty():
				ix.resize(v.size())
				for i in v.size():
					ix[i] = i
			if ix.size() / 3 > MAX_TRIS_PER_MESH:
				continue
			var base := verts.size()
			for p in v:
				verts.append(xf * p)
			for i in ix:
				idx.append(base + i)
			st.triangles += ix.size() / 3
		st.meshes += 1
	if idx.is_empty():
		return st
	var occ := ArrayOccluder3D.new()
	occ.set_arrays(verts, idx)
	var oi := OccluderInstance3D.new()
	oi.name = "HouseOccluder"
	oi.occluder = occ
	house.add_child(oi)
	oi.transform = Transform3D.IDENTITY
	return st


static func _opaque(m: Material) -> bool:
	if m is BaseMaterial3D:
		return (m as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
	return m != null   # shader materials on the shells are opaque
