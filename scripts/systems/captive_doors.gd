extends Node
## CaptiveDoors: real hinged doors in the captive house's doorways (the asset pack's house came with almost none).
## Every inner doorway that is really a doorway (two jambs, a lintel lower than the ceiling either side, a flat floor
## through it) gets the supplied wooden door leaf (door_wood_01.glb, hinge at its edge) as a HouseDoor: open / close with
## E, hinge swing, real door sounds, a solid leaf while closed (player + Chacha), see-through never.
##   - Chacha opens closed doors in his way (guest_navigation.gd) - you HEAR him coming through the house.
##   - Close a door behind you and he loses sight of you; he still knows the house.
##   - Some doors start closed (a new mix every game): the house has to be explored, room by room.
## The swing side is the one with free space (no furniture / wall in the leaf's arc). Doorways near the stair
## barriers, the gate, the wake-up spot and the secret room's bookcase are left alone.

const LEAF := "res://assets/models/doors/door_wood_01.glb"
const LEAF_W := 1.635
const LEAF_H := 2.537
const CLOSED_SHARE := 1.0   # developer, 16 Nov: every door starts closed

var doors: Array[Node] = []
var stats := {"cells": 0, "sides": 0, "width": 0, "jamb17": 0, "ahead": 0, "lintel": 0, "floor": 0, "ok": 0, "swing": 0}


func build(house: Node3D, cells: Array, skip_keys: Dictionary, keep_clear: Array, rng: RandomNumberGenerator, world_aabb: AABB) -> int:
	name = "CaptiveDoors"
	if not ResourceLoader.exists(LEAF) or cells.is_empty():
		return 0
	var space := house.get_world_3d().direct_space_state
	var placed: Array[Vector3] = []
	for c in cells:
		var v: Vector3 = c
		if skip_keys.has(Vector3i(roundi(v.x / 0.6), roundi(v.z / 0.6), roundi(v.y / 2.0))):
			continue   # a roomy cell (open floor) is never a doorway
		if not world_aabb.grow(-0.3).has_point(Vector3(v.x, world_aabb.get_center().y, v.z)):
			continue
		var bad := false
		for k in keep_clear:
			if v.distance_to(k) < 2.5:
				bad = true
		if bad:
			continue
		stats.cells += 1
		var d := _doorway_at(space, v)
		if d.is_empty():
			continue
		var mid: Vector3 = d.mid
		var dup := false
		for p in placed:
			if p.distance_to(mid) < 1.3:
				dup = true
		if dup:
			continue
		if _make_door(house, space, d, rng):
			placed.append(mid)
	print("[CaptiveDoors] %d doors  %s" % [doors.size(), str(stats)])
	return doors.size()


## A doorway through cell v: walls both sides within 0.75 m at 1.0 m and 1.7 m, open ahead / behind, a lintel at least
## 0.2 m lower than the ceiling of the rooms either side, a level floor through it.
func _doorway_at(space: PhysicsDirectSpaceState3D, v: Vector3) -> Dictionary:
	for axis in [Vector3.RIGHT, Vector3.BACK]:
		var side: Vector3 = Vector3.BACK if axis == Vector3.RIGHT else Vector3.RIGHT
		var o := v + Vector3(0, 1.0, 0)
		var d1 := probe(space, o, side, 1.1, 0.09, axis)
		var d2 := probe(space, o, -side, 1.1, 0.09, axis)
		if d1 < 0.0 or d2 < 0.0:
			stats.sides += 1
			continue
		var a: Vector3 = o + side * d1
		var b: Vector3 = o - side * d2
		var w := a.distance_to(b)
		if w < 0.72 or w > 1.75:
			stats.width += 1
			continue
		var o2 := v + Vector3(0, 1.7, 0)
		if probe(space, o2, side, 1.2, 0.09, axis) < 0.0 or probe(space, o2, -side, 1.2, 0.09, axis) < 0.0:
			stats.jamb17 += 1
			continue
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + axis * 1.0, 1)).is_empty() \
				or not space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o - axis * 1.0, 1)).is_empty():
			stats.ahead += 1
			continue
		var mid := (a + b) * 0.5
		mid.y = v.y
		var lintel := _up(space, mid, axis)
		var room1 := _up(space, mid + axis * 1.0, axis)
		var room2 := _up(space, mid - axis * 1.0, axis)
		if lintel > 2.5 or lintel < 1.95 or minf(room1, room2) < lintel + 0.2:
			stats.lintel += 1
			continue
		# level floor through the doorway (no stair)
		var f1 := _floor(space, mid + axis * 0.7)
		var f2 := _floor(space, mid - axis * 0.7)
		if is_nan(f1) or is_nan(f2) or absf(f1 - v.y) > 0.12 or absf(f2 - v.y) > 0.12:
			stats.floor += 1
			continue
		stats.ok += 1
		return {"mid": mid, "axis": axis, "side": (a - b).normalized(), "w": w, "h": lintel}
	return {}


func _up(space: PhysicsDirectSpaceState3D, p: Vector3, axis: Vector3) -> float:
	var o := p + Vector3(0, 1.5, 0)
	var d := probe(space, o, Vector3.UP, 2.5, 0.09, axis)
	return (1.5 + d) if d >= 0.0 else 9.0


## Distance along `dir` to the first solid (layer 1), by stepping a small sphere: the house's walls are open-ended
## planes, so a ray running along a wall slips past its end (the door jamb). -1 when nothing within `maxd`.
static func probe(space: PhysicsDirectSpaceState3D, from: Vector3, dir: Vector3, maxd: float, step := 0.09, span := Vector3.ZERO) -> float:
	# `span`: a horizontal axis across the wall. The doorway cells sit INSIDE the hollow wall's thickness, so the
	# probe is a thin plate 0.8 m long across it - it touches the wall faces as soon as it reaches the jamb.
	var q := PhysicsShapeQueryParameters3D.new()
	var basis := Basis.IDENTITY
	if span != Vector3.ZERO:
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.05, 0.1, 0.8)
		q.shape = bx
		var zc := span.normalized()
		basis = Basis(dir, zc.cross(dir).normalized(), zc)
	else:
		var sph := SphereShape3D.new()
		sph.radius = 0.05
		q.shape = sph
	q.collision_mask = 1
	var t := step
	while t <= maxd:
		q.transform = Transform3D(basis, from + dir * t)
		if not space.intersect_shape(q, 1).is_empty():
			return t
		t += step
	return -1.0


func _floor(space: PhysicsDirectSpaceState3D, p: Vector3) -> float:
	var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p - Vector3(0, 0.6, 0), 1))
	return (h.position as Vector3).y if not h.is_empty() else NAN


func _make_door(house: Node3D, space: PhysicsDirectSpaceState3D, d: Dictionary, rng: RandomNumberGenerator) -> bool:
	var mid: Vector3 = d.mid
	var side: Vector3 = d.side       # from jamb b towards jamb a
	var w: float = float(d.w) + 0.02
	var h: float = minf(float(d.h), 2.2) - 0.02
	var hinge := mid + side * (w * 0.5)
	var leaf_dir := -side                 # hinge -> free edge
	# the swing: a quarter circle into the side with room for it
	var swing := 0.0
	for sgn in [1.0, -1.0]:
		var ok := true
		for deg in [30.0, 60.0, 88.0]:
			var dirv := leaf_dir.rotated(Vector3.UP, deg_to_rad(deg * sgn))
			for hh in [0.25, 1.0]:
				var from := hinge + Vector3(0, hh, 0) + dirv * 0.12
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, hinge + Vector3(0, hh, 0) + dirv * (w - 0.05), 1)).is_empty():
					ok = false
			if not ok:
				break
		if ok:
			swing = 90.0 * sgn
			break
	if swing == 0.0:
		stats.swing += 1
		return false
	var pivot := Node3D.new()
	pivot.name = "CaptiveDoor%d" % doors.size()
	house.add_child(pivot)
	pivot.global_position = hinge
	# local +X = hinge -> free edge
	pivot.global_basis = Basis(leaf_dir, Vector3.UP, leaf_dir.cross(Vector3.UP).normalized())
	var leaf := (load(LEAF) as PackedScene).instantiate() as Node3D
	pivot.add_child(leaf)
	leaf.scale = Vector3(w / LEAF_W, h / LEAF_H, 0.45)
	_weather(leaf)
	# the interactable leaf: a HouseDoor body at the leaf's centre, rotating with the pivot
	var body := StaticBody3D.new()
	body.name = "HouseDoor"
	body.set_script(load("res://scripts/interactables/house_door.gd"))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, h, 0.09)
	cs.shape = bs
	body.add_child(cs)
	body.position = Vector3(w * 0.5, h * 0.5, 0.0)
	pivot.add_child(body)
	body.call("setup", pivot, swing, false, false, "")
	body.set("swing_speed", 0.7)
	body.set_meta("captive_door", true)
	doors.append(body)
	if rng.randf() >= CLOSED_SHARE:
		_open_silently(body)
	return true


## The pack's leaf is clean bright paint: in the abandoned house it glowed like a floating white slab in the dark rooms
## (Argon 015858 / 015947). Old, dirty, darker paint (one shared material per surface).
static var _weathered := {}

static func _weather(leaf: Node3D) -> void:
	for n in leaf.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s)
			if not (m is BaseMaterial3D):
				continue
			if not _weathered.has(m):
				var d := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
				d.albedo_color = (m as BaseMaterial3D).albedo_color * Color(0.58, 0.54, 0.48)
				d.roughness = maxf(d.roughness, 0.9)
				d.metallic_specular = 0.25
				_weathered[m] = d
			mi.set_surface_override_material(s, _weathered[m])


func _open_silently(body: Node) -> void:
	body.set("is_open", true)
	body.call("_set_open_ratio", 1.0)
	body.call("set_block_solid", false)
	body.set("solid", false)
	body.set("prompt", "Close Door")


## Opens every door without a sound (the automated play-through; a Continue never needs it).
func open_all() -> void:
	for b in doors:
		if is_instance_valid(b) and not bool(b.get("is_open")):
			_open_silently(b)


## Removes the door in a doorway that something else uses (the secret room's bookcase).
func remove_near(p: Vector3, r: float) -> void:
	for i in range(doors.size() - 1, -1, -1):
		var b := doors[i] as Node3D
		if is_instance_valid(b) and (b.get_parent() as Node3D).global_position.distance_to(p) < r:
			b.get_parent().queue_free()
			doors.remove_at(i)


# The bookcase removes one generated doorway. A hinge key is stable across that removal.
func _hinge_key(door: Node) -> String:
	var hinge: Vector3 = (door.get_parent() as Node3D).global_position
	return "%d:%d:%d" % [roundi(hinge.x * 100.0), roundi(hinge.y * 100.0), roundi(hinge.z * 100.0)]

func capture() -> Array:
	var out: Array = []
	for door: Node in doors:
		if is_instance_valid(door):
			out.append({"hinge": _hinge_key(door), "open": bool(door.get("is_open"))})
	return out

func restore(st: Array) -> void:
	var by_hinge: Dictionary = {}
	for entry: Variant in st:
		if entry is Dictionary and entry.has("hinge"):
			by_hinge[String(entry.hinge)] = bool(entry.get("open", false))
	for index: int in doors.size():
		var door: Node = doors[index]
		if not is_instance_valid(door):
			continue
		var key: String = _hinge_key(door)
		var opened: bool
		if by_hinge.has(key):
			opened = bool(by_hinge[key])
		elif by_hinge.is_empty() and st.size() == doors.size() and st[index] is bool:
			opened = bool(st[index]) # Legacy saves are safe only when the door count still matches.
		else:
			continue
		if opened and not bool(door.get("is_open")):
			_open_silently(door)
		elif not opened and bool(door.get("is_open")):
			door.set("is_open", false)
			door.call("_set_open_ratio", 0.0)
			door.call("set_block_solid", true)
			door.set("solid", true)
			door.set("prompt", "Open Door")
