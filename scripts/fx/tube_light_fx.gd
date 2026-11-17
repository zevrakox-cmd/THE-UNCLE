extends Node3D
## TubeLightFX: a ceiling tube light (housing + emissive tube + real light) and a wall switch lever.
## flip() plays the whole sequence: the lever clicks, the tube buzzes and stutters, then BURSTS (flash, sparks, falling glass
## shards that bounce on the floor, stinger SFX) and the room stays dark. Everything is procedural (no extra assets).
##   var fx := TubeLightFX.new(); parent.add_child(fx); fx.setup(ceiling_pos, switch_pos, floor_y); await fx.flip()

signal burst_done

const GLASS := "res://assets/audio/stinger_glass_shatter.tres"
const GLASS_B := "res://assets/audio/sfx/glass_break.tres"
const ZAP := "res://assets/audio/stinger_static_burst.tres"
const POP := "res://assets/audio/sfx/house/bulb_pop.ogg"   # Hydrogen (CC0): a tube bursting with a glass tinkle
const CLICK := "res://assets/audio/real/cc0/light_switch.tres"   # the wall switch for the tubes
const HUM := "res://assets/audio/amb_electric_hum.tres"

var _tube: MeshInstance3D
var _glow: OmniLight3D
var _lever: Node3D
var _floor_y: float = 0.0
var _mat: StandardMaterial3D
var _sfx_cache: Dictionary = {}
var burst_happened: bool = false
var lit: bool = false
var _flipping := false


func setup(ceiling_pos: Vector3, switch_pos: Vector3, floor_y: float, wall_normal: Vector3 = Vector3(0, 0, 1), ceiling_normal: Vector3 = Vector3.DOWN) -> void:
	_floor_y = floor_y
	name = "TubeLightFX"
	global_position = ceiling_pos
	# Sit flush on the ceiling even where it slopes (the attic bedroom): local +Y points into the ceiling, the tube runs
	# along the slope's level direction (world X projected onto the ceiling plane).
	var up := -ceiling_normal.normalized()
	if up.dot(Vector3.UP) > 0.2:
		var x := (Vector3.RIGHT - up * Vector3.RIGHT.dot(up)).normalized()
		if x.length() < 0.5:
			x = (Vector3.FORWARD - up * Vector3.FORWARD.dot(up)).normalized()
		global_transform = Transform3D(Basis(x, up, x.cross(up)), ceiling_pos)
	elif absf(up.dot(Vector3.UP)) < 0.3:
		# a WALL mount (the usual Pakistani tube light): runs level along the wall, the diffuser faces into the room
		var wx := Vector3.UP.cross(-up).normalized()
		global_transform = Transform3D(Basis(wx, up, wx.cross(up)), ceiling_pos)
	# housing: dark metal channel with rounded end caps and a diffuser lip
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.32, 0.33, 0.34)
	metal.roughness = 0.45
	metal.metallic = 0.6
	var housing := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(1.32, 0.045, 0.15)
	housing.mesh = hb
	housing.material_override = metal
	housing.position = Vector3(0, 0.0225, 0)
	add_child(housing)
	for sgn in [-1.0, 1.0]:
		var cap := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.075
		cm.bottom_radius = 0.075
		cm.height = 0.045
		cm.radial_segments = 20
		cap.mesh = cm
		cap.material_override = metal
		cap.position = Vector3(sgn * 0.66, 0.0225, 0)
		add_child(cap)
		# lamp holder at each end of the tube
		var holder := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.036
		hm.bottom_radius = 0.036
		hm.height = 0.05
		hm.radial_segments = 20
		holder.mesh = hm
		holder.rotation_degrees = Vector3(0, 0, 90)
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.1, 0.1, 0.1)
		dark.roughness = 0.6
		holder.material_override = dark
		holder.position = Vector3(sgn * 0.61, -0.035, 0)
		add_child(holder)
	# tube: rounded glass capsule (24 segments) around a glowing phosphor core
	_tube = MeshInstance3D.new()
	var tb := CapsuleMesh.new()
	tb.radius = 0.026
	tb.height = 1.2
	tb.radial_segments = 24
	tb.rings = 8
	_tube.mesh = tb
	_tube.rotation_degrees = Vector3(0, 0, 90)
	_tube.position = Vector3(0, -0.035, 0)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.9, 0.93, 0.95, 0.9)
	_mat.emission_enabled = true
	_mat.emission = Color(0.9, 0.95, 1.0)
	_mat.emission_energy_multiplier = 0.0
	_mat.roughness = 0.15
	_mat.metallic_specular = 1.0
	_tube.material_override = _mat
	add_child(_tube)
	_glow = OmniLight3D.new()
	# an old tube in a Pakistani bedroom: cool, a touch green, bright under it and gone by the corners - it washed the
	# room and the hall outside flat white at 1.5 (17 Nov review)
	_glow.light_color = Color(0.86, 0.96, 0.92)
	_glow.light_energy = 0.0
	_glow.omni_range = 5.0
	_glow.omni_attenuation = 1.5
	_glow.shadow_enabled = false
	_glow.position = Vector3(0, -0.35, 0)
	add_child(_glow)
	# wall switch lever (small rocker on the existing plate)
	# No fake lever mesh any more: the house's own wall switch stays as modelled; this is only an invisible anchor for the click sound.
	_lever = Node3D.new()
	get_parent().add_child(_lever)
	_lever.global_position = switch_pos + wall_normal.normalized() * 0.02


func _stream(path: String) -> AudioStream:
	if not _sfx_cache.has(path):
		_sfx_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _sfx_cache[path]


func _sfx(path: String, db: float = 0.0, at: Vector3 = Vector3.INF, pitch: float = 1.0) -> void:
	var st := _stream(path)
	if st == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = st
	p.bus = "SFX"
	p.volume_db = db
	p.pitch_scale = pitch
	p.unit_size = 5.0
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = global_position if at == Vector3.INF else at
	p.play()


## Normal operation (before the power cut): the tube comes on with a short flicker or goes off, lever clicks.
func toggle() -> void:
	if burst_happened:
		return
	var turning_on := not lit
	_sfx(CLICK, -2.0, _lever.global_position, 0.8 if turning_on else 0.6)
	var tw := create_tween()
	tw.tween_property(_lever, "rotation_degrees:x", 24.0 if turning_on else -24.0, 0.09)
	await get_tree().create_timer(0.12).timeout
	if turning_on:
		for v in [0.5, 0.0, 0.8, 0.2, 1.0]:
			_set_light(v)
			await get_tree().create_timer(0.06).timeout
	lit = turning_on
	_set_light(1.0 if lit else 0.0)


## Initial / restored state without animation.
func set_lit(on: bool) -> void:
	if burst_happened:
		return
	lit = on
	_set_light(1.0 if on else 0.0)
	if _lever != null:
		_lever.rotation_degrees.x = 24.0 if on else -24.0


## Restored game where the tube already failed.
func set_broken() -> void:
	if not burst_happened:
		set_broken_pose()
	burst_happened = true
	lit = false
	_tube.visible = false
	_set_light(0.0)


## The whole house loses power: the tube is simply dark.
func power_cut() -> void:
	if burst_happened:
		return
	lit = false
	_set_light(0.0)


func _set_light(e: float) -> void:
	_mat.emission_energy_multiplier = e * 2.4
	_glow.light_energy = e * 0.95


## The whole interaction. Awaitable; emits burst_done at the end.
func flip() -> void:
	if _flipping or burst_happened:
		return
	_flipping = true
	# 1) lever snaps up
	_sfx(CLICK, -2.0, _lever.global_position, 0.8)
	var tw := create_tween()
	tw.tween_property(_lever, "rotation_degrees:x", 24.0, 0.09)
	await get_tree().create_timer(0.35).timeout
	# 2) electrical buzz, the tube stutters on
	_sfx(HUM, -6.0, global_position, 1.4)
	var pattern := [[0.9, 0.05], [0.0, 0.12], [0.6, 0.07], [0.0, 0.2], [1.0, 0.09], [0.0, 0.08], [0.8, 0.14], [0.2, 0.06], [1.0, 0.5]]
	var a11y := get_node_or_null("/root/A11y")
	if a11y != null and bool(a11y.get("reduce_flashing")):
		pattern = [[0.12, 0.5], [0.18, 0.8], [0.08, 0.4]]
	for step in pattern:
		_set_light(float(step[0]))
		await get_tree().create_timer(float(step[1])).timeout
	# 3) overload: the light swells then bursts
	_sfx(ZAP, -5.0, global_position, 1.1)
	for i in 5:
		_set_light(0.18 if a11y != null and bool(a11y.get("reduce_flashing")) else 0.45 + 0.15 * i)
		await get_tree().create_timer(0.03).timeout
	_burst()
	await get_tree().create_timer(1.4).timeout
	burst_done.emit()


## The burst knocks the fitting loose: its right-hand screw gives, it drops on the left one and swings to rest a little
## askew (about 8 degrees), the way a cheap batten fitting hangs after a blow.
func _shake_loose() -> void:
	var base := transform
	var pivot := Vector3(-0.66, 0.0, 0.0)   # the left end cap stays screwed to the wall
	var set_ang := func(a: float) -> void:
		var r := Basis(Vector3.UP, a)   # local +Y points into the wall: a turn in the wall's plane
		transform = Transform3D(base.basis * r, base.origin + base.basis * (pivot - r * pivot))
	var tw := create_tween()
	var swing := [0.26, -0.08, 0.18, 0.09, 0.15, 0.13, 0.14]
	var dur := [0.12, 0.2, 0.22, 0.24, 0.26, 0.3, 0.4]
	for k in swing.size():
		tw.tween_method(set_ang, 0.0 if k == 0 else float(swing[k - 1]), float(swing[k]), float(dur[k])).set_trans(Tween.TRANS_SINE)


func set_broken_pose() -> void:
	var base := transform
	var r := Basis(Vector3.UP, 0.14)
	var pivot := Vector3(-0.66, 0.0, 0.0)
	transform = Transform3D(base.basis * r, base.origin + base.basis * (pivot - r * pivot))


func _burst() -> void:
	burst_happened = true
	# flash (the blackout hides every house light: this one must be visible for the burst)
	_glow.visible = true
	_glow.light_color = Color(1.0, 0.85, 0.6)
	var a11y := get_node_or_null("/root/A11y")
	_glow.light_energy = 0.2 if a11y != null and bool(a11y.get("reduce_flashing")) else 2.0
	_mat.emission_energy_multiplier = 0.0
	_tube.visible = false
	if ResourceLoader.exists(POP):
		_sfx(POP, 0.0, global_position)
	else:
		_sfx(GLASS, 1.5, global_position)
		_sfx(GLASS_B, -2.0, global_position, 1.15)
	var tw := create_tween()
	tw.tween_property(_glow, "light_energy", 0.0, 0.18)
	tw.tween_callback(func() -> void: _glow.visible = false)
	_shake_loose()
	# subtle pop flash on the screen and a short jolt of the camera (never blinding whiteout)
	var JS := load("res://scripts/fx/jumpscare_fx.gd") as GDScript
	var pl := get_parent().get_node_or_null("Player") if get_parent() != null else null
	if JS != null:
		JS.call("flash", get_tree().current_scene if get_tree().current_scene != null else self, Color(1.0, 0.93, 0.8), 0.02)
		if pl != null:
			JS.call("shake", pl, 0.06, 0.35)
	# smoke: a grey puff that drifts down and spreads under the dead housing
	var smoke := CPUParticles3D.new()
	smoke.one_shot = true
	smoke.explosiveness = 0.7
	smoke.amount = 10
	smoke.lifetime = 2.6
	smoke.direction = Vector3.DOWN
	smoke.spread = 60.0
	smoke.initial_velocity_min = 0.08
	smoke.initial_velocity_max = 0.35
	smoke.gravity = Vector3(0, -0.05, 0)
	smoke.scale_amount_min = 0.25
	smoke.scale_amount_max = 0.6
	var sq := QuadMesh.new()
	sq.size = Vector2(0.5, 0.5)
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.vertex_color_use_as_albedo = true
	# a soft round puff (a radial gradient), never a hard-edged square in the torch beam
	var puff := GradientTexture2D.new()
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	puff.width = 64
	puff.height = 64
	var pg := Gradient.new()
	pg.set_color(0, Color(1, 1, 1, 1))
	pg.set_color(1, Color(1, 1, 1, 0))
	puff.gradient = pg
	smoke_mat.albedo_texture = puff
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL   # lit by the torch only: dark smoke in the dark
	smoke_mat.disable_receive_shadows = true
	sq.material = smoke_mat
	smoke.mesh = sq
	var grad := Gradient.new()
	grad.set_color(0, Color(0.30, 0.29, 0.28, 0.22))
	grad.add_point(0.25, Color(0.26, 0.25, 0.24, 0.16))
	grad.set_color(grad.get_point_count() - 1, Color(0.2, 0.2, 0.2, 0.0))
	smoke.color_ramp = grad
	add_child(smoke)
	smoke.position = Vector3(0, -0.08, 0)
	smoke.emitting = true
	smoke.finished.connect(smoke.queue_free)
	# embers: a few slow orange specks that keep falling after the sparks
	var emb := CPUParticles3D.new()
	emb.one_shot = true
	emb.explosiveness = 0.3
	emb.amount = 10
	emb.lifetime = 1.8
	emb.direction = Vector3.DOWN
	emb.spread = 35.0
	emb.initial_velocity_min = 0.2
	emb.initial_velocity_max = 0.7
	emb.gravity = Vector3(0, -1.6, 0)
	var em := SphereMesh.new()
	em.radius = 0.006
	em.height = 0.012
	em.radial_segments = 4
	em.rings = 2
	var emat := StandardMaterial3D.new()
	emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	emat.albedo_color = Color(1.0, 0.45, 0.12)
	em.material = emat
	emb.mesh = em
	add_child(emb)
	emb.position = Vector3(0, -0.05, 0)
	emb.emitting = true
	emb.finished.connect(emb.queue_free)
	# broken stubs left in the housing
	for sgn in [-1.0, 1.0]:
		var stub := MeshInstance3D.new()
		var cb := CylinderMesh.new()
		cb.top_radius = 0.026
		cb.bottom_radius = 0.026
		cb.height = 0.16
		cb.radial_segments = 20
		stub.mesh = cb
		stub.rotation_degrees = Vector3(0, 0, 90)
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.25, 0.25, 0.24)
		sm.roughness = 0.6
		stub.material_override = sm
		stub.position = Vector3(sgn * 0.52, -0.035, 0)
		add_child(stub)
	# sparks: bright, short, fall with gravity
	var sp := CPUParticles3D.new()
	sp.one_shot = true
	sp.explosiveness = 0.95
	sp.amount = 38
	sp.lifetime = 0.7
	sp.direction = Vector3.DOWN
	sp.spread = 70.0
	sp.initial_velocity_min = 1.0
	sp.initial_velocity_max = 3.6
	sp.gravity = Vector3(0, -9.0, 0)
	var spm := BoxMesh.new()
	spm.size = Vector3(0.012, 0.012, 0.05)
	var spmat := StandardMaterial3D.new()
	spmat.albedo_color = Color(1.0, 0.7, 0.3)
	spmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spm.material = spmat
	sp.mesh = spm
	add_child(sp)
	sp.position = Vector3(0, -0.06, 0)
	sp.emitting = true
	sp.finished.connect(sp.queue_free)
	# glass shards: tiny translucent slivers that fall, bounce once on the floor and settle
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.82, 0.9, 0.95, 0.55)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.roughness = 0.1
	gmat.metallic_specular = 1.0
	for i in 18:
		var qm := PrismMesh.new()
		qm.size = Vector3(rng.randf_range(0.02, 0.07), rng.randf_range(0.03, 0.12), 0.006)
		var start := global_position + Vector3(rng.randf_range(-0.55, 0.55), -0.05, rng.randf_range(-0.05, 0.05))
		_spawn_glass(qm, qm.size, gmat, start, rng, i % 6 == 0)
	# rounded fragments of the tube itself: short pieces of glass cylinder that fall and roll
	for i in 6:
		var fm := CylinderMesh.new()
		fm.top_radius = 0.026
		fm.bottom_radius = 0.026
		fm.height = rng.randf_range(0.05, 0.2)
		fm.radial_segments = 16
		var fstart := global_position + Vector3(rng.randf_range(-0.5, 0.5), -0.04, rng.randf_range(-0.04, 0.04))
		_spawn_glass(fm, Vector3(.052, fm.height, .052), gmat, fstart, rng, false)
	# a thin wisp of smoke
	var sm2 := CPUParticles3D.new()
	sm2.amount = 10
	sm2.lifetime = 2.6
	sm2.one_shot = true
	sm2.explosiveness = 0.2
	sm2.direction = Vector3.UP
	sm2.spread = 12.0
	sm2.initial_velocity_min = 0.1
	sm2.initial_velocity_max = 0.25
	sm2.gravity = Vector3.ZERO
	var smm := SphereMesh.new()
	smm.radius = 0.05
	smm.height = 0.1
	smm.radial_segments = 6
	smm.rings = 3
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.4, 0.4, 0.42, 0.3)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smm.material = smat
	sm2.mesh = smm
	sm2.scale_amount_min = 0.8
	sm2.scale_amount_max = 2.4
	add_child(sm2)
	sm2.position = Vector3(0, -0.08, 0)
	sm2.emitting = true
	sm2.finished.connect(sm2.queue_free)


func _spawn_glass(mesh: Mesh, size: Vector3, material: Material, start: Vector3, rng: RandomNumberGenerator, clink: bool) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = "TubeGlass"
	body.add_to_group("tube_debris")
	body.mass = 0.02
	body.collision_layer = 0 # never blocks player, pickups or interaction rays
	body.collision_mask = 1 | Interactable.SOLID_BLOCK_LAYER
	body.continuous_cd = true
	body.linear_damp = 0.25
	body.angular_damp = 0.7
	var physics := PhysicsMaterial.new()
	physics.friction = 0.7
	physics.bounce = 0.18
	body.physics_material_override = physics
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(maxf(size.x, .012), maxf(size.y, .012), maxf(size.z, .012))
	shape.shape = box
	body.add_child(shape)
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(visual)
	get_parent().add_child(body)
	body.global_position = start
	body.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
	body.linear_velocity = Vector3(rng.randf_range(-.5,.5), rng.randf_range(-.4,.1), rng.randf_range(-.5,.5))
	body.angular_velocity = Vector3(rng.randf_range(-5,5), rng.randf_range(-5,5), rng.randf_range(-5,5))
	if clink:
		body.contact_monitor = true
		body.max_contacts_reported = 1
		body.body_entered.connect(func(_other: Node) -> void:
			if is_instance_valid(body): _sfx("res://assets/audio/sfx/glass_clink.tres", -12, body.global_position, rng.randf_range(.9,1.2)), CONNECT_ONE_SHOT)
	get_tree().create_timer(25.0).timeout.connect(func() -> void:
		if is_instance_valid(body): body.queue_free())
	return body
