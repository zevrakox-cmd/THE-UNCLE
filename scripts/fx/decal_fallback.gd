extends RefCounted
## DecalFallback (P2-03, 30 Nov): GL Compatibility - the phones' renderer - cannot draw Decal nodes, so blood, drag
## smears, handprints, footprints and grime become alpha-blended quads there. Forward+ keeps the real Decal node and
## adds nothing.
##   DecalFallback.on_phone()                                  # true on Compatibility (the phone path)
##   var q := DecalFallback.quad_node(size, tex, tint, true)   # phones: an unattached quad; add it, then set global_transform
##                                                              # so its local +Y is the surface normal (x / z = size.x / size.y)
##                                                              # persist = true for set dressing (level stains, handprints)
##   DecalFallback.attach(decal)                               # legacy: on phones, swaps the Decal for a quad on its surface
##                                                              # (only used for permanent dressing, so it persists by default)
## The quad sits LIFT metres off its surface (on the normal), so it never z-fights.
## Two separate phone budgets (2026-12-02 review fix):
##   - transient quads (combat blood, default persist = false) are capped by tier (CAP_BY_TIER: 8 / 16 / 24 / 32 for
##     Low / Medium / High / Ultra); the oldest transient quad is freed first.
##   - persistent quads (set dressing, persist = true) have their own cap (STATIC_CAP_BY_TIER: 64 / 80 / 96 / 128),
##     so a later blood splat can never free a level's kept stains. The oldest persistent quad is only freed when the
##     level exceeds that larger cap.

const GraphicsSettings := preload("res://scripts/systems/graphics_settings.gd")
const LIFT := 0.005
const CAP_BY_TIER := [8, 16, 24, 32]
const STATIC_CAP_BY_TIER := [64, 80, 96, 128]

static var _mats := {}
static var _live: Array[Node3D] = []         # transient (blood) quads
static var _static_live: Array[Node3D] = []  # persistent set dressing quads


static func on_phone() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


## Phone path: an unattached quad (Node3D, its mesh lifted LIFT on local +Y). Caller adds it to a parent and places it.
## persist = true puts it in the set-dressing budget, which transient blood cannot evict.
static func quad_node(size: Vector2, tex: Texture2D, tint: Color, persist: bool = false) -> Node3D:
	var w := Node3D.new()
	w.name = "DecalQuad"
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = _material(tex, tint)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, LIFT, 0)
	w.add_child(mi)
	_track(w, persist)
	return w


## Legacy path for permanent dressing: on phones, swaps the Decal for a persistent quad on its surface.
static func attach(d: Decal, persist: bool = true) -> void:
	if d == null or not on_phone():
		return
	d.tree_entered.connect(func() -> void: _place.call_deferred(d, persist), CONNECT_ONE_SHOT)
	if d.is_inside_tree():
		_place.call_deferred(d, persist)


static func _cap() -> int:
	return CAP_BY_TIER[clampi(GraphicsSettings.current_tier(), 0, CAP_BY_TIER.size() - 1)]


static func _static_cap() -> int:
	return STATIC_CAP_BY_TIER[clampi(GraphicsSettings.current_tier(), 0, STATIC_CAP_BY_TIER.size() - 1)]


static func _prune(list: Array[Node3D]) -> Array[Node3D]:
	var kept: Array[Node3D] = []
	for n in list:
		if is_instance_valid(n) and n.is_inside_tree():
			kept.append(n)
	return kept


## Keeps at most the tier cap of quads per budget alive: frees the oldest in-tree quad of that budget before the new
## one is appended. Transient and persistent quads never evict each other.
static func _track(w: Node3D, persist: bool = false) -> void:
	var kept := _prune(_static_live if persist else _live)
	var cap := _static_cap() if persist else _cap()
	while kept.size() >= cap:
		kept[0].queue_free()
		kept.remove_at(0)
	kept.append(w)
	if persist:
		_static_live = kept
	else:
		_live = kept


static func _material(tex: Texture2D, tint: Color) -> StandardMaterial3D:
	var key := "%s|%s" % [str(tex.get_rid() if tex != null else 0), tint.to_html()]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.55
	# [20 Nov playthrough review] a lit quad is not a decal: blood read as bright orange paint under the warm torch.
	# Blood (by texture name, or gore's generated splats) goes deeper red and wet - dark, with a sheen.
	var tp := tex.resource_path.to_lower() if tex != null else ""
	var bloody := tp == "" or tp.contains("blood") or tp.contains("splat") or tp.contains("smear") or tp.contains("hand") or tp.contains("streak") or tp.contains("gore")
	if bloody:
		m.albedo_color = Color(tint.r * 0.58, tint.g * 0.4, tint.b * 0.4, tint.a)
		m.roughness = 0.18
		m.metallic_specular = 0.75
	m.render_priority = 1
	_mats[key] = m
	return m


static func _place(d: Decal, persist: bool = true) -> void:
	if not is_instance_valid(d) or not d.is_inside_tree():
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
	# the plane's +Y on the surface normal, its X / Z following the decal's own (so the smear keeps its direction)
	var x := d.global_basis.x.normalized()
	x = (x - n * x.dot(n)).normalized() if absf(x.dot(n)) < 0.98 else n.cross(Vector3.FORWARD).normalized()
	var z := x.cross(n).normalized()
	var parent := d.get_parent()
	if parent == null:
		return
	var w := quad_node(Vector2(d.size.x, d.size.z), d.texture_albedo, d.modulate, persist)
	w.visible = d.visible
	parent.add_child(w)
	w.global_transform = Transform3D(Basis(x, n, z), at)
	d.queue_free()   # on this renderer the Decal draws nothing: the quad replaces it
