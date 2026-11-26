extends RefCounted
## PropKit: pull single named meshes out of a multi-model pack (FBX / GLB) as a standing prop.
##   PropKit.piece("res://assets/environment/halloween/halloween.fbx", ["Tree_02"], 7.0)
## -> a Node3D whose meshes keep their pack materials, scaled so the prop is `height` m tall (or, with by_width, that wide),
##    standing on y = 0 and centred on X/Z. Instances share meshes and materials (cheap to repeat).

static var _cache: Dictionary = {}   # path -> PackedScene


static func piece(path: String, names: Array, size: float, by_width := false) -> Node3D:
	if not _cache.has(path):
		if not ResourceLoader.exists(path):
			return Node3D.new()
		_cache[path] = load(path)
	var src := (_cache[path] as PackedScene).instantiate() as Node3D
	var raw := Node3D.new()
	for n in src.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not (String(mi.name) in names):
			continue
		var copy := MeshInstance3D.new()
		# EscapeHouse finds the removable fuse cover by its authored mesh name.
		copy.name = mi.name
		copy.mesh = mi.mesh
		copy.transform = _rel_xf(mi, src)
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s)
			if m != null:
				copy.set_surface_override_material(s, m)
		raw.add_child(copy)
	src.free()
	var bb := AABB()
	var first := true
	for c in raw.get_children():
		var mi := c as MeshInstance3D
		var b := mi.transform * mi.mesh.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	var wrap := Node3D.new()
	wrap.add_child(raw)
	if first:
		return wrap
	var k := size / maxf(maxf(bb.size.x, bb.size.z) if by_width else bb.size.y, 0.0001)
	raw.scale = Vector3.ONE * k
	raw.position = Vector3(-bb.get_center().x * k, -bb.position.y * k, -bb.get_center().z * k)
	wrap.set_meta("size", bb.size * k)
	return wrap


static func _rel_xf(node: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf
