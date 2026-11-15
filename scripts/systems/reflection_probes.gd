extends RefCounted
## ReflectionProbes: a few box-projected probes over a house so glass, tiles, varnished wood and wet floors reflect the
## room they are in instead of the sky. Cheap: each probe renders its six faces once (UPDATE_ONCE), never again.
## Only on the sharp looks (PSX "Light" / "Minimal" = High / Ultra): on the strong PS1 look nothing is glossy enough to
## show them, and the weakest phones keep the memory. Ambient is left to the baked light (AMBIENT_DISABLED).
##   ReflectionProbes.place(parent, floor_points)   # world-space floor cells, e.g. a house flood-fill

const CELL := 5.5          # one probe per ~5.5 m square of floor on each level
const LEVEL_H := 2.6       # floor-to-floor height used to split the cells into levels
const MIN_POINTS := 18     # ignore tiny pockets (a cupboard, the stair ramp)
const MAX_PC := 10
const MAX_MOBILE := 5
const SETTLE := 2.5        # seconds after the house is built before the probes capture it


static func enabled() -> bool:
	# real reflections are an Ultra-only luxury (developer: phones and lower tiers use cheap wet gloss instead)
	if OS.has_feature("mobile") or RenderingServer.get_current_rendering_method() != "forward_plus":
		return false
	var gs := load("res://scripts/systems/graphics_settings.gd") as GDScript
	return int(gs.call("current_tier")) >= 3


static func place(parent: Node3D, floor_points: Array[Vector3]) -> int:
	if parent == null or floor_points.is_empty() or not enabled():
		return 0
	var mobile: bool = bool((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("is_mobile"))
	var y0 := INF
	for p in floor_points:
		y0 = minf(y0, p.y)
	# bucket the floor cells: level x grid square
	var groups := {}
	for p in floor_points:
		var key := Vector3i(floori(p.x / CELL), floori((p.y - y0 + 0.4) / LEVEL_H), floori(p.z / CELL))
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(p)
	var boxes: Array = []
	for key in groups:
		var pts: Array = groups[key]
		if pts.size() < MIN_POINTS:
			continue
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for p: Vector3 in pts:
			lo = lo.min(p)
			hi = hi.max(p)
		boxes.append({"n": pts.size(), "lo": lo, "hi": hi})
	boxes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.n) > int(b.n))
	boxes.resize(mini(boxes.size(), MAX_MOBILE if mobile else MAX_PC))
	var cfgs: Array = []
	for b: Dictionary in boxes:
		var lo: Vector3 = b.lo
		var hi: Vector3 = b.hi
		cfgs.append({"size": Vector3(maxf(hi.x - lo.x + 1.2, 2.0), 2.8, maxf(hi.z - lo.z + 1.2, 2.0)),
			"pos": parent.to_local(Vector3((lo.x + hi.x) * 0.5, lo.y + 1.35, (lo.z + hi.z) * 0.5))})
	if cfgs.is_empty():
		return 0
	# created (and so captured) only once the house has settled - and only then, so nothing is ever left orphaned
	# by a scene change in between; the house is moved, never rotated or scaled
	parent.get_tree().create_timer(SETTLE).timeout.connect(func() -> void:
		if not is_instance_valid(parent) or not parent.is_inside_tree():
			return
		for k in cfgs.size():
			var rp := ReflectionProbe.new()
			rp.name = "RoomProbe%d" % k
			rp.update_mode = ReflectionProbe.UPDATE_ONCE
			rp.box_projection = true
			rp.interior = true
			rp.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
			rp.intensity = 0.65
			rp.blend_distance = 0.6
			rp.size = cfgs[k].size
			rp.max_distance = 0.0
			rp.position = cfgs[k].pos
			parent.add_child(rp))
	return cfgs.size()
