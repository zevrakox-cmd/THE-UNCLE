extends Node3D
class_name JungleRoad
## The forest road the intro car arrives on, before the colony. Built once, at runtime, from the route the car drives:
## an asphalt ribbon (centre dashes + edge lines painted into a small nearest-filtered texture), a dirt shoulder, a dark ground plane and
## the supplied PSX trees (assets/props/trees/slr, ~100 triangles each) scattered in 50 m chunks of MultiMeshes. Each chunk is one draw call
## per tree type and is culled by distance (visibility_range_end), so only the stretch around the car is ever drawn.
## Everything is in the local space of the node this is added to (the Path3D "RoadPath"), same as the route points.

const TREE_PATHS := [
	"res://assets/props/trees/slr/tree_rt_2.glb",
	"res://assets/props/trees/slr/tree_rt_2_1.glb",
	"res://assets/props/trees/slr/tree_rt_3.glb",
	"res://assets/props/trees/slr/tree_rt_1.glb",
	"res://assets/props/trees/slr/dead_tree_rt_2.glb",
]
const BUSH_PATH := "res://assets/props/trees/slr/small_tree_rt_1.glb"
const ROAD_HALF := 4.4
const SHOULDER := 8.0
const CHUNK_M := 50.0
const VIS_END := 145.0
const GROUND_Y := 0.10
const LEAD_M := 440.0   # road behind the car's starting point: the drive in to the station (intro ARRIVAL_ROAD_M) plus margin
const ROAD_Y := 0.30     # local: ~2 cm under the colony asphalt it runs into
const JOIN_HALF := 10.0  # the colony cross street is 20 m wide; the last JOIN_M of forest road widens to it
const JOIN_M := 45.0

var _route: PackedVector3Array
var _end_s: float = 0.0
var _tree_parts: Array = []   # [{mesh, xform, height}] per tree type
var _rng := RandomNumberGenerator.new()
## [Vector3 centre (path-local), radius] areas kept free of trees (the petrol station at the start of the road)
var clear_zones: Array = []
## [20 Nov] side roads (scripts/cinematics/road_forks.gd): path-local 1 m polylines that leave the main road and rejoin
## it. Each gets asphalt, verges and its own forest; no tree or roadside prop stands on any road.
var branches: Array = []
var _road_grid := {}          # Vector2i cell (8 m) -> PackedVector2Array of road centre points (main + side roads)
const GRID_M := 8.0
const ROAD_CLEAR := 9.0       # trees keep this far from any road's centre line (the main road's verge is 8 m)


## route: dense (1 m) samples, local space. end_s: arc length (m) at which the jungle ends and the colony's own road takes over.
func build(route: PackedVector3Array, end_s: float) -> void:
	# The car starts on route[0], already rolling, with the chase camera behind it: the road, verges and forest continue
	# LEAD_M straight back from there so the camera never sees where the road begins.
	var back := Vector3(route[mini(3, route.size() - 1)].x - route[0].x, 0.0, route[mini(3, route.size() - 1)].z - route[0].z).normalized()
	var ext := PackedVector3Array()
	for k in range(int(LEAD_M), 0, -1):
		ext.append(route[0] - back * float(k))
	ext.append_array(route)
	_route = ext
	_end_s = minf(end_s + LEAD_M, float(_route.size() - 1))
	# Long flat road / ground strips: the PS1 affine warp and vertex snap bend the lane markings and make the asphalt swim
	# as the car moves. Keep the forest road perspective-correct (scripts/fx/psx_materials.gd honours this meta).
	set_meta("psx_disable", true)
	_rng.seed = 7731
	_build_road_grid()
	_build_ribbons()
	for bi in branches.size():
		_build_branch_ribbon(branches[bi], bi)
	_build_ground()
	_load_tree_parts()
	_scatter()
	for bi in branches.size():
		_scatter_branch(branches[bi], bi)
	_add_sign()
	_build_mist()
	_build_roadside()


func _tangent(i: int) -> Vector3:
	var a := _route[maxi(i - 1, 0)]
	var b := _route[mini(i + 1, _route.size() - 1)]
	var t := Vector3(b.x - a.x, 0.0, b.z - a.z)
	return t.normalized() if t.length() > 0.0001 else Vector3(1, 0, 0)


func _left(t: Vector3) -> Vector3:
	return Vector3.UP.cross(t).normalized()


func _build_ribbons() -> void:
	var road := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shoulder := SurfaceTool.new()
	shoulder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 2
	var n := int(_end_s) / step
	for k in n:
		var i0 := k * step
		var i1 := mini((k + 1) * step, int(_end_s))
		var c0 := _route[i0]
		var c1 := _route[i1]
		var l0 := _left(_tangent(i0))
		var l1 := _left(_tangent(i1))
		var v0 := float(i0) / 6.0
		var v1 := float(i1) / 6.0
		var h0 := _half_at(i0)
		var h1 := _half_at(i1)
		var s0 := h0 + (SHOULDER - ROAD_HALF)
		var s1 := h1 + (SHOULDER - ROAD_HALF)
		_quad(road, c0 + l0 * h0, c0 - l0 * h0, c1 - l1 * h1, c1 + l1 * h1, ROAD_Y, Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1))
		# shoulders on both sides (dirt, slightly lower); they stop before the colony's own kerbs and lawns
		if float(i1) < _end_s - 10.0:
			_quad(shoulder, c0 + l0 * s0, c0 + l0 * h0, c1 + l1 * h1, c1 + l1 * s1, ROAD_Y - 0.05, Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1))
			_quad(shoulder, c0 - l0 * h0, c0 - l0 * s0, c1 - l1 * s1, c1 - l1 * h1, ROAD_Y - 0.05, Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1))
	var rm := MeshInstance3D.new()
	rm.name = "JungleRoadAsphalt"
	rm.mesh = road.commit()
	rm.material_override = _asphalt_material()
	rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rm)
	var sm := MeshInstance3D.new()
	sm.name = "JungleRoadShoulder"
	sm.mesh = shoulder.commit()
	sm.material_override = _dirt_material()
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sm)


## Road half-width at sample i: the forest width, easing out to the colony street's width over the last JOIN_M metres.
func _half_at(i: int) -> float:
	var t := clampf((float(i) - (_end_s - JOIN_M)) / JOIN_M, 0.0, 1.0)
	return lerpf(ROAD_HALF, JOIN_HALF, t * t * (3.0 - 2.0 * t))


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, y: float, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	var pts := [a, c, b, a, d, c]   # clockwise seen from above = front face in Godot
	var uvs := [ua, uc, ub, ua, ud, uc]
	for k in 6:
		st.set_normal(Vector3.UP)
		st.set_uv(uvs[k])
		var p: Vector3 = pts[k]
		st.add_vertex(Vector3(p.x, y, p.z))


func _asphalt_material() -> StandardMaterial3D:
	var w := 128
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for y in h:
		for x in w:
			var g := 0.15 + r.randf() * 0.07
			var col := Color(g, g * 1.02, g * 1.1)
			# edge lines (solid) and a dashed centre line
			if (x >= 5 and x <= 7) or (x >= w - 8 and x <= w - 6):
				col = Color(0.5, 0.5, 0.47)
			elif x >= 62 and x <= 65 and (y % 128) < 64:
				col = Color(0.55, 0.52, 0.34)
			img.set_pixel(x, y, col)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _dirt_material() -> StandardMaterial3D:
	return _noise_material(Color(0.15, 0.12, 0.08), 0.04, 5, 32)


func _noise_material(base: Color, spread: float, seed_v: int, size: int) -> StandardMaterial3D:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	for y in size:
		for x in size:
			var k := 1.0 + (r.randf() - 0.5) * spread * 10.0
			img.set_pixel(x, y, Color(base.r * k, base.g * k, base.b * k))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 1.0
	m.uv1_scale = Vector3(60, 60, 1)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _build_ground() -> void:
	var pm := PlaneMesh.new()
	pm.add_uv2 = true   # the macro anti-tiling layer of the forest floor reads UV2
	pm.size = Vector2(900.0, 760.0)
	var mi := MeshInstance3D.new()
	mi.name = "JungleGround"
	mi.mesh = pm
	mi.material_override = _noise_material(Color(0.08, 0.12, 0.065), 0.05, 3, 32)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# south of the colony, centred on the route
	var minv := Vector3(1e9, 0, 1e9)
	var maxv := Vector3(-1e9, 0, -1e9)
	for i in range(0, int(_end_s), 10):
		minv.x = minf(minv.x, _route[i].x)
		maxv.x = maxf(maxv.x, _route[i].x)
		minv.z = minf(minv.z, _route[i].z)
		maxv.z = maxf(maxv.z, _route[i].z)
	# the forest floor starts where the colony's lawns end and runs well past the far end
	var z_south := minv.z + 3.0
	var z_north := maxv.z + 200.0
	pm.size = Vector2(900.0, z_north - z_south)
	mi.position = Vector3((minv.x + maxv.x) * 0.5, GROUND_Y, (z_south + z_north) * 0.5)
	var real := _ground_material(pm.size, 3.5)
	if real != null:
		mi.material_override = real
	add_child(mi)
	# and a lower sheet of the same ground under the colony edge, so any gap between its lawns, kerbs and the forest is ground,
	# not black sky (0.5 m down: never fights with the colony surfaces above it)
	var under := MeshInstance3D.new()
	under.name = "JungleGroundUnder"
	var um := PlaneMesh.new()
	um.add_uv2 = true   # the macro anti-tiling layer of the forest floor reads UV2
	um.size = Vector2(900.0, 120.0)
	under.mesh = um
	under.material_override = mi.material_override
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.position = Vector3(mi.position.x, GROUND_Y - 0.5, minv.z - 50.0)
	add_child(under)


## The forest floor: ambientCG Ground054 (CC0) mud and leaf litter, tiled every `tile` metres. It was a flat
## near-black noise colour, which read as a void next to the station forecourt and the road (playtest 16 Nov).
func _ground_material(size: Vector2, tile: float) -> StandardMaterial3D:
	const DIR := "res://assets/ground/mud/Ground054_1K-JPG_"
	if not ResourceLoader.exists(DIR + "Color.jpg"):
		return null
	var m := StandardMaterial3D.new()
	m.resource_name = "ForestFloor"
	m.albedo_texture = load(DIR + "Color.jpg") as Texture2D
	m.albedo_color = Color(0.78, 0.8, 0.72)
	m.normal_enabled = true
	m.normal_texture = load(DIR + "NormalGL.jpg") as Texture2D
	m.normal_scale = 0.8
	m.roughness_texture = load(DIR + "Roughness.jpg") as Texture2D
	m.roughness = 1.0
	m.uv1_scale = Vector3(size.x / tile, size.y / tile, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# [20 Nov] anti-tiling: the 3.5 m mud tile repeated across 900 m read as wallpaper. A large, soft noise (one patch
	# every ~45 m, darker wet mud to lighter leaf litter) is multiplied over it on UV2 (the planes carry add_uv2), so
	# the repeat never lines up. One extra texture read.
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.012
	nz.fractal_octaves = 3
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.58, 0.52, 0.44))
	ramp.set_color(1, Color(1.0, 1.0, 0.94))
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.noise = nz
	nt.color_ramp = ramp
	m.detail_enabled = true
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_albedo = nt
	m.uv2_scale = Vector3(size.x / 45.0, size.y / 45.0, 1.0)
	m.albedo_color = Color(0.92, 0.94, 0.85)   # the macro pass darkens on average: lift the base so the mean stays put
	return m


func _load_tree_parts() -> void:
	var wind_shader := load("res://assets/shaders/foliage_wind.gdshader") as Shader
	var mat_cache := {}
	for path in TREE_PATHS + [BUSH_PATH]:
		if not ResourceLoader.exists(path):
			continue
		var root := (load(path) as PackedScene).instantiate() as Node3D
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			var xf := _rel_xform(mi, root)
			var ab := xf * mi.get_aabb()
			var mesh_use: Mesh = mi.mesh
			if wind_shader != null:
				var cloned := mi.mesh.duplicate(false) as Mesh
				if cloned != null:
					for s in cloned.get_surface_count():
						var bm := mi.get_active_material(s) as BaseMaterial3D
						if bm != null and (bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or path == BUSH_PATH or s > 0):
							var mid := bm.get_instance_id()
							if not mat_cache.has(mid):
								var sm := ShaderMaterial.new()
								sm.shader = wind_shader
								sm.set_shader_parameter("albedo_color", bm.albedo_color)
								sm.set_shader_parameter("has_albedo_tex", bm.albedo_texture != null)
								if bm.albedo_texture != null:
									sm.set_shader_parameter("albedo_tex", bm.albedo_texture)
								sm.set_shader_parameter("uv_scale", bm.uv1_scale)
								sm.set_shader_parameter("uv_offset", bm.uv1_offset)
								sm.set_shader_parameter("alpha_cut", 0.45)
								sm.set_shader_parameter("wind_strength", 0.04)
								mat_cache[mid] = sm
							cloned.surface_set_material(s, mat_cache[mid])
					mesh_use = cloned
			var parts: Array = [{"mesh": mesh_use, "xform": xf}]
			var entry := {"parts": parts, "height": maxf(ab.size.y, 0.1), "bottom": ab.position.y, "bush": path == BUSH_PATH}
			_tree_parts.append(entry)
			break
		root.free()


func _rel_xform(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _scatter() -> void:
	if _tree_parts.is_empty():
		return
	var chunks := int(ceil(_end_s / CHUNK_M))
	for c in chunks:
		var s0 := float(c) * CHUNK_M
		var s1 := minf(s0 + CHUNK_M, _end_s - 14.0)
		if s1 <= s0:
			continue
		# one MultiMesh per tree type per chunk
		var per_type: Array = []
		for t in _tree_parts.size():
			per_type.append([])
		var count := 78
		for k in count:
			var s := _rng.randf_range(s0, s1)
			var i := int(s)
			var ctr := _route[i]
			var side := 1.0 if _rng.randf() < 0.5 else -1.0
			var band := _rng.randf()
			var off: float
			if band < 0.35:
				off = _rng.randf_range(SHOULDER + 1.0, SHOULDER + 7.0)
			elif band < 0.75:
				off = _rng.randf_range(SHOULDER + 7.0, SHOULDER + 28.0)
			else:
				off = _rng.randf_range(SHOULDER + 28.0, SHOULDER + 85.0)
			var l := _left(_tangent(i))
			var pos := ctr + l * off * side
			var ti := _rng.randi() % _tree_parts.size()
			var in_clear := false
			for z in clear_zones:
				if Vector2(pos.x - (z[0] as Vector3).x, pos.z - (z[0] as Vector3).z).length() < float(z[1]):
					in_clear = true
			if in_clear or (not branches.is_empty() and _on_branch(pos, ROAD_CLEAR)):
				continue
			per_type[ti].append([pos, ti])
		for ti in _tree_parts.size():
			var list: Array = per_type[ti]
			if list.is_empty():
				continue
			_emit_chunk(ti, list, c)


func _emit_chunk(ti: int, list: Array, chunk_i: int) -> void:
	var entry: Dictionary = _tree_parts[ti]
	var part: Dictionary = entry["parts"][0]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true   # [20 Nov] per-tree tint for the foliage shader (set before instance_count)
	mm.mesh = part["mesh"]
	mm.instance_count = list.size()
	var base_xf: Transform3D = part["xform"]
	for k in list.size():
		var pos: Vector3 = list[k][0]
		var target_h: float = _rng.randf_range(0.5, 0.8) if bool(entry["bush"]) else _rng.randf_range(9.0, 16.0)
		var sc: float = target_h / float(entry["height"])
		var yaw := _rng.randf() * TAU
		var tilt := Vector3(_rng.randf_range(-0.04, 0.04), 0.0, _rng.randf_range(-0.04, 0.04))
		var basis := Basis.from_euler(Vector3(tilt.x, yaw, tilt.z)).scaled(Vector3(sc, sc * _rng.randf_range(0.9, 1.15), sc))
		var place := Transform3D(basis, Vector3(pos.x, GROUND_Y - float(entry["bottom"]) * sc * 0.0, pos.z))
		mm.set_instance_transform(k, place * base_xf)
		# no two trees the same: brighter / darker, some yellowing, a few sickly grey-green (alpha 1 = tint on)
		var v := _rng.randf_range(0.78, 1.08)
		var tint := Color(v * _rng.randf_range(0.86, 1.14), v * _rng.randf_range(0.92, 1.04), v * _rng.randf_range(0.8, 1.0), 1.0)
		if _rng.randf() < 0.12:
			tint = Color(v * 0.86, v * 0.9, v * 0.84, 1.0)
		mm.set_instance_custom_data(k, tint)
	var inst := MultiMeshInstance3D.new()
	inst.name = "Forest_%d_%d" % [chunk_i, ti]
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# road fog (atmosphere.gd) ends at 95 m x view_scale: chunks stay drawn beyond it and dither out, never pop
	inst.visibility_range_end = VIS_END * float((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("view_scale"))
	inst.visibility_range_end_margin = 25.0
	inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(inst)


## A plain roadside sign (wooden post + board) a little before the colony.
func _add_sign() -> void:
	var i := int(maxf(_end_s - 70.0, 0.0))
	var c := _route[i]
	var l := _left(_tangent(i))
	var t := _tangent(i)
	var post := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.18, 3.0, 0.18)
	post.mesh = bm
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.12, 0.085, 0.05)
	post.material_override = wood
	var spot := c + l * (ROAD_HALF + 1.6)   # left verge (traffic keeps left), facing the oncoming lane
	post.position = Vector3(spot.x, ROAD_Y + 1.5, spot.z)
	add_child(post)
	var board := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(2.6, 1.0, 0.08)
	board.mesh = bb
	var bm2 := StandardMaterial3D.new()
	bm2.albedo_color = Color(0.05, 0.22, 0.12)
	board.material_override = bm2
	board.position = Vector3(spot.x, ROAD_Y + 2.7, spot.z)
	board.basis = Basis.looking_at(t, Vector3.UP)
	add_child(board)
	var lab := Label3D.new()
	lab.text = "GULGASHT COLONY\n1 km"
	lab.font_size = 44
	lab.pixel_size = 0.0085
	lab.modulate = Color(0.9, 0.92, 0.88)
	lab.outline_size = 0
	lab.double_sided = false
	lab.position = board.position - t * 0.06
	lab.basis = Basis.looking_at(t, Vector3.UP)
	add_child(lab)



## Low mist in the tree lines on both sides and lying across the road ahead (and behind), one MultiMesh of soft cards
## (assets/shaders/ground_mist.gdshader). It gives the night road its depth and hides the far edge on every renderer.
func _build_mist() -> void:
	var xforms: Array[Transform3D] = []
	var i := 6
	while i < int(_end_s) - 4:
		var p := _route[i]
		var t := _tangent(i)
		var l := _left(t)
		var yaw := atan2(t.x, t.z)
		for side in [-1.0, 1.0]:
			var d := ROAD_HALF + _rng.randf_range(1.5, SHOULDER + 3.0)
			var w := _rng.randf_range(10.0, 16.0)
			var h := _rng.randf_range(1.6, 2.6)
			var c: Vector3 = p + l * d * float(side) + t * _rng.randf_range(-3.0, 3.0)
			# a card parallel to the road, standing on the ground
			var b := Basis(Vector3.UP, yaw + PI * 0.5).scaled(Vector3(w, h, 1.0))
			xforms.append(Transform3D(b, Vector3(c.x, GROUND_Y + h * 0.5 - 0.05, c.z)))
		# every ~27 m a thin sheet lying across the road: the mist "ahead" that the headlights cut into
		if i % 27 == 0:
			var hw := _half_at(i) * 2.0 + 10.0
			var b2 := Basis(Vector3.UP, yaw).scaled(Vector3(hw, 1.3, 1.0))
			xforms.append(Transform3D(b2, Vector3(p.x, GROUND_Y + 0.6, p.z)))
		i += 9
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/ground_mist.gdshader")
	q.material = mat
	mm.mesh = q
	mm.instance_count = xforms.size()
	for k in xforms.size():
		mm.set_instance_transform(k, xforms[k])
	var mi := MultiMeshInstance3D.new()
	mi.name = "RoadMist"
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("psx_disable", true)
	add_child(mi)



# ---- roadside dressing (Poly Haven CC0, assets/props/roadside/) -------------------------------------------------------
const RS := "res://assets/props/roadside/"
const POLE_EVERY := 45.0
const POLE_SIDE := -1.0          # the line runs along the left verge
const DRESS_CHUNK := 100.0
## [file, count per 100 m, band ("verge" right at the shoulder / "trees" in the tree line), scale min, max]
const DRESS := [
	["fern_02/fern_02_1k.gltf", 7, "trees", 0.8, 1.3],
	["shrub_03/shrub_03_1k.gltf", 5, "trees", 0.9, 1.6],
	["shrub_04/shrub_04_1k.gltf", 5, "verge", 1.0, 1.8],
	["tree_stump_01/tree_stump_01_1k.gltf", 2, "trees", 0.8, 1.2],
	["dead_tree_trunk/dead_tree_trunk_1k.gltf", 1, "trees", 0.9, 1.3],
	["old_tyre/old_tyre_1k.gltf", 0.35, "verge", 1.0, 1.0],
	["can_rusted/can_rusted_1k.gltf", 1, "verge", 1.0, 1.0],
	["bleach_bottle/bleach_bottle_1k.gltf", 0.6, "verge", 1.0, 1.0],
	["plastic_bottle_gallon/plastic_bottle_gallon_1k.gltf", 0.5, "verge", 1.0, 1.0],
	["cardboard_box_01/cardboard_box_01_1k.gltf", 0.4, "verge", 0.9, 1.1],
]


## The parts of a model as [mesh, transform relative to the model root]; parts smaller than min_size are dropped.
func _model_parts(path: String, min_size: float = 0.0, name_prefix: String = "") -> Array:
	if not ResourceLoader.exists(path):
		return []
	var root := (load(path) as PackedScene).instantiate() as Node3D
	var parts: Array = []
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		if name_prefix != "" and not String(mi.name).begins_with(name_prefix):
			continue
		if mi.get_aabb().size.length() < min_size:
			continue
		parts.append([mi.mesh, _rel_xform(mi, root)])
	root.free()
	return parts


func _emit_parts(parts: Array, xforms: Array[Transform3D], nm: String, vis_end: float) -> void:
	if xforms.is_empty():
		return
	for pi in parts.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = parts[pi][0]
		mm.instance_count = xforms.size()
		var local: Transform3D = parts[pi][1]
		for k in xforms.size():
			mm.set_instance_transform(k, xforms[k] * local)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d" % [nm, pi]
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = vis_end * float((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("view_scale"))
		mmi.visibility_range_end_margin = 10.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mmi)


func _clear_at(pos: Vector3) -> bool:
	if not branches.is_empty() and _on_branch(pos, 6.0):
		return false   # the poles / props of the main verge stand back from a side road's mouth
	for z in clear_zones:
		if Vector2(pos.x - (z[0] as Vector3).x, pos.z - (z[0] as Vector3).z).length() < float(z[1]):
			return false
	return true


func _build_roadside() -> void:
	var span := _end_s - 20.0
	if span <= 0.0:
		return
	# electricity poles (one assembled preset of the kit; bolts / nails too small to see are dropped) + sagging lines
	var pole := _model_parts(RS + "modular_electricity_poles/modular_electricity_poles_1k.gltf", 0.12, "preset_02_")
	var base := Transform3D.IDENTITY
	if not pole.is_empty():
		# the preset stands at x -4.5 in the kit: bring its foot to the origin
		var foot := (pole[0][1] as Transform3D).origin
		for pp in pole:
			if String((pp[0] as Mesh).resource_name).contains("pole") or (pp[0] as Mesh).get_aabb().size.y > 4.0:
				foot = (pp[1] as Transform3D).origin
				break
		base = Transform3D(Basis.IDENTITY, Vector3(-foot.x, 0.0, -foot.z))
	var tops: Array[Vector3] = []
	var dress_chunks := int(ceil(span / DRESS_CHUNK))
	for c in dress_chunks:
		var s0 := float(c) * DRESS_CHUNK
		var s1 := minf(s0 + DRESS_CHUNK, span)
		var pole_x: Array[Transform3D] = []
		var s := ceilf(s0 / POLE_EVERY) * POLE_EVERY + 8.0
		while s < s1:
			var i := int(s)
			var t := _tangent(i)
			var p: Vector3 = _route[i] + _left(t) * (ROAD_HALF + 2.2) * POLE_SIDE
			p.y = GROUND_Y
			if _clear_at(p):
				var yaw := atan2(t.x, t.z) + _rng.randf_range(-0.05, 0.05)
				var lean := Basis(t.normalized(), _rng.randf_range(-0.04, 0.04))   # old poles lean a little
				var xf := Transform3D(lean * Basis(Vector3.UP, yaw), p) * base
				pole_x.append(xf)
				tops.append(p + Vector3(0, 5.6, 0))
			s += POLE_EVERY
		if not pole.is_empty():
			_emit_parts(pole, pole_x, "Pole%d" % c, 170.0)
		# undergrowth in the tree lines, litter on the verges
		for d in DRESS:
			var parts := _model_parts(RS + String(d[0]), 0.0)
			if parts.is_empty():
				continue
			var xs: Array[Transform3D] = []
			var n := int(floor(float(d[1]) * (s1 - s0) / DRESS_CHUNK + _rng.randf()))
			for k in n:
				var ss := _rng.randf_range(s0, s1)
				var i := int(ss)
				var side := 1.0 if _rng.randf() < 0.5 else -1.0
				var off := _rng.randf_range(ROAD_HALF + 0.6, ROAD_HALF + 2.6) if String(d[2]) == "verge" else _rng.randf_range(SHOULDER + 0.5, SHOULDER + 9.0)
				var p: Vector3 = _route[i] + _left(_tangent(i)) * off * side
				p.y = GROUND_Y
				if not _clear_at(p):
					continue
				var sc := _rng.randf_range(float(d[3]), float(d[4]))
				var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * sc)
				if String(d[0]).begins_with("can_") or String(d[0]).contains("bottle"):
					b = Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5)   # lying on its side
					p.y += 0.05
				xs.append(Transform3D(b, p))
			_emit_parts(parts, xs, "Dress%d_%s" % [c, String(d[0]).get_slice("/", 0)], 60.0 if String(d[2]) == "verge" else 90.0)
	_build_wires(tops)


## Two sagging lines between neighbouring poles (catenary, 0.9 m sag), thin dark tubes, one mesh.
func _build_wires(tops: Array[Vector3]) -> void:
	if tops.size() < 2:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 0.009
	for k in tops.size() - 1:
		var a := tops[k]
		var b := tops[k + 1]
		if a.distance_to(b) > POLE_EVERY * 1.6:
			continue   # a gap (the station clearing): no line across it
		var across := (b - a).cross(Vector3.UP).normalized()
		for lateral in [-0.45, 0.45]:
			var prev := Vector3.ZERO
			for j in 17:
				var t := float(j) / 16.0
				var p: Vector3 = a.lerp(b, t) + across * float(lateral)
				p.y -= 0.9 * 4.0 * t * (1.0 - t)
				if j > 0:
					var dir: Vector3 = (p - prev).normalized()
					var u: Vector3 = dir.cross(Vector3.UP).normalized() * r
					var v := Vector3.UP * r
					for q in [[prev - u, prev + u, p + u, p - u], [prev - v, prev + v, p + v, p - v]]:
						st.add_vertex(q[0]); st.add_vertex(q[1]); st.add_vertex(q[2])
						st.add_vertex(q[0]); st.add_vertex(q[2]); st.add_vertex(q[3])
				prev = p
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "PowerLines"
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.03, 0.03, 0.03)
	mat.roughness = 0.4
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---- [20 Nov] side roads ---------------------------------------------------------------------------------------------

func _grid_add(p: Vector3, tag: int) -> void:
	var c := Vector2i(floori(p.x / GRID_M), floori(p.z / GRID_M))
	if not _road_grid.has(c):
		_road_grid[c] = []
	(_road_grid[c] as Array).append(Vector3(p.x, float(tag), p.z))   # y carries which road: -1 main, else branch index


func _build_road_grid() -> void:
	_road_grid.clear()
	if branches.is_empty():
		return
	for i in range(0, int(_end_s), 2):
		_grid_add(_route[i], -1)
	for bi in branches.size():
		var pts: PackedVector3Array = branches[bi]
		for i in range(0, pts.size(), 2):
			_grid_add(pts[i], bi)


## Any road (main or side) within r of pos (XZ).
func _on_road(pos: Vector3, r: float, only_branches: bool = false) -> bool:
	var c := Vector2i(floori(pos.x / GRID_M), floori(pos.z / GRID_M))
	var reach := int(ceil(r / GRID_M))
	var r2 := r * r
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			var cell: Variant = _road_grid.get(Vector2i(c.x + dx, c.y + dz))
			if cell == null:
				continue
			for q: Vector3 in cell:
				if only_branches and q.y < 0.0:
					continue
				var ddx := q.x - pos.x
				var ddz := q.z - pos.z
				if ddx * ddx + ddz * ddz < r2:
					return true
	return false


func _on_branch(pos: Vector3, r: float) -> bool:
	return _on_road(pos, r, true)


func _on_main(pos: Vector3, r: float) -> bool:
	var c := Vector2i(floori(pos.x / GRID_M), floori(pos.z / GRID_M))
	var reach := int(ceil(r / GRID_M))
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			var cell: Variant = _road_grid.get(Vector2i(c.x + dx, c.y + dz))
			if cell == null:
				continue
			for q: Vector3 in cell:
				if q.y < 0.0 and Vector2(q.x - pos.x, q.z - pos.z).length() < r:
					return true
	return false


## A side road: a little narrower than the main road, laid 1 cm under it so where they overlap (the fork, the merge)
## the main road's asphalt and lines win; its verges sit under both asphalts.
func _build_branch_ribbon(pts: PackedVector3Array, bi: int) -> void:
	if pts.size() < 4:
		return
	var half := ROAD_HALF * 0.85
	var road := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shoulder := SurfaceTool.new()
	shoulder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 2
	var n := (pts.size() - 1) / step
	for k in n:
		var i0 := k * step
		var i1 := mini((k + 1) * step, pts.size() - 1)
		var c0 := pts[i0]
		var c1 := pts[i1]
		var l0 := _left(_ptangent(pts, i0))
		var l1 := _left(_ptangent(pts, i1))
		var v0 := float(i0) / 6.0
		var v1 := float(i1) / 6.0
		var s := half + (SHOULDER - ROAD_HALF)
		_quad(road, c0 + l0 * half, c0 - l0 * half, c1 - l1 * half, c1 + l1 * half, ROAD_Y - 0.012, Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1))
		_quad(shoulder, c0 + l0 * s, c0 + l0 * half, c1 + l1 * half, c1 + l1 * s, ROAD_Y - 0.065, Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1))
		_quad(shoulder, c0 - l0 * half, c0 - l0 * s, c1 - l1 * s, c1 - l1 * half, ROAD_Y - 0.065, Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1))
	var rm := MeshInstance3D.new()
	rm.name = "SideRoadAsphalt_%d" % bi
	rm.mesh = road.commit()
	rm.material_override = _asphalt_material()
	rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rm)
	var sm := MeshInstance3D.new()
	sm.name = "SideRoadShoulder_%d" % bi
	sm.mesh = shoulder.commit()
	sm.material_override = _dirt_material()
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sm)
	_build_branch_posts(pts, half, bi)


## White reflector posts along both edges of a side road's first and last 70 m: at night the headlights only show the
## split if something catches them (playtest 20 Nov: the forks could not be seen, so nobody knew where to steer).
func _build_branch_posts(pts: PackedVector3Array, half: float, bi: int) -> void:
	var xf: Array[Transform3D] = []
	var n := pts.size()
	var idx: Array[int] = []
	for i in range(10, mini(70, n - 1), 6):
		idx.append(i)
	for i in range(maxi(n - 70, 70), n - 10, 6):
		idx.append(i)
	for i in idx:
		var l := _left(_ptangent(pts, i))
		for sd: float in [1.0, -1.0]:
			var p := pts[i] + l * (half + 0.9) * sd
			if _on_main(p, ROAD_HALF + 0.8):
				continue   # the inner edge at the mouth lies on the main road itself
			xf.append(Transform3D(Basis.IDENTITY, Vector3(p.x, ROAD_Y + 0.45, p.z)))
	if xf.is_empty():
		return
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.9, 0.12)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.84, 0.8)
	m.emission_enabled = true
	m.emission = Color(0.9, 0.85, 0.75)
	m.emission_energy_multiplier = 0.18   # a reflector's glint, readable in the dark without lighting anything
	m.roughness = 0.6
	bm.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = xf.size()
	for k in xf.size():
		mm.set_instance_transform(k, xf[k])
	var inst := MultiMeshInstance3D.new()
	inst.name = "SideRoadPosts_%d" % bi
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)


func _ptangent(pts: PackedVector3Array, i: int) -> Vector3:
	var a := pts[maxi(i - 1, 0)]
	var b := pts[mini(i + 1, pts.size() - 1)]
	var t := Vector3(b.x - a.x, 0.0, b.z - a.z)
	return t.normalized() if t.length() > 0.0001 else Vector3(1, 0, 0)


## Forest along a side road (both sides, a bit thinner than the main road's; the space between the two roads is
## filled from both). Chunk names are offset so they never clash with the main road's.
func _scatter_branch(pts: PackedVector3Array, bi: int) -> void:
	if _tree_parts.is_empty() or pts.size() < 20:
		return
	var total := float(pts.size() - 1)
	var chunks := int(ceil(total / CHUNK_M))
	for c in chunks:
		var s0 := float(c) * CHUNK_M
		var s1 := minf(s0 + CHUNK_M, total)
		var per_type: Array = []
		for t in _tree_parts.size():
			per_type.append([])
		for k in 60:
			var i := clampi(int(_rng.randf_range(s0, s1)), 0, pts.size() - 1)
			var side := 1.0 if _rng.randf() < 0.5 else -1.0
			var band := _rng.randf()
			var off: float
			if band < 0.4:
				off = _rng.randf_range(SHOULDER + 1.0, SHOULDER + 7.0)
			elif band < 0.8:
				off = _rng.randf_range(SHOULDER + 7.0, SHOULDER + 24.0)
			else:
				off = _rng.randf_range(SHOULDER + 24.0, SHOULDER + 60.0)
			var pos := pts[i] + _left(_ptangent(pts, i)) * off * side
			if _on_road(pos, ROAD_CLEAR) or not _clear_zone_ok(pos):
				continue
			var ti := _rng.randi() % _tree_parts.size()
			per_type[ti].append([pos, ti])
		for ti in _tree_parts.size():
			if not (per_type[ti] as Array).is_empty():
				_emit_chunk(ti, per_type[ti], 1000 + bi * 100 + c)


func _clear_zone_ok(pos: Vector3) -> bool:
	for z in clear_zones:
		if Vector2(pos.x - (z[0] as Vector3).x, pos.z - (z[0] as Vector3).z).length() < float(z[1]):
			return false
	return true
