extends Node
## SecretRoom: Dadi's room in the captive house, hidden behind a bookcase.
##   - One doorway of the house is closed by a full bookcase. One red book sticks out: pull it and the bookcase swings
##     into the room on a hinge (real collision, so it is a wall until then).
##   - The room behind it is a SAFE ROOM: Chacha has not set foot in his mother's room since he was a boy. He stops at
##     the threshold, never looks in, never hears what happens inside (guest_ai.gd safe_cells).
##   - Inside: his gun cabinet, shut with a three-wheel number lock. The code is in Dadi's diary, lying somewhere else
##     in the house (a different code every game). The cabinet holds the shotgun and three shells.
## Found automatically: a doorway whose closing cuts off one small room (20-160 floor cells) inside the house, away
## from the stairs barriers, the exits and the wake-up spot. If no doorway fits, nothing is built and EscapeHouse keeps
## its padlocked chest + small key instead.

const I18N := preload("res://scripts/systems/i18n.gd")
const ItemSfx := preload("res://scripts/systems/item_sfx.gd")
const EscapeItems := preload("res://scripts/systems/escape_items.gd")
const BOOKSHELF := "res://assets/interior/props/bookshelf.glb"
const BOOK := "res://assets/interior/props/book2.glb"
const CABINET := "res://assets/interior/props/cabinetLow.glb"
const DoorsScript := preload("res://scripts/systems/captive_doors.gd")
const MIN_CELLS := 20
const MAX_CELLS := 160
const SEARCH_MS := 1400        # time budget for the doorway search at load

var esc: Node = null           # EscapeHouse
var sqd: Node = null
var house: Node3D = null
var active := false
var opened := false
var code := "307"
var region: Dictionary = {}    # cell keys of the room (Vector3i, EscapeHouse._cell_key)
var region_cells: Array[Vector3] = []
var door_center := Vector3.ZERO
var door_dir := Vector3.FORWARD    # from the house into the room
var door_width := 1.0
var _pivot: Node3D = null
var _shelf_ia: Node = null
var _swing := 85.0
var cabinet_ia: Node = null
var cabinet_lock: Node3D = null
var cabinet_pos := Vector3.ZERO
var _diary_ia: Node = null
var _ui: CanvasLayer = null
var _wheels: Array[int] = [0, 0, 0]
var _wheel_lbls: Array[Label] = []
var _sel := 0
var _prev_mouse := Input.MOUSE_MODE_CAPTURED
var _was_paused := false
var _told_safe := false
var _safe_t := 0.0
var _keep_extra: Array = []
var _by_xz := {}


func setup(escape: Node, rng: RandomNumberGenerator, keep_clear_extra: Array) -> bool:
	esc = escape
	process_mode = Node.PROCESS_MODE_ALWAYS   # the lock's keyboard input runs while the tree is paused
	_keep_extra = keep_clear_extra
	sqd = escape.get("sqd")
	house = escape.get("house")
	name = "SecretRoom"
	code = "%d%d%d" % [rng.randi_range(1, 9), rng.randi_range(0, 9), rng.randi_range(0, 9)]
	if not _find_doorway(rng):
		print("[SecretRoom] no doorway fits - keeping the padlocked chest")
		return false
	active = true
	_build_bookcase()
	print("[SecretRoom] doorway at %s, %d cells behind it, width %.2f" % [str(door_center.snapped(Vector3(0.1, 0.1, 0.1))), region.size(), door_width])
	return true


## True when a world point is inside Dadi's room (the safe room).
func contains(p: Vector3) -> bool:
	return active and region.has(_key(p))


# ---- the doorway --------------------------------------------------------------------------------------------------
func _key(c: Vector3) -> Vector3i:
	return Vector3i(roundi(c.x / 0.6), roundi(c.z / 0.6), roundi(c.y / 2.0))


func _bfs(start: Vector3, blocked: Dictionary) -> Dictionary:
	var by_xz := _by_xz
	var seen := {_key(start): true}
	var queue: Array = [start]
	var qi := 0
	while qi < queue.size():
		var cur: Vector3 = queue[qi]
		qi += 1
		var g := Vector2i(roundi(cur.x / 0.6), roundi(cur.z / 0.6))
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nk: Vector2i = g + o
			if not by_xz.has(nk):
				continue
			for n in by_xz[nk]:
				var nv: Vector3 = n
				if absf(nv.y - cur.y) > 0.6:
					continue
				var key := _key(nv)
				if seen.has(key) or blocked.has(key):
					continue
				seen[key] = true
				queue.append(nv)
	return seen


func _find_doorway(rng: RandomNumberGenerator) -> bool:
	var cells: Array = house.get("reachable")
	if cells.size() < 200:
		return false
	var space := (sqd.player as Node3D).get_world_3d().direct_space_state
	var hb: AABB = esc.call("_world_aabb", house.get("house_aabb"))
	var spawn: Vector3 = esc.get("cap").get("spawn_pos")
	var start: Vector3 = cells[0]
	var bd := INF
	for c in cells:
		var d := (c as Vector3).distance_to(spawn)
		if d < bd:
			bd = d
			start = c
	var keep_clear: Array[Vector3] = [spawn, esc.get("cap").get("gate_pos")]
	for e in _keep_extra:
		keep_clear.append(e)
	_by_xz = {}
	for c in cells:
		var v: Vector3 = c
		var k := Vector2i(roundi(v.x / 0.6), roundi(v.z / 0.6))
		if not _by_xz.has(k):
			_by_xz[k] = []
		(_by_xz[k] as Array).append(v)
	# doorway candidates: walls left and right within reach, open ahead and behind
	var cands: Array = []
	for c in cells:
		var v: Vector3 = c
		if not hb.grow(-0.4).has_point(Vector3(v.x, hb.get_center().y, v.z)) or v.y < -1.0:
			continue
		var near_clear := false
		for k in keep_clear:
			if v.distance_to(k) < 3.0:
				near_clear = true
		if near_clear:
			continue
		var o := v + Vector3(0, 1.0, 0)
		for axis in [Vector3.RIGHT, Vector3.BACK]:
			var side: Vector3 = Vector3.BACK if axis == Vector3.RIGHT else Vector3.RIGHT
			var d1: float = DoorsScript.probe(space, o, side, 1.1, 0.09, axis)
			var d2: float = DoorsScript.probe(space, o, -side, 1.1, 0.09, axis)
			if d1 < 0.0 or d2 < 0.0:
				continue
			var a: Vector3 = o + side * d1
			var b: Vector3 = o - side * d2
			var w := a.distance_to(b)
			if w < 0.7 or w > 1.75:
				continue
			var f1 := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + axis * 1.2, 1))
			var f2 := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o - axis * 1.2, 1))
			if not f1.is_empty() or not f2.is_empty():
				continue
			# jambs need head room too (not just two chairs): a hit at 1.7 m on both sides
			var o2 := v + Vector3(0, 1.7, 0)
			if DoorsScript.probe(space, o2, side, 1.2, 0.09, axis) < 0.0 or DoorsScript.probe(space, o2, -side, 1.2, 0.09, axis) < 0.0:
				continue
			var mid := (a + b) * 0.5
			cands.append({"cell": v, "axis": axis, "side": side, "w": w, "mid": Vector3(mid.x, v.y, mid.z)})
	for i in range(cands.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = cands[i]
		cands[i] = cands[j]
		cands[j] = t
	var full := _bfs(start, {}).size()
	var stats := {"cands": cands.size(), "tried": 0, "small": 0, "big": 0, "outside": 0}
	var t0 := Time.get_ticks_msec()
	var tried: Array[Vector3] = []
	var best: Dictionary = {}
	for cd in cands:
		if Time.get_ticks_msec() - t0 > SEARCH_MS:
			break
		var mid: Vector3 = cd.mid
		var dup := false
		for t in tried:
			if t.distance_to(mid) < 1.4:
				dup = true
		if dup:
			continue
		tried.append(mid)
		stats.tried += 1
		var axis: Vector3 = cd.axis
		var side: Vector3 = cd.side
		var blocked := {}
		for c in cells:
			var v: Vector3 = c
			if absf(v.y - mid.y) > 0.5:
				continue
			var rel := v - mid
			if absf(rel.dot(axis)) <= 0.4 and absf(rel.dot(side)) <= float(cd.w) * 0.5 + 0.1:
				blocked[_key(v)] = true
		var seen := _bfs(start, blocked)
		var lost := full - seen.size() - blocked.size()
		if lost < MIN_CELLS or lost > MAX_CELLS:
			if lost < MIN_CELLS:
				stats.small += 1
			else:
				stats.big += 1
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
				if v.distance_to(kc) < 2.0:
					ok = false
			reg[k] = true
			reg_cells.append(v)
		if not ok or reg_cells.is_empty():
			stats.outside += 1
			continue
		# which way is the room?
		var into := axis
		var probe := mid + axis * 0.9
		var nearest := INF
		var toward_pos := false
		for v in reg_cells:
			var d := v.distance_to(probe)
			if d < nearest:
				nearest = d
		var nearest_neg := INF
		for v in reg_cells:
			nearest_neg = minf(nearest_neg, v.distance_to(mid - axis * 0.9))
		toward_pos = nearest <= nearest_neg
		into = axis if toward_pos else -axis
		# a room you can stand in properly, closest to the size of a bedroom
		var score := absf(float(reg_cells.size()) - 70.0)
		if best.is_empty() or score < float(best.score):
			best = {"score": score, "mid": mid, "into": into, "w": float(cd.w), "reg": reg, "cells": reg_cells}
	print("[SecretRoom] doorway search: %s" % str(stats))
	if best.is_empty():
		return false
	door_center = best.mid
	door_dir = best.into
	door_width = best.w
	region = best.reg
	region_cells.assign(best.cells)
	return true


# ---- the bookcase ---------------------------------------------------------------------------------------------------
func _load_model(path: String) -> Node3D:
	var ps := load(path) as PackedScene
	return ps.instantiate() as Node3D if ps != null else null


func _build_bookcase() -> void:
	var root := sqd.get_parent() as Node3D
	var side := Vector3(-door_dir.z, 0, door_dir.x)          # along the wall
	var w := door_width + 0.12
	# the hinge on one jamb; the case hangs from it towards the other jamb
	_pivot = Node3D.new()
	_pivot.name = "SecretBookcase"
	root.add_child(_pivot)
	_pivot.global_position = door_center + side * (w * 0.5) - door_dir * 0.2
	_pivot.rotation.y = atan2(-door_dir.x, -door_dir.z)     # local +Z = out of the room (towards the player)
	var body := StaticBody3D.new()
	_pivot.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, 2.05, 0.36)
	cs.shape = bs
	body.add_child(cs)
	# local frame: the case spans local -X from the hinge (side maps to local +X or -X depending on yaw)
	var local_side := _pivot.global_basis.inverse() * side
	var span := -signf(local_side.x) if absf(local_side.x) > 0.5 else -1.0
	cs.position = Vector3(span * w * 0.5, 1.025, 0.0)
	var shelf := _load_model(BOOKSHELF)
	if shelf != null:
		body.add_child(shelf)
		shelf.scale = Vector3(w / 1.69, 2.05 / 2.51, 0.36 / 0.49)
		shelf.position = Vector3(span * w * 0.5, 0.0, 0.03)
	# the red book: standing on the second shelf from the top, pulled out a little
	var book := _load_model(BOOK)
	if book != null:
		body.add_child(book)
		book.rotation = Vector3(0, 0, PI * 0.5)
		book.scale = Vector3(1.0, 1.3, 1.0)
		book.position = Vector3(span * w * 0.3, 1.42, 0.2)
		for mi in book.find_children("*", "MeshInstance3D", true, false):
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.55, 0.06, 0.05)
			m.roughness = 0.7
			(mi as MeshInstance3D).material_override = m
	# the interaction (on the book; the prompt reads from anywhere in front of the case)
	var book_world := _pivot.global_transform * Vector3(span * w * 0.3, 1.42, 0.22)
	_shelf_ia = sqd._create_interactable("SecretBook", book_world, Vector3(0.5, 0.5, 0.3), I18N.t("Pull the red book"), _pull_book)
	(_shelf_ia as Node3D).global_basis = _pivot.global_basis
	_shelf_ia.remove_meta("enabled_at")
	# swing direction: the free edge must move INTO the room
	var free_edge := Vector3(span * w, 0, 0)
	var test := Basis(Vector3.UP, deg_to_rad(85.0)) * free_edge
	_swing = 85.0 if (_pivot.global_basis * test).dot(door_dir) > 0.0 else -85.0


func _pull_book() -> void:
	if opened:
		return
	opened = true
	(_shelf_ia as Node).call("set_enabled", false)
	ItemSfx.play(get_tree(), "search")
	esc.call("_noise", (sqd.player as Node3D).global_position, 0.3)
	await get_tree().create_timer(0.5).timeout
	ItemSfx.play(get_tree(), "bookcase")
	var tw := create_tween()
	tw.tween_property(_pivot, "rotation:y", _pivot.rotation.y + deg_to_rad(_swing), 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	esc.call("_say", "A room behind the shelf... It smells of attar. Dadi's room.")


func open_instant() -> void:
	if not active:
		return
	opened = true
	if _shelf_ia != null:
		(_shelf_ia as Node).call("set_enabled", false)
	if _pivot != null:
		_pivot.rotation.y += deg_to_rad(_swing)


# ---- inside: the gun cabinet ----------------------------------------------------------------------------------------
## Builds the cabinet against the room's wall farthest from the door. Returns false when the room has no wall spot.
func build_cabinet() -> bool:
	if not active:
		return false
	var space := (sqd.player as Node3D).get_world_3d().direct_space_state
	var far := door_center
	var fd := -1.0
	for v in region_cells:
		var d := Vector2(v.x - door_center.x, v.z - door_center.z).length()
		if d > fd:
			fd = d
			far = v
	# the wall behind that cell: the first hit going away from the door
	var dirs: Array[Vector3] = [door_dir, Vector3(-door_dir.z, 0, door_dir.x), Vector3(door_dir.z, 0, -door_dir.x)]
	var hit := {}
	var wall_dir := door_dir
	for d in dirs:
		var o := far + Vector3(0, 0.5, 0)
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 1.4, 1))
		if not h.is_empty():
			hit = h
			wall_dir = d
			break
	if hit.is_empty():
		return false
	var root := sqd.get_parent() as Node3D
	var cab := _load_model(CABINET)
	if cab == null:
		return false
	root.add_child(cab)
	cab.rotation.y = atan2(-wall_dir.x, -wall_dir.z)   # its front (+Z) faces into the room
	var wp: Vector3 = hit.position
	cab.global_position = Vector3(wp.x, far.y, wp.z) - wall_dir * 0.5
	# sit it on the floor with its back against the wall, from its real (rotated) bounds
	var bb := _world_aabb_of(cab)
	cab.global_position.y += far.y - bb.position.y
	var back_now := bb.get_center().dot(wall_dir) + absf((bb.size * wall_dir).length()) * 0.5
	cab.global_position += wall_dir * (wp.dot(wall_dir) - 0.03 - back_now)
	bb = _world_aabb_of(cab)
	var depth := absf((bb.size * wall_dir).length())
	cabinet_pos = Vector3(bb.get_center().x, far.y, bb.get_center().z)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bb.size
	cs.shape = bs
	body.add_child(cs)
	root.add_child(body)
	body.global_position = bb.get_center()
	# the number lock on its front
	var front := bb.get_center() - wall_dir * (depth * 0.5 + 0.02)
	front.y = far.y + bb.size.y * 0.7
	var raw := EscapeItems._from_scene(EscapeItems.KIT, ["Lock_Body-V2_0", "Lock_Bar-V2_0"], "")
	cabinet_lock = EscapeItems._normalise(raw if raw != null else Node3D.new(), 0.1)
	root.add_child(cabinet_lock)
	cabinet_lock.global_position = front
	cabinet_lock.rotation.y = atan2(-wall_dir.x, -wall_dir.z)
	cabinet_ia = sqd._create_interactable("SecretCabinet", front - wall_dir * 0.05, Vector3(0.9, 0.9, 0.5),
		I18N.t("A locked gun cabinet"), _use_cabinet)
	cabinet_ia.remove_meta("enabled_at")
	return true


func _world_aabb_of(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var a := mi.global_transform * mi.mesh.get_aabb()
		out = a if first else out.merge(a)
		first = false
	return out if not first else AABB(n.global_position - Vector3(0.4, 0, 0.4), Vector3(0.8, 1.0, 0.8))


func _use_cabinet() -> void:
	if bool((esc.get("chest_state") as Dictionary).open):
		return
	_open_lock_ui()


# ---- Dadi's diary (the code) ----------------------------------------------------------------------------------------
func place_diary(at: Vector3) -> void:
	var root := sqd.get_parent() as Node3D
	var book := _load_model(BOOK)
	if book != null:
		root.add_child(book)
		book.global_position = at + Vector3(0, 0.005, 0)
		book.rotation.y = randf_range(-PI, PI)
		for mi in book.find_children("*", "MeshInstance3D", true, false):
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.22, 0.3, 0.18)
			(mi as MeshInstance3D).material_override = m
	_diary_ia = sqd._create_interactable("DadiDiary", at + Vector3(0, 0.08, 0), Vector3(0.45, 0.3, 0.45), I18N.t("Read the diary"), _read_diary)
	_diary_ia.remove_meta("enabled_at")
	_diary_ia.set_meta("hand_reach", true)


func _read_diary() -> void:
	var body := I18N.tf("Nadeem has not come into my room since he was nine. He stops at the door like there is a wall there. He is afraid of me, even now.\n\nHis father's gun is in my room, in the cabinet, where he cannot reach it. He never knew. I hid my room behind the books - the red one opens it.\n\nThe numbers are the day Noor was born: %s %s %s.\n\n- Amma", [code[0], code[1], code[2]])
	var game := get_node_or_null("/root/Game")
	if game != null and game.has_method("open_note"):
		game.call("open_note", "Dadi's diary", body)


# ---- the three-wheel lock -------------------------------------------------------------------------------------------
func _open_lock_ui() -> void:
	if _ui != null:
		return
	add_to_group("back_overlay")
	_build_ui()
	_was_paused = get_tree().paused
	get_tree().paused = true
	_prev_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ItemSfx.play(get_tree(), "menu_open")


func _close_lock_ui() -> void:
	if _ui == null:
		return
	remove_from_group("back_overlay")
	_ui.queue_free()
	_ui = null
	_wheel_lbls.clear()
	get_tree().paused = _was_paused
	Input.mouse_mode = _prev_mouse
	ItemSfx.play(get_tree(), "menu_close")


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 60
	_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ui)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.88)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 22)
	center.add_child(col)
	var title := Label.new()
	title.text = I18N.t("Turn the wheels")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	I18N.style_text(title, I18N.ui_lang(), 30)
	col.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	for i in 3:
		var wc := VBoxContainer.new()
		wc.add_theme_constant_override("separation", 8)
		row.add_child(wc)
		var up := _btn("▲", 44)
		up.pressed.connect(_turn.bind(i, 1))
		wc.add_child(up)
		var lbl := Label.new()
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.custom_minimum_size = Vector2(110, 110)
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 72)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.16, 0.14, 0.12)
		sb.border_color = Color(0.55, 0.45, 0.25)
		sb.set_border_width_all(3)
		lbl.add_theme_stylebox_override("normal", sb)
		wc.add_child(lbl)
		_wheel_lbls.append(lbl)
		var dn := _btn("▼", 44)
		dn.pressed.connect(_turn.bind(i, -1))
		wc.add_child(dn)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 30)
	col.add_child(btns)
	var ok := _btn(I18N.t("Open"), 30)
	ok.pressed.connect(_try_code)
	btns.add_child(ok)
	var back := _btn(I18N.t("Back"), 30)
	back.pressed.connect(_close_lock_ui)
	btns.add_child(back)
	_refresh_wheels()
	ok.grab_focus.call_deferred()


func _btn(t: String, size: int) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(150 if size < 40 else 110, 74)
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_ALL
	I18N.style_text(b, I18N.ui_lang(), size)
	return b


func _turn(i: int, d: int) -> void:
	for wheel: Label in _wheel_lbls:
		wheel.modulate = Color.WHITE
	_sel = i
	_wheels[i] = (_wheels[i] + d + 10) % 10
	ItemSfx.play(get_tree(), "dial")
	_refresh_wheels()


func _refresh_wheels() -> void:
	for i in _wheel_lbls.size():
		_wheel_lbls[i].text = str(_wheels[i])
		_wheel_lbls[i].add_theme_color_override("font_color", Color(1.0, 0.85, 0.45) if i == _sel else Color(0.85, 0.82, 0.75))


func _try_code() -> void:
	var entered := "%d%d%d" % [_wheels[0], _wheels[1], _wheels[2]]
	if entered != code:
		ItemSfx.play(get_tree(), "locked")
		# Colour plus motion: the failure remains clear without audio or colour perception.
		for wheel: Label in _wheel_lbls:
			var origin_x: float = wheel.position.x
			var feedback: Tween = wheel.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			wheel.modulate = Color(1.0, 0.30, 0.25)
			if not A11y.reduce_motion:
				for offset: float in [8.0, -8.0, 5.0, -5.0, 0.0]:
					feedback.tween_property(wheel, "position:x", origin_x + offset, 0.045)
			# Keep the error colour until the next wheel turn so a slow frame cannot hide it.
		return
	_close_lock_ui()
	esc.call("_open_chest", 3)   # frees the lock, disables the cabinet, gives the shotgun + 3 shells


func _unhandled_input(event: InputEvent) -> void:
	if _ui == null:
		return
	if event.is_action_pressed("ui_cancel"):
		_close_lock_ui()
	elif event.is_action_pressed("ui_left"):
		_sel = (_sel + 2) % 3
		_refresh_wheels()
	elif event.is_action_pressed("ui_right"):
		_sel = (_sel + 1) % 3
		_refresh_wheels()
	elif event.is_action_pressed("ui_up"):
		_turn(_sel, 1)
	elif event.is_action_pressed("ui_down"):
		_turn(_sel, -1)
	else:
		return
	get_viewport().set_input_as_handled()


# ---- the safe room in play -------------------------------------------------------------------------------------------
func _process(delta: float) -> void:
	if not active or sqd == null or get_tree().paused:
		return
	var g = sqd.get("guest_stalker")
	if g != null and is_instance_valid(g) and (g.get("safe_cells") as Dictionary).is_empty():
		g.set("safe_cells", region)
	if not opened or _told_safe:
		return
	var p := sqd.get("player") as Node3D
	if p == null or not region.has(_key(p.global_position)):
		_safe_t = 0.0
		return
	_safe_t += delta
	if _safe_t > 4.0:
		_told_safe = true
		esc.call("_say", "He never comes in here. Not into her room. I'm safe here... for now.")
