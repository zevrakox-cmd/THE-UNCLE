extends Node3D
## Arham's car: "Retro Car With Interior" by Bricchi Games (CC BY 4.0 - credit in docs/ASSET_LICENSES.md and the credits),
## an 80s sedan with a full cabin, separate doors / wheels / steering wheel and emissive headlights. Replaces the
## exterior-only GGBot wagon behind the same interface, so the intro, the parked car at the house and the captive
## house's escape car all use it:
##   FLWheel FRWheel RLWheel RRWheel   wheel pivots (spin: rotation.x)
##   SteeringWheel                     steering pivot (turn: rotation.z, along the column)
##   LDoor                             the DRIVER's door pivot (meta "door_open_sign": multiply the open angle by it)
##   DriverEye                         Marker3D at the driver's eyes (first-person cabin camera)
##   set_speed_kmh(v)                  kept for callers (no extra gauge: the model has its own dashboard)
## Frame: faces +Z, ground at y = 0, about 6.2 m long in its own units (the owners scale it by 0.72 -> ~4.5 m) - the
## same frame as the old wagon. Right-hand drive (mirrored), like a car in Pakistan.

const FBX := "res://assets/models/vehicles/retro_car/retro_car.fbx"
const TEX := "res://assets/models/vehicles/retro_car/retro_car_blue.png"
const EMI := "res://assets/models/vehicles/retro_car/retro_car_emissive.png"
const S := 1.31                 # raw 4.73 m long -> 6.2 units (x 0.72 by the owners = 4.46 m)
const LIFT := 0.77              # raw bottom is at y = -0.77

const Slice := preload("res://scripts/systems/load_slice.gd")

var _kmh := 0.0
var _glass_mats: Array[ShaderMaterial] = []
var _glass_parts: Array = []          # [MeshInstance3D, surface, ShaderMaterial]
# wipers (two real blades; the glass shader clears behind them with the same phase)
const CAR_M := 0.72                   # owners scale the car by 0.72: one car unit = 0.72 m
const WIPE_LO := 0.12
const WIPE_HI := 2.40
var _wipers: Array[Node3D] = []
var _wphase := 0.0
var _wipers_on := false
var _last_pos := Vector3.INF
var _self_kmh := 0.0
var _kmh_at := 0   # when a driver last reported the speed (a parked car is never told 0)


func _ready() -> void:
	# [P0-01] the body may have been built outside the tree already (prepare_off_tree); then only the rig is left
	var pre := has_meta("prepared_off_tree")
	if pre:
		remove_meta("prepared_off_tree")   # a later re-entry returns below, as before
	var mirror := get_node_or_null("Mirror")
	if not ResourceLoader.exists(FBX) or (mirror != null and not pre):
		return
	var raw: Node3D = null
	if mirror == null:
		raw = _build_body()
	elif mirror.get_child_count() > 0:
		raw = mirror.get_child(0) as Node3D
	if raw == null:
		return
	# moving parts get clean pivots OUTSIDE the mirror (so rotations keep their usual direction)
	var parts := {}
	for n in raw.find_children("*", "MeshInstance3D", true, false):
		parts[String(n.name)] = n
	_wheel_pivot(parts, "L_Tire_front", "FRWheel")    # raw left = right after the mirror
	_wheel_pivot(parts, "R_Tire_Front", "FLWheel")
	_wheel_pivot(parts, "L_Tire_Back", "RRWheel")
	_wheel_pivot(parts, "R_Tire_Back", "RLWheel")
	_steering_pivot(parts.get("Steering"))
	_door_pivot(parts.get("L_Door_Front"))           # the raw left front door is the driver's door after the mirror
	_cabin()
	# [P0-01] the glass frames and the wipers (a pass over the glass vertices) get a later frame of their own; until then
	# the wipers are not there and _process waits for them
	_setup_glass_frames_later()
	# the GPU rain (rain_fx.gd) dies on the body: a particle collider the size of the car, so no drop ever reaches the
	# cabin even while it drives under the falling rain (the heightfield alone lagged behind a moving roof)
	# Fitted to the body (16 Nov): the old 2.4 x 1.95 x 6.1 m box reached half a metre above the roof and past both
	# bumpers, so the splash rings bloomed in the air around the car. Two boxes now follow the silhouette: the body up
	# to the bonnet line, and the cabin up to the roof (a wagon roof runs to the tailgate).
	# (16 Nov) the rain is shader sheets now (rain_sheets.gd): no particle colliders on the car


## The mirrored body with its materials: only this node's own subtree, so it can be built before the node is in the tree.
func _build_body() -> Node3D:
	var mirror := Node3D.new()
	mirror.name = "Mirror"
	mirror.scale = Vector3(-S, S, S)          # right-hand drive: the raw model is left-hand drive
	mirror.position = Vector3(0.1, LIFT * S, 0.49)   # centred: the raw body sits 0.08 / 0.37 m off its origin
	add_child(mirror)
	var raw := (load(FBX) as PackedScene).instantiate() as Node3D
	mirror.add_child(raw)
	_materials(raw)
	return raw


## [P0-01] run by the loading screen on the instanced scene before the switch (loading_screen.gd): the model instance and
## its materials leave the scene's first frame. Sets meta "prepared_off_tree"; _ready then builds the rig as before.
func prepare_off_tree(tree: SceneTree) -> void:
	if is_inside_tree() or has_meta("prepared_off_tree") or get_node_or_null("Mirror") != null:
		return
	if not ResourceLoader.exists(FBX):
		set_meta("prepared_off_tree", true)   # nothing to build (_ready returns at once); don't hold the loader
		return
	# a frame after the loader's call, on the shared start-up budget (the house model's passes run in these frames too)
	await tree.process_frame
	await Slice.step(tree)
	var t := Time.get_ticks_usec()
	build_body_off_tree()
	Slice.lap("car model off-tree body", t)


## The same, at once, for a car in a scene instanced outside the tree (also on a worker thread: intro_launcher.gd does it
## for the intro's car with the scene's instance). No-op once in the tree or built.
func build_body_off_tree() -> void:
	if is_inside_tree() or get_node_or_null("Mirror") != null or not ResourceLoader.exists(FBX):
		return   # entered meanwhile (the loader timed out): _ready builds it
	if _build_body() != null:
		set_meta("prepared_off_tree", true)


func _setup_glass_frames_later() -> void:
	var tree := get_tree()
	await tree.process_frame
	await tree.process_frame
	await Slice.step(tree)
	if is_inside_tree():
		_setup_glass_frames()


func _materials(raw: Node3D) -> void:
	var body := StandardMaterial3D.new()
	body.albedo_texture = load(TEX)
	# blocky texels only on the Low (PS1) preset
	var t_low := int((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("current_tier")) <= 0
	body.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS if t_low else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	body.roughness = 0.55
	body.metallic_specular = 0.6
	if ResourceLoader.exists(EMI):
		body.emission_enabled = true
		body.emission_texture = load(EMI)
		body.emission = Color(1, 0.95, 0.8)
		body.emission_energy_multiplier = 1.6
		body.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY   # ADD (the default) made the whole body glow white
	# wet glass (assets/shaders/rain_glass.gdshader): one material per glass mesh, because the water's axes live in each
	# mesh's own frame (the doors are separate meshes)
	# PC Medium+: the refracting glass; phones and Low: the cheap alpha glass (same water, same wipers)
	var pc_glass := RenderingServer.get_current_rendering_method() == "forward_plus" 		and int((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("current_tier")) >= 1
	var glass_shader := load("res://assets/shaders/rain_glass_pc.gdshader" if pc_glass else "res://assets/shaders/rain_glass.gdshader") as Shader
	for n in raw.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			var is_glass := src != null and src.resource_name.to_lower().contains("window")
			if not is_glass:
				mi.set_surface_override_material(s, body)
				continue
			var glass := ShaderMaterial.new()
			glass.shader = glass_shader
			glass.set_shader_parameter("wetness", _glass_wetness())
			mi.set_surface_override_material(s, glass)
			_glass_mats.append(glass)
			_glass_parts.append([mi, s, glass])


func _reparent_keep(n: Node3D, to: Node3D) -> void:
	var gt := n.global_transform
	n.get_parent().remove_child(n)
	to.add_child(n)
	n.global_transform = gt


func _wheel_pivot(parts: Dictionary, mesh_name: String, pivot_name: String) -> void:
	var mi := parts.get(mesh_name) as MeshInstance3D
	if mi == null:
		return
	var p := Node3D.new()
	p.name = pivot_name
	add_child(p)
	p.global_position = (mi.global_transform * mi.mesh.get_aabb()).get_center()
	_reparent_keep(mi, p)


func _steering_pivot(n: Node) -> void:
	var mi := n as MeshInstance3D
	if mi == null:
		return
	var p := Node3D.new()
	p.name = "SteeringWheel"
	add_child(p)
	var bb := mi.global_transform * mi.mesh.get_aabb()
	p.global_position = bb.get_center()
	var holder := mi.get_parent() as Node3D        # the importer wraps it ("Steering" node) - move the mesh itself
	# +Z of the pivot along the column (right-handed even though the source sits under the mirror)
	var zc := (global_basis.inverse() * mi.global_basis.z).normalized()
	if zc.length() > 0.5:
		p.basis = Basis.looking_at(-zc, Vector3.UP)
	_reparent_keep(mi, p)
	if holder != null and holder.get_child_count() == 0 and holder != self:
		holder.queue_free()
	# the driver's eyes: behind the wheel, head height (the cabin camera reads this)
	var eye := Marker3D.new()
	eye.name = "DriverEye"
	add_child(eye)
	eye.position = to_local(p.global_position) + Vector3(0.14, 0.62, -0.62)   # a touch inboard: the A-pillar no longer fills the view


func _door_pivot(n: Node) -> void:
	var mi := n as MeshInstance3D
	if mi == null:
		return
	var p := Node3D.new()
	p.name = "LDoor"
	add_child(p)
	var lb := (global_transform.affine_inverse() * mi.global_transform) * mi.mesh.get_aabb()
	# hinge: the door's front edge (+Z is forward), outer face
	p.position = Vector3(lb.position.x if lb.get_center().x < 0.0 else lb.end.x, lb.get_center().y, lb.end.z)
	_reparent_keep(mi, p)
	# the driver's door is on -X (the car's right): a positive turn about +Y swings its rear edge out
	set_meta("door_open_sign", 1.0 if to_local(p.global_position).x < 0.0 else -1.0)


## A faint warm glow on the dash at night (the model's own textured instrument panel stays; no extra gauge).
func _cabin() -> void:
	var sw := get_node_or_null("SteeringWheel") as Node3D
	if sw == null:
		return
	var glow := OmniLight3D.new()
	glow.name = "DashGlow"
	glow.light_color = Color(1.0, 0.72, 0.4)
	glow.light_energy = 0.08
	glow.omni_range = 0.6
	glow.shadow_enabled = false
	add_child(glow)
	glow.position = sw.position + Vector3(0, 0.12, 0.05)
	# the dashboard clock: green LED digits in the middle of the dash (Noor glances at it when the engine stops)
	var clock := Label3D.new()
	clock.name = "DashClock"
	clock.text = "8:45"
	clock.font_size = 40
	clock.pixel_size = 0.00045
	clock.visible = false   # shown only while Noor glances at it (intro_director _dash_look)
	clock.modulate = Color(0.45, 1.0, 0.55)
	clock.outline_size = 0
	clock.shaded = false
	clock.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	clock.no_depth_test = false
	clock.set_meta("psx_disable", true)
	add_child(clock)
	clock.position = Vector3(0.0, sw.position.y + 0.16, sw.position.z)
	# a little Pakistani flag on a stand in the middle of the dash (as in so many cars at home); it trembles with the
	# engine. Car units: 1 = 0.72 m.
	# Desk-flag size (≈ 14 × 9 cm on a 20 cm chrome stick in a round base), standing off-centre toward the passenger side
	# so it never sits in the middle of the windscreen, turned to face the driver (developer, 17 Nov).
	var holder := Node3D.new()
	holder.name = "DashFlagHolder"
	add_child(holder)
	# +Z is the car's forward and the driver sits on -X: the stand goes just past the middle on the passenger side, and
	# the flag's printed face (+Z) is turned back toward the driver's eyes - he sees the front, the pole on his left
	# [21 Nov] measured against the real glass (game_eval): at +0.36 with a 0.27 stand the flag stood 17 cm OUT through
	# the windscreen (glass y 1.38 there, flag top 1.55). Further back and shorter, its top is ~4 cm under the glass.
	holder.position = Vector3(0.2, sw.position.y + 0.075, sw.position.z + 0.16)   # the flag's far corner leans forward: +0.22 still left it 2.5 cm through the glass
	var to_eye := Vector3(sw.position.x, 0.0, sw.position.z - 0.45) - Vector3(holder.position.x, 0.0, holder.position.z)
	holder.rotation.y = atan2(to_eye.x, to_eye.z)
	var base := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 0.032
	bcyl.bottom_radius = 0.042
	bcyl.height = 0.022
	base.mesh = bcyl
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.05, 0.05, 0.055)
	bm.roughness = 0.35
	base.material_override = bm
	holder.add_child(base)
	var stand := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.0035
	cyl.bottom_radius = 0.0045
	cyl.height = 0.18
	stand.mesh = cyl
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.78, 0.77, 0.74)
	sm.metallic = 0.9
	sm.roughness = 0.25
	stand.material_override = sm
	holder.add_child(stand)
	stand.position = Vector3(0, 0.09 + 0.011, 0)
	var tip := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.008
	sph.height = 0.016
	tip.mesh = sph
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.85, 0.68, 0.3)
	tm.metallic = 1.0
	tm.roughness = 0.3
	tip.material_override = tm
	holder.add_child(tip)
	tip.position = Vector3(0, 0.196, 0)
	var flag := MadeInPakistan.waving_flag(0.19, 0.127)
	flag.name = "DashFlag"
	holder.add_child(flag)
	flag.position = Vector3(0.095 + 0.004, 0.188 - 0.0635, 0.0)
	var fm := flag.material_override as ShaderMaterial
	if fm != null:
		fm.set_shader_parameter("wind", 0.35)   # the engine's tremble and the vents, not a gale
	for n in [base, stand, tip]:
		(n as MeshInstance3D).set_meta("static_batch_exclude", true)
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cg := OmniLight3D.new()
	cg.light_color = Color(0.4, 1.0, 0.5)
	cg.light_energy = 0.05
	cg.omni_range = 0.35
	cg.shadow_enabled = false
	clock.add_child(cg)


func set_speed_kmh(v: float) -> void:
	_kmh = v
	_kmh_at = Time.get_ticks_msec()
	var on := v > 1.0 and bool(Engine.get_meta("storm_active", false))
	if on != _wipers_on:
		print("[Wagon] wipers %s (blades=%d)" % ["on" if on else "off", _wipers.size()])
	_wipers_on = on
	for g in _glass_mats:
		g.set_shader_parameter("speed", clampf(v / 90.0, 0.0, 1.0))
		g.set_shader_parameter("wetness", _glass_wetness())


func _glass_wetness() -> float:
	if not bool(Engine.get_meta("storm_active", false)):
		return 0.25   # dew and old drops even without the storm
	return clampf(0.45 + float(Engine.get_meta("storm_intensity", 0.75)) * 0.55, 0.0, 1.0)


## Axes for the water (world up, car forward/right, metres) in each glass mesh's own frame; then the windscreen, found
## from the glass faces that look forward at the front of the car, and two wiper blades on its base.
func _setup_glass_frames() -> void:
	var inv_root := global_transform.affine_inverse()
	var ws_pts: Array[Vector3] = []
	var ws_n := Vector3.ZERO
	var ws_owner: MeshInstance3D = null
	for part in _glass_parts:
		var mi: MeshInstance3D = part[0]
		var mat: ShaderMaterial = part[2]
		var rel: Transform3D = inv_root * mi.global_transform        # mesh -> car
		var ib := rel.basis.inverse()                                  # car -> mesh
		mat.set_shader_parameter("up_o", (ib * Vector3.UP).normalized())
		mat.set_shader_parameter("fwd_o", (ib * Vector3.BACK).normalized())   # the car faces +Z
		mat.set_shader_parameter("right_o", (ib * Vector3.RIGHT).normalized())
		mat.set_shader_parameter("units_per_m", (ib * Vector3.UP).length() / CAR_M)
		mat.set_shader_parameter("ws_center", Vector3(0, 0, -1.0e6))   # no windscreen on this mesh unless found below
		if mi.mesh == null or int(part[1]) >= mi.mesh.get_surface_count():
			continue
		var arr := mi.mesh.surface_get_arrays(int(part[1]))
		# a surface can come back without vertex or normal data (freed or stripped mesh): skip it, don't crash
		if arr.size() <= Mesh.ARRAY_NORMAL or arr[Mesh.ARRAY_VERTEX] == null or arr[Mesh.ARRAY_NORMAL] == null:
			continue
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		if vs.size() != ns.size():
			continue
		var zsum := 0.0
		for v in vs:
			zsum += (rel * v).z
		var zmid := zsum / maxf(1.0, float(vs.size()))
		for i in vs.size():
			var vc := rel * vs[i]
			var nc := (rel.basis * ns[i]).normalized()
			if absf(nc.z) > 0.35 and absf(nc.y) > 0.15 and vc.z > zmid + 0.4:
				ws_pts.append(vc)
				ws_n += nc if nc.z > 0.0 else -nc
				ws_owner = mi
	print("[Wagon] windscreen points=%d" % ws_pts.size())
	if ws_pts.size() < 3 or ws_owner == null:
		return
	var c := Vector3.ZERO
	var xmin := INF
	var xmax := -INF
	for v in ws_pts:
		c += v
		xmin = minf(xmin, v.x)
		xmax = maxf(xmax, v.x)
	c /= float(ws_pts.size())
	var nrm := ws_n.normalized()
	var up_pane := (Vector3.UP - nrm * Vector3.UP.dot(nrm)).normalized()
	var right := Vector3.RIGHT
	var bottom := INF
	var top := -INF
	for v in ws_pts:
		bottom = minf(bottom, (v - c).dot(up_pane))
		top = maxf(top, (v - c).dot(up_pane))
	var w := xmax - xmin
	var cx := (xmin + xmax) * 0.5
	var base := c + up_pane * (bottom + 0.04)
	var pa := base + right * (cx - w * 0.22 - base.x)
	var pb := base + right * (cx + w * 0.08 - base.x)
	# the blades are only as long as the glass allows: both tips stay inside the pane outline (a little in from the
	# pillars and the roof) for the whole stroke, so the top of the sweep never runs through the A-pillar
	var outline := PackedVector2Array()
	for v in ws_pts:
		outline.append(Vector2(v.x - cx, (v - c).dot(up_pane)))
	outline = Geometry2D.convex_hull(outline)
	var inset := Geometry2D.offset_polygon(outline, -w * 0.03)
	if not inset.is_empty():
		outline = inset[0]
	var blade := minf(w * 0.46, (top - bottom) * 0.92)
	while blade > w * 0.1 and not _blades_fit(outline, [pa, pb], blade, c, cx, up_pane):
		blade *= 0.97
	# the shader of the mesh that holds the windscreen gets the wiper frame, in that mesh's own space
	var to_mesh: Transform3D = (inv_root * ws_owner.global_transform).affine_inverse()
	for part in _glass_parts:
		if part[0] != ws_owner:
			continue
		var mat: ShaderMaterial = part[2]
		mat.set_shader_parameter("ws_center", to_mesh * c)
		mat.set_shader_parameter("ws_up", (to_mesh.basis * up_pane).normalized())
		mat.set_shader_parameter("right_o", (to_mesh.basis * right).normalized())
		mat.set_shader_parameter("pivot_a", to_mesh * pa)
		mat.set_shader_parameter("pivot_b", to_mesh * pb)
		mat.set_shader_parameter("blade_len", blade * (to_mesh.basis * Vector3.RIGHT).length())
		mat.set_shader_parameter("sweep_lo", WIPE_LO)
		mat.set_shader_parameter("sweep_hi", WIPE_HI)
	# the blades: a black steel arm and a rubber strip lying on the glass, pivoting in the pane plane
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.03, 0.03, 0.035)
	steel.roughness = 0.45
	steel.metallic = 0.6
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(0.015, 0.015, 0.015)
	rubber.roughness = 0.9
	for pv: Vector3 in [pa, pb]:
		var piv := Node3D.new()
		piv.name = "Wiper"
		add_child(piv)
		piv.set_meta("frame", [right, up_pane, nrm])
		piv.position = pv + nrm * 0.02
		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(blade * 0.98, 0.02, 0.018)
		arm.mesh = am
		arm.material_override = steel
		arm.position = Vector3(blade * 0.49, 0, 0.012)
		piv.add_child(arm)
		var strip := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(blade * 0.8, 0.012, 0.012)
		strip.mesh = sm
		strip.material_override = rubber
		strip.position = Vector3(blade * 0.56, 0, -0.002)
		piv.add_child(strip)
		var hub := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.022
		hm.bottom_radius = 0.026
		hm.height = 0.03
		hub.mesh = hm
		hub.material_override = steel
		hub.rotation = Vector3(PI * 0.5, 0, 0)
		piv.add_child(hub)
		_wipers.append(piv)
	_set_wiper_angle(WIPE_LO)


func _blades_fit(outline: PackedVector2Array, pivots: Array, blade: float, c: Vector3, cx: float, up_pane: Vector3) -> bool:
	for k in 25:
		var a := lerpf(WIPE_LO, WIPE_HI, k / 24.0)
		var d := Vector3.RIGHT * cos(a) + up_pane * sin(a)
		for pv: Vector3 in pivots:
			var tip := pv + d * blade
			if not Geometry2D.is_point_in_polygon(Vector2(tip.x - cx, (tip - c).dot(up_pane)), outline):
				return false
	return true


func _set_wiper_angle(a: float) -> void:
	for piv in _wipers:
		var f: Array = piv.get_meta("frame")
		var r: Vector3 = f[0]
		var u: Vector3 = f[1]
		var nn: Vector3 = f[2]
		var dirv := r * cos(a) + u * sin(a)
		piv.transform.basis = Basis(dirv, nn.cross(dirv), nn)


func _process(delta: float) -> void:
	if _wipers.is_empty():
		return
	# the car measures its own speed (not every driver of it calls set_speed_kmh): wipers run whenever it moves in the rain
	var p := global_position
	if delta > 0.0 and _last_pos != Vector3.INF:
		var kmh := p.distance_to(_last_pos) / delta * 3.6
		_self_kmh = lerpf(_self_kmh, kmh, clampf(delta * 3.0, 0.0, 1.0))
	_last_pos = p
	if Time.get_ticks_msec() - _kmh_at > 500:
		_kmh = 0.0   # nobody is driving it any more: the last reported speed is stale
	var moving := maxf(_kmh, _self_kmh) > 3.0
	_wipers_on = moving and bool(Engine.get_meta("storm_active", false))
	if moving and _kmh < 1.0:
		for g in _glass_mats:
			g.set_shader_parameter("speed", clampf(_self_kmh / 90.0, 0.0, 1.0))
	var period := 1.4 if maxf(_kmh, _self_kmh) > 40.0 else 1.9
	if _wipers_on or _wphase > 0.0:
		_wphase += delta / period
		if _wphase >= 1.0:
			_wphase = fmod(_wphase, 1.0) if _wipers_on else 0.0   # engine off: they finish the stroke and rest
		_set_wiper_angle(WIPE_LO + (WIPE_HI - WIPE_LO) * (0.5 - 0.5 * cos(TAU * _wphase)))
	var on := 1.0 if (_wipers_on or _wphase > 0.0) else 0.0
	for g in _glass_mats:
		g.set_shader_parameter("wiper_phase", _wphase)
		g.set_shader_parameter("wiper_period", period)
		g.set_shader_parameter("wipers_on", on)



## The car body's bounds in this node's space (wheels included, the cabin camera and lights ignored).
func _body_bounds() -> AABB:
	var out := AABB()
	var first := true
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var b := (global_transform.affine_inverse() * mi.global_transform) * mi.mesh.get_aabb() if is_inside_tree() else _rel(mi) * mi.mesh.get_aabb()
		if b.size.length() > 12.0:
			continue
		out = b if first else out.merge(b)
		first = false
	return out


func _rel(node: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != self:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf
