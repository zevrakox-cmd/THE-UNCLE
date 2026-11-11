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
const VIS_END := 230.0
const GROUND_Y := 0.10
const ROAD_Y := 0.20

var _route: PackedVector3Array
var _end_s: float = 0.0
var _tree_parts: Array = []   # [{mesh, xform, height}] per tree type
var _rng := RandomNumberGenerator.new()


## route: dense (1 m) samples, local space. end_s: arc length (m) at which the jungle ends and the colony's own road takes over.
func build(route: PackedVector3Array, end_s: float) -> void:
	_route = route
	_end_s = minf(end_s, float(route.size() - 1))
	_rng.seed = 7731
	_build_ribbons()
	_build_ground()
	_load_tree_parts()
	_scatter()
	_add_sign()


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
		_quad(road, c0 + l0 * ROAD_HALF, c0 - l0 * ROAD_HALF, c1 - l1 * ROAD_HALF, c1 + l1 * ROAD_HALF, ROAD_Y, Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1))
		# shoulders on both sides (dirt, slightly lower)
		_quad(shoulder, c0 + l0 * SHOULDER, c0 + l0 * ROAD_HALF, c1 + l1 * ROAD_HALF, c1 + l1 * SHOULDER, ROAD_Y - 0.05, Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1))
		_quad(shoulder, c0 - l0 * ROAD_HALF, c0 - l0 * SHOULDER, c1 - l1 * SHOULDER, c1 - l1 * ROAD_HALF, ROAD_Y - 0.05, Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1))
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
	mi.position = Vector3((minv.x + maxv.x) * 0.5, GROUND_Y, (minv.z + maxv.z) * 0.5 + 60.0)
	add_child(mi)


func _load_tree_parts() -> void:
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
			var parts: Array = [{"mesh": mi.mesh, "xform": xf}]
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
	var inst := MultiMeshInstance3D.new()
	inst.name = "Forest_%d_%d" % [chunk_i, ti]
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.visibility_range_end = VIS_END
	inst.visibility_range_end_margin = 20.0
	inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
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
	lab.text = "GULSHAN ENCLAVE\n1 km"
	lab.font_size = 44
	lab.pixel_size = 0.0085
	lab.modulate = Color(0.9, 0.92, 0.88)
	lab.outline_size = 0
	lab.double_sided = false
	lab.position = board.position - t * 0.06
	lab.basis = Basis.looking_at(t, Vector3.UP)
	add_child(lab)
