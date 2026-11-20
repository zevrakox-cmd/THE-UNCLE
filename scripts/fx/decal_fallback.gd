extends RefCounted
## DecalFallback (20 Nov): GL Compatibility - the phones' renderer - cannot draw Decal nodes, so all the blood, drag
## smears, handprints and grime were invisible on Android. On that renderer every decal also gets a flat textured quad,
## laid on the surface the decal projects onto (a ray along its -Y), 4 mm off it so it never z-fights. Forward+ keeps
## the real decal and adds nothing.
##   DecalFallback.attach(decal)    # before or after it enters the tree; placement waits for its final transform

static var _mats := {}


static func attach(d: Decal) -> void:
	if d == null or RenderingServer.get_current_rendering_method() != "gl_compatibility":
		return
	d.tree_entered.connect(func() -> void: _place.call_deferred(d), CONNECT_ONE_SHOT)
	if d.is_inside_tree():
		_place.call_deferred(d)


static func _material(d: Decal) -> StandardMaterial3D:
	var key := "%s|%s" % [str(d.texture_albedo.get_rid() if d.texture_albedo != null else 0), d.modulate.to_html()]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = d.texture_albedo
	m.albedo_color = d.modulate
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.55
	# [20 Nov playthrough review] a lit quad is not a decal: blood read as bright orange paint under the warm torch.
	# Blood (by texture name, or gore's generated splats) goes deeper red and wet - dark, with a sheen.
	var tp := d.texture_albedo.resource_path.to_lower() if d.texture_albedo != null else ""
	var bloody := tp == "" or tp.contains("blood") or tp.contains("splat") or tp.contains("smear") or tp.contains("hand") or tp.contains("streak") or tp.contains("gore")
	if bloody:
		m.albedo_color = Color(d.modulate.r * 0.58, d.modulate.g * 0.4, d.modulate.b * 0.4, d.modulate.a)
		m.roughness = 0.18
		m.metallic_specular = 0.75
	m.render_priority = 1
	_mats[key] = m
	return m


static func _place(d: Decal) -> void:
	if not is_instance_valid(d) or not d.is_inside_tree() or d.get_node_or_null("DecalQuad") != null:
		return
	var up := d.global_basis.y.normalized()
	var span := maxf(d.size.y * 0.5, 0.06)
	var at := d.global_position
	var n := up
	var q := PhysicsRayQueryParameters3D.create(at + up * span, at - up * span, 1)
	var hit := d.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		at = hit.position
		n = (hit.normal as Vector3).normalized()
	var mi := MeshInstance3D.new()
	mi.name = "DecalQuad"
	var pm := PlaneMesh.new()
	pm.size = Vector2(d.size.x, d.size.z)
	mi.mesh = pm
	mi.material_override = _material(d)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	d.add_child(mi)
	# the plane's +Y on the surface normal, its X / Z following the decal's own (so the smear keeps its direction)
	var x := d.global_basis.x.normalized()
	x = (x - n * x.dot(n)).normalized() if absf(x.dot(n)) < 0.98 else n.cross(Vector3.FORWARD).normalized()
	var z := x.cross(n).normalized()
	mi.global_transform = Transform3D(Basis(x, n, z), at + n * 0.004)
	mi.visible = d.visible
