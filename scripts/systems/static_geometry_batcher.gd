extends RefCounted
## Batch immutable imported geometry by material and spatial cell for GL Compatibility.
## Source nodes and collision remain intact; doors, glass, emissives and moving props
## stay independent. Cell-sized batches retain room/colony frustum culling.
const CELL := 8.0
const MOVING := ["door", "drawer", "window", "glass", "light", "lamp", "chandelier", "flower", "cereal", "refrigerator", "oven", "stove", "clock", "picture", "photo", "tv", "screen", "control"]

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

static func build(root: Node3D) -> Dictionary:
	if root.has_node("StaticBatches"):
		return {}
	var groups := {}
	var material_keys := {}
	var sources: Array[MeshInstance3D] = []
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.skin != null or not mi.is_visible_in_tree():
			continue
		var nm := String(mi.name).to_lower()
		var skip := false
		for word in MOVING:
			if word in nm:
				skip = true
		var ancestor := mi.get_parent()
		while ancestor != null and ancestor != root:
			if ancestor.get_script() != null or ancestor is CollisionObject3D or ancestor.is_in_group("static_batch_exclude"):
				skip = true
			ancestor = ancestor.get_parent()
		for surf in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(surf)
			if mi.mesh.surface_get_primitive_type(surf) != Mesh.PRIMITIVE_TRIANGLES:
				skip = true
			if mat is BaseMaterial3D:
				var base := mat as BaseMaterial3D
				var glows := base.emission_enabled and (base.emission.r + base.emission.g + base.emission.b > 0.03 or base.emission_texture != null)
				if base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or glows:
					skip = true
		if skip:
			continue
		var xf := root.global_transform.affine_inverse() * mi.global_transform
		var center := xf * mi.mesh.get_aabb().get_center()
		var cell := Vector3i(floori(center.x / CELL), floori(center.y / CELL), floori(center.z / CELL))
		for surf in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(surf)
			var material_id: int = mat.get_instance_id() if mat != null else 0
			if not material_keys.has(material_id):
				material_keys[material_id] = material_key(mat)
			var key := "%s/%s/%s/%s" % [cell, material_keys[material_id], mi.layers, mi.cast_shadow]
			if not groups.has(key):
				var tool := SurfaceTool.new()
				tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				tool.set_material(mat)
				groups[key] = {"tool": tool, "layers": mi.layers, "shadow": mi.cast_shadow}
			(groups[key]["tool"] as SurfaceTool).append_from(bake_surface(mi.mesh,surf,xf),0,Transform3D.IDENTITY)
		sources.append(mi)
	var container := Node3D.new()
	container.name = "StaticBatches"
	root.add_child(container)
	for key in groups:
		var info: Dictionary = groups[key]
		var batch := MeshInstance3D.new()
		batch.mesh = (info["tool"] as SurfaceTool).commit()
		batch.layers = info["layers"]
		batch.cast_shadow = info["shadow"]
		container.add_child(batch)
	for mi in sources:
		mi.layers = 0
	var result := {"sources": sources.size(), "batches": groups.size()}
	print("[StaticBatch] ", result)
	return result
