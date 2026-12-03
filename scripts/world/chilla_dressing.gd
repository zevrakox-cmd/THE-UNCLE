extends Node3D
## Chilla art layer (P2-04): diyas (brass oil lamps with a small flicker), knotted red-and-black threads on door frames and
## window bars, a folded taweez by the front door and a string of prayer beads in the bedroom. All of it is procedural
## (primitive meshes and the small materials in assets/chilla/), built at runtime; nothing here touches house.tscn.
##   ChillaDressing.attach(house_root)   # once, after SetDressing.apply (see the report for the call site)
## Mechanic API (P2-05):
##   get_lamps(room) / get_knots(room)   # Diya / Knot nodes in that room id
##   signals lamp_snuffed(room) and knot_cut(room)
##   Diya.snuff() and Knot.cut(): return true once, then false (no double signal)
## Room ids match ambience_beds.gd: kitchen, hall, upstairs, bedroom, bathroom, cellar.
## Phones: lamps are OmniLight3D with shadows off, so LightBudget counts and budgets them like any other lamp. They are not
## in "light_budget_keep". Low tier flickers every other frame. Reduce Flashing cuts the flicker depth to 0.05.
## The chilla props are respectful devotional objects: no text, no script, no mocking of prayer or faith.

signal lamp_snuffed(room: StringName)
signal knot_cut(room: StringName)

const Slice := preload("res://scripts/systems/load_slice.gd")
const SELF_PATH := "res://scripts/world/chilla_dressing.gd"
const ASSETS := "res://assets/chilla/"
const NODE_NAME := "ChillaDressing"
const LOW_TIER := 0
const FLICKER_DEPTH := 0.18
const FLICKER_DEPTH_CALM := 0.05
## Physics ticks the placements wait for house and cellar colliders before a spec is reported as skipped.
const WAIT_TICKS := 120

## World-space anchors, the same frame as set_dressing.gd. Each spec is placed by a raycast on the real surface; a
## spec whose ray finds nothing goes into "skipped" instead of floating in the air.
const LAMPS := [
	{"room": "kitchen", "near": Vector3(7.6, 1.3, -10.2)},
	{"room": "hall", "near": Vector3(3.2, 1.05, -7.0)},
	{"room": "upstairs", "near": Vector3(5.4, 4.3, -9.5)},
	{"room": "bedroom", "near": Vector3(0.8, 3.7, -2.2)},
	{"room": "bathroom", "near": Vector3(1.6, 2.9, -10.2)},
	{"room": "cellar", "near": Vector3(2.6, -1.8, -23.9)},
]
## "near" sits on the frame or bar; "dir" points into the wall the thread is tied to.
const KNOTS := [
	{"room": "hall", "near": Vector3(3.0, 1.4, -5.8), "dir": Vector3(0, 0, -1)},
	{"room": "kitchen", "near": Vector3(6.2, 1.4, -7.5), "dir": Vector3(0, 0, 1)},
	{"room": "bedroom", "near": Vector3(0.9, 4.3, -4.2), "dir": Vector3(1, 0, 0)},
	{"room": "bathroom", "near": Vector3(1.4, 2.4, -9.5), "dir": Vector3(0, 0, 1)},
]
const TAWEEZ := {"room": "hall", "near": Vector3(2.4, 1.6, -5.2), "dir": Vector3(0, 0, 1)}
const BEADS := {"room": "bedroom", "near": Vector3(0.3, 3.7, -3.0)}
const BEAD_COUNT := 33

var _lamps: Dictionary = {}     # room (String) -> Array of Diya
var _knots: Dictionary = {}     # room (String) -> Array of Knot
var _mats: Dictionary = {}
var _skipped := PackedStringArray()
var _n_lamps := 0
var _n_knots := 0
var _n_extra := 0               # taweez and beads, for the [Chilla] line
var _low := false
var _depth := FLICKER_DEPTH


## Adds the dressing under house_root once; a second call returns the node that is already there.
static func attach(house_root: Node) -> Node:
	if house_root == null:
		return null
	var existing := house_root.get_node_or_null(NODE_NAME)
	if existing != null:
		return existing
	var d := (load(SELF_PATH) as GDScript).new() as Node3D
	d.name = NODE_NAME
	house_root.add_child(d)
	return d


func get_lamps(room: StringName) -> Array:
	return (_lamps.get(String(room), []) as Array).duplicate()


func get_knots(room: StringName) -> Array:
	return (_knots.get(String(room), []) as Array).duplicate()


func _ready() -> void:
	# Under the loading screen: the loader waits for this group, and the work is spread over frames (load_slice.gd).
	add_to_group("load_pending")
	_build()


func _build() -> void:
	var tree := get_tree()
	_mats = _make_materials()
	_low = _low_tier()
	_depth = _flicker_depth()
	# A body added this frame reaches the physics space only on the next physics step, and the house and cellar
	# colliders are still being built. So each placement is retried on later physics ticks; one that still finds no
	# surface after WAIT_TICKS goes into "skipped" instead of being dropped on the first miss.
	var jobs: Array = []
	for spec in LAMPS:
		jobs.append(["diya " + spec["room"], _place_lamp.bind(spec)])
	for spec in KNOTS:
		jobs.append(["knot " + spec["room"], _place_knot.bind(spec)])
	jobs.append(["taweez", _place_taweez])
	jobs.append(["prayer beads", _place_beads])
	for _tick in WAIT_TICKS:
		await tree.physics_frame
		if not is_inside_tree():
			return
		var pending: Array = []
		for job in jobs:
			await Slice.step(tree)
			if not is_inside_tree():
				return
			if not (job[1] as Callable).call():
				pending.append(job)
		jobs = pending
		if jobs.is_empty():
			break
	for job in jobs:
		_skipped.append(job[0])
	remove_from_group("load_pending")
	set_meta("setup_done", true)
	print("[Chilla] lamps %d/%d knots %d/%d taweez+beads %d/2 skipped %s" % [_n_lamps, LAMPS.size(), _n_knots, KNOTS.size(), _n_extra, str(_skipped)])


func _space() -> PhysicsDirectSpaceState3D:
	return get_world_3d().direct_space_state


func _place_lamp(spec: Dictionary) -> bool:
	var hit := _ray_up(_space(), spec["near"])
	if hit.is_empty():
		return false
	var d := Diya.new()
	add_child(d)
	d.setup(self, spec["room"], _low, _depth, _mats)
	d.global_position = (hit["position"] as Vector3) + Vector3(0, 0.002, 0)
	_add(_lamps, spec["room"], d)
	_n_lamps += 1
	return true


func _place_knot(spec: Dictionary) -> bool:
	var pl := _wall_point(_space(), spec["near"], spec["dir"])
	if pl.is_empty():
		return false
	var k := Knot.new()
	add_child(k)
	k.setup(self, spec["room"], _mats)
	_face(k, pl)
	_add(_knots, spec["room"], k)
	_n_knots += 1
	return true


func _place_taweez() -> bool:
	var pl := _wall_point(_space(), TAWEEZ["near"], TAWEEZ["dir"])
	if pl.is_empty():
		return false
	var t := Node3D.new()
	t.name = "Taweez"
	add_child(t)
	var cord := Parts.cyl(0.0018, 0.04, _mats.thread_red)
	cord.position = Vector3(0, 0.018, 0.006)
	t.add_child(cord)
	var pouch := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.026, 0.034, 0.007)
	pouch.mesh = bm
	pouch.material_override = _mats.cloth
	pouch.position = Vector3(0, -0.014, 0.0065)
	t.add_child(pouch)
	_face(t, pl)
	_n_extra += 1
	return true


func _place_beads() -> bool:
	var pl := _ray_up(_space(), BEADS["near"])
	if pl.is_empty():
		return false
	var sm := SphereMesh.new()
	sm.radius = 0.0075
	sm.height = 0.015
	sm.radial_segments = 6
	sm.rings = 3
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sm
	mm.instance_count = BEAD_COUNT
	for i in BEAD_COUNT:
		var a := TAU * float(i) / float(BEAD_COUNT)
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(cos(a) * 0.045, 0.0075, sin(a) * 0.045)))
	var inst := MultiMeshInstance3D.new()
	inst.name = "PrayerBeads"
	inst.multimesh = mm
	inst.material_override = _mats.bead
	add_child(inst)
	inst.global_position = (pl["position"] as Vector3) + Vector3(0, 0.002, 0)
	inst.rotation.y = randf() * TAU
	_n_extra += 1
	return true


## Lays a node's local +Z along the wall normal, with local +Y up, at the hit point.
func _face(n: Node3D, hit: Dictionary) -> void:
	var nrm := (hit["normal"] as Vector3).normalized()
	var tangent := Vector3.UP.cross(nrm).normalized()
	var up := nrm.cross(tangent)
	n.global_transform = Transform3D(Basis(tangent, up, nrm), (hit["position"] as Vector3) + nrm * 0.006)


func _low_tier() -> bool:
	var gs := load("res://scripts/systems/graphics_settings.gd") as GDScript
	return gs != null and int(gs.call("current_tier")) == LOW_TIER


func _flicker_depth() -> float:
	var a11y := get_node_or_null("/root/A11y")
	if a11y != null and bool(a11y.get("reduce_flashing")):
		return FLICKER_DEPTH_CALM
	return FLICKER_DEPTH


static func _make_materials() -> Dictionary:
	return {
		"brass": _mat("brass.tres", Color(0.72, 0.52, 0.22), 0.35, 0.8),
		"flame": _mat("flame.tres", Color(1.0, 0.6, 0.2), 0.6, 0.0, 2.5),
		"thread_red": _mat("thread_red.tres", Color(0.55, 0.04, 0.04), 0.85),
		"thread_black": _mat("thread_black.tres", Color(0.06, 0.05, 0.05), 0.8),
		"cloth": _mat("cloth.tres", Color(0.22, 0.3, 0.22), 0.9),
		"bead": _mat("bead.tres", Color(0.35, 0.22, 0.12), 0.45),
	}


static func _mat(file: String, albedo: Color, rough: float, metal: float = 0.0, emit: float = 0.0) -> StandardMaterial3D:
	var m := load(ASSETS + file) as StandardMaterial3D
	if m != null:
		return m
	m = StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = albedo
		m.emission_energy_multiplier = emit
	return m


## Shared primitive builders, used by the outer script and by the inner Diya and Knot classes.
class Parts extends RefCounted:
	static func cyl(radius: float, height: float, mat: Material) -> MeshInstance3D:
		var cm := CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = height
		cm.radial_segments = 6
		cm.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = mat
		return mi

	static func ball(radius: float, mat: Material, at: Vector3) -> MeshInstance3D:
		var sm := SphereMesh.new()
		sm.radius = radius
		sm.height = radius * 2.0
		sm.radial_segments = 8
		sm.rings = 4
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = mat
		mi.position = at
		return mi


static func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	if space == null:
		return {}
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


static func _ray_up(space: PhysicsDirectSpaceState3D, near: Vector3) -> Dictionary:
	var hit := _ray(space, near + Vector3(0, 0.6, 0), near - Vector3(0, 1.2, 0))
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.85:
		return {}
	return hit


static func _wall_point(space: PhysicsDirectSpaceState3D, near: Vector3, dir: Vector3) -> Dictionary:
	var d := dir.normalized()
	var hit := _ray(space, near - d * 0.4, near + d * 0.6)
	if hit.is_empty() or absf((hit["normal"] as Vector3).y) > 0.5:
		return {}
	return hit


static func _add(dict: Dictionary, room: StringName, node: Node) -> void:
	var key := String(room)
	if not dict.has(key):
		dict[key] = []
	(dict[key] as Array).append(node)


## One diya: a brass bowl, a flame and a small warm OmniLight3D with a flicker. snuff() puts it out.
class Diya extends Node3D:
	var room: StringName = &""
	var lit := true
	var _dressing: Node = null
	var _light: OmniLight3D = null
	var _flame: MeshInstance3D = null
	var _base := 1.1
	var _depth := 0.18
	var _low := false
	var _seed := 0.0

	func setup(dressing: Node, room_id: StringName, low: bool, depth: float, mats: Dictionary) -> void:
		_dressing = dressing
		room = room_id
		_low = low
		_depth = depth
		_seed = randf() * 100.0
		var bowl := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.04
		bm.bottom_radius = 0.022
		bm.height = 0.035
		bm.radial_segments = 8
		bm.rings = 1
		bowl.mesh = bm
		bowl.material_override = mats.brass
		bowl.position = Vector3(0, 0.0175, 0)
		add_child(bowl)
		_flame = Parts.ball(0.012, mats.flame, Vector3(0, 0.048, 0))
		add_child(_flame)
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.62, 0.28)
		_light.omni_range = 2.2
		_light.light_energy = _base
		_light.shadow_enabled = false
		_light.position = Vector3(0, 0.07, 0)
		add_child(_light)

	func _process(_delta: float) -> void:
		if not lit:
			return
		if _low and Engine.get_process_frames() % 2 == 1:
			return
		var t := Time.get_ticks_msec() * 0.001
		var wobble := sin(t * 7.3 + _seed) * sin(t * 2.9 + _seed * 1.7)
		_light.light_energy = _base * (1.0 - _depth * (0.5 + 0.5 * wobble))
		_flame.scale.y = 1.0 + 0.15 * wobble * (_depth / FLICKER_DEPTH)

	## Puts the lamp out. Returns false if it was already out.
	func snuff() -> bool:
		if not lit:
			return false
		lit = false
		_light.visible = false
		_flame.visible = false
		if is_instance_valid(_dressing):
			_dressing.emit_signal("lamp_snuffed", room)
		return true


## One knotted thread: a red band tied with three black knots, the two tails hanging below. cut() snaps the right half
## and lets the tails sag.
class Knot extends Node3D:
	var room: StringName = &""
	var is_cut := false
	var _dressing: Node = null
	var _right: MeshInstance3D = null
	var _tails: Node3D = null

	func setup(dressing: Node, room_id: StringName, mats: Dictionary) -> void:
		_dressing = dressing
		room = room_id
		var left := Parts.cyl(0.0045, 0.13, mats.thread_red)
		left.rotation_degrees.z = 90.0
		left.position = Vector3(-0.065, 0, 0.006)
		add_child(left)
		_right = Parts.cyl(0.0045, 0.13, mats.thread_red)
		_right.rotation_degrees.z = 90.0
		_right.position = Vector3(0.065, 0, 0.006)
		add_child(_right)
		add_child(Parts.ball(0.007, mats.thread_black, Vector3(0, 0, 0.008)))
		add_child(Parts.ball(0.006, mats.thread_black, Vector3(-0.03, 0, 0.008)))
		add_child(Parts.ball(0.006, mats.thread_black, Vector3(0.03, 0, 0.008)))
		_tails = Node3D.new()
		_tails.position = Vector3(0, 0, 0.006)
		add_child(_tails)
		for x in [-0.01, 0.01]:
			var tail := Parts.cyl(0.0025, 0.11, mats.thread_red)
			tail.position = Vector3(x, -0.055, 0)
			_tails.add_child(tail)

	## Cuts the thread. Returns false if it was already cut.
	func cut() -> bool:
		if is_cut:
			return false
		is_cut = true
		_right.visible = false
		_tails.rotation_degrees.z = -35.0
		if is_instance_valid(_dressing):
			_dressing.emit_signal("knot_cut", room)
		return true
