extends RefCounted
## GoreFX: stylised PSX-horror blood. Everything is procedural (no asset dependencies) and uses plain quads and
## CPU particles so it works in the GL Compatibility renderer.
##   var GoreFX := preload("res://scripts/fx/gore_fx.gd")
##   GoreFX.floor_splat(parent, world_pos, 0.9)        # pool / splatter lying on a floor
##   GoreFX.wall_splat(parent, world_pos, normal, 0.7)  # splat on a wall (normal points away from the wall)
##   GoreFX.burst(parent, world_pos, normal, 28)        # one-shot droplets (hit / catch)
##   GoreFX.drag_trail(parent, from, to, floor_y)       # smeared trail between two points
##   GoreFX.handprint(parent, world_pos, normal)

static var _tex_cache: Dictionary = {}


## "Reduce gore" accessibility option (A11y.reduce_gore): every public effect below becomes a no-op.
static func _blocked() -> bool:
	var loop := Engine.get_main_loop() as SceneTree
	if loop == null:
		return false
	var a := loop.root.get_node_or_null("A11y")
	return a != null and bool(a.get("reduce_gore"))


const SPRITE := "res://assets/fx/blood/blood_red.png"   # 4 frames of 32x32 pixel-art splats (CC0, AntumDeluge)
static var _frames: Array = []


## Pixel-art splat frame (hard, jagged, 4-shade pixels - NOT smooth round blobs). Falls back to the procedural blob if the sprite
## sheet is missing. Deterministic per seed; mirrored/flipped variants multiply the variety.
static func splat_texture(seed_value: int = 1) -> Texture2D:
	if _frames.is_empty() and ResourceLoader.exists(SPRITE):
		var sheet := load(SPRITE) as Texture2D
		if sheet != null:
			var img := sheet.get_image()
			if img != null and img.get_width() >= 32 and img.get_height() >= 128:
				img.convert(Image.FORMAT_RGBA8)
				for i in 4:
					_frames.append(img.get_region(Rect2i(0, i * 32, 32, 32)))
	if not _frames.is_empty():
		var key := 1000 + seed_value
		if _tex_cache.has(key):
			return _tex_cache[key]
		var im: Image = (_frames[seed_value % _frames.size()] as Image).duplicate()
		if (seed_value / 4) % 2 == 1:
			im.flip_x()
		if (seed_value / 8) % 2 == 1:
			im.flip_y()
		im = _refine(im, seed_value)
		var tx := ImageTexture.create_from_image(im)
		_tex_cache[key] = tx
		return tx
	return _procedural_blob(seed_value)


## Turns the 32x32 pixel-art splat into a fine-grained, dried-blood texture: smooth 4x upscale (no big blocky pixels), alpha re-cut for a
## ragged crisp edge, dark brown-red body with a darker crusted centre, and mottled noise. 128x128 result.
static func _refine(src: Image, seed_value: int) -> Image:
	var im := src.duplicate() as Image
	im.convert(Image.FORMAT_RGBA8)
	im.resize(128, 128, Image.INTERPOLATE_LANCZOS)
	var noise := FastNoiseLite.new()
	noise.seed = seed_value * 31 + 7
	noise.frequency = 0.09
	var n2 := FastNoiseLite.new()
	n2.seed = seed_value * 17 + 3
	n2.frequency = 0.35
	for y in 128:
		for x in 128:
			var c := im.get_pixel(x, y)
			if c.a < 0.35:
				im.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var lum := (c.r + c.g + c.b) / 3.0
			var m := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var grain := n2.get_noise_2d(x, y) * 0.5 + 0.5
			var d := Vector2(x - 64, y - 64).length() / 64.0
			var depth := clampf(1.0 - d, 0.0, 1.0)
			var base := Color(0.34, 0.035, 0.04).lerp(Color(0.16, 0.012, 0.018), depth * 0.75)
			base = base.lerp(Color(0.22, 0.05, 0.03), m * 0.45)
			var shade := clampf(0.55 + lum * 0.5 + (grain - 0.5) * 0.25, 0.4, 1.15)
			im.set_pixel(x, y, Color(base.r * shade, base.g * shade, base.b * shade, 1.0))
	im.generate_mipmaps()
	return im


## Fallback: dark-red blobby splatter texture (alpha cut). Deterministic per seed.
static func _procedural_blob(seed_value: int = 1) -> ImageTexture:
	if _tex_cache.has(seed_value):
		return _tex_cache[seed_value]
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919
	var blobs := rng.randi_range(5, 9)
	for b in blobs:
		var c := Vector2(size * 0.5, size * 0.5) + Vector2(rng.randf_range(-12, 12), rng.randf_range(-12, 12))
		var r := rng.randf_range(4.0, 14.0) if b > 0 else 15.0
		for y in size:
			for x in size:
				var d := Vector2(x, y).distance_to(c)
				if d < r:
					var shade := 0.55 + 0.35 * (1.0 - d / r)
					img.set_pixel(x, y, Color(0.42 * shade, 0.02, 0.03, 1.0))
	# flung droplets
	for i in rng.randi_range(6, 12):
		var a := rng.randf() * TAU
		var dist := rng.randf_range(16.0, 28.0)
		var p := Vector2(size * 0.5, size * 0.5) + Vector2(cos(a), sin(a)) * dist
		var rr := rng.randf_range(1.0, 2.6)
		for y in range(int(p.y - rr) - 1, int(p.y + rr) + 2):
			for x in range(int(p.x - rr) - 1, int(p.x + rr) + 2):
				if x >= 0 and y >= 0 and x < size and y < size and Vector2(x, y).distance_to(p) <= rr:
					img.set_pixel(x, y, Color(0.38, 0.02, 0.03, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[seed_value] = tex
	return tex


static func _quad(size: float, tex: Texture2D, wet: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	mi.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = Color(1.0, 0.85, 0.85, 1.0) if wet else Color(0.78, 0.68, 0.68, 1.0)   # the texture itself is already dried-blood dark
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.roughness = 0.25 if wet else 0.8
	mat.metallic_specular = 0.7 if wet else 0.2
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func floor_splat(parent: Node, pos: Vector3, size: float = 0.9, seed_value: int = -1) -> Node3D:
	if _blocked():
		return null
	if seed_value < 0:
		seed_value = int(abs(pos.x * 31.0 + pos.z * 17.0)) % 12 + 1
	var q := _quad(size, splat_texture(seed_value))
	parent.add_child(q)
	q.global_position = pos + Vector3(0, 0.012, 0)
	q.rotation = Vector3(-PI * 0.5, (pos.x * 3.1 + pos.z * 1.7), 0)
	return q


static func wall_splat(parent: Node, pos: Vector3, normal: Vector3, size: float = 0.7, seed_value: int = -1) -> Node3D:
	if _blocked():
		return null
	if seed_value < 0:
		seed_value = int(abs(pos.x * 13.0 + pos.y * 29.0 + pos.z * 7.0)) % 12 + 1
	var q := _quad(size, splat_texture(seed_value))
	parent.add_child(q)
	q.global_position = pos + normal.normalized() * 0.012
	var n := normal.normalized()
	var up := Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT
	q.global_transform.basis = Basis.looking_at(-n, up)
	q.rotate_object_local(Vector3.FORWARD, (pos.x + pos.z) * 2.3)
	return q


## Dried drip/streak running down a wall: a tall narrow quad of the dried-blood texture (width x length metres), top at `pos`.
static func wall_streak(parent: Node, pos: Vector3, normal: Vector3, width: float = 0.2, length: float = 1.2, seed_value: int = 1) -> Node3D:
	if _blocked():
		return null
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(width, length)
	mi.mesh = qm
	var tmp := _quad(1.0, splat_texture(seed_value))
	mi.material_override = tmp.material_override
	tmp.free()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var n := normal.normalized()
	mi.global_position = pos + n * 0.014 - Vector3(0, length * 0.5, 0)
	mi.global_transform.basis = Basis.looking_at(-n, Vector3.UP)
	return mi


## Environmental storytelling: old dried blood placed on whatever walls really surround `centers`. Random horizontal rays from each
## centre (height 0.8-2.1 m) find the nearest wall; a hit gets a splat with a drip running down to the floor, sometimes a handprint,
## sometimes a stain at the foot of the wall. Positions and normals come from the actual collision, so nothing floats or sinks.
static func dress_walls(parent: Node3D, centers: Array, count: int, rng_seed: int = 1, max_dist: float = 3.6) -> int:
	if _blocked() or parent == null or not parent.is_inside_tree():
		return 0
	var space := parent.get_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 6:
		tries += 1
		var c: Vector3 = centers[rng.randi() % centers.size()]
		var a := rng.randf() * TAU
		var h := rng.randf_range(0.8, 2.1)
		var from := Vector3(c.x, c.y + h, c.z)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(cos(a), 0, sin(a)) * max_dist)
		q.collision_mask = 1
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var n: Vector3 = hit["normal"]
		if absf(n.y) > 0.3:
			continue
		var pos: Vector3 = hit["position"]
		var seed_v := rng.randi_range(1, 24)
		var r := rng.randf()
		if r < 0.18:
			handprint(parent, pos, n)
		else:
			wall_splat(parent, pos, n, rng.randf_range(0.35, 0.95), seed_v)
		if r > 0.35:
			var drop := rng.randf_range(0.6, minf(h + 0.1, 1.8))
			wall_streak(parent, pos - Vector3(0, 0.1, 0), n, rng.randf_range(0.08, 0.2), drop, seed_v + 3)
		if r > 0.75:
			var fy := pos.y - h
			floor_splat(parent, Vector3(pos.x, fy, pos.z) + n * 0.35, rng.randf_range(0.5, 1.1), seed_v + 5)
		placed += 1
	return placed


## Wet smear: a row of overlapping splats of decreasing size from `from` to `to`.
static func drag_trail(parent: Node, from: Vector3, to: Vector3, floor_y: float, spacing: float = 0.55) -> void:
	if _blocked():
		return
	var dist := from.distance_to(to)
	var steps := maxi(2, int(dist / spacing))
	for i in steps + 1:
		var t := float(i) / float(steps)
		var p := from.lerp(to, t)
		p.y = floor_y
		p.x += sin(t * 17.0) * 0.12
		floor_splat(parent, p, lerpf(0.9, 0.35, t), 1 + (i % 12))


static func handprint(parent: Node, pos: Vector3, normal: Vector3) -> void:
	if _blocked():
		return
	# a palm blob + four finger streaks, all on the wall plane
	wall_splat(parent, pos, normal, 0.32, 3)
	for k in 4:
		wall_splat(parent, pos + Vector3(0, 0.16 + 0.02 * k, 0) + normal.cross(Vector3.UP).normalized() * (-0.09 + 0.06 * k), normal, 0.12, 5 + k)


## One-shot droplet burst that falls and leaves tiny floor splats where it lands is too costly; it just sprays.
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
	m.size = Vector3(0.05, 0.05, 0.05)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.02, 0.03)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	p.mesh = m
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	var timer := p.get_tree().create_timer(1.6)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free())


## Full-screen blood splatter that fades out (used when the Guest catches the player).
static func screen_splatter(host: Node, hold: float = 1.4) -> void:
	if _blocked():
		return
	var layer := CanvasLayer.new()
	layer.layer = 95
	host.add_child(layer)
	var vp_size := host.get_viewport().get_visible_rect().size
	var rng := RandomNumberGenerator.new()
	rng.seed = Time.get_ticks_msec()
	for i in 9:
		var tr := TextureRect.new()
		tr.texture = splat_texture(1 + (i % 12))
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var s := rng.randf_range(0.25, 0.6) * vp_size.y
		tr.size = Vector2(s, s)
		tr.position = Vector2(rng.randf() * (vp_size.x - s), rng.randf() * (vp_size.y - s))
		tr.rotation = rng.randf() * TAU
		tr.pivot_offset = tr.size * 0.5
		tr.modulate = Color(0.75, 0.62, 0.62, 0.92)
		layer.add_child(tr)
	var tw := layer.create_tween()
	tw.tween_interval(hold)
	tw.tween_callback(func() -> void:
		for c in layer.get_children():
			var t2 := layer.create_tween()
			t2.tween_property(c, "modulate:a", 0.0, 1.2))
	tw.tween_interval(1.4)
	tw.tween_callback(layer.queue_free)
