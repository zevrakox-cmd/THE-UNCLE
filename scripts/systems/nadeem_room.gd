extends Node
## NadeemRoom: the real Chachu's room in the captive house (100x plan, item 4 - "night 2 has a new rule").
##   - One of the house's hinged doors that shuts off a small dead-end room is locked from the first night, NADEEM
##     scratched into the paint. He never opens it, never breaks it (guest_navigation skips "hunter_never" doors).
##   - Its key is part of the item chain (EscapeHouse.placed["key_nadeem"]) but it only turns up after he has caught
##     you once: on the second night Noor hears it drop somewhere in the house (EscapeHouse.wake_nadeem_key).
##   - Inside: the chair turned to the wall, the real Nadeem's notebook (the pages before the cellar diary: his bad
##     right knee, the man under the streetlight who limps like him and then runs like a boy, the room he locks at
##     night), and two shotgun shells. Once it is open it is a safe room: he stops at the threshold (guest safe_cells).
## Found like Dadi's room (secret_room.gd): a door whose closing cuts 15-140 floor cells off the rest of the house,
## inside the house, away from the exits. Deterministic for a given layout, so a saved game finds the same door.
const I18N := preload("res://scripts/systems/i18n.gd")
const ItemSfx := preload("res://scripts/systems/item_sfx.gd")
const EscapeItems := preload("res://scripts/systems/escape_items.gd")
const RETRO := "res://assets/interior/props/"
const KEY_ID := "key_nadeem"
const MIN_CELLS := 15
const MAX_CELLS := 140
const LOCK_LINE := "Locked. Scratched deep into the paint: NADEEM."
const NOTE_TITLE := "Nadeem's notebook, the pages before"
const NOTE_TEXT := "3 November. Rain again. The right knee has been bad since I fell off the roof in '98. I limp to the gate and back and call it a walk.\n\n6 November. Someone has been in this room. The chair was turned to the window. I keep it facing the wall; I do not like the window at night.\n\n9 November. A man under the streetlight at the end of the lane, watching the house. He limped the way I limp. When a car came he crossed the road quickly, like a boy. Like a man whose knee never hurt.\n\n11 November. The kitchen smells of cooking I did not do. Two plates in the rack, both used.\n\n12 November. I lock this room at night now and keep the key on me. Whatever walks in my house stops at this door. I hear it stand there and breathe the way I breathe.\n\n13 November. Noor rang - he will come on the 14th. I said almost nothing. Tonight, from downstairs, my own voice on the phone: \"Come, beta. I will wait at the window.\"\n\n- N."

var esc: Node = null
var sqd: Node = null
var house: Node = null
var cap: Node = null
var active := false
var opened := false
var door: Node = null              # the HouseDoor body
var door_center := Vector3.ZERO
var region := {}
var region_cells: Array[Vector3] = []
var _by_xz := {}
var _t := 0.0
var _told_safe := false
var _shells_ia: Node = null
var _shells_node: Node3D = null


func setup(escape: Node, keep_clear_extra: Array) -> bool:
	esc = escape
	sqd = escape.get("sqd")
	house = escape.get("house")
	cap = escape.get("cap")
	name = "NadeemRoom"
	if not _find_room(keep_clear_extra):
		print("[NadeemRoom] no door fits - no locked room this game")
		return false
	active = true
	door.set("locked", true)
	door.set("lock_message", I18N.t(LOCK_LINE))
	door.set_meta("hunter_never", true)
	_scratch_name()
	_furnish()
	print("[NadeemRoom] door at %s, %d cells behind it" % [str(door_center.snapped(Vector3(0.1, 0.1, 0.1))), region.size()])
	return true


func contains(p: Vector3) -> bool:
	return active and region.has(_key(p))


func _key(c: Vector3) -> Vector3i:
	return Vector3i(roundi(c.x / 0.6), roundi(c.z / 0.6), roundi(c.y / 2.0))


func _bfs(start: Vector3, blocked: Dictionary) -> Dictionary:
	var seen := {_key(start): true}
	var queue: Array = [start]
	var qi := 0
	while qi < queue.size():
		var cur: Vector3 = queue[qi]
		qi += 1
		var g := Vector2i(roundi(cur.x / 0.6), roundi(cur.z / 0.6))
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nk: Vector2i = g + o
			if not _by_xz.has(nk):
				continue
			for n in _by_xz[nk]:
				var nv: Vector3 = n
				if absf(nv.y - cur.y) > 0.6:
					continue
				var k := _key(nv)
				if seen.has(k) or blocked.has(k):
					continue
				seen[k] = true
				queue.append(nv)
	return seen


## The closed pose of a captive door: its leaf centre, the doorway's normal and width (the door may be open in a save).
func _closed_frame(body: Node) -> Dictionary:
	var pivot := body.get_parent() as Node3D
	var cs := body.get_child(0) as CollisionShape3D if body.get_child_count() > 0 else null
	if pivot == null or cs == null or not (cs.shape is BoxShape3D):
		return {}
	var w := (cs.shape as BoxShape3D).size.x
	var parent_basis := (pivot.get_parent() as Node3D).global_basis if pivot.get_parent() is Node3D else Basis.IDENTITY
	var cb: Basis = body.get("_closed_basis") if body.get("_door_mesh") != null else pivot.basis
	var gb := parent_basis * cb
	var lp: Vector3 = (body as Node3D).position
	var center := pivot.global_position + gb * lp
	var side := Vector3(gb.x.x, 0, gb.x.z).normalized()
	var normal := Vector3(gb.z.x, 0, gb.z.z).normalized()
	return {"center": center, "side": side, "normal": normal, "w": w}


func _find_room(keep_extra: Array) -> bool:
	var cd = cap.get("doors")
	if cd == null:
		return false
	var cells: Array = house.get("reachable")
	if cells.size() < 200:
		return false
	var hb: AABB = esc.call("_world_aabb", house.get("house_aabb"))
	var spawn: Vector3 = cap.get("spawn_pos")
	var start: Vector3 = cells[0]
	var bd := INF
	for c in cells:
		var d := (c as Vector3).distance_to(spawn)
		if d < bd:
			bd = d
			start = c
	var keep_clear: Array[Vector3] = [spawn, cap.get("gate_pos")]
	for e in keep_extra:
		keep_clear.append(e)
	_by_xz = {}
	for c in cells:
		var v: Vector3 = c
		var k := Vector2i(roundi(v.x / 0.6), roundi(v.z / 0.6))
		if not _by_xz.has(k):
			_by_xz[k] = []
		(_by_xz[k] as Array).append(v)
	var secret = esc.get("secret")
	var full := _bfs(start, {}).size()
	var best: Dictionary = {}
	for body in cd.get("doors"):
		if not is_instance_valid(body):
			continue
		var f := _closed_frame(body)
		if f.is_empty():
			continue
		var mid: Vector3 = f.center
		if secret != null and (secret.get("door_center") as Vector3).distance_to(mid) < 2.5:
			continue
		# the doorway's floor: the nearest walkable cell under the leaf
		var fy := NAN
		var fd := INF
		for c in cells:
			var v: Vector3 = c
			var dd := Vector2(v.x - mid.x, v.z - mid.z).length()
			if dd < 0.9 and v.y < mid.y and mid.y - v.y < 2.0 and dd < fd:
				fd = dd
				fy = v.y
		if is_nan(fy):
			continue
		var blocked := {}
		for c in cells:
			var v: Vector3 = c
			if absf(v.y - fy) > 0.5:
				continue
			var rel := v - Vector3(mid.x, fy, mid.z)
			if absf(rel.dot(f.normal)) <= 0.45 and absf(rel.dot(f.side)) <= float(f.w) * 0.5 + 0.15:
				blocked[_key(v)] = true
		if blocked.is_empty():
			continue
		var seen := _bfs(start, blocked)
		var lost := full - seen.size() - blocked.size()
		if lost < MIN_CELLS or lost > MAX_CELLS:
			continue
		var reg := {}
		var reg_cells: Array[Vector3] = []
		var ok := true
		for c in cells:
			var v: Vector3 = c
			var k := _key(v)
			if seen.has(k) or blocked.has(k):
				continue
			if not hb.has_point(Vector3(v.x, hb.get_center().y, v.z)):
				ok = false   # the cut-off part reaches outside: not a room
				break
			for kc in keep_clear:
				if v.distance_to(kc) < 2.5:
					ok = false
			if secret != null and bool(secret.call("contains", v)):
				ok = false
			reg[k] = true
			reg_cells.append(v)
		if not ok or reg_cells.is_empty():
			continue
		var score := absf(float(reg_cells.size()) - 50.0)
		if best.is_empty() or score < float(best.score):
			best = {"score": score, "door": body, "mid": Vector3(mid.x, fy, mid.z), "reg": reg, "cells": reg_cells}
	if best.is_empty():
		return false
	door = best.door
	door_center = best.mid
	region = best.reg
	region_cells.assign(best.cells)
	return true


## NADEEM scratched into the paint on the hall side of the leaf, at eye height (rides with the door when it swings).
func _scratch_name() -> void:
	var cs := door.get_child(0) as CollisionShape3D
	var bs := cs.shape as BoxShape3D if cs != null else null
	if bs == null:
		return
	var cen := Vector3.ZERO
	for c in region_cells:
		cen += c
	cen /= float(region_cells.size())
	var f := _closed_frame(door)
	var out_sign := -1.0 if (f.normal as Vector3).dot(cen - door_center) > 0.0 else 1.0
	var lbl := Label3D.new()
	lbl.name = "ScratchedName"
	lbl.text = "N A D E E M"
	lbl.font_size = 40
	lbl.pixel_size = 0.0028
	lbl.outline_size = 0
	lbl.double_sided = false
	lbl.shaded = true
	lbl.modulate = Color(0.78, 0.72, 0.62, 0.85)   # bare wood under the dark paint
	door.add_child(lbl)
	lbl.position = Vector3(0, 0.42, (bs.size.z * 0.5 + 0.006) * out_sign)
	lbl.rotation = Vector3(0, 0.0 if out_sign > 0.0 else PI, deg_to_rad(-4.0))


# ---- inside -----------------------------------------------------------------------------------------------------------
## The cell farthest from the door with a wall within 0.8 m: [cell, toward-the-wall dir, wall point].
func _far_wall() -> Array:
	var space := (sqd.player as Node3D).get_world_3d().direct_space_state
	var order := region_cells.duplicate()
	order.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(door_center) > b.distance_to(door_center))
	for c in order:
		var o: Vector3 = c + Vector3(0, 0.9, 0)
		for d in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 0.8, 1))
			if not hit.is_empty() and absf((hit.normal as Vector3).y) < 0.3:
				return [c, d, hit.position]
	return []


func _prop(path: String, height: float, solid := false) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var n := (load(path) as PackedScene).instantiate() as Node3D
	var holder := Node3D.new()
	holder.add_child(n)
	add_child(holder)
	var bb := AABB()
	var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		var b := (n.global_transform.affine_inverse() * mi.global_transform) * mi.mesh.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	if first:
		return holder
	var k := height / maxf(bb.size.y, 0.001)
	n.scale = Vector3.ONE * k
	n.position = Vector3(-bb.get_center().x * k, -bb.position.y * k, -bb.get_center().z * k)
	holder.set_meta("size", bb.size * k)
	if solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var sz: Vector3 = bb.size * k
		bs.size = Vector3(maxf(sz.x, 0.2), maxf(sz.y, 0.2), maxf(sz.z, 0.2))
		cs.shape = bs
		cs.position = Vector3(0, bs.size.y * 0.5, 0)
		body.add_child(cs)
		holder.add_child(body)
	return holder


func _furnish() -> void:
	var w := _far_wall()
	if w.is_empty():
		return
	var cell: Vector3 = w[0]
	var d: Vector3 = w[1]
	var hit: Vector3 = w[2]
	var along := Vector3(-d.z, 0, d.x)
	var base := Vector3(hit.x, cell.y, hit.z)
	# his chair, turned to face the wall ("I do not like the window at night")
	var chair := _prop(RETRO + "chair.glb", 0.95)
	if chair != null:
		chair.global_transform = Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), base - d * 0.55)
	# the small table beside it: the notebook and two shells
	var table := _prop(RETRO + "tableSmall.glb", 0.62, true)
	var top_y := cell.y + 0.62
	if table != null:
		table.global_transform = Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), base - d * 0.35 + along * 0.85)
		top_y = cell.y + (table.get_meta("size", Vector3(0.6, 0.62, 0.6)) as Vector3).y
	var at := base - d * 0.35 + along * 0.85
	var note: Node3D = (load("res://scripts/lore/authored_note.gd") as GDScript).new()
	note.set("entry", {"id": "nadeem_notebook", "title_en": NOTE_TITLE, "text_en": NOTE_TEXT})
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.38, 0.25, 0.38)
	col.shape = box
	note.add_child(col)
	add_child(note)
	note.global_position = Vector3(at.x, top_y + 0.02, at.z) - along * 0.1
	note.call("set_available", true)
	note.remove_meta("enabled_at")
	# the notebook itself: a worn cloth cover over pale pages (authored notes draw nothing of their own)
	var book := Node3D.new()
	add_child(book)
	book.global_transform = Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z) + 0.35), note.global_position - Vector3(0, 0.02, 0))
	for part in [[Vector3(0.17, 0.026, 0.23), Vector3(0, 0.013, 0), Color(0.24, 0.13, 0.09)], [Vector3(0.16, 0.02, 0.215), Vector3(0.006, 0.014, 0), Color(0.82, 0.78, 0.66)]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = part[0]
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = part[2]
		m.roughness = 0.95
		mi.material_override = m
		mi.position = part[1]
		book.add_child(mi)
	var shells := EscapeItems.make_model("shells", sqd)
	if shells != null:
		shells.scale = Vector3.ONE * float((esc.get_script() as GDScript).get_script_constant_map().get("WORLD_ITEM_SCALE", 1.0))
		add_child(shells)
		shells.global_position = Vector3(at.x, top_y + 0.02, at.z) + along * 0.14
		_shells_node = shells
	var sp := Vector3(at.x, top_y + 0.1, at.z) + along * 0.14
	_shells_ia = sqd._create_interactable("NadeemShells", sp, Vector3(0.4, 0.35, 0.4), I18N.t("Take the %s") % I18N.t(EscapeItems.item_name("shells")).to_lower(), _take_shells)
	_shells_ia.remove_meta("enabled_at")


func _take_shells() -> void:
	var inv: Node = esc.get("inventory")
	if inv == null or not bool(inv.call("add", "shells", 2)):
		sqd.show_subtitle("Noor", "Hands are full. Can't carry more.", 2.5)
		return
	ItemSfx.play(get_tree(), "pickup")
	if is_instance_valid(_shells_node):
		_shells_node.queue_free()
	if is_instance_valid(_shells_ia):
		_shells_ia.queue_free()


# ---- the key and the door ---------------------------------------------------------------------------------------------
func _open(silent: bool) -> void:
	opened = true
	door.set("locked", false)   # "hunter_never" stays: still never his door, he stops at the threshold
	if silent:
		return
	var inv: Node = esc.get("inventory")
	if inv != null:
		inv.call("remove", KEY_ID)
	ItemSfx.play(get_tree(), "unlock")
	if door.has_method("open"):
		door.call("open")
	sqd.show_subtitle("Noor", "Chachu's room... it's cold. Like nobody has been in here for days.", 3.6)


func _process(delta: float) -> void:
	if not active:
		return
	_t += delta
	if _t < 0.2:
		return
	_t = 0.0
	var inv: Node = esc.get("inventory")
	var placed: Dictionary = esc.get("placed")
	if not opened and placed.has(KEY_ID) and bool(placed[KEY_ID].taken) and inv != null and not bool(inv.call("has", KEY_ID)):
		_open(true)   # a saved game: the key was used before
	var p := sqd.player as Node3D
	if p == null:
		return
	if not opened and inv != null and bool(inv.call("has", KEY_ID)):
		var to := door_center - p.global_position
		to.y = 0.0
		var cam := p.get_node_or_null("Head/Camera3D") as Node3D
		var fwd := -(cam.global_basis.z if cam != null else p.global_basis.z)
		fwd.y = 0.0
		if to.length() < 1.7 and (to.length() < 0.6 or fwd.normalized().dot(to.normalized()) > 0.5):
			_open(false)
	if opened:
		var g = sqd.get("guest_stalker")
		if g != null and is_instance_valid(g):
			var sc: Dictionary = g.get("safe_cells")
			if not sc.has(region.keys()[0]):
				var secret = esc.get("secret")
				if secret != null and bool(secret.get("active")):
					sc.merge(secret.get("region") as Dictionary)
				sc.merge(region)
				g.set("safe_cells", sc)
			if not _told_safe and contains(p.global_position) and (g as Node3D).global_position.distance_to(door_center) < 3.0:
				_told_safe = true
				sqd.show_subtitle("Noor", "He stopped at the door. He won't come in here.", 3.2)
