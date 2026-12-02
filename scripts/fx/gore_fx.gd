extends RefCounted
## GoreFX: blood that belongs in the PS1 world. Textured quads (Decal nodes do not exist in GL Compatibility).
##   var GoreFX := preload("res://scripts/fx/gore_fx.gd")
##   GoreFX.floor_splat(parent, near_pos, 0.9)          # pool on the floor under/near near_pos
##   GoreFX.wall_splat(parent, near_pos, normal, 0.7)    # stain on the wall that near_pos is in front of
##   GoreFX.wall_streak(parent, top_pos, normal, w, len) # dried run down a wall (stops at the real floor)
##   GoreFX.drag_trail(parent, from, to, floor_y)        # smeared trail
##   GoreFX.handprint(parent, pos, normal)
##   GoreFX.burst(parent, pos, normal, 28)               # one-shot spray
##   GoreFX.screen_splatter(host, 1.4)                   # blood on the lens (catch)
##
## Budgets (phones, Compatibility): every quad helper takes `persist` (default true = set dressing, kept in its own
## larger budget that combat blood cannot evict). Pass persist = false for transient blood (e.g. a gunshot floor
## splat) so it draws from the small capped blood budget instead.
##
## Placement rules (2026-11-11): every stain is placed by raycast on the real collision surface, aligned to its
## normal and lifted 5 mm. The four corners must hit the same plane (within 3 cm) or the stain shrinks once, then is
## skipped: nothing hangs off an edge, floats over a gap or lands on a door. Hand-placed coordinates are only a hint.
##
## Textures: CC0 stains from the Screaming Brain Studios "Horror Texture Pack" (OpenGameArt), the OpenGameArt
## "liquid splatter pixel texture" and "Blood Overlay" (see assets/fx/blood/README.txt). Nearest filtering at
## 256 px so blood has the same texel size as the walls around it. Falls back to the old 32 px sprite if missing.

const STAIN_DIR := "res://assets/fx/blood/stains/"
const HAND_TEX := "res://assets/fx/blood/handprint.png"
const LEFT_FOOT := "res://assets/fx/blood/footprint_left.png"
const RIGHT_FOOT := "res://assets/fx/blood/footprint_right.png"
const OVERLAY_TEX := "res://assets/fx/blood/screen_overlay.png"
const SPRITE := "res://assets/fx/blood/blood_red.png"   # old 4 x 32 px sheet (CC0, AntumDeluge), fallback only
const STREAK_DIR := "res://assets/fx/blood/streaks/"
const FRESH := Color(1.0, 0.92, 0.92)     # the stain textures already carry the dark arterial colour
const DRIED := Color(0.62, 0.5, 0.44)     # older blood: darker, browner
const MAX_DRESS := 10                      # random wall dressing cap per call

static var debug := false   # prints why a stain was rejected (screenshot harness)
static var _stains: Array = []
static var _frames: Array = []
static var _tex_cache: Dictionary = {}


static func _blocked() -> bool:
	var loop := Engine.get_main_loop() as SceneTree
	if loop == null:
		return false
	var a := loop.root.get_node_or_null("A11y")
	return a != null and bool(a.get("reduce_gore"))


# ---- textures --------------------------------------------------------------------------------------------------------
static func _load_stains() -> void:
	if not _stains.is_empty():
		return
	var dir := DirAccess.open(STAIN_DIR)
	if dir == null:
		return
	for f in dir.get_files():
		var name := f.trim_suffix(".import").trim_suffix(".remap")
		if name.ends_with(".png") and not _stains.has(STAIN_DIR + name):
			_stains.append(STAIN_DIR + name)
	_stains.sort()


static func splat_texture(seed_value: int = 1) -> Texture2D:
	_load_stains()
	if not _stains.is_empty():
		var path: String = _stains[absi(seed_value) % _stains.size()]
		if not _tex_cache.has(path):
			_tex_cache[path] = load(path)
		return _tex_cache[path]
	return _sprite_fallback(seed_value)


static func _streak_texture(seed_value: int) -> Texture2D:
	var path := STREAK_DIR + "streak_%02d.png" % (1 + absi(seed_value) % 5)
	if ResourceLoader.exists(path):
		if not _tex_cache.has(path):
			_tex_cache[path] = load(path)
		return _tex_cache[path]
	return splat_texture(seed_value + 7)


static func _sprite_fallback(seed_value: int) -> Texture2D:
	if _frames.is_empty() and ResourceLoader.exists(SPRITE):
		var img := (load(SPRITE) as Texture2D).get_image()
		if img != null and img.get_height() >= 128:
			img.convert(Image.FORMAT_RGBA8)
			for i in 4:
				_frames.append(img.get_region(Rect2i(0, i * 32, 32, 32)))
	if _frames.is_empty():
		return null
	var key := 1000 + (absi(seed_value) % 4)
	if not _tex_cache.has(key):
		_tex_cache[key] = ImageTexture.create_from_image(_frames[absi(seed_value) % 4])
	return _tex_cache[key]


## Forward+: a real Decal. Compatibility (phones): no Decal node at all, only the capped quad from DecalFallback.
## Either way the caller adds the node and sets global_transform (local +Y = surface normal).
## persist = set dressing (its own phone budget); false = transient combat blood (capped separately).
static func _decal(size: Vector2, tex: Texture2D, wet: bool, persist: bool = true) -> Node3D:
	var tint := FRESH if wet else DRIED
	var fallback := preload("res://scripts/fx/decal_fallback.gd")
	if fallback.on_phone():
		return fallback.quad_node(size, tex, tint, persist)
	var d := Decal.new()
	d.name = "Blood"
	d.size = Vector3(size.x, 0.18, size.y)
	d.texture_albedo = tex
	d.modulate = tint
	d.upper_fade = 0.25
	d.lower_fade = 0.25
	d.normal_fade = 0.55
	d.distance_fade_enabled = true
	d.distance_fade_begin = 22.0
	d.distance_fade_length = 4.0
	d.cull_mask = 1
	return d


static func _decal_basis(n: Vector3) -> Basis:
	var y_axis := n.normalized()
	var up_ref := Vector3.FORWARD if absf(y_axis.y) >= 0.95 else Vector3.UP
	var x_axis := up_ref.cross(y_axis).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	return Basis(x_axis, y_axis, z_axis).orthonormalized()


# ---- surface finding -------------------------------------------------------------------------------------------------
static func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.collide_with_areas = false
	var h := space.intersect_ray(q)
	if h.is_empty():
		return h
	var col: Object = h.get("collider")
	if col is Node and (String((col as Node).name).to_lower().contains("door") or col is CharacterBody3D or col is RigidBody3D):
		return {}   # never on doors, people or loose props
	return h


## Surface hit near `pos` along `dir` (unit, pointing INTO the surface), or {} if none within reach.
static func _find_surface(space: PhysicsDirectSpaceState3D, pos: Vector3, dir: Vector3, reach: float) -> Dictionary:
	return _ray(space, pos - dir * reach, pos + dir * reach)


## True when the quad of `half` extent centred at `hit` lies flat on one surface (all corners within 3 cm of the plane).
static func _fits(space: PhysicsDirectSpaceState3D, hit: Vector3, n: Vector3, half: float) -> bool:
	var t := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := n.cross(t).normalized()
	for c in [t + b, t - b, -t + b, -t - b]:
		var p: Vector3 = hit + (c as Vector3) * half * 0.85
		var h := _ray(space, p + n * 0.25, p - n * 0.25)
		if h.is_empty():
			return false
		if absf(n.dot((h["position"] as Vector3) - hit)) > 0.03 or (h["normal"] as Vector3).dot(n) < 0.9:
			return false
	return true


static func _place(parent: Node, hit: Dictionary, size: float, tex: Texture2D, wet: bool, spin: float, persist: bool = true) -> Node3D:
	var n: Vector3 = (hit["normal"] as Vector3).normalized()
	var d := _decal(Vector2(size, size), tex, wet, persist)
	parent.add_child(d)
	d.global_transform = Transform3D(_decal_basis(n), hit["position"] as Vector3)
	d.rotate_object_local(Vector3.UP, spin)
	return d


static func _space(parent: Node) -> PhysicsDirectSpaceState3D:
	if parent == null or not parent.is_inside_tree():
		return null
	var w3d: World3D = (parent as Node3D).get_world_3d() if parent is Node3D else (parent.get_viewport().world_3d if parent.get_viewport() != null else null)
	return w3d.direct_space_state if w3d != null else null


# ---- public API ------------------------------------------------------------------------------------------------------
## persist (default true) = set dressing. Pass false for transient combat blood so it uses the capped blood budget.
static func floor_splat(parent: Node, pos: Vector3, size: float = 0.9, seed_value: int = -1, wet: bool = false, persist: bool = true) -> Node3D:
	if _blocked():
		return null
	var space := _space(parent)
	if space == null:
		return null
	if seed_value < 0:
		seed_value = int(absf(pos.x * 31.0 + pos.z * 17.0))
	var hit := _ray(space, pos + Vector3(0, 0.6, 0), pos - Vector3(0, 1.2, 0))
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.85:
		if debug: print("[Gore] floor: no floor under ", pos, " hit=", hit)
		return null
	var s := size
	if not _fits(space, hit["position"], hit["normal"], s * 0.5):
		s *= 0.55
		if not _fits(space, hit["position"], hit["normal"], s * 0.5):
			if debug: print("[Gore] floor: does not fit at ", hit["position"], " size ", size)
			return null
	return _place(parent, hit, s, splat_texture(seed_value), wet, float(seed_value % 360) * 0.0174533, persist)


static func wall_splat(parent: Node, pos: Vector3, normal: Vector3, size: float = 0.7, seed_value: int = -1, wet: bool = false, persist: bool = true) -> Node3D:
	if _blocked():
		return null
	var space := _space(parent)
	if space == null:
		return null
	if seed_value < 0:
		seed_value = int(absf(pos.x * 13.0 + pos.y * 29.0 + pos.z * 7.0))
	var hit := _find_surface(space, pos, -normal.normalized(), 0.35)
	if hit.is_empty() or absf((hit["normal"] as Vector3).y) > 0.3:
		if debug: print("[Gore] wall: no wall at ", pos, " hit=", hit)
		return null
	var s := size
	if not _fits(space, hit["position"], hit["normal"], s * 0.5):
		s *= 0.55
		if not _fits(space, hit["position"], hit["normal"], s * 0.5):
			return null
	return _place(parent, hit, s, splat_texture(seed_value), wet, float(seed_value % 360) * 0.0174533, persist)


## A dried run down a wall from `pos`; its length stops 2 cm above the real floor under it.
static func wall_streak(parent: Node, pos: Vector3, normal: Vector3, width: float = 0.2, length: float = 1.2, seed_value: int = 1, persist: bool = true) -> Node3D:
	if _blocked():
		return null
	var space := _space(parent)
	if space == null:
		return null
	var hit := _find_surface(space, pos, -normal.normalized(), 0.35)
	if hit.is_empty() or absf((hit["normal"] as Vector3).y) > 0.3:
		return null
	var n: Vector3 = (hit["normal"] as Vector3).normalized()
	var top: Vector3 = hit["position"]
	var fl := _ray(space, top + n * 0.05, top + n * 0.05 - Vector3(0, length + 0.5, 0))
	var run := length
	if not fl.is_empty():
		run = minf(length, top.y - (fl["position"] as Vector3).y - 0.02)
	if run < 0.15:
		return null
	# the wall must continue all the way down (no doorway or table edge in the middle)
	var bottom := top - Vector3(0, run, 0)
	if _ray(space, bottom + n * 0.2, bottom - n * 0.2).is_empty():
		return null
	var d := _decal(Vector2(width, run), _streak_texture(seed_value), false, persist)
	parent.add_child(d)
	d.global_transform = Transform3D(_decal_basis(n), top - Vector3(0, run * 0.5, 0))
	return d


## Environmental storytelling on the real walls around `centers` (capped at MAX_DRESS per call).
static func dress_walls(parent: Node3D, centers: Array, count: int, rng_seed: int = 1, max_dist: float = 3.6) -> int:
	if _blocked() or parent == null or not parent.is_inside_tree() or centers.is_empty():
		return 0
	count = mini(count, MAX_DRESS)
	var space := _space(parent)
	if space == null:
		return 0
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 8:
		tries += 1
		var c: Vector3 = centers[rng.randi() % centers.size()]
		var a := rng.randf() * TAU
		var h := rng.randf_range(0.9, 1.7)
		var from := Vector3(c.x, c.y + h, c.z)
		var hit := _ray(space, from, from + Vector3(cos(a), 0, sin(a)) * max_dist)
		if hit.is_empty() or absf((hit["normal"] as Vector3).y) > 0.3:
			continue
		var pos: Vector3 = hit["position"]
		var n: Vector3 = hit["normal"]
		var seed_v := rng.randi_range(1, 999)
		if wall_splat(parent, pos, n, rng.randf_range(0.3, 0.7), seed_v) == null:
			continue
		if rng.randf() < 0.5:
			wall_streak(parent, pos - Vector3(0, 0.08, 0), n, rng.randf_range(0.07, 0.14), rng.randf_range(0.5, 1.4), seed_v)
		placed += 1
	return placed


## Smeared trail: overlapping stains that get smaller, each on the real floor under the line.
static func drag_trail(parent: Node, from: Vector3, to: Vector3, _floor_y: float = 0.0, spacing: float = 0.6, persist: bool = true) -> void:
	if _blocked():
		return
	var dist := from.distance_to(to)
	var steps := maxi(2, int(dist / spacing))
	for i in steps + 1:
		var t := float(i) / float(steps)
		var p := from.lerp(to, t)
		p += Vector3(sin(t * 17.0) * 0.1, 0, cos(t * 11.0) * 0.06)
		floor_splat(parent, p, lerpf(0.75, 0.35, t), 11 + i * 3, i < 2, persist)


static func handprint(parent: Node, pos: Vector3, normal: Vector3, persist: bool = true) -> void:
	if _blocked():
		return
	if ResourceLoader.exists(HAND_TEX):
		var space := _space(parent)
		if space == null:
			return
		var hit := _find_surface(space, pos, -normal.normalized(), 0.35)
		if hit.is_empty() or not _fits(space, hit["position"], hit["normal"], 0.12):
			return
		var print_decal := _place(parent, hit, 0.27, load(HAND_TEX), true, 0.25, persist)
		print_decal.set_meta("story_gore", "handprint")
	else:
		wall_splat(parent, pos, normal, 0.26, 41, true, persist)


## A few alternating bare prints left on the floor from an earlier crossing.
static func footprints(parent: Node, start: Vector3, end: Vector3, count: int, persist: bool = true) -> void:
	if _blocked() or count < 2 or not ResourceLoader.exists(LEFT_FOOT) or not ResourceLoader.exists(RIGHT_FOOT):
		return
	var space := _space(parent)
	if space == null:
		return
	var left := load(LEFT_FOOT) as Texture2D
	var right := load(RIGHT_FOOT) as Texture2D
	var direction := end - start
	direction.y = 0.0
	var side := direction.normalized().cross(Vector3.UP) * 0.09
	var yaw := atan2(-direction.x, -direction.z)
	for step in count:
		var is_left := step % 2 == 0
		var pos := start.lerp(end, float(step) / float(count - 1)) + (-side if is_left else side)
		var hit := _ray(space, pos + Vector3.UP * 0.32, pos - Vector3.UP * 0.48)
		if hit.is_empty() or (hit["normal"] as Vector3).y < 0.9:
			continue
		if not _fits(space, hit["position"], hit["normal"], 0.14):
			continue
		var track := _place(parent, hit, 0.30, left if is_left else right, step < 2, yaw + (0.13 if is_left else -0.13), persist)
		track.set_meta("story_gore", "bare_footprint")


## One-shot droplet spray (catch / hit).
static func burst(parent: Node, pos: Vector3, normal: Vector3 = Vector3.UP, amount: int = 24) -> void:
	if _blocked():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 0.9
	p.direction = normal
	p.spread = 55.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.5
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var m := BoxMesh.new()
	m.size = Vector3(0.035, 0.035, 0.035)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.02, 0.02)
	m.material = mat
	p.mesh = m
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.get_tree().create_timer(1.6).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free())


## Blood on the lens: the CC0 full-screen overlay, two hard steps in (PS1 has no smooth fades), slow fade out.
static func screen_splatter(host: Node, hold: float = 1.4) -> void:
	if _blocked():
		return
	var layer := CanvasLayer.new()
	layer.layer = 95
	host.add_child(layer)
	var tr := TextureRect.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.texture = load(OVERLAY_TEX) if ResourceLoader.exists(OVERLAY_TEX) else splat_texture(3)
	tr.modulate = Color(0.55, 0.0, 0.0, 0.0)
	layer.add_child(tr)
	var tw := layer.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(tr, "modulate:a", 0.55, 0.0)
	tw.tween_interval(0.05)
	tw.tween_property(tr, "modulate:a", 0.9, 0.0)
	tw.tween_interval(hold)
	tw.tween_property(tr, "modulate:a", 0.0, 1.4)
	tw.tween_callback(layer.queue_free)
