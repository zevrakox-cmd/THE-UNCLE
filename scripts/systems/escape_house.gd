extends Node
## EscapeHouse: the Granny-style escape loop of the captive chapter, on top of CaptiveChapter's plot, gate and hunter.
##   - Every new game hides the items in different places: some lie in the open on tables and shelves, most are inside
##     things you have to search (chests, boxes, wardrobes, the fridge, the washing machines). Many of those are empty.
##     Searching makes noise.
##   - Three ways out, each with more than one solution:
##       PATIO GATE   chain (bolt cutters) + padlock (brass key) + seized winch bolt (wrench)
##       SIDE DOOR    boards (claw hammer, from the padlocked toolbox) + lock (iron key OR screwdriver on the hinges)
##       ROOF         [P3-05] ladder chain (bolt cutters) + hatch screws (screwdriver), then climb out and drop into the yard
##   - A padlocked chest (small key) holds his shotgun. Shells are rare; gunpowder + empty shells combine into two more.
##     A hit puts him down for a while; it never kills him.
##   - Caught: he takes back the last thing you found and hides it somewhere new.
##   - No markers here. Items and exits are found by looking.
## A real brick wall (supplied modular kit) closes the plot instead of the old invisible boundary.

const EscapeItems := preload("res://scripts/systems/escape_items.gd")
const ItemSfx := preload("res://scripts/systems/item_sfx.gd")
const PropKit := preload("res://scripts/world/prop_kit.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
const InventoryScript := preload("res://scripts/systems/inventory.gd")
const InventoryMenuScript := preload("res://scripts/ui/inventory_menu.gd")
const ItemInspect := preload("res://scripts/ui/item_inspect.gd")
const GEO := "res://assets/interior/geometry/"

## Where things can be: mesh-name prefix of the abandoned house -> prompt (search) / "" (an open surface)
const SEARCH := {"cofre": "Search the chest", "caja": "Search the box", "closet": "Search the wardrobe", "refrigerador": "Open the fridge",
	"lavadora": "Look in the washing machine", "secadora": "Look in the dryer", "cesta": "Search the basket", "estufa": "Open the oven"}
const SURFACE := ["mesa", "mesa_trabajo", "estanteria", "librero", "anaquel", "estante", "cama"]
const ITEMS_TO_HIDE := ["key_toolbox", "key_basement", "hammer", "cutters", "key_padlock", "wrench", "key_iron", "screwdriver", "key_desk", "key_small", "gunpowder", "casings", "shells", "key_car", "phone"]   # Noor's car only needs its keys (no tyre iron)
## Granny-style chain (developer, 16 Nov: "one key opens the next lock"). Each item lives on one storey:
##   ground: the toolbox key -> upstairs: the padlocked toolbox (hammer) and the cellar key -> the cellar: the iron key
##   (side door), the drawer key, the screwdriver (fuse box) and the wrench -> upstairs: the locked drawer (car keys).
## The crowbar is gone: the hammer is the only thing that pulls the boards. "" = any storey.
const ZONE := {"key_toolbox": "ground", "key_small": "ground", "key_padlock": "ground", "key_basement": "up", "hammer": "up",
	"cutters": "up", "key_car": "up", "key_iron": "cellar", "key_desk": "cellar", "screwdriver": "cellar", "wrench": "cellar"}
## item -> [the key that opens its container, the prompt]: these items sit in a padlocked container
const LOCKED := {"hammer": ["key_toolbox", "Open the padlocked toolbox"], "key_car": ["key_desk", "Open the locked drawer"]}
const LOCKED_LINE := {"key_toolbox": "A padlocked toolbox. Needs a small key.", "key_desk": "Desk drawer's locked. Tiny keyhole."}
## Noor's line when he finds a chain item (voiced by stem, see _bark_stem)
const CHAIN_LINES := {"key_toolbox": "Small key. Tag says TOOLBOX.", "hammer": "Claw hammer. This'll pry the boards off.",
	"key_desk": "Tiny key. 'DESK' scratched onto it.", "key_car": "My car keys! He hid them right in his desk.",
	"key_basement": "The cellar key. Heavy brass.", "key_iron": "Old iron key. Looks like a back-door key."}
const PADLOCK_GLB := "res://assets/props/padlocks_keys/padlock.glb"
## house-local (model space) barrier spots, measured with the c1 harness "cstairs" profile
const GRILLE_AT := Vector3(-35.2, -0.19, -126.7)     # top of the cellar stairs
const PLANKS_AT := Vector3(-29.15, -0.19, -126.7)    # foot of the stairs up
## extra containers from the supplied retro interior pack, set against walls (the house's own boxes are mostly downstairs)
const PROP_CONTAINERS := [["box.glb", "Search the box"], ["box2.glb", "Search the box"], ["box3.glb", "Search the box"],
	["cabinetLow.glb", "Open the cabinet"], ["sideboard.glb", "Open the sideboard"]]
const EXTRA_CONTAINERS := 12
const OPEN_SHARE := 0.45        # nearly half lie in the open (with a glint), the rest are inside containers
const SEARCH_NOISE := 0.4
const WORLD_ITEM_SCALE := 1.5    # items lying in the open read on a phone screen (Granny-style), the item screen is true size

var cap: Node = null              # CaptiveChapter
var sqd: Node = null
var house: Node3D = null
var rng := RandomNumberGenerator.new()
var seed_value := 0
var spots: Array = []             # [{type, prompt, pos (item / interact), stand, mesh}]
var placed: Dictionary = {}       # item id -> {"spot": int, "taken": bool, "node": Node3D, "ia": Node}
var containers: Dictionary = {}   # spot index -> {"ia": Node, "item": String, "searched": bool}
var last_taken := ""
var gate_used: Dictionary = {"chain": false, "padlock": false, "winch": false, "power": false}
var _gate_inspected := false
var door_state: Dictionary = {"boards": false, "lock": false, "open": false}
var chest_state: Dictionary = {"open": false, "spot": -1}
var inventory: Node = null
var nadeem: Node = null   # NadeemRoom: the real Chachu's locked room, its key turns up on the second night
var menu: CanvasLayer = null
var _door_pos := Vector3.ZERO
var _door_out := Vector3.LEFT
var _door_ia: Node = null
var _door_leaf: Node3D = null
var _door_planks: Node3D = null
var _door_block: StaticBody3D = null
var _chest_ia: Node = null
var _chest_lock: Node3D = null
var _done := false
var secret: Node = null          # SecretRoom: Dadi's room behind the bookcase (safe room + the gun cabinet)
var secret_gun := false          # the shotgun is in the secret room's cabinet (number lock) instead of the chest


## Dadi's room (secret_room.gd): a doorway closed by a bookcase. Spots inside are dropped (nothing is hidden behind
## the bookcase except the gun), the diary with the cabinet code goes on a free surface outside.
func _build_secret_room() -> void:
	secret = (load("res://scripts/systems/secret_room.gd") as GDScript).new()
	add_child(secret)
	var keep: Array = [house.call("to_world", GRILLE_AT), house.call("to_world", PLANKS_AT)]
	if not bool(secret.call("setup", self, rng, keep)):
		secret.queue_free()
		secret = null
		return
	var kept: Array = []
	for sp in spots:
		if not secret.call("contains", sp.stand) and not secret.call("contains", sp.pos):
			kept.append(sp)
	spots = kept
	var cd = cap.get("doors")
	if cd != null:
		cd.call("remove_near", secret.get("door_center"), 1.6)   # the bookcase stands in that doorway
	secret_gun = bool(secret.call("build_cabinet"))
	if not secret_gun:
		return
	# the diary: a free surface on the ground floor, away from the bookcase
	var spawn_y: float = (cap.get("spawn_pos") as Vector3).y
	var order: Array = range(spots.size())
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = order[i]
		order[i] = order[j]
		order[j] = t
	for i in order:
		var sp: Dictionary = spots[i]
		if sp.type == "surface" and absf((sp.stand as Vector3).y - spawn_y) < 1.2 and (sp.pos as Vector3).distance_to(secret.get("door_center")) > 5.0:
			secret.call("place_diary", sp.pos)
			spots.remove_at(i)
			return
	for i in order:   # anywhere then
		if spots[i].type == "surface":
			secret.call("place_diary", spots[i].pos)
			spots.remove_at(i)
			return


func setup(captive: Node, cells: Array[Vector3], seed_in: int) -> void:
	cap = captive
	sqd = captive.get("sqd")
	house = captive.get("house")
	var forced := 0
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("seed="):
			forced = int(String(a).substr(5))   # tests: replay one exact layout
	seed_value = seed_in if seed_in != 0 else (forced if forced != 0 else int(Time.get_unix_time_from_system()) ^ randi())
	rng.seed = seed_value
	_ensure_inventory()
	_collect_spots(cells)
	_add_prop_containers(cells)
	_build_secret_room()
	_build_walls(cells)
	_build_nadeem_room()
	_place_chest()
	_build_barriers()
	# [bug hunt 18 Nov] every search container must exist BEFORE the items are placed: an empty crate created
	# afterwards can bury or cover an item (the screwdriver on seed 41504827 sat half inside the later-created
	# EscSearch54's proxy - the real probe only ever targeted the crate). The proxy-box segment test in
	# _reachable can only see containers that already exist when an item's spot is picked. (_make_container
	# consumes no rng, so the seeded layout stream is unchanged.)
	for i in spots.size():
		if spots[i].type == "search" and not containers.has(i) and i != chest_state.spot:
			_make_container(i, "")
	_place_items()
	_place_nadeem_key()
	var open_cells: Array[Vector3] = []   # never inside the locked room
	for c in cells:
		if nadeem == null or not nadeem.call("contains", c):
			open_cells.append(c)
	var fuse_cells: Array[Vector3] = []
	for c in open_cells:
		if secret == null or not secret.call("contains", c):
			fuse_cells.append(c)
	_build_roof_route(fuse_cells)     # [P3-05] before the traps: they keep off the ladder
	_place_traps(open_cells)
	_scatter_notes()
	_build_fuse_box(fuse_cells)
	inventory.connect("changed", _car_prompt)
	_tag_hand_reach()
	print("[Escape] seed=%d spots=%d items=%d containers=%d" % [seed_value, spots.size(), placed.size(), containers.size()])
	if OS.is_debug_build():
		for k in placed:
			var sp: Dictionary = spots[int(placed[k].spot)]
			print("[Escape] item %s at %s (%s)" % [k, str((sp.pos as Vector3).snapped(Vector3.ONE * 0.01)), String(sp.get("prompt", ""))])


# ---- the missing people's story: every captive-house note goes to a different free surface, all floors ---------------
## [100x plan, item 4] the real Chachu's room: one more locked door (scripts/systems/nadeem_room.gd). After the side door
## exists (it must stay outside the room); nothing else is placed in the room.
func _build_nadeem_room() -> void:
	nadeem = (load("res://scripts/systems/nadeem_room.gd") as GDScript).new()
	add_child(nadeem)
	var keep: Array = [house.call("to_world", GRILLE_AT), house.call("to_world", PLANKS_AT), _door_pos]
	if not bool(nadeem.call("setup", self, keep)):
		nadeem.queue_free()
		nadeem = null
		return
	var kept: Array = []
	for sp in spots:
		if not nadeem.call("contains", sp.stand) and not nadeem.call("contains", sp.pos):
			kept.append(sp)
	spots = kept


## Its key joins the chain but stays out of the world ("dormant") until he has caught you once.
func _place_nadeem_key() -> void:
	if nadeem == null:
		return
	var avoid: Array = [cap.get("spawn_pos")]
	for id in placed:
		avoid.append(spots[int(placed[id].spot)].pos)
	var i := _pick_spot(true, avoid)
	if i < 0:
		i = _pick_spot(false, avoid)
	if i < 0:
		push_warning("[Escape] no spot for the iron key")
		return
	placed["key_nadeem"] = {"spot": i, "taken": false, "node": null, "ia": null, "dormant": true}
	if int(sqd.get("_captive_catches")) > 0:
		wake_nadeem_key(true)


## The second night: the key is in the house now (Noor hears it fall).
func wake_nadeem_key(silent := false) -> void:
	if not placed.has("key_nadeem") or not bool(placed["key_nadeem"].get("dormant", false)):
		return
	placed["key_nadeem"].dormant = false
	if not bool(placed["key_nadeem"].taken):
		_materialise("key_nadeem")
		_tag_hand_reach()
	if not silent:
		get_tree().create_timer(7.5).timeout.connect(func() -> void:
			if is_instance_valid(sqd):
				ItemSfx.play(get_tree(), "pickup")
				sqd.show_subtitle("Noor", "That door with his name on it... I heard a key fall somewhere.", 3.6))


func _scatter_notes() -> void:
	var notes := sqd.get_node_or_null("StoryNotes")
	if notes == null:
		return
	var placed_notes: Dictionary = notes.get("_notes")
	var free: Array = []
	for i in spots.size():
		if spots[i].type != "surface" or i == chest_state.spot:
			continue
		var used := false
		for id in placed:
			if int(placed[id].spot) == i:
				used = true
		if not used:
			free.append(i)
	for i in range(free.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = free[i]
		free[i] = free[j]
		free[j] = t
	var k := 0
	for id in placed_notes:
		var gate := int((notes.get("PLACEMENTS") as Dictionary).get(id, [0])[0]) if notes.get("PLACEMENTS") != null else 0
		if gate != 26 or k >= free.size():
			continue
		var n := placed_notes[id] as Node3D
		n.global_position = (spots[free[k]].pos as Vector3) + Vector3(0, 0.03, 0)
		n.rotation.y = rng.randf_range(-PI, PI)
		k += 1
	print("[Escape] %d notes scattered" % k)


# ---- noise traps (glass, buckets, loose boards): placed anew every game, never on the way to items or exits ---------
var traps: Node3D = null

func _place_traps(cells: Array[Vector3]) -> void:
	var avoid: Array = [cap.get("spawn_pos"), cap.get("gate_pos"), _door_pos]
	for sp in spots:
		avoid.append((sp.stand as Vector3))
	# [P3-05] the roof ladder's foot and every item spot are critical: no trap may sit on them
	var critical: Array = []
	var ladder := Vector3.INF
	if _roof_built:
		avoid.append(_roof_base)
		ladder = _roof_base
		critical.append(_roof_base)
	for sp in spots:
		critical.append(sp.pos as Vector3)
	traps = (load("res://scripts/systems/captive_traps.gd") as GDScript).new()
	sqd.get_parent().add_child(traps)
	traps.call("setup", sqd.player, cells, avoid, seed_value, critical, ladder)
	_trap_points.clear()
	for t in traps.get("traps"):
		_trap_points.append(t["pos"])   # [P3-05] a roof rebuild keeps off these


# ---- inventory --------------------------------------------------------------------------------------------------------
func _ensure_inventory() -> void:
	inventory = sqd.get("inventory") as Node
	if inventory == null:
		inventory = InventoryScript.new()
		inventory.name = "Inventory"
		sqd.add_child(inventory)
		sqd.set("inventory", inventory)
	menu = sqd.get_node_or_null("InventoryMenu") as CanvasLayer
	if menu == null:
		menu = InventoryMenuScript.new()
		menu.name = "InventoryMenu"
		menu.set("inventory", inventory)
		menu.set("director", sqd)
		menu.set("use_handler", use_item)
		sqd.add_child(menu)
	menu.set("available", true)


## USE / EQUIP / LOAD from the item screen. Returns the line shown under the slots.
func use_item(id: String) -> String:
	match id:
		"shotgun":
			_equip_shotgun()
			return I18N.t("You hold the shotgun.")
		"shells":
			var gun: Node = sqd.get("gun_system")
			if gun == null or not is_instance_valid(gun):
				return I18N.t("Nothing to load them into.")
			var n := int(inventory.call("count", "shells"))
			gun.call("set_ammo", int(gun.get("ammo")) + n)
			inventory.call("remove", "shells", n)
			ItemSfx.play(get_tree(), "load")
			return I18N.t("Loaded.")
	return I18N.t("Not here. Use it where it is needed.")


func _equip_shotgun() -> void:
	if sqd.get("gun_system") != null and is_instance_valid(sqd.get("gun_system")):
		return
	var player: Node = sqd.player
	sqd.set("has_shotgun", true)
	var gun: Node = (load("res://scripts/player/gun_system.gd") as GDScript).new()
	gun.name = "GunSystem"
	player.add_child(gun)
	gun.call("setup", player)
	gun.call("set_ammo", 0)
	sqd.set("gun_system", gun)
	ItemSfx.play(get_tree(), "load")


# ---- spots ------------------------------------------------------------------------------------------------------------
func _collect_spots(cells: Array[Vector3]) -> void:
	var space := (sqd.player as Node3D).get_world_3d().direct_space_state
	var all_cells: Array = house.get("reachable")   # every walkable cell (the roomy subset keeps away from the furniture)
	if all_cells.is_empty():
		all_cells = cells
	var hide_meshes: Array = []
	for h in cap.get("hide_spots"):
		hide_meshes.append((h as Node3D).global_position)
	for n in house.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var nm := String(mi.name).to_lower()
		var base := nm.rstrip("0123456789_. ")
		var prompt := ""
		var is_search := false
		for k in SEARCH:
			if base == k:
				prompt = SEARCH[k]
				is_search = true
		var is_surface := base in SURFACE
		if not is_search and not is_surface:
			continue
		var bb: AABB = mi.global_transform * mi.mesh.get_aabb()
		if bb.size.x > 6.0 or bb.size.z > 6.0 or bb.size.y > 3.6:
			continue
		var c := bb.get_center()
		if base == "closet":
			var used_for_hiding := false
			for h in hide_meshes:
				if Vector2(h.x - c.x, h.z - c.z).length() < 1.0:
					used_for_hiding = true
			if used_for_hiding:
				continue
		# a reachable floor cell beside it, on the same storey, that can SEE it (1.9 m can be the room behind the wall)
		var near: Array = []
		for cell in all_cells:
			if absf(cell.y - bb.position.y) > 0.75:
				continue
			var d := Vector2(cell.x - c.x, cell.z - c.z).length()
			if d < 1.9:
				near.append([d, cell])
		near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		var stand := Vector3.INF
		var grown := bb.grow(0.12)
		for pair in near.slice(0, 12):
			var cell: Vector3 = pair[1]
			var eye := cell + Vector3(0, 1.5, 0)
			var aim := Vector3(c.x, minf(c.y, cell.y + 1.1), c.z)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, aim, 1))
			if hit.is_empty() or grown.has_point(hit.position as Vector3):
				stand = cell
				break
		if stand == Vector3.INF:
			continue
		var spot := {"type": "search" if is_search else "surface", "prompt": prompt, "stand": stand, "mesh": mi}
		if is_search:
			spot["pos"] = Vector3(c.x, minf(c.y, stand.y + 1.1), c.z)
		else:
			# the top board within reach: cast down from just above arm height
			var from := Vector3(c.x, minf(bb.end.y + 0.15, stand.y + 1.7), c.z)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, Vector3(c.x, stand.y - 0.2, c.z), 1))
			var top: float = (hit.position as Vector3).y if not hit.is_empty() else bb.end.y
			if top - stand.y < 0.35 or top - stand.y > 1.65:
				continue
			spot["pos"] = Vector3(c.x, top + 0.005, c.z)
		spots.append(spot)


## Wall-side cells (reachable, not roomy) whose inward neighbour is roomy: a 0.5 m box there never closes a corridor.
func _add_prop_containers(roomy_cells: Array[Vector3]) -> void:
	var all_cells: Array = house.get("reachable")
	var hb := _world_aabb(house.get("house_aabb"))
	var roomy := {}
	for c in roomy_cells:
		roomy[Vector3i(roundi(c.x / 0.6), roundi(c.z / 0.6), roundi(c.y / 2.0))] = true
	var space := (sqd.player as Node3D).get_world_3d().direct_space_state
	var cands: Array = []
	for c in all_cells:
		var cc: Vector3 = c
		if not Rect2(hb.position.x, hb.position.z, hb.size.x, hb.size.z).has_point(Vector2(cc.x, cc.z)):
			continue   # inside the house only
		var k := Vector3i(roundi(cc.x / 0.6), roundi(cc.z / 0.6), roundi(cc.y / 2.0))
		if roomy.has(k):
			continue
		for dv in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var d: Vector3 = dv
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(cc + Vector3(0, 0.5, 0), cc + Vector3(0, 0.5, 0) + d * 0.75, 1))
			if hit.is_empty():
				continue
			var inner := cc - d * 0.6
			if roomy.has(Vector3i(roundi(inner.x / 0.6), roundi(inner.z / 0.6), roundi(cc.y / 2.0))):
				cands.append([cc, d, (hit.position as Vector3)])
			break
	# spread them out
	var chosen: Array = []
	for i in range(cands.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = cands[i]
		cands[i] = cands[j]
		cands[j] = t
	for cd in cands:
		if chosen.size() >= EXTRA_CONTAINERS:
			break
		var far := true
		for o in chosen:
			if (o[0] as Vector3).distance_to(cd[0]) < 3.5:
				far = false
		for sp in spots:
			if (sp.pos as Vector3).distance_to(cd[0]) < 2.0:
				far = false
		for dn in get_tree().get_nodes_in_group("door"):   # never in a door's swing
			if dn.has_meta("captive_door") and (dn.get_parent() as Node3D).global_position.distance_to(cd[0]) < 1.5:
				far = false
		if far:
			chosen.append(cd)
	_route_blocked.clear()
	_route_count = _reach_count()
	for cd in chosen:
		var kind: Array = PROP_CONTAINERS[rng.randi_range(0, PROP_CONTAINERS.size() - 1)]
		var ps := load("res://assets/interior/props/" + String(kind[0])) as PackedScene
		if ps == null:
			continue
		var inst := ps.instantiate() as Node3D
		sqd.get_parent().add_child(inst)
		var wall_dir: Vector3 = cd[1]
		var wall_hit: Vector3 = cd[2]
		var floor_y: float = (cd[0] as Vector3).y
		var mi := inst.find_children("*", "MeshInstance3D", true, false)
		var bb := AABB()
		if not mi.is_empty():
			bb = (mi[0] as MeshInstance3D).get_aabb()
		inst.rotation.y = atan2(-wall_dir.x, -wall_dir.z)   # its front (+Z) faces into the room
		var depth := maxf(bb.size.z, 0.3)
		var at := Vector3(wall_hit.x, floor_y, wall_hit.z) - wall_dir * (depth * 0.5 + 0.04)
		inst.global_position = at - Vector3(0, bb.position.y, 0)
		# never in a doorway / corridor: drop it if its footprint (+ the player's radius) cuts any part of the house off
		if not _footprint_ok(at, inst.rotation.y, Vector2(maxf(bb.size.x, 0.3), depth), floor_y):
			inst.queue_free()
			continue
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(maxf(bb.size.x, 0.3), maxf(bb.size.y, 0.3), depth)
		cs.shape = bs
		body.add_child(cs)
		inst.add_child(body)
		cs.position = bb.get_center()
		var top := floor_y + bb.size.y
		spots.append({"type": "search", "prompt": String(kind[1]), "stand": (cd[0] as Vector3) - wall_dir * 0.6, "mesh": mi[0] if not mi.is_empty() else inst,
			"pos": Vector3(at.x, minf(top, floor_y + 1.0) - 0.15, at.z)})


# ---- route safety for the random wall-side boxes ---------------------------------------------------------------------
var _route_blocked := {}   # Vector3i cell keys covered by boxes placed this game
var _route_count := 0      # cells reachable from the spawn with those boxes in place


func _cell_key(c: Vector3) -> Vector3i:
	return Vector3i(roundi(c.x / 0.6), roundi(c.z / 0.6), roundi(c.y / 2.0))


## Cells reachable from the spawn over the flood grid (4-neighbours, steps under 0.6 m), skipping blocked cells.
func _reach_count(extra: Dictionary = {}) -> int:
	var cells: Array = house.get("reachable")
	var by_xz := {}
	for c in cells:
		var v: Vector3 = c
		var k := Vector2i(roundi(v.x / 0.6), roundi(v.z / 0.6))
		if not by_xz.has(k):
			by_xz[k] = []
		(by_xz[k] as Array).append(v)
	var sp: Vector3 = cap.get("spawn_pos")
	var start: Variant = null
	var best := INF
	for c in cells:
		var d := (c as Vector3).distance_to(sp)
		if d < best and not _route_blocked.has(_cell_key(c)) and not extra.has(_cell_key(c)):
			best = d
			start = c
	if start == null:
		return 0
	var seen := {_cell_key(start): true}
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
				var key := _cell_key(nv)
				if seen.has(key) or _route_blocked.has(key) or extra.has(key):
					continue
				seen[key] = true
				queue.append(nv)
	return queue.size()


func _footprint_ok(at: Vector3, yaw: float, size: Vector2, floor_y: float) -> bool:
	var rot := Basis(Vector3.UP, yaw)
	var hx := size.x * 0.5 + 0.3
	var hz := size.y * 0.5 + 0.3
	var mine := {}
	for c in (house.get("reachable") as Array):
		var v: Vector3 = c
		if absf(v.y - floor_y) > 0.5:
			continue
		var local: Vector3 = rot.inverse() * (v - at)
		if absf(local.x) <= hx and absf(local.z) <= hz:
			mine[_cell_key(v)] = true
	if mine.is_empty():
		return true
	var after := _reach_count(mine)
	# allowed to lose only the cells under it (plus a little slack at wall corners); anything more = a cut-off room
	if after < _route_count - mine.size() - 2:
		print("[Escape] box skipped: it would cut off %d cells" % (_route_count - mine.size() - after))
		return false
	for k in mine:
		_route_blocked[k] = true
	_route_count = after
	return true


func _pick_spot(want_search: bool, avoid: Array, ground_only := false, zone := "", prefer: Array = [], exclude: Array = []) -> int:
	var order: Array = range(spots.size())
	# deterministic shuffle from the run seed
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = order[i]
		order[i] = order[j]
		order[j] = t
	for strict in [true, false]:
		for i in order:
			var s: Dictionary = spots[i]
			if (s.type == "search") != want_search or (containers.has(i) and String(containers[i].item) != "") or i == chest_state.spot:
				continue
			if i in exclude:
				continue
			var dy: float = (s.stand as Vector3).y - (cap.get("spawn_pos") as Vector3).y
			if ground_only and absf(dy) > 1.2:
				continue
			if zone != "" and _zone_of(dy) != zone:
				continue
			if not _reachable(s, i):
				continue
			if dy < -1.2 and not barrier_state.grille and zone != "cellar":
				continue   # never behind a barrier the player has not opened yet (unless the chain puts it there)
			if dy > 1.2 and not barrier_state.planks:
				continue
			var taken := false
			for k in placed:
				if int(placed[k].spot) == i:
					taken = true
			if taken:
				continue
			if strict and not prefer.is_empty():
				var fits := false
				for w in prefer:
					if String(s.prompt).to_lower().contains(String(w)):
						fits = true
				if not fits:
					continue
			if strict:
				var near := false
				for p in avoid:
					if (p as Vector3).distance_to(s.pos) < 4.0:
						near = true
				if near:
					continue
			return i
	return -1


## Can a player standing at the spot's cell actually point at it? (eye 1.5 m up; the ray must not stop on the world
## more than a few cm short of the item / the container's search box). Shelves and crates whose collision swallowed the
## pickup made items nobody could take (full runs, 16 Nov).
var _reach_cache := {}

func _reachable(s: Dictionary, idx := -1) -> bool:
	var key := str(s.pos)
	if _reach_cache.has(key):
		return bool(_reach_cache[key])
	var space := (sqd.player as Node3D).get_world_3d().direct_space_state
	# a person must FIT where they would stand: floor under it, nothing in the body's space (a stand cell inside a
	# cupboard or a wall corner made the cutters unreachable on seed 41504827 - the gate never opened, 18 Nov)
	var stand: Vector3 = s.stand
	var body := CapsuleShape3D.new()
	body.radius = 0.28
	body.height = 1.3
	var bq := PhysicsShapeQueryParameters3D.new()
	bq.shape = body
	bq.collision_mask = 1
	bq.transform = Transform3D(Basis(), stand + Vector3(0, 0.95, 0))
	if sqd.player is CollisionObject3D:
		bq.exclude = [(sqd.player as CollisionObject3D).get_rid()]
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(stand + Vector3(0, 0.6, 0), stand - Vector3(0, 0.6, 0), 1))
	if not space.intersect_shape(bq, 1).is_empty() or floor_hit.is_empty():
		_reach_cache[key] = false
		return false
	var eye: Vector3 = stand + Vector3(0, 1.5, 0)
	var target: Vector3 = (s.pos as Vector3) + (Vector3(0, 0.2, 0) if s.type == "surface" else Vector3.ZERO)
	var ok := true
	if s.type == "surface":
		# 1 | 8 like the search boxes and like the real crosshair (player_controller interact_ray mask 1|8):
		# another crate's or item's proxy in front of the item blocks the take the same way a wall does. The
		# screwdriver sat half inside the crate's own proxy volume on seed 41504827 - the mask-1 ray could not
		# see the crate and called the spot reachable; the real probe only ever targeted the crate (bug hunt, 18 Nov)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, target, 1 | 8))
		ok = hit.is_empty() or (hit.position as Vector3).distance_to(target) < 0.3
		# [bug hunt 18 Nov] the physics space has not flushed anything this synchronous setup() created, so the ray
		# above cannot see the crate or the placed item that covers or buries the new one: on seed 41504827 the
		# screwdriver sat half inside the big crate's own proxy volume and the real probe only ever targeted that
		# crate. Same medicine as the bed boxes below: test the eye->item segment against the proxy boxes directly.
		if ok and _proxy_segment_blocked(eye, target, null, 0.3, idx):
			ok = false
	else:
		# the search box reaches 0.15 m past the container: the ray must get that close to its outside
		var mi := s.mesh as MeshInstance3D
		var grown := AABB(target - Vector3(0.5, 0.45, 0.5), Vector3(1.0, 0.9, 1.0))
		if mi != null and mi.mesh != null:
			grown = (mi.global_transform * mi.mesh.get_aabb()).grow(0.15)
		# 1 | 8: other interactables count too - a hide spot's zone (the bed beside the box) caught the aim first, 18 Nov
		var rq2 := PhysicsRayQueryParameters3D.create(eye, target, 1 | 8)
		rq2.collide_with_areas = true   # hide spots and interactables are areas: the player's probe sees them
		var hit2 := space.intersect_ray(rq2)
		ok = hit2.is_empty() or grown.has_point(hit2.position as Vector3)
		# the under-bed hide zones are switched off while items are placed (no collision yet): test their boxes directly
		if ok:
			for hb in _bed_hide_boxes():
				var seg: Variant = (hb as AABB).intersects_segment(eye, target)
				if seg != null and not grown.has_point(seg as Vector3):
					ok = false
					break
		# [bug hunt 18 Nov] containers and items created earlier in this same setup() are not in the physics space
		# either: a crate placed right in front of this box would eat the aim. Blocked only when the entering
		# point lands outside the grown box (a hit at the box itself still counts, exactly like the ray above).
		if ok and _proxy_segment_blocked(eye, target, grown, 0.0, idx):
			ok = false
		# and within the hand's reach (the player's interact probe is 2.5 m from the eye): a box low on the floor with the
		# stand cell 1.9 m away was just out of reach - the cutters could never be taken (seed 41504827, 18 Nov)
		var nearest := eye.clamp(grown.position, grown.end)
		if eye.distance_to(nearest) > 2.2:
			ok = false
	_reach_cache[key] = ok
	return ok


## [bug hunt 18 Nov] True when an already-created proxy box (a search container or a placed item) stands between
## the eye and the spot's target. The physics space does not flush anything this synchronous setup() created
## until the next physics step, so the rays above cannot see them - these boxes are tested as plain axis-aligned
## AABBs instead (the proxies are unrotated BoxShape3D bodies, see _create_interactable). accept_box null
## (surface items): a hit counts only within `tol` of the target - the same support rule the ray applies.
## accept_box = grown (search boxes): a hit counts only inside the grown mesh box. skip_container excludes the
## spot's own container (a search spot's box contains its own target point, so it must not block itself).
func _proxy_segment_blocked(eye: Vector3, target: Vector3, accept_box: Variant, tol: float, skip_container := -1) -> bool:
	for ci in containers:
		if int(ci) == skip_container:
			continue
		if _proxy_box_blocks((containers[ci] as Dictionary).get("ia"), eye, target, accept_box, tol):
			return true
	for pid in placed:
		if _proxy_box_blocks(placed[pid].get("ia"), eye, target, accept_box, tol):
			return true
	return false


func _proxy_box_blocks(ia: Node, eye: Vector3, target: Vector3, accept_box: Variant, tol: float) -> bool:
	if ia == null or not is_instance_valid(ia) or (ia as Node3D).get_child_count() == 0:
		return false
	var col := (ia as Node3D).get_child(0) as CollisionShape3D
	if col == null or not (col.shape is BoxShape3D):
		return false
	var half := (col.shape as BoxShape3D).size * 0.5
	var box := AABB((ia as Node3D).global_position - half, half * 2.0)
	var seg: Variant = box.intersects_segment(eye, target)
	if seg == null:
		return false
	if accept_box != null:
		return not (accept_box as AABB).has_point(seg as Vector3)
	return ((seg as Vector3) - target).length() > tol


var _bed_boxes: Array = []
var _bed_boxes_done := false

func _bed_hide_boxes() -> Array:
	if _bed_boxes_done:
		return _bed_boxes
	_bed_boxes_done = true
	for n in sqd.find_children("CaptiveBedHideIA*", "StaticBody3D", true, false):
		for cs in (n as Node).find_children("*", "CollisionShape3D", true, false):
			var c := cs as CollisionShape3D
			if c.shape is BoxShape3D:
				var half := (c.shape as BoxShape3D).size * 0.5
				_bed_boxes.append(AABB(c.global_position - half, half * 2.0))
	return _bed_boxes


func _zone_of(dy: float) -> String:
	if dy > 1.8:
		return "up"
	if dy < -2.0:
		return "cellar"
	return "ground"


# ---- items ------------------------------------------------------------------------------------------------------------
func _place_items() -> void:
	var avoid: Array = [cap.get("spawn_pos")]
	var skip: Array[String] = []
	if secret_gun:
		skip.append_array(["key_small", "shells"])   # the cabinet has a number lock and its own three shells
	if _car == null:
		skip.append_array(["key_car", "tire_iron"])  # no car this game: never fill the bag with dead weight
	for id in ITEMS_TO_HIDE:
		if id in skip:
			continue
		var open := rng.randf() < OPEN_SHARE and not LOCKED.has(id)
		var zone := String(ZONE.get(id, ""))
		var prefer: Array = (["box", "chest"] if id == "hammer" else ["cabinet", "sideboard", "wardrobe"]) if LOCKED.has(id) else []
		var i := _pick_spot(not open, avoid, false, zone, prefer)
		if i < 0 and not LOCKED.has(id):
			i = _pick_spot(open, avoid, false, zone)
		if i < 0:
			push_warning("[Escape] no %s spot for %s: any storey" % [zone, id])
			i = _pick_spot(not open, avoid)
			if i < 0 and not LOCKED.has(id):
				i = _pick_spot(open, avoid)
		if i < 0:
			push_warning("[Escape] no spot for " + id)
			continue
		avoid.append(spots[i].pos)
		placed[id] = {"spot": i, "taken": false, "node": null, "ia": null}
		_materialise(id)
		if LOCKED.has(id) and containers.has(i):
			_lock_container(i, String(LOCKED[id][0]), String(LOCKED[id][1]))
	var per_zone := {}
	for id in placed:
		var z := _zone_of((spots[int(placed[id].spot)].stand as Vector3).y - (cap.get("spawn_pos") as Vector3).y)
		per_zone[z] = (per_zone.get(z, []) as Array) + [id]
	print("[Escape] chain zones %s" % str(per_zone))


## Put item `id` at its current spot: visible on a surface, or hidden inside a container.
func _materialise(id: String) -> void:
	var p: Dictionary = placed[id]
	var s: Dictionary = spots[int(p.spot)]
	if s.type == "search":
		if containers.has(int(p.spot)):
			containers[int(p.spot)].item = id
			containers[int(p.spot)].searched = false
			(containers[int(p.spot)].ia as Node).call("set_enabled", true)
			(containers[int(p.spot)].ia as Node).set_meta("prompt", s.prompt)
		else:
			_make_container(int(p.spot), id)
		return
	var m := EscapeItems.make_model(id, sqd)
	m.scale = Vector3.ONE * WORLD_ITEM_SCALE
	m.set_meta("item_size", (m.get_meta("item_size", Vector3(0.1, 0.03, 0.1)) as Vector3) * WORLD_ITEM_SCALE)
	sqd.get_parent().add_child(m)
	m.global_position = s.pos
	m.rotation.y = rng.randf_range(-PI, PI)
	p.node = m
	_add_glint(m)
	var ia: Node = sqd._create_interactable("EscItem_" + id, s.pos + Vector3(0, 0.2, 0), Vector3(0.7, 0.5, 0.7), I18N.t("Take the %s") % I18N.t(EscapeItems.item_name(id)).to_lower(), func() -> void: _take(id))
	ia.remove_meta("enabled_at")
	p.ia = ia


## A tiny sparkle on items lying in the open: catches the eye within a few metres (in the torch or not), never from afar.
func _add_glint(item: Node3D) -> void:
	var g := MeshInstance3D.new()
	g.name = "Glint"
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	g.mesh = q
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.92, 0.75, 0.0)
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var dx := absf(x - 7.5) / 7.5
			var dy := absf(y - 7.5) / 7.5
			var v := clampf(1.0 - minf(dx * 4.0 + dy, dy * 4.0 + dx), 0.0, 1.0)   # four-point star
			img.set_pixel(x, y, Color(1, 1, 1, v))
	mat.albedo_texture = ImageTexture.create_from_image(img)
	g.material_override = mat
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.visibility_range_end = 7.0
	g.set_meta("psx_disable", true)
	var size: Vector3 = item.get_meta("item_size", Vector3(0.1, 0.03, 0.1))
	g.position = Vector3(0.0, size.y + 0.03, 0.0)
	item.add_child(g)
	var tw := g.create_tween().set_loops()
	tw.tween_interval(rng.randf_range(1.2, 3.5))
	tw.tween_property(mat, "albedo_color:a", 0.85, 0.12)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.35)


func _make_container(i: int, item: String) -> void:
	var s: Dictionary = spots[i]
	# the search box must stick out of the container's own collision on every side, or the crosshair ray hits the crate
	# and never the prompt (a big crate swallowed a 1 m box: an item nobody could search for - full run, 16 Nov)
	var size := Vector3(1.0, 0.9, 1.0)
	var mi := s.mesh as MeshInstance3D
	if mi != null and mi.mesh != null:
		var bb: AABB = mi.global_transform * mi.mesh.get_aabb()
		size = Vector3(maxf(1.0, bb.size.x + 0.3), maxf(0.9, minf(bb.size.y + 0.3, 2.4)), maxf(1.0, bb.size.z + 0.3))
	var ia: Node = sqd._create_interactable("EscSearch%d" % i, s.pos, size, I18N.t(String(s.prompt)), func() -> void: _search(i))
	ia.remove_meta("enabled_at")
	containers[i] = {"ia": ia, "item": item, "searched": false}


## A real padlock on the container's front; the container only opens with `key`.
func _lock_container(i: int, key: String, prompt: String) -> void:
	var c: Dictionary = containers[i]
	var s: Dictionary = spots[i]
	c["lock"] = key
	s["prompt"] = prompt
	(c.ia as Node).set_meta("prompt", I18N.t(prompt))
	var raw: Node3D = null
	if ResourceLoader.exists(PADLOCK_GLB):
		raw = (load(PADLOCK_GLB) as PackedScene).instantiate() as Node3D
	if raw == null:
		raw = EscapeItems._from_scene(EscapeItems.KIT, ["Lock_Body-V2_0", "Lock_Bar-V2_0"], "")
	var lk := EscapeItems._normalise(raw if raw != null else Node3D.new(), 0.11)
	sqd.get_parent().add_child(lk)
	var face := (s.stand as Vector3) - (s.pos as Vector3)
	face.y = 0.0
	face = face.normalized() if face.length() > 0.01 else Vector3.FORWARD
	# on the front face of the container, at the height of its lid / drawer
	var space := (sqd.player as Node3D).get_world_3d().direct_space_state
	var from := (s.pos as Vector3) + face * 1.2
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, (s.pos as Vector3) - face * 0.2, 1))
	var at: Vector3 = (hit.position as Vector3) + face * 0.025 if not hit.is_empty() else (s.pos as Vector3) + face * 0.3
	lk.global_position = at - Vector3(0, 0.06, 0)
	lk.rotation.y = atan2(face.x, face.z)
	c["lock_node"] = lk


func _unlock_container(i: int) -> void:
	var c: Dictionary = containers[i]
	c["lock"] = ""
	var lk = c.get("lock_node")
	if lk != null and is_instance_valid(lk):
		var tw := (lk as Node3D).create_tween()
		tw.tween_property(lk, "global_position", (lk as Node3D).global_position + Vector3(0, -0.35, 0), 0.35).set_ease(Tween.EASE_IN)
		tw.tween_callback((lk as Node3D).queue_free)
	c["lock_node"] = null


func _search(i: int) -> void:
	var c: Dictionary = containers[i]
	if c.searched:
		return
	var lock := String(c.get("lock", ""))
	if lock != "":
		if not inventory.call("has", lock):
			if not _sfx_file("res://assets/audio/sfx/escape/drawer_locked.ogg" if lock == "key_desk" else "", spots[i].pos):
				ItemSfx.play(get_tree(), "locked")
			_noise((spots[i].pos as Vector3), 0.25)
			_say(String(LOCKED_LINE.get(lock, "Locked.")))
			return
		inventory.call("remove", lock)
		if not _sfx_file("res://assets/audio/sfx/escape/padlock_open.ogg", spots[i].pos):
			ItemSfx.play(get_tree(), "unlock")
		if lock == "key_toolbox":
			get_tree().create_timer(0.45).timeout.connect(func() -> void: _sfx_file("res://assets/audio/sfx/escape/toolbox_open.ogg", spots[i].pos))
		_unlock_container(i)
	_noise((spots[i].pos as Vector3), SEARCH_NOISE)
	ItemSfx.play(get_tree(), "search")
	c.searched = true
	(c.ia as Node).call("set_enabled", false)
	var id := String(c.item)
	if id == "":
		_say(_pick(_empty_lines(String(spots[i].prompt))))
		return
	c.item = ""
	if not inventory.call("add", id, _amount(id)):
		c.item = id
		c.searched = false
		(c.ia as Node).call("set_enabled", true)
		_say("Hands are full. Can't carry more.")
		return
	placed[id].taken = true
	last_taken = id
	_found(id)
	if id == "phone":
		_phone_found()


func _take(id: String) -> void:
	var p: Dictionary = placed[id]
	if p.taken:
		return
	if not inventory.call("add", id, _amount(id)):
		_say("Hands are full. Can't carry more.")
		return
	p.taken = true
	last_taken = id
	if p.node != null and is_instance_valid(p.node):
		(p.node as Node3D).queue_free()
	p.node = null
	if p.ia != null and is_instance_valid(p.ia):
		(p.ia as Node).queue_free()
	p.ia = null
	_noise((sqd.player as Node3D).global_position, 0.2)
	_found(id)
	if id == "phone":
		_phone_found()


func _amount(id: String) -> int:
	return 2 if id in ["shells", "casings"] else 1


func _found(id: String) -> void:
	var kind := String(EscapeItems.info(id).get("kind", ""))
	var cue := "pickup"
	match kind:
		"key": cue = "pickup_keys"
		"tool": cue = "pickup_metal"
		"weapon": cue = "pickup_heavy"
		"note", "paper", "document": cue = "pickup_paper"
	ItemSfx.play(get_tree(), cue)
	if CHAIN_LINES.has(id):
		_say(String(CHAIN_LINES[id]))
	elif I18N.sub_lang() != "off":
		sqd._show_subtitle_raw(I18N.speaker("Noor"), I18N.sub_str("Found: %s") % I18N.sub_str(EscapeItems.item_name(id)), 2.6)
	refresh_guidance()
	if id != "phone":
		ItemInspect.present(sqd, id, sqd)


## Give one actionable next step from the current escape state.
func refresh_guidance() -> void:
	_car_prompt()
	_refresh_gate_prompt()
	if not is_instance_valid(sqd) or _done or car_state.gone or bool(sqd.get("game_ended")) or police_state >= 3:
		return
	var has_car_key := bool(inventory.call("has", "key_car")) or bool(car_state.key)
	var t := "Find the patio gate and see what is keeping it shut."
	var has_hammer := bool(inventory.call("has", "hammer"))
	if outside:
		if not is_instance_valid(_car_ia):
			t = "Follow the road away from the house."
		elif has_car_key:
			t = "Your car. Get to it. Now."
		else:
			t = "Find your car keys inside, or run for the road."
	elif bool(cap.get("gate_open")) or door_state.open:
		if is_instance_valid(_car_ia) and not has_car_key:
			t = "The way out is open. Find your car keys, or run for the road."
			if inventory.call("has", "key_desk"):
				t = "A drawer key. Find the locked drawer."
		elif bool(cap.get("gate_open")):
			t = "Get out through the open patio gate."
		else:
			t = "Get out through the open side door."
	elif _gate_inspected:
		t = _gate_objective()
	elif has_car_key:
		t = "You have your car keys. Find a way out of the house."
	elif bool(inventory.call("has", "key_desk")):
		t = "A drawer key. Find the locked drawer."
	elif has_hammer and (bool(inventory.call("has", "key_iron")) or bool(inventory.call("has", "screwdriver"))):
		t = "The side door: pull the boards, then the lock."
	elif bool(inventory.call("has", "key_basement")):
		t = "The cellar key. The grille over the cellar stairs."
	elif barrier_state.grille:
		t = "The cellar grille is open. Search downstairs."
	elif has_hammer:
		t = "The hammer pulls the boards on the side door. Its lock needs a key: search the cellar."
	elif bool(inventory.call("has", "key_toolbox")):
		t = "A toolbox key. Find the padlocked toolbox. Upstairs, maybe."
	if String(sqd.get("_objective_source")) != t:
		sqd.set_objective(t)


func _gate_objective() -> String:
	if not bool(gate_used.get("power", false)):
		if fuse_state == 1:
			return "Throw the main breaker to power the gate."
		return "The gate needs power. Find the fuse box."
	if not gate_used.chain:
		return "A chain... cutters. Search the rooms."
	if not gate_used.padlock:
		return "The gate's padlock needs a key."
	if not gate_used.winch:
		return "The winch is seized. Find a wrench."
	return "The gate has power. Go back and open it."


## Caught: he takes back the last thing you found and hides it again, somewhere new.
## [P0-09] The new spot must keep the whole escape solvable from the CURRENT state: not behind a barrier that is still
## shut, not inside a container whose key is still out of reach, and no other item may become unreachable because of
## it (unreachable_items() plays the lock chain forward). Tries a container or an open spot (random order), and only
## then falls back to the old spot (where the player already took it from).
func on_caught() -> void:
	reset_outside()
	wake_nadeem_key()
	if last_taken == "" or not inventory.call("has", last_taken) or last_taken == "shotgun" or not placed.has(last_taken):
		refresh_guidance()
		return
	var id := last_taken
	last_taken = ""
	inventory.call("remove", id, int(inventory.call("count", id)))
	var old := int(placed[id].spot)
	var avoid: Array = [(spots[old].pos as Vector3), (sqd.player as Node3D).global_position]
	var i := rehide_spot(id, avoid)
	if i < 0:
		i = old
		if not _rehide_ok(id, old, unreachable_items({id: -1}).size()):
			push_warning("[Escape] re-hide of %s: no solvable spot, kept the old one" % id)
	placed[id].spot = i
	placed[id].taken = false
	_materialise(id)
	_tag_hand_reach()
	refresh_guidance()
	print("[Escape] caught: %s re-hidden at spot %d (was %d)" % [id, i, old])
	get_tree().create_timer(4.6).timeout.connect(func() -> void:
		if is_instance_valid(sqd):
			sqd.show_subtitle("Noor", "The %s... he took it back." % EscapeItems.item_name(id).to_lower(), 3.2))


## [P0-09] A new spot for `id` (not in the inventory, not yet re-placed) that keeps the escape solvable, or -1.
func rehide_spot(id: String, avoid: Array) -> int:
	var baseline := unreachable_items({id: -1}).size()   # never make things worse than they already are
	var first := rng.randf() > 0.25
	for want_search in [first, not first]:   # (every storey already includes the ground floor: no ground-only pass)
		var tried: Array = []
		for _n in spots.size():
			var j := _pick_spot(bool(want_search), avoid, false, "", [], tried)
			if j < 0:
				break
			if _rehide_ok(id, j, baseline):
				return j
			tried.append(j)
	return -1


func _rehide_ok(id: String, spot_i: int, baseline: int) -> bool:
	var left := unreachable_items({id: spot_i})
	return not (id in left) and left.size() <= baseline


## [P0-09] Items still in the world that the player could NOT get from the current state, playing the lock chain
## forward: a spot counts only when _reachable() passes and no shut barrier is in the way (the cellar grille opens with
## key_basement, the stair boards with the hammer); a locked container needs its key first. `override` maps an item
## id to a spot index to test (-1 = the item is out of the world). Taken and dormant items are skipped; what the
## player carries counts as already held.
func unreachable_items(override: Dictionary = {}) -> Array:
	return _closure(override).pending


## [P0-09] The lock chain played forward (see unreachable_items). Returns {pending, have, grille, planks}.
func _closure(override: Dictionary = {}) -> Dictionary:
	var have := {}
	var pending: Array = []
	for id in placed:
		var p: Dictionary = placed[id]
		if override.has(id):
			if int(override[id]) >= 0:
				pending.append(id)
			continue
		if bool(p.get("dormant", false)):
			continue
		if bool(p.taken):
			have[id] = true
			continue
		pending.append(id)
	for id in ["key_basement", "key_toolbox", "key_desk", "hammer", "crowbar"]:
		if inventory != null and bool(inventory.call("has", id)):
			have[id] = true
	var grille := bool(barrier_state.grille) or have.has("key_basement")
	var planks := bool(barrier_state.planks) or have.has("hammer") or have.has("crowbar")
	var changed := true
	while changed and not pending.is_empty():
		changed = false
		for id in pending.duplicate():
			var si := int(override.get(id, placed[id].spot))
			if si < 0 or si >= spots.size():
				continue
			var s: Dictionary = spots[si]
			var dy: float = (s.stand as Vector3).y - (cap.get("spawn_pos") as Vector3).y
			if (dy < -1.2 and not grille) or (dy > 1.2 and not planks):
				continue
			if not _reachable(s, si):
				continue
			if containers.has(si):
				var lock := String((containers[si] as Dictionary).get("lock", ""))
				if lock != "" and not have.has(lock):
					continue
			pending.erase(id)
			have[id] = true
			changed = true
			if id == "key_basement":
				grille = true
			if id == "hammer" or id == "crowbar":
				planks = true
	return {"pending": pending, "have": have, "grille": grille, "planks": planks}


# ---- the patio gate ---------------------------------------------------------------------------------------------------
## Called by CaptiveChapter when the player uses the gate. Applies whatever the inventory can do; true when it opens.
func try_gate() -> bool:
	_gate_inspected = true
	var did := false
	if not gate_used.chain and inventory.call("has", "cutters"):
		gate_used.chain = true
		did = true
		if sqd.gate_chain_mesh:
			sqd.gate_chain_mesh.visible = false
		ItemSfx.play(get_tree(), "unlock")
	if not gate_used.padlock and inventory.call("has", "key_padlock"):
		gate_used.padlock = true
		did = true
		inventory.call("remove", "key_padlock")
		ItemSfx.play(get_tree(), "unlock")
	if not gate_used.winch and inventory.call("has", "wrench"):
		gate_used.winch = true
		did = true
		ItemSfx.play(get_tree(), "load")
	var left: Array = []
	if not gate_used.chain:
		left.append("a chain")
	if not gate_used.padlock:
		left.append("a padlock")
	if not gate_used.winch:
		left.append("a winch bolt rusted solid")
	if not bool(gate_used.get("power", false)):
		left.append("no power to the winch motor")
	if left.is_empty():
		return true
	if not did:
		ItemSfx.play(get_tree(), "locked")
	_noise((sqd.player as Node3D).global_position, 0.5)
	_say(("Still locked: %s." if did else "The gate won't move: %s.") % ", ".join(left))
	refresh_guidance()
	return false


func _refresh_gate_prompt() -> void:
	var proxy := cap.get("gate_ia") as Node
	if not is_instance_valid(proxy) or bool(cap.get("gate_open")):
		return
	if not _gate_inspected:
		proxy.set_meta("prompt", I18N.t("The gate is chained and padlocked"))
		return
	var remaining := 0
	for requirement in ["chain", "padlock", "winch", "power"]:
		if not bool(gate_used.get(requirement, false)):
			remaining += 1
	proxy.set_meta("prompt", I18N.t("Open the gate") if remaining == 0 else I18N.tf("Use the gate (%d more needed)", [remaining]))


# ---- the third way out: Arham's own car in the yard, facing a boarded wooden gate -------------------------------------
# He drove Arham here in Arham's car. The wheel nuts are loose (tyre iron), the battery clamp is off (wrench - the same
# wrench the patio gate's winch needs), the key is hidden. Starting it is LOUD: he comes running; then ram the gate.
const CAR_SCENE := "res://scenes/vehicles/wagon_model.tscn"
const CAR_SCALE := 0.72
var car_state: Dictionary = {"wheel": false, "battery": false, "key": false, "gone": false}
var _car: Node3D = null
var _car_spot := Vector3.INF
var _car_dir := Vector3.FORWARD      # nose direction (toward the wall it rams)
var _car_ia: Node = null
var _garage_vis: Node3D = null
var _garage_block: StaticBody3D = null
var _car_light: SpotLight3D = null


## A flat, clear 5.4 x 2.6 m patch of yard (outside the house), 3.5-6 m from a plot wall, the car facing that wall.
func _find_car_spot(a: AABB) -> void:
	var cells: Array = house.get("reachable")
	var hb := _world_aabb(house.get("house_aabb"))
	var keys := {}
	for c in cells:
		keys[Vector2i(roundi(c.x / 0.6), roundi(c.z / 0.6))] = c.y
	var gate_pos: Vector3 = cap.get("gate_pos")
	var best := INF
	for c in cells:
		var cc: Vector3 = c
		if Rect2(hb.position.x - 0.8, hb.position.z - 0.8, hb.size.x + 1.6, hb.size.z + 1.6).has_point(Vector2(cc.x, cc.z)):
			continue
		if cc.distance_to(gate_pos) < 8.0 or cc.distance_to(_door_pos) < 8.0:
			continue
		for side in [[absf(cc.z - a.end.z), Vector3(0, 0, 1)], [absf(cc.z - a.position.z), Vector3(0, 0, -1)], [absf(cc.x - a.end.x), Vector3(1, 0, 0)], [absf(cc.x - a.position.x), Vector3(-1, 0, 0)]]:
			var d: float = side[0]
			if d < 3.5 or d > 6.0:
				continue
			var dir: Vector3 = side[1]
			var along_z := absf(dir.z) > 0.5
			var ok := true
			for i in range(-4, 5):
				for j in range(-2, 3):
					var k := Vector2i(roundi(cc.x / 0.6) + (j if along_z else i), roundi(cc.z / 0.6) + (i if along_z else j))
					if not keys.has(k) or absf(float(keys[k]) - cc.y) > 0.25:
						ok = false
						break
				if not ok:
					break
			if not ok:
				continue
			var score := absf(d - 4.6)
			if score < best:
				best = score
				_car_spot = cc
				_car_dir = dir


func _build_car(root: Node3D, floor_y: float) -> void:
	if _car_spot == Vector3.INF:
		print("[Escape] no room for the car: two exits this game")
		return
	var ps := load(CAR_SCENE) as PackedScene
	if ps == null:
		return
	_car = ps.instantiate() as Node3D
	sqd.get_parent().add_child(_car)
	# the wagon model faces +Z at yaw 0
	_car.global_transform = Transform3D(Basis(Vector3.UP, atan2(_car_dir.x, _car_dir.z)).scaled(Vector3.ONE * CAR_SCALE), _car_spot + Vector3(0, 0.0, 0))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.5, 2.1, 6.1)
	cs.shape = bs
	cs.position = Vector3(0, 1.1, 0)
	body.add_child(cs)
	_car.add_child(body)
	var side := Vector3(-_car_dir.z, 0, _car_dir.x)
	var car_ia_size := Vector3(1.8, 1.4, 0.8) if absf(_car_dir.x) > 0.5 else Vector3(0.8, 1.4, 1.8)
	_car_ia = sqd._create_interactable("EscCar", _car_spot + side * 1.35 + Vector3(0, 1.0, 0), car_ia_size, I18N.t("Noor's car"), _use_car)
	_car_ia.remove_meta("enabled_at")
	car_state.wheel = true      # his own car: nothing wrong with it - only the keys are missing
	car_state.battery = true
	_car_prompt()
	return
	# (old garage version, unused) the boarded wooden gate in the wall in front of the bumper
	var wall_pt := _car_spot + _car_dir * 5.0
	_garage_vis = Node3D.new()
	root.add_child(_garage_vis)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.48, 0.37, 0.27)
	wood.roughness = 0.95
	if ResourceLoader.exists("res://assets/environment/halloween/WoodPlanksOld.jpg"):
		wood.albedo_texture = load("res://assets/environment/halloween/WoodPlanksOld.jpg")
		wood.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	var across := Vector3(-_car_dir.z, 0, _car_dir.x)
	for k in 11:
		var pm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.34, 2.7 + rng.randf_range(-0.15, 0.15), 0.06)
		pm.mesh = bm
		pm.material_override = wood
		_garage_vis.add_child(pm)
		pm.global_transform = Transform3D(Basis(Vector3.UP, atan2(across.x, across.z) - PI * 0.5), Vector3(wall_pt.x, floor_y + 1.35, wall_pt.z) + across * (-1.8 + k * 0.36) - _car_dir * 0.15)
	for h in [0.6, 2.1]:
		var bar := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(4.0, 0.16, 0.06)
		bar.mesh = bb
		bar.material_override = wood
		_garage_vis.add_child(bar)
		bar.global_transform = Transform3D(Basis(Vector3.UP, atan2(across.x, across.z) - PI * 0.5), Vector3(wall_pt.x, floor_y + h, wall_pt.z) - _car_dir * 0.22)
	_garage_block = sqd._static_box(sqd.get_parent(), Vector3(4.2, 3.0, 4.2), Vector3(wall_pt.x, floor_y + 1.5, wall_pt.z) + _car_dir * 1.9, "GarageGateBlock")


const CAR_ACTIONS := [
	["wheel", "tire_iron", "Tighten the wheel nuts", "Wheel needs a tyre iron"],
	["battery", "wrench", "Reconnect the battery", "Battery needs a wrench"],
	["key", "key_car", "Insert the car keys", "Car keys needed"],
]


func _use_car() -> void:
	if car_state.gone:
		return
	match _car_action():
		"wheel":
			car_state.wheel = true
			ItemSfx.play(get_tree(), "load")
			_noise((sqd.player as Node3D).global_position, 0.45)
			_say("Wheel nuts were loose... tight now.")
		"battery":
			car_state.battery = true
			ItemSfx.play(get_tree(), "unlock")
			_say("Battery terminal was off. Back on.")
		"key":
			car_state.key = true
			inventory.call("remove", "key_car")
			ItemSfx.play(get_tree(), "pickup_keys")
		"start":
			_start_car()
			return
		_:
			ItemSfx.play(get_tree(), "locked")
			_noise((sqd.player as Node3D).global_position, 0.5)
	_car_prompt()


func _car_action() -> String:
	var missing := false
	for requirement in CAR_ACTIONS:
		if not bool(car_state[requirement[0]]):
			missing = true
			if inventory.call("has", requirement[1]):
				return requirement[0]
	return "" if missing else "start"


func _car_prompt() -> void:
	if not is_instance_valid(_car_ia) or car_state.gone:
		return
	var action := _car_action()
	var prompt := "Start the car"
	for requirement in CAR_ACTIONS:
		if action == requirement[0]:
			prompt = requirement[2]
			break
		if action == "" and not bool(car_state[requirement[0]]):
			prompt = requirement[3]
			break
	_car_ia.set_meta("prompt", I18N.t(prompt))


## The car escape, after the petrol station's get-in (developer, 16 Nov: "the player passed up through the roof while it
## drove; fix getting in; drive ahead, then black, then the story"):
##  1. the driver's door swings open; a cabin camera glides from Noor's eyes, down through the door, into the seat
##  2. the door shuts; the key, the starter grinds twice, catches; headlights on the track ahead
##  3. Chachu comes round the wall, running; Noor glances back at him, then the road; the car pulls away down the track
##  4. the camera is placed from the car's DriverEye every frame (the body is hidden and parked): it can never leave the
##     cabin, so no roof clipping; free look with the mouse / a finger, easing back to the road
##  5. 6 s down the track into the trees, the fade to black and the ending's lines.
var _drive_cam: Camera3D = null
var _cab_yaw := 0.0
var _cab_pitch := 0.0
var _cab_idle := 0.0
var _glance := 0.0            # 0..1: eyes on Chachu behind the car
var _drive_t := 0.0
var _driving := false

func _start_car() -> void:
	sqd.select_escape_ending("car")
	sqd.set("_escape_committed", true)
	sqd.player.set("cine_lock", true)
	car_state.gone = true
	_done = true   # committed: the ending is coming, nothing else may end the game now
	(_car_ia as Node).call("set_enabled", false)
	var p := (sqd.player as Node3D)
	var g = sqd.guest_stalker
	if g != null and is_instance_valid(g):
		g.set_meta("story_cinematic_lock", true)   # he can no longer catch: the car is the end
	p.set_physics_process(false)
	p.set_process_input(false)
	p.set("velocity", Vector3.ZERO)
	for layer: CanvasLayer in p.find_children("*", "CanvasLayer", true, false):
		layer.hide()   # no prompt / crosshair over the cabin
	sqd.set_objective("")
	var oc = sqd.get("_obj_container")
	if oc is CanvasItem:
		(oc as CanvasItem).hide()
	var door := _car.get_node_or_null("LDoor") as Node3D
	var eye := _car.get_node_or_null("DriverEye") as Node3D
	var sign := float(_car.get_meta("door_open_sign", 1.0))
	_car_sfx("res://assets/audio/real/horror/car_door_open.ogg", -6.0)
	if door != null:
		create_tween().tween_property(door, "rotation_degrees:y", 62.0 * sign, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# 1. the glide into the seat (an arc: out to the open door, a dip as he ducks under the roof line, into the seat)
	var pcam := p.get_node_or_null("Head/Camera3D") as Camera3D
	_drive_cam = Camera3D.new()
	_drive_cam.name = "EscapeCarCamera"
	_drive_cam.fov = pcam.fov if pcam != null else 72.0
	_drive_cam.near = 0.03   # the cabin is small: the pillars and the roof lining stay out of the near plane
	sqd.get_parent().add_child(_drive_cam)
	_drive_cam.global_transform = pcam.global_transform if pcam != null else p.global_transform
	_drive_cam.make_current()
	await get_tree().create_timer(0.35).timeout
	var from := _drive_cam.global_transform
	var to := _seat_transform(eye)
	var door_pt := (door.global_position if door != null else to.origin) + Vector3(0, 0.05, 0)
	var outside_pt := from.origin.lerp(door_pt, 0.6)
	var duck := door_pt.lerp(to.origin, 0.5) + Vector3(0, -0.12, 0)
	var q0 := from.basis.get_rotation_quaternion()
	var q1 := to.basis.get_rotation_quaternion()
	var gl := create_tween()
	gl.tween_method(func(k: float) -> void:
		# quadratic Bezier, from -> outside the door -> ducked -> seat
		var c1 := from.origin.lerp(outside_pt, k).lerp(outside_pt.lerp(duck, k), k)
		var c2 := outside_pt.lerp(duck, k).lerp(duck.lerp(to.origin, k), k)
		var pos := c1.lerp(c2, k)
		var tilt := Basis(Vector3.RIGHT, -sin(k * PI) * 0.12)   # the head bows going under the roof
		_drive_cam.global_transform = Transform3D(Basis(q0.slerp(q1, k)) * tilt, pos), 0.0, 1.0, 1.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await gl.finished
	# the body rides along, hidden (its flashlight off with it): the guest, the sound and the save all stay sane
	p.visible = false
	p.global_position = to.origin - Vector3(0, 1.1, 0)
	_driving = true
	_drive_t = 0.0
	if door != null:
		create_tween().tween_property(door, "rotation_degrees:y", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(0.3).timeout
	_car_sfx("res://assets/audio/real/horror/car_door_close.ogg", -3.0)
	Engine.set_meta("storm_in_car", true)
	await get_tree().create_timer(0.6).timeout
	# 2. the key; the starter grinds twice - loud - then catches
	_say("Come on... come on, start...")
	# Hydrogen's one-file start (grind at 0 s, grind at 1.4 s, the catch at 2.5 s) matches the shakes below
	const START_ESC := "res://assets/audio/real/horror/car_start_escape.ogg"
	var one_file := ResourceLoader.exists(START_ESC)
	if one_file:
		_car_sfx(START_ESC, -2.0)
	else:
		ItemSfx.play(get_tree(), "load")
	_noise(_car_spot, 1.0)
	_shake_cab(0.6, 0.004)
	await get_tree().create_timer(1.4).timeout
	if not one_file:
		ItemSfx.play(get_tree(), "load")
	_shake_cab(0.6, 0.004)
	await get_tree().create_timer(1.1).timeout
	if not one_file:
		var eng := AudioStreamPlayer3D.new()
		eng.stream = load("res://assets/audio/real/horror/car_start.ogg")
		eng.unit_size = 10.0
		eng.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		_car.add_child(eng)
		eng.play()
	_shake_cab(1.2, 0.008)
	var idle := _car_loop("res://assets/audio/real/horror/car_idle_loop.ogg", -9.0)
	_car_light = SpotLight3D.new()
	_car_light.spot_range = 26.0
	_car_light.spot_angle = 32.0
	_car_light.spot_attenuation = 0.8
	_car_light.light_energy = 3.2
	_car_light.light_color = Color(1.0, 0.95, 0.8)
	_car_light.shadow_enabled = false
	_car.add_child(_car_light)
	_car_light.global_transform = Transform3D(Basis.looking_at(_car_dir + Vector3(0, -0.08, 0), Vector3.UP), _car_spot + _car_dir * 2.5 + Vector3(0, 0.75, 0))
	# the tail lights: a red wash on the track behind (it is what lights him when Noor looks back). A spot aimed back
	# from the bumper, so none of the red spills forward into the cabin.
	var tail := SpotLight3D.new()
	tail.light_color = Color(1.0, 0.12, 0.08)
	tail.light_energy = 2.2
	tail.spot_range = 11.0
	tail.spot_angle = 55.0
	tail.shadow_enabled = false
	_car.add_child(tail)
	tail.global_transform = Transform3D(Basis.looking_at(-_car_dir + Vector3(0, -0.15, 0), Vector3.UP), _car_spot - _car_dir * 2.4 + Vector3(0, 0.55, 0))
	await get_tree().create_timer(0.9).timeout
	# 3. he comes round the wall, running - too late. Noor looks back at him, then at the road
	if g != null and is_instance_valid(g):
		# out of the gate, beside the car: the look goes through the side glass, not into the B-pillar
		var gp: Vector3 = cap.get("gate_pos")
		var at: Vector3 = gp + (cap.get("gate_outward") as Vector3) * 1.5
		var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 3, 0), at - Vector3(0, 4, 0), 1))
		g.global_position = (hit.position as Vector3) + Vector3(0, 0.05, 0) if not hit.is_empty() else at
		g.look_at(Vector3(_car_spot.x, g.global_position.y, _car_spot.z), Vector3.UP)
		g.visible = true
		g.set("state", 2)
	var gt := create_tween()
	gt.tween_property(self, "_glance", 1.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	gt.tween_interval(0.8)
	gt.tween_property(self, "_glance", 0.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_say("GO! MOVE!")
	await get_tree().create_timer(1.0).timeout
	_car_sfx("res://assets/audio/real/horror/car_gear.ogg", -4.0)
	const GRAVEL := "res://assets/audio/real/horror/car_gravel_loop.ogg"   # Hydrogen 0-100 part 6 (the dirt track)
	var roll := _car_loop(GRAVEL if ResourceLoader.exists(GRAVEL) else "res://assets/audio/real/horror/car_asphalt_loop.ogg", -30.0)
	# 4. down the track: 0 -> ~40 km/h in 6 s, the tyres on the gravel rise as the idle fades into the rev
	var start := _car.global_position
	var dist := 34.0
	# [20 Nov] the wheels roll with the distance travelled (the whole car slid on still tyres)
	var wheels: Array[Node3D] = []
	for wn in ["FLWheel", "FRWheel", "RLWheel", "RRWheel"]:
		var w := _car.find_child(wn, true, false) as Node3D
		if w != null:
			wheels.append(w)
	var wheel_x0: Array[float] = []
	for w in wheels:
		wheel_x0.append(w.rotation.x)
	var dv := create_tween()
	dv.tween_method(func(k: float) -> void:
		var d := dist * k * k   # constant acceleration
		_car.global_position = start + _car_dir * d
		for wi in wheels.size():
			wheels[wi].rotation.x = wheel_x0[wi] - d / 0.33   # tyre radius ~0.33 m
		p.global_position = _seat_transform(eye).origin - Vector3(0, 1.1, 0)
		if roll != null:
			roll.volume_db = lerpf(-30.0, -8.0, minf(k * 2.0, 1.0))
			roll.pitch_scale = lerpf(0.7, 1.15, k)
		if idle != null:
			idle.pitch_scale = lerpf(1.0, 1.6, k)
			idle.volume_db = lerpf(-9.0, -5.0, k), 0.0, 1.0, 6.0)
	const REV := "res://assets/audio/real/horror/car_rev_away.ogg"   # 0 -> 40 km/h in the cabin, 6 s (Hydrogen)
	if ResourceLoader.exists(REV):
		_car_sfx(REV, -4.0)
	await get_tree().create_timer(3.6).timeout
	# 5. into the trees: black, and the story is told (the epilogue fades in over 1.4 s while the car still drives)
	if not bool(sqd.get("game_ended")):
		sqd._trigger_game_completion_ending()
	await get_tree().create_timer(4.0).timeout
	for a in [idle, roll]:
		if a != null and is_instance_valid(a):
			create_tween().tween_property(a, "volume_db", -60.0, 2.0)


## The driver's eyes looking down the track (the DriverEye marker of the wagon model; a fallback above the seat).
func _seat_transform(eye: Node3D) -> Transform3D:
	var pos := eye.global_position if eye != null else _car.global_position + Vector3(0, 1.15, 0)
	# 6 cm lower and a little down: the wheel and the dash in the bottom of the view, the track ahead in the middle
	return Transform3D(Basis.looking_at(_car_dir, Vector3.UP) * Basis(Vector3.RIGHT, -0.11), pos + Vector3(0, -0.06, 0))


var _cab_shake := 0.0
var _cab_shake_amp := 0.0

func _shake_cab(seconds: float, amp: float) -> void:
	_cab_shake = maxf(_cab_shake, seconds)
	_cab_shake_amp = maxf(_cab_shake_amp, amp)


## The cabin camera, every frame while seated: the eyes from the car's own marker (so the view rides inside the cabin),
## the free look, the glance back at Chachu, the engine shiver and the road bumps once moving.
func _update_drive_cam(delta: float) -> void:
	if not _driving or _drive_cam == null or not is_instance_valid(_drive_cam) or _car == null:
		return
	_drive_t += delta
	var oc = sqd.get("_obj_container")
	if oc is CanvasItem and (oc as CanvasItem).visible:
		(oc as CanvasItem).hide()   # the director's HUD layout shows it again on its own; not over the cabin
	var eye := _car.get_node_or_null("DriverEye") as Node3D
	var seat := _seat_transform(eye)
	_cab_idle += delta
	if _cab_idle > 1.6:
		_cab_yaw = lerpf(_cab_yaw, 0.0, 1.0 - exp(-1.8 * delta))
		_cab_pitch = lerpf(_cab_pitch, 0.0, 1.0 - exp(-1.8 * delta))
	var yaw := _cab_yaw
	var g = sqd.guest_stalker if sqd != null else null
	if _glance > 0.001 and g != null and is_instance_valid(g):
		var to: Vector3 = (g as Node3D).global_position + Vector3(0, 1.4, 0) - seat.origin
		var fl := Vector3(to.x, 0, to.z)
		if fl.length() > 0.1:
			var rel := wrapf(atan2(-fl.x, -fl.z) - atan2(-_car_dir.x, -_car_dir.z), -PI, PI)
			yaw = lerpf(yaw, clampf(rel, -2.0, 2.0), _glance)   # over the shoulder, as far as a neck turns
	var calm := A11y.reduce_motion_strength > 0.5
	var spd := clampf(_self_speed() / 11.0, 0.0, 1.0)
	var bump := Vector3(sin(_drive_t * 29.0) * 0.001, sin(_drive_t * 21.0) * 0.0015 + sin(_drive_t * 2.7) * 0.006 * spd, 0.0)
	if _cab_shake > 0.0:
		_cab_shake -= delta
		bump += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _cab_shake_amp
	else:
		_cab_shake_amp = 0.0
	if calm:
		bump *= 0.2
	var sw := _car.get_node_or_null("SteeringWheel") as Node3D
	if sw != null and spd > 0.05:
		sw.rotation.z = sin(_drive_t * 1.3) * 0.12 * spd + sin(_drive_t * 3.7) * 0.03 * spd   # small corrections on the ruts
	var b := seat.basis * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _cab_pitch)
	_drive_cam.global_transform = Transform3D(b, seat.origin + b * bump)


var _last_car_pos := Vector3.INF
var _car_speed := 0.0

func _self_speed() -> float:
	if _car == null:
		return 0.0
	var pnow := _car.global_position
	if _last_car_pos != Vector3.INF:
		var dt := get_process_delta_time()
		if dt > 0.0:
			_car_speed = lerpf(_car_speed, pnow.distance_to(_last_car_pos) / dt, 0.2)
	_last_car_pos = pnow
	return _car_speed


func _unhandled_input(event: InputEvent) -> void:
	if not _driving:
		return
	var rel := Vector2.ZERO
	if event is InputEventMouseMotion:
		rel = (event as InputEventMouseMotion).relative * 0.0025
	elif event is InputEventScreenDrag:
		rel = (event as InputEventScreenDrag).relative * 0.004
	if rel != Vector2.ZERO:
		_cab_idle = 0.0
		_cab_yaw = clampf(_cab_yaw - rel.x, -1.6, 1.6)
		_cab_pitch = clampf(_cab_pitch - rel.y, -0.45, 0.35)


func _car_sfx(path: String, db: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var a := AudioStreamPlayer.new()
	a.stream = load(path)
	a.volume_db = db
	a.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
	a.finished.connect(a.queue_free)
	add_child(a)
	a.play()


func _car_loop(path: String, db: float) -> AudioStreamPlayer:
	if not ResourceLoader.exists(path):
		return null
	var a := AudioStreamPlayer.new()
	var st := load(path)
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	a.stream = st
	a.volume_db = db
	a.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
	add_child(a)
	a.play()
	return a


# ---- the figure in the lightning (captive house) ---------------------------------------------------------------------
## A flash through the boarded windows: for a third of a second Chachu stands at the end of the hall, looking at you.
## The next flash, 1.8 s later, shows the same hall empty. No sting, no line (the petrol station's tree-line trick,
## indoors). Only while he is far away and not hunting you, at most every 100-160 s, never in the first minute.
var _fig_t := 60.0
var _fig_busy := false

func _tick_flash_figure(delta: float) -> void:
	_fig_t -= delta
	if _fig_t > 0.0 or _fig_busy or _done or outside or not bool(cap.get("active")):
		return
	_fig_t = 4.0   # try again soon if this moment does not fit
	if bool(sqd.get("game_ended")) or bool(sqd.get("_catch_active")) or bool(sqd.get("is_hiding")):
		return
	var g = sqd.guest_stalker
	var p := sqd.player as Node3D
	if g != null and is_instance_valid(g):
		if int(g.get("state")) == 2 or (g as Node3D).global_position.distance_to(p.global_position) < 14.0:
			return
	var cam := get_viewport().get_camera_3d()
	if cam == null or randf() > 0.5:
		return
	var spot := _flash_spot(cam)
	if spot == Vector3.INF:
		return
	_fig_t = randf_range(100.0, 160.0)
	_flash_figure(spot, cam)


## A floor cell 5-11 m ahead in the view, on this storey, in plain sight of the camera.
func _flash_spot(cam: Camera3D) -> Vector3:
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	if fwd.length() < 0.1:
		return Vector3.INF
	fwd = fwd.normalized()
	var eye := cam.global_position
	var cells: Array = house.get("reachable")
	var space := cam.get_world_3d().direct_space_state
	var ex: Array[RID] = [(sqd.player as CollisionObject3D).get_rid()]
	var tries := 0
	for c in cells:
		var cv: Vector3 = c
		var to := cv - eye
		var flat := Vector2(to.x, to.z)
		var d := flat.length()
		if d < 5.0 or d > 11.0 or absf(cv.y - (eye.y - 1.5)) > 1.0:
			continue
		if Vector3(to.x, 0, to.z).normalized().dot(fwd) < 0.94:   # within ~20 degrees of where he looks
			continue
		tries += 1
		if tries > 24:
			break
		var q := PhysicsRayQueryParameters3D.create(eye, cv + Vector3(0, 1.5, 0), 1)
		q.exclude = ex
		if space.intersect_ray(q).is_empty():
			return cv
	return Vector3.INF


func _flash_figure(spot: Vector3, cam: Camera3D) -> void:
	var fig: Node3D = sqd.get("uncle_actor") as Node3D
	if fig == null or not is_instance_valid(fig):
		return
	_fig_busy = true
	var prev_xf := fig.global_transform
	var prev_vis := fig.visible
	fig.visible = false
	fig.global_position = spot + Vector3(0, 0.02, 0)
	var to := cam.global_position - spot
	fig.rotation.y = atan2(-to.z, to.x)   # the rig faces +X at yaw 0
	print("[Escape] figure in the lightning at %s (%.1f m)" % [str(spot.snapped(Vector3.ONE * 0.1)), Vector2(to.x, to.z).length()])
	var storm_s := load("res://scripts/world/storm.gd")
	storm_s.call("strike", get_tree(), true)
	await get_tree().create_timer(0.04).timeout
	if is_instance_valid(fig):
		fig.visible = true
	await get_tree().create_timer(0.36).timeout
	if is_instance_valid(fig):
		fig.visible = prev_vis
		fig.global_transform = prev_xf
	await get_tree().create_timer(1.8).timeout
	storm_s.call("strike", get_tree(), false)   # the same hall again: nobody
	_fig_busy = false


# ---- stair barriers: an iron grille over the cellar stairs (rusted key), planks across the stairs up (crowbar / hammer) --
var barrier_state: Dictionary = {"grille": false, "planks": false}
var _grille_body: StaticBody3D = null
var _grille_vis: Node3D = null
var _planks_body: StaticBody3D = null
var _planks_vis: Node3D = null
var _grille_ia: Node = null
var _planks_ia: Node = null


func _build_barriers() -> void:
	var PK := preload("res://scripts/world/prop_kit.gd")
	var g: Vector3 = house.call("to_world", GRILLE_AT)
	_grille_vis = PK.piece("res://assets/environment/halloween/halloween.fbx", ["Fence_Metal_05"], 1.4, true)
	sqd.get_parent().add_child(_grille_vis)
	_grille_vis.global_position = g
	_grille_vis.rotation.y = PI * 0.5   # spans the 1.3 m stair width (along Z)
	_grille_vis.scale = Vector3(1.0, 0.85, 1.0)
	_grille_body = sqd._static_box(sqd.get_parent(), Vector3(0.15, 2.4, 1.5), g + Vector3(0, 1.2, 0), "CellarGrille")
	_grille_ia = sqd._create_interactable("EscGrille", g + Vector3(-0.5, 1.1, 0), Vector3(0.6, 1.6, 1.4), I18N.t("A padlocked grille"), _use_grille)
	_grille_ia.remove_meta("enabled_at")
	var p: Vector3 = house.call("to_world", PLANKS_AT)
	_planks_vis = Node3D.new()
	sqd.get_parent().add_child(_planks_vis)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.38, 0.27)
	wood.roughness = 0.95
	if ResourceLoader.exists("res://assets/environment/halloween/WoodPlanksOld.jpg"):
		wood.albedo_texture = load("res://assets/environment/halloween/WoodPlanksOld.jpg")
		wood.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	for k in 4:
		var pm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.18, 1.55)
		pm.mesh = bm
		pm.material_override = wood
		_planks_vis.add_child(pm)
		pm.global_position = p + Vector3(0.12, 0.35 + k * 0.42, 0)
		pm.rotation_degrees = Vector3(rng.randf_range(-12.0, 12.0), 0, 0)
	_planks_body = sqd._static_box(sqd.get_parent(), Vector3(0.15, 2.2, 1.5), p + Vector3(0.12, 1.1, 0), "StairPlanks")
	_planks_ia = sqd._create_interactable("EscPlanks", p + Vector3(0.6, 1.1, 0), Vector3(0.6, 1.6, 1.4), I18N.t("Boards nailed across the stairs"), _use_planks)
	_planks_ia.remove_meta("enabled_at")
	# developer, 16 Nov: the stairs are open from the start (both floors to explore); the house is gated by its
	# padlocks and keys instead, so the stair boards are removed at once
	_open_planks(false)


func _use_grille() -> void:
	if barrier_state.grille:
		return
	if not inventory.call("has", "key_basement"):
		ItemSfx.play(get_tree(), "locked")
		_noise((sqd.player as Node3D).global_position, 0.3)
		_say("Padlocked grille over the cellar stairs. Smells like oil and rust down there.")
		return
	inventory.call("remove", "key_basement")
	_open_grille()
	refresh_guidance()
	ItemSfx.play(get_tree(), "unlock")


## The hunter's grid A* caches "blocked" per cell; a removed barrier must be forgotten or he can never follow.
func _forget_hunter_grid() -> void:
	var g = sqd.guest_stalker
	if g == null or not is_instance_valid(g):
		return
	var nav = g.get("_nav")
	var agent = nav.get("_agent") if nav != null else null
	if agent != null:
		(agent.get("_cache") as Dictionary).clear()


func _open_grille() -> void:
	barrier_state.grille = true
	if _grille_body != null:
		_grille_body.queue_free()
	_forget_hunter_grid.call_deferred()
	if _grille_ia != null:
		(_grille_ia as Node).call("set_enabled", false)
	if _grille_vis != null:
		create_tween().tween_property(_grille_vis, "rotation:y", _grille_vis.rotation.y + 1.6, 0.9)


func _use_planks() -> void:
	if barrier_state.planks:
		return
	if not (inventory.call("has", "crowbar") or inventory.call("has", "hammer")):
		ItemSfx.play(get_tree(), "locked")
		_say("Boards nailed right across the stairs. Need something to pry them off.")
		return
	ItemSfx.play(get_tree(), "boards")
	_noise((sqd.player as Node3D).global_position, 0.85)
	_open_planks(true)


func _open_planks(animate: bool) -> void:
	barrier_state.planks = true
	if _planks_body != null:
		_planks_body.queue_free()
	_forget_hunter_grid.call_deferred()
	if _planks_ia != null:
		(_planks_ia as Node).call("set_enabled", false)
	if _planks_vis != null:
		if animate:
			var tw := create_tween()
			for c in _planks_vis.get_children():
				tw.tween_property(c, "global_position", (c as Node3D).global_position + Vector3(0.6, -1.0, 0), 0.22)
			tw.tween_callback(_planks_vis.queue_free)
		else:
			_planks_vis.queue_free()


# ---- the weapon chest -------------------------------------------------------------------------------------------------
func _place_chest() -> void:
	if secret_gun:   # the gun is in Dadi's room, behind a number lock
		chest_state.spot = -1
		_chest_ia = secret.get("cabinet_ia")
		_chest_lock = secret.get("cabinet_lock")
		return
	var cands: Array = []
	for i in spots.size():
		var nm := String((spots[i].mesh as Node).name).to_lower()
		if nm.begins_with("cofre"):
			cands.append(i)
	if cands.is_empty():
		for i in spots.size():
			if spots[i].type == "search":
				cands.append(i)
	if cands.is_empty():
		return
	var i: int = cands[rng.randi_range(0, cands.size() - 1)]
	chest_state.spot = i
	var s: Dictionary = spots[i]
	var raw := EscapeItems._from_scene(EscapeItems.KIT, ["Lock_Body-V2_0", "Lock_Bar-V2_0"], "")
	_chest_lock = EscapeItems._normalise(raw if raw != null else Node3D.new(), 0.09)
	sqd.get_parent().add_child(_chest_lock)
	var face := (s.stand as Vector3) - (s.pos as Vector3)
	face.y = 0.0
	face = face.normalized() if face.length() > 0.01 else Vector3.FORWARD
	_chest_lock.global_position = (s.pos as Vector3) + face * 0.42 - Vector3(0, 0.05, 0)
	_chest_lock.rotation.y = atan2(face.x, face.z)
	_chest_ia = sqd._create_interactable("EscChest", s.pos, Vector3(1.1, 0.9, 1.1), I18N.t("A padlocked chest"), _use_chest)
	_chest_ia.remove_meta("enabled_at")


func _use_chest() -> void:
	if chest_state.open:
		return
	if not inventory.call("has", "key_small"):
		ItemSfx.play(get_tree(), "locked")
		_noise((sqd.player as Node3D).global_position, 0.25)
		_say("Padlocked. Something heavy shifts around inside.")
		return
	inventory.call("remove", "key_small")
	_open_chest(1)


## The chest / the gun cabinet opens: the shotgun and `shells` shells (kept in the bag even when it is full).
func _open_chest(shells: int) -> void:
	if chest_state.open:
		return
	chest_state.open = true
	ItemSfx.play(get_tree(), "unlock")
	if _chest_lock != null and is_instance_valid(_chest_lock):
		_chest_lock.queue_free()
	_chest_lock = null
	if _chest_ia != null and is_instance_valid(_chest_ia):
		(_chest_ia as Node).call("set_enabled", false)
	inventory.call("add", "shotgun")
	inventory.call("add", "shells", shells)   # 15 slots: there is always room (see inventory.gd)
	_found("shotgun")
	var line := "His shotgun. One shell. It won't kill him... but it might put him down." if shells == 1 else "His father's shotgun. Three shells. It won't kill him... but it will put him down."
	get_tree().create_timer(2.8).timeout.connect(func() -> void:
		if is_instance_valid(sqd):
			sqd.show_subtitle("Noor", line, 4.0))


# ---- the brick wall and the side door ---------------------------------------------------------------------------------
func _build_walls(cells: Array[Vector3]) -> void:
	var a: AABB = house.get("patio_aabb")
	if a.size.x < 5.0:
		return
	a = _world_aabb(a)
	var gate_pos: Vector3 = cap.get("gate_pos")
	var gate_out: Vector3 = cap.get("gate_outward")
	var x0 := a.position.x
	var x1 := a.end.x
	var z0 := a.position.z
	var z1 := a.end.z
	# the side door: the west wall, at the reachable cell closest to the wall's middle
	var wz := (z0 + z1) * 0.5
	var best := Vector3.INF
	var bd := 1e9
	for c in cells:
		if absf(c.x - (x0 + 1.2)) > 1.4:
			continue
		var d := absf(c.z - wz) + absf(c.x - (x0 + 1.2)) * 2.0
		if d < bd:
			bd = d
			best = c
	if best == Vector3.INF:
		best = Vector3(x0 + 1.2, -0.48, wz)
	_door_pos = Vector3(x0, best.y, best.z)
	_door_out = Vector3.LEFT
	# Noor's own car: Chachu drove him here in it and left it on the forest track outside the gate - seen through the
	# bars from the yard. Getting out of the plot is half of it; the car (and the keys he took) is the way away.
	var g_side := Vector3(-gate_out.z, 0, gate_out.x)
	_car_spot = Vector3(gate_pos.x, gate_pos.y, gate_pos.z) + gate_out * 10.5 + g_side * 2.2
	_car_dir = g_side
	var hit_g := (sqd.player as Node3D).get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(_car_spot + Vector3(0, 3.0, 0), _car_spot - Vector3(0, 4.0, 0), 1))
	if not hit_g.is_empty():
		_car_spot.y = (hit_g["position"] as Vector3).y
	var floor_y := best.y - 0.35
	var root := Node3D.new()
	root.name = "PlotBrickWall"
	sqd.get_parent().add_child(root)
	# sides: [start, end, fixed, along_x, inward normal]
	var sides := [
		[x0, x1, z0, true, Vector3(0, 0, 1)],
		[x0, x1, z1, true, Vector3(0, 0, -1)],
		[z0, z1, x0, false, Vector3(1, 0, 0)],
		[z0, z1, x1, false, Vector3(-1, 0, 0)],
	]
	for sd in sides:
		var gaps: Array = []
		var along_x: bool = sd[3]
		var fixed: float = sd[2]
		# the gate's gap, if the gate faces this side
		var on_side := (along_x and absf(gate_out.z) > 0.5 and signf(gate_out.z) == -signf((sd[4] as Vector3).z)) or (not along_x and absf(gate_out.x) > 0.5 and signf(gate_out.x) == -signf((sd[4] as Vector3).x))
		if on_side:
			var g := gate_pos.x if along_x else gate_pos.z
			gaps.append([g - 1.7, g + 1.7, "gate"])
		if not along_x and is_equal_approx(fixed, x0):
			gaps.append([_door_pos.z - 2.0, _door_pos.z + 2.0, "door"])
		if _car_spot != Vector3.INF:
			var wp := _car_spot + _car_dir * 5.0
			if along_x and absf(_car_dir.z) > 0.5 and absf(wp.z - fixed) < 1.0:
				gaps.append([wp.x - 2.0, wp.x + 2.0, "garage"])
			elif not along_x and absf(_car_dir.x) > 0.5 and absf(wp.x - fixed) < 1.0:
				gaps.append([wp.z - 2.0, wp.z + 2.0, "garage"])
		gaps.sort_custom(func(p, q) -> bool: return p[0] < q[0])
		var cur: float = sd[0]
		for g in gaps:
			_wall_run(root, cur, g[0], fixed, along_x, sd[4], floor_y)
			if g[2] == "door":
				_wall_piece(root, "wallDoorBrick", (g[0] + g[1]) * 0.5, fixed, along_x, sd[4], floor_y, 1.0)
			cur = g[1]
		_wall_run(root, cur, sd[1], fixed, along_x, sd[4], floor_y)
	_build_side_door(root, floor_y)
	_build_car(root, floor_y)
	_build_forest(a, floor_y)


## Outside the wall: a dead forest instead of black. Forest-floor strips around the plot and ~170 trees / bushes (supplied
## PSX trees + the Halloween pack's dead trees) as MultiMeshes, thinning out into the depth fog. Nothing stands in front of
## the gate or the side door, so both ways out read as paths into the trees.
const FOREST_TREES := [
	["res://assets/props/trees/slr/dead_tree_rt_2.glb", 7.5, 30], ["res://assets/props/trees/slr/tree_rt_1.glb", 9.0, 24],
	["res://assets/props/trees/slr/tree_rt_3.glb", 10.0, 24], ["res://assets/props/trees/slr/tree_rt_2.glb", 8.5, 20],
	["res://assets/props/trees/slr/small_tree_rt_1.glb", 2.2, 40],
]
const FOREST_RING_M := 34.0     # trees stand in a ring this far out from the plot (was 55 m: hundreds drawn into the fog)


func _build_forest(a: AABB, _floor_y: float) -> void:
	var root := Node3D.new()
	root.name = "CaptiveForest"
	sqd.get_parent().add_child(root)
	root.set_meta("psx_disable", true)
	# ground: four strips round the plot (not under it: the pool and patio have their own floors). Mud broken by dead
	# grass in one shader (assets/shaders/forest_ground.gdshader) over textures already in memory.
	var mat := _forest_ground_mat(false)
	var R := 100.0   # wide enough for the drive down the track (the far edge is deep in the fog)
	# the floor is drawn where the walkable collider is (the gate height): the car, the track and the player all stand on
	# it (it was drawn 10 cm lower, so the car seemed to float)
	var gy: float = (cap.get("gate_pos") as Vector3).y - 0.015
	for strip in [
		[Vector3((a.position.x + a.end.x) * 0.5, gy, a.position.z - R * 0.5 - 0.5), Vector2(a.size.x + 2.0 * R + 2.0, R)],
		[Vector3((a.position.x + a.end.x) * 0.5, gy, a.end.z + R * 0.5 + 0.5), Vector2(a.size.x + 2.0 * R + 2.0, R)],
		[Vector3(a.position.x - R * 0.5 - 0.5, gy, (a.position.z + a.end.z) * 0.5), Vector2(R, a.size.z + 1.0)],
		[Vector3(a.end.x + R * 0.5 + 0.5, gy, (a.position.z + a.end.z) * 0.5), Vector2(R, a.size.z + 1.0)],
	]:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = strip[1]
		mi.mesh = pm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		mi.global_position = strip[0]
	var ground_body := StaticBody3D.new()
	ground_body.name = "ForestGroundBody"
	root.add_child(ground_body)
	var top_y: float = (cap.get("gate_pos") as Vector3).y
	var ac := a.get_center()
	for col in [
		[Vector3(ac.x, top_y - 0.2, a.position.z - R * 0.5 + 0.75), Vector3(a.size.x + 2.0 * R + 2.0, 0.4, R + 2.5)],
		[Vector3(ac.x, top_y - 0.2, a.end.z + R * 0.5 - 0.75), Vector3(a.size.x + 2.0 * R + 2.0, 0.4, R + 2.5)],
		[Vector3(a.position.x - R * 0.5 + 0.75, top_y - 0.2, ac.z), Vector3(R + 2.5, 0.4, a.size.z + 4.0)],
		[Vector3(a.end.x + R * 0.5 - 0.75, top_y - 0.2, ac.z), Vector3(R + 2.5, 0.4, a.size.z + 4.0)],
	]:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = col[1]
		cs.shape = bx
		ground_body.add_child(cs)
		cs.global_position = col[0]
	# [bug hunt 18 Nov, task 4] the imported yard floor has thin seams with no collider at all (floorscan:
	# ~110 'nothing below 5 m' samples along the west/east yard margins, an interior seam by the side door and
	# a U-shape round the planter; the pool was NOT patched - it has its own Piso_pisina bottom collider).
	# A capsule can drop through a 0.5 m seam, so close them with thin invisible boxes at the gate height.
	var seam_patches := [
		[Vector3(a.position.x + 5.0, top_y - 0.2, a.position.z + 25.8), Vector3(1.4, 0.4, 13.0)],
		[Vector3(a.position.x + 40.5, top_y - 0.2, a.position.z + 25.8), Vector3(1.4, 0.4, 13.0)],
		[Vector3(a.position.x + 19.8, top_y - 0.2, a.position.z + 28.5), Vector3(12.6, 0.4, 1.4)],
		[Vector3(a.position.x + 14.0, top_y - 0.2, a.position.z + 31.0), Vector3(1.4, 0.4, 4.0)],
		[Vector3(a.position.x + 25.0, top_y - 0.2, a.position.z + 14.8), Vector3(1.4, 0.4, 5.6)],
		[Vector3(a.position.x + 29.0, top_y - 0.2, a.position.z + 12.0), Vector3(9.0, 0.4, 1.4)],
		[Vector3(a.position.x + 33.0, top_y - 0.2, a.position.z + 14.8), Vector3(1.4, 0.4, 5.6)]
	]
	for sm in seam_patches:
		var scs := CollisionShape3D.new()
		var sbox := BoxShape3D.new()
		sbox.size = sm[1]
		scs.shape = sbox
		ground_body.add_child(scs)
		scs.global_position = sm[0]
	# keep-clear lanes in front of the exits
	var gate_pos: Vector3 = cap.get("gate_pos")
	var gate_out: Vector3 = cap.get("gate_outward")
	var lanes := [[gate_pos, gate_out], [_door_pos, _door_out]]
	var track_lanes: Array = []
	if _car_spot != Vector3.INF:
		_build_track(root, gate_pos, gate_out, gy)
		track_lanes = [[_car_spot - _car_dir * TRACK_BACK_M, _car_dir, TRACK_BACK_M + TRACK_AHEAD_M, 3.4],
				[gate_pos, gate_out, gate_pos.distance_to(_car_spot) + 2.0, 2.6]]
	var inner := a.grow(2.5)
	var outer := a.grow(FOREST_RING_M)
	for t in FOREST_TREES:
		var ps := load(String(t[0])) as PackedScene
		if ps == null:
			continue
		var src := ps.instantiate() as Node3D
		var parts: Array = []
		var bb := AABB()
		var first := true
		for n in src.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			var xf: Transform3D = EscapeItems._rel_xf(mi, src)
			parts.append([_cutout_mesh(mi), xf])
			var b := xf * mi.mesh.get_aabb()
			bb = b if first else bb.merge(b)
			first = false
		src.free()
		if first:
			continue
		var base_k := float(t[1]) / maxf(bb.size.y, 0.01)
		var xforms: Array[Transform3D] = []
		var tries := 0
		while xforms.size() < int(t[2]) and tries < int(t[2]) * 20:
			tries += 1
			var p := Vector3(rng.randf_range(outer.position.x, outer.end.x), gy - 0.05, rng.randf_range(outer.position.z, outer.end.z))
			if inner.has_point(Vector3(p.x, inner.get_center().y, p.z)):
				continue
			var blocked := false
			for ln in lanes:
				var o: Vector3 = ln[0]
				var d: Vector3 = ln[1]
				var rel := Vector3(p.x - o.x, 0, p.z - o.z)
				var along := rel.dot(d)
				if along > -1.0 and along < 26.0 and absf(rel.dot(Vector3(-d.z, 0, d.x))) < 3.5:
					blocked = true
			for ln in track_lanes:
				var rel2 := Vector3(p.x - (ln[0] as Vector3).x, 0, p.z - (ln[0] as Vector3).z)
				var al: float = rel2.dot(ln[1])
				if al > -1.0 and al < float(ln[2]) and absf(rel2.dot(Vector3(-(ln[1] as Vector3).z, 0, (ln[1] as Vector3).x))) < float(ln[3]):
					blocked = true
			if blocked:
				continue
			var k := base_k * rng.randf_range(0.8, 1.25)
			xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-PI, PI)).scaled(Vector3.ONE * k), p - Vector3(0, bb.position.y * k, 0)))
		# the belt along the track beyond the ring: the drive runs between trees, not into open fog
		if _car_spot != Vector3.INF:
			var belt := int(t[2]) * 2
			var side_v := Vector3(-_car_dir.z, 0, _car_dir.x)
			var placed_b := 0
			var tries_b := 0
			while placed_b < belt and tries_b < belt * 10:
				tries_b += 1
				var al := rng.randf_range(8.0, TRACK_AHEAD_M + 10.0)
				var off := rng.randf_range(3.8, 16.0) * (1.0 if rng.randf() < 0.5 else -1.0)
				var pb := _car_spot + _car_dir * al + side_v * off
				pb.y = gy - 0.05
				if outer.grow(-2.0).has_point(Vector3(pb.x, outer.get_center().y, pb.z)):
					continue   # inside the ring: the ring already has its trees there
				var kb := base_k * rng.randf_range(0.8, 1.3)
				xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-PI, PI)).scaled(Vector3.ONE * kb), pb - Vector3(0, bb.position.y * kb, 0)))
				placed_b += 1
		_add_tree_chunks(root, parts, xforms)


const TRACK_BACK_M := 25.0
const TRACK_AHEAD_M := 95.0
const TREE_CHUNK_M := 28.0
const TREE_DRAW_M := 75.0
var _ground_mats := {}


## One material per kind (floor / track) shared by every strip; the textures are the same Texture2D resources the rest of
## the game uses (one copy in VRAM).
func _forest_ground_mat(track: bool) -> Material:
	if _ground_mats.has(track):
		return _ground_mats[track]
	var sh := load("res://assets/shaders/forest_ground.gdshader") as Shader
	var m: Material
	const MUD := "res://assets/ground/mud/Ground054_1K-JPG_"
	const GRASS := "res://assets/ground/grass/Grass001_1K-JPG_Color.jpg"
	if sh != null and ResourceLoader.exists(MUD + "Color.jpg"):
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("mud_tex", load(MUD + "Color.jpg"))
		sm.set_shader_parameter("mud_nrm", load(MUD + "NormalGL.jpg"))
		sm.set_shader_parameter("grass_tex", load(GRASS) if ResourceLoader.exists(GRASS) else load(MUD + "Color.jpg"))
		sm.set_shader_parameter("is_track", 1.0 if track else 0.0)
		m = sm
	else:
		var st := StandardMaterial3D.new()
		st.albedo_color = Color(0.16, 0.15, 0.11)
		st.roughness = 1.0
		m = st
	_ground_mats[track] = m
	return m


## The dirt track the car stands on: a spur out of the gate, and the track itself running past the car into the trees
## (where the car drives off). Flat planes a hair above the forest floor; their edges are ragged in the shader.
func _build_track(root: Node3D, gate_pos: Vector3, gate_out: Vector3, gy: float) -> void:
	var mat := _forest_ground_mat(true)
	var segs := [
		[_car_spot - _car_dir * TRACK_BACK_M, _car_dir, TRACK_BACK_M + TRACK_AHEAD_M, 4.2],
		[gate_pos + gate_out * 0.6, gate_out, maxf(gate_pos.distance_to(_car_spot) - 1.0, 2.0), 3.0],
	]
	var lift := 0.015
	for sg in segs:
		var o: Vector3 = sg[0]
		var d: Vector3 = sg[1]
		var length: float = sg[2]
		var pm := PlaneMesh.new()
		pm.size = Vector2(float(sg[3]) * 1.15, length)
		pm.subdivide_depth = int(length / 6.0)   # vertex lighting on Low: the headlights need vertices along it
		var mi := MeshInstance3D.new()
		mi.name = "ForestTrack"
		mi.mesh = pm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("psx_disable", true)
		root.add_child(mi)
		# PlaneMesh: X across, Z along. Basis with Z = d
		var z := Vector3(d.x, 0, d.z).normalized()
		var x := Vector3.UP.cross(z).normalized()
		var mid := o + d * (length * 0.5)
		mi.global_transform = Transform3D(Basis(x, Vector3.UP, z), Vector3(mid.x, gy + lift, mid.z))
		lift += 0.01   # the spur over the track where they cross (no z-fighting)


## Trees of one kind as MultiMeshes in square chunks of the ground: a chunk outside the view or past TREE_DRAW_M is not
## drawn at all (one MultiMesh for the whole ring had an AABB the size of the forest, so every tree always drew). The
## meshes and materials are shared by all chunks: one copy in memory, however dense.
func _add_tree_chunks(root: Node3D, parts: Array, xforms: Array[Transform3D]) -> void:
	var chunks := {}
	for xf in xforms:
		var key := Vector2i(floori(xf.origin.x / TREE_CHUNK_M), floori(xf.origin.z / TREE_CHUNK_M))
		if not chunks.has(key):
			chunks[key] = []
		(chunks[key] as Array).append(xf)
	for key in chunks:
		var list: Array = chunks[key]
		for part in parts:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, (list[i] as Transform3D) * (part[1] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = TREE_DRAW_M
			mmi.visibility_range_end_margin = 6.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			root.add_child(mmi)


## Leaves and twigs with a texture alpha drew as solid cards ("trees render badly"): cut them out, both sides.
static func _cutout_mesh(mi: MeshInstance3D) -> Mesh:
	var m := mi.mesh.duplicate() as Mesh
	if not (m is ArrayMesh):
		return mi.mesh
	for si in m.get_surface_count():
		var mat := mi.get_active_material(si)
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture != null:
			var d := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
			var name_l := (String(mat.resource_name) + String(mi.name)).to_lower()
			if name_l.contains("leaf") or name_l.contains("leav") or name_l.contains("branch") or name_l.contains("foliage") or name_l.contains("twig") or d.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				d.alpha_scissor_threshold = 0.45
				d.cull_mode = BaseMaterial3D.CULL_DISABLED
			(m as ArrayMesh).surface_set_material(si, d)
	return m


func _wall_run(root: Node3D, from: float, to: float, fixed: float, along_x: bool, inward: Vector3, floor_y: float) -> void:
	var length := to - from
	if length < 0.3:
		return
	var n := maxi(1, int(ceil(length / 4.0)))
	var w := length / float(n)
	for k in n:
		_wall_piece(root, "wallBrick", from + w * (float(k) + 0.5), fixed, along_x, inward, floor_y, w / 4.0)


## One 4 m kit panel (a single plane at local z = 1.95) placed so the plane lies on the wall line, facing into the plot.
var _wall_mats := {}

func _wall_piece(root: Node3D, piece: String, centre: float, fixed: float, along_x: bool, inward: Vector3, floor_y: float, sx: float) -> void:
	var ps := load(GEO + piece + ".glb") as PackedScene
	if ps == null:
		return
	var inst := ps.instantiate() as Node3D
	root.add_child(inst)
	var yaw := atan2(-inward.x, -inward.z)   # local +Z (where the plane sits) points out of the plot; the face looks in
	var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(sx, 1.0, 1.0))
	var p := Vector3(centre, floor_y, fixed) if along_x else Vector3(fixed, floor_y, centre)
	inst.global_transform = Transform3D(basis, p - Basis(Vector3.UP, yaw) * Vector3(0, 0, 1.95))
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			if mat is BaseMaterial3D:
				# [20 Nov perf] one material per (surface, stretch), shared by every panel - a copy per panel broke batching
				var key := "%d|%.3f" % [mat.get_instance_id(), sx]
				if not _wall_mats.has(key):
					var d := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
					d.cull_mode = BaseMaterial3D.CULL_DISABLED
					d.uv1_scale = Vector3(sx, 1.0, 1.0)
					_wall_mats[key] = d
				mi.set_surface_override_material(s, _wall_mats[key])


func _cut_plot_wall_gap(walls: StaticBody3D, along_x: bool, wall_coord: float, gap_center: float, half_gap: float) -> void:
	for cs in walls.get_children():
		var shape := cs as CollisionShape3D
		if shape == null or shape.disabled or not (shape.shape is BoxShape3D):
			continue
		var gp := shape.global_position
		var bs := (shape.shape as BoxShape3D).size
		if (bs.z < 2.0 and absf(gp.z - wall_coord) < 0.8) if along_x else (bs.x < 2.0 and absf(gp.x - wall_coord) < 0.8):
			var lo := (gp.x - bs.x * 0.5) if along_x else (gp.z - bs.z * 0.5)
			var hi := (gp.x + bs.x * 0.5) if along_x else (gp.z + bs.z * 0.5)
			var gap0 := gap_center - half_gap
			var gap1 := gap_center + half_gap
			if gap1 <= lo or gap0 >= hi:
				continue
			shape.disabled = true
			shape.queue_free()
			for seg in [[lo, minf(gap0, hi)], [maxf(gap1, lo), hi]]:
				if seg[1] - seg[0] > 0.1:
					var c := CollisionShape3D.new()
					var b := BoxShape3D.new()
					b.size = Vector3(seg[1] - seg[0], bs.y, bs.z) if along_x else Vector3(bs.x, bs.y, seg[1] - seg[0])
					c.shape = b
					walls.add_child(c)
					c.global_position = Vector3((seg[0] + seg[1]) * 0.5, gp.y, gp.z) if along_x else Vector3(gp.x, gp.y, (seg[0] + seg[1]) * 0.5)


func _build_side_door(root: Node3D, floor_y: float) -> void:
	# a gap in the invisible plot wall, closed by the door's own collider until it opens (and for the open patio gate)
	var walls := house.get_node_or_null("PlotWalls") as StaticBody3D
	if walls != null:
		_cut_plot_wall_gap(walls, false, _door_pos.x - 0.5, _door_pos.z, 0.8)
		var pa: AABB = _world_aabb(house.get("patio_aabb"))
		if pa.size.x >= 5.0:
			var gate_pos: Vector3 = cap.get("gate_pos")
			var gate_out: Vector3 = cap.get("gate_outward")
			if absf(gate_out.z) > 0.5:
				_cut_plot_wall_gap(walls, true, (pa.position.z - 0.5) if gate_out.z < 0.0 else (pa.end.z + 0.5), gate_pos.x, 2.2)
			elif absf(gate_out.x) > 0.5:
				_cut_plot_wall_gap(walls, false, (pa.position.x - 0.5) if gate_out.x < 0.0 else (pa.end.x + 0.5), gate_pos.z, 2.2)
	# the door itself (kit frame + leaf, hinged), seen from the plot
	var ps := load(GEO + "doorWood.glb") as PackedScene
	var door := ps.instantiate() as Node3D if ps != null else Node3D.new()
	root.add_child(door)
	var yaw := atan2(-1.0, 0.0)   # inward = +X
	door.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(_door_pos.x, floor_y, _door_pos.z) - Basis(Vector3.UP, yaw) * Vector3(0, 0, 1.95))
	_door_leaf = door.find_child("doorWood_001", true, false) as Node3D
	_door_reveals(root, floor_y)
	# boards nailed across it: Argon's CC0 plank model (Planks037A wood, iron nails), not flat brown boxes (playtest 16 Nov)
	_door_planks = Node3D.new()
	root.add_child(_door_planks)
	for k in 3:
		var plank := _plank_piece(1.75)
		_door_planks.add_child(plank)
		plank.global_transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-9.0, 9.0))) * plank.basis,
			Vector3(_door_pos.x + 0.32, floor_y + 0.75 + k * 0.62, _door_pos.z))
	var bulb := OmniLight3D.new()   # a dying bulb over the door: the way out is seen from across the yard
	bulb.name = "SideDoorBulb"
	bulb.light_color = Color(1.0, 0.8, 0.55)
	bulb.light_energy = 0.8
	bulb.omni_range = 6.0
	root.add_child(bulb)
	bulb.global_position = Vector3(_door_pos.x + 0.6, floor_y + 3.1, _door_pos.z)
	_door_block = sqd._static_box(sqd.get_parent(), Vector3(0.3, 3.0, 1.7), Vector3(_door_pos.x, floor_y + 1.5, _door_pos.z), "SideDoorBlock")
	_door_ia = sqd._create_interactable("EscSideDoor", Vector3(_door_pos.x + 0.55, floor_y + 1.3, _door_pos.z), Vector3(0.6, 2.0, 1.6), I18N.t("A boarded door"), _use_door)
	_door_ia.remove_meta("enabled_at")


## One plank (assets/props/boards/plank_single.glb, CC0) `length` metres long, centred, lying along world Z with its
## face toward X (as the boards were). Falls back to a plain box if the model is missing.
func _plank_piece(length: float) -> Node3D:
	var path := "res://assets/props/boards/plank_single.glb"
	var holder := Node3D.new()
	if not ResourceLoader.exists(path):
		var pm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.16, length)
		pm.mesh = bm
		holder.add_child(pm)
		return holder
	var raw := (load(path) as PackedScene).instantiate() as Node3D
	holder.add_child(raw)
	var bb := AABB()
	var first := true
	for m in raw.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != null and n != raw:
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var b2 := xf * mi.mesh.get_aabb()
		bb = b2 if first else bb.merge(b2)
		first = false
	# model: length on X, thickness on Y, width on Z  ->  length along world Z, thickness along X, width up (Y)
	var k := length / maxf(bb.size.x, 0.01)
	raw.basis = Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)) * Basis.from_scale(Vector3(k, 1.0, 1.0))
	raw.position = -(raw.basis * bb.get_center())
	return holder


## The kit wall is a flat plane: a door in it looks glued on. Brick jambs and a lintel 0.32 m deep (the wall's own
## brick texture, triplanar) give the opening real thickness, plus a worn concrete step - it reads as a doorway now.
func _door_reveals(root: Node3D, floor_y: float) -> void:
	var brick: Material = null
	var wp := load(GEO + "wallBrick.glb") as PackedScene
	if wp != null:
		var tmp := wp.instantiate() as Node3D
		for m in tmp.find_children("*", "MeshInstance3D", true, false):
			var bm := (m as MeshInstance3D).get_active_material(0) as BaseMaterial3D
			if bm != null:
				var d := bm.duplicate() as BaseMaterial3D
				d.uv1_triplanar = true
				d.uv1_scale = Vector3(0.5, 0.5, 0.5)
				d.cull_mode = BaseMaterial3D.CULL_DISABLED
				brick = d
				break
		tmp.free()
	var depth := 0.32
	var cx := _door_pos.x + depth * 0.5 - 0.02   # the reveal sits on the yard side of the wall plane
	var parts := [
		[Vector3(depth, 2.72, 0.26), Vector3(cx, floor_y + 1.36, _door_pos.z - 1.04)],   # jamb
		[Vector3(depth, 2.72, 0.26), Vector3(cx, floor_y + 1.36, _door_pos.z + 1.04)],   # jamb
		[Vector3(depth, 0.26, 2.34), Vector3(cx, floor_y + 2.83, _door_pos.z)],          # lintel
	]
	for pt in parts:
		var mi := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = pt[0]
		mi.mesh = bx
		mi.material_override = brick
		root.add_child(mi)
		mi.global_position = pt[1]
	var step := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.55, 0.12, 2.0)
	step.mesh = sb
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.36, 0.35, 0.33)
	cm.roughness = 0.95
	step.material_override = cm
	root.add_child(step)
	step.global_position = Vector3(_door_pos.x + 0.1, floor_y + 0.06, _door_pos.z)


func _use_door() -> void:
	if door_state.open:
		return
	var did := false
	if not door_state.boards:
		if inventory.call("has", "crowbar") or inventory.call("has", "hammer"):
			door_state.boards = true
			did = true
			ItemSfx.play(get_tree(), "boards")
			_noise(_door_pos, 0.85)   # prying boards is loud: he will come
			if _door_planks != null:
				var tw := create_tween()
				for p in _door_planks.get_children():
					tw.tween_property(p, "global_position", (p as Node3D).global_position + Vector3(0.5, -1.2, 0), 0.25)
				tw.tween_callback(_door_planks.queue_free)
		else:
			ItemSfx.play(get_tree(), "locked")
			_say("Nailed shut with boards. Need a hammer or crowbar.")
			return
	if not door_state.lock:
		if inventory.call("has", "key_iron"):
			inventory.call("remove", "key_iron")
			door_state.lock = true
			did = true
			ItemSfx.play(get_tree(), "unlock")
		elif inventory.call("has", "screwdriver"):
			door_state.lock = true
			did = true
			ItemSfx.play(get_tree(), "load")
			_say("Hinge screws are coming loose, one by one...")
		else:
			if not did:
				ItemSfx.play(get_tree(), "locked")
			_say("Boards are off, door's still locked. Need an old key... or the hinges.")
			if _door_ia != null:
				_door_ia.set_meta("prompt", I18N.t("A locked door"))
			return
	door_state.open = true
	(_door_ia as Node).call("set_enabled", false)
	if _door_block != null:
		_door_block.queue_free()
	if _door_leaf != null:
		create_tween().tween_property(_door_leaf, "rotation_degrees:y", _door_leaf.rotation_degrees.y + 95.0, 1.2)
	refresh_guidance()
	sqd._say("res://assets/audio/voice/noor_gate_escape.ogg", "Noor", "It's open... the trees. Go. Now.", 3.0)
	var g = sqd.guest_stalker
	if g != null and is_instance_valid(g):
		g.set("state", 2)   # he heard it


var _progress_signature: String = ""
var _progress_poll: float = 0.0

func _progress_key() -> String:
	if not is_instance_valid(inventory):
		return ""
	var progress: Dictionary = capture()
	progress.erase("police_t")
	progress.erase("traps")
	(progress["outside_run"] as Dictionary).erase("elapsed")
	return JSON.stringify(progress)

func _process(delta: float) -> void:
	_progress_poll -= delta
	if _progress_poll <= 0.0:
		_progress_poll = 1.0   # [20 Nov perf] a full capture + JSON: once a second is plenty to notice progress
		var current: String = _progress_key()
		if current != _progress_signature:
			_progress_signature = current
			if is_instance_valid(sqd):
				sqd.request_story_checkpoint()
	_update_drive_cam(delta)
	if sqd != null and sqd.player != null:
		_tick_police(delta)
		_tick_outside(delta)
		_tick_flash_figure(delta)
	if _done or not door_state.open or sqd == null or sqd.player == null or bool(sqd.get("game_ended")) or bool(sqd.get("_catch_active")):
		return
	var p := (sqd.player as Node3D).global_position
	if p.x < _door_pos.x - 0.8 and absf(p.z - _door_pos.z) < 2.0:
		player_left("door")


# ---- outside the walls ------------------------------------------------------------------------------------------------
# Out through the gate or the side door: the night air, the forest - and Noor's own car on the track. On foot he is
# no match for Chachu, who comes out after him fast; only the car (with the keys) gets him away. Caught = next night.
const OUTSIDE_CHASE_AFTER := 9.0
var outside := false
var _left_via := "gate"
var _pounced := false
var _outside_t := 0.0
var _outside_chase_pending := false
var _outside_token := 0

# ---- the roof: the second way out (P3-05) -----------------------------------------------------------------------------------
# A ladder stands upstairs under a loft hatch. Its chain is cut with the bolt cutters (the patio gate's tool, not used up);
# the hatch is screwed shut from above (screwdriver). Climbing out drops you in the yard on the far side of the house, and
# that ends as the "through the trees" escape (ENDING C). Those three steps are the whole roof lock chain.
const ROOF_CLEAR := 2.6          # no item spot, the spawn or the side door within this many metres of the ladder
const ROOF_SEED_SALT := 40417    # the roof's own RNG stream: the notes, traps and fuse box keep their seeded layouts
const ROOF_TRAP_CLEAR := 1.0     # a rebuilt ladder foot stays this far from every trap
var roof_state: Dictionary = {"ladder": false, "hatch": false}
var _roof_built := false
var _roof_base := Vector3.ZERO   # the ladder's foot: the player stands here to use it
var _roof_drop := Vector3.ZERO   # the yard cell the climb drops you on
var _roof_ia: Node = null
var _roof_hatch: MeshInstance3D = null
var _roof_chain: MeshInstance3D = null
var _roof_root: Node3D = null
var _roof_rng := RandomNumberGenerator.new()
var _roof_pool: Array[Vector3] = []   # the walkable cells the ladder may stand on (kept for rebuild_roof_route)
var _house_rect := Rect2()            # the house footprint on the floor plane (the roof exit is outside it)
var _trap_points: Array = []          # the noise traps' cells, set after they are placed


## Picks a free upstairs cell with a solid ceiling 2.2-3.4 m above it, and a yard cell 3-7.5 m away to drop onto.
func _build_roof_route(cells: Array[Vector3]) -> void:
	var space := (sqd.player as Node3D).get_world_3d().direct_space_state
	var spawn_y: float = (cap.get("spawn_pos") as Vector3).y
	var hb := _world_aabb(house.get("house_aabb"))
	var house_rect := Rect2(hb.position.x, hb.position.z, hb.size.x, hb.size.z)
	_house_rect = house_rect
	var keep: Array[Vector3] = []   # a copy: a rebuild passes _roof_pool itself
	keep.assign(cells)
	_roof_pool = keep
	var yard: Array = []
	for c in house.get("reachable"):
		var v: Vector3 = c
		if absf(v.y - spawn_y) < 1.0 and not house_rect.has_point(Vector2(v.x, v.z)):
			yard.append(v)
	var pool: Array = []
	for c in cells:
		var v: Vector3 = c
		var dy := v.y - spawn_y
		if dy >= 1.5 and dy <= 4.0 and house_rect.has_point(Vector2(v.x, v.z)):
			pool.append(v)
	if yard.is_empty() or pool.is_empty():
		push_warning("[Escape] no roof route: no upstairs cell or no yard cell")
		return
	_roof_rng.seed = seed_value + ROOF_SEED_SALT
	for i in range(pool.size() - 1, 0, -1):   # deterministic shuffle from the run seed, on the roof's own stream
		var j := _roof_rng.randi_range(0, i)
		var t = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	for c in pool:
		var v: Vector3 = c
		if _near_fixed(v, ROOF_CLEAR) or _near_trap(v):
			continue
		var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(v + Vector3(0, 0.3, 0), v + Vector3(0, 3.6, 0), 1))
		if up.is_empty() or (up.normal as Vector3).y > -0.5:
			continue   # no ceiling above, or the hit does not face down
		var h := (up.position as Vector3).y - v.y
		if h < 2.2 or h > 3.4 or not _stand_fits(v):
			continue
		var drop := Vector3.INF
		var bd := INF
		for o in yard:
			var d := v.distance_to(o)
			if d >= 3.0 and d <= 7.5 and d < bd:
				bd = d
				drop = o
		if drop == Vector3.INF:
			continue
		_make_roof_route(v, h, drop)
		return
	push_warning("[Escape] no roof route: no cell under a clear ceiling")


## True when `v` is within `r` of the spawn, the side door or any item spot (its stand or its target).
func _near_fixed(v: Vector3, r: float) -> bool:
	var spawn: Vector3 = cap.get("spawn_pos")
	if Vector2(v.x - spawn.x, v.z - spawn.z).length() < r:
		return true
	if _door_pos != Vector3.ZERO and v.distance_to(_door_pos) < r:
		return true
	for sp in spots:
		if v.distance_to(sp.pos as Vector3) < r or v.distance_to(sp.stand as Vector3) < r:
			return true
	return false


func _near_trap(v: Vector3) -> bool:
	for tp in _trap_points:
		if v.distance_to(tp as Vector3) < ROOF_TRAP_CLEAR:
			return true
	return false


## [P3-05] Sweep hook: drop the roof route and build it again for seed `sd`, over the same spots and cell pool.
func rebuild_roof_route(sd: int) -> void:
	seed_value = sd
	if is_instance_valid(_roof_root):
		_roof_root.queue_free()
	if _roof_ia != null and is_instance_valid(_roof_ia):
		(_roof_ia as Node).queue_free()
	_roof_root = null
	_roof_ia = null
	_roof_hatch = null
	_roof_chain = null
	_roof_built = false
	roof_state = {"ladder": false, "hatch": false}
	_build_roof_route(_roof_pool)


## The body fits where the player would stand: floor under it, nothing in the body's space (as _reachable checks).
func _stand_fits(stand: Vector3) -> bool:
	var space := (sqd.player as Node3D).get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.28
	body.height = 1.3
	var bq := PhysicsShapeQueryParameters3D.new()
	bq.shape = body
	bq.collision_mask = 1
	bq.transform = Transform3D(Basis(), stand + Vector3(0, 0.95, 0))
	if sqd.player is CollisionObject3D:
		bq.exclude = [(sqd.player as CollisionObject3D).get_rid()]
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(stand + Vector3(0, 0.6, 0), stand - Vector3(0, 0.6, 0), 1))
	return not floor_hit.is_empty() and space.intersect_shape(bq, 1).is_empty()


func _make_roof_route(v: Vector3, h: float, drop: Vector3) -> void:
	_roof_built = true
	_roof_base = v
	_roof_drop = drop
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.32, 0.22, 0.14)
	wood.roughness = 0.9
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.36, 0.36, 0.38)
	metal.roughness = 0.6
	metal.metallic = 0.5
	var root := Node3D.new()        # visuals only: no collision, the body can stand under it
	root.name = "RoofLadder"
	sqd.get_parent().add_child(root)
	_roof_root = root
	for x in [-0.22, 0.22]:
		_roof_mesh(root, Vector3(0.05, h, 0.05), v + Vector3(x, h * 0.5, 0.0), wood)
	for k in range(1, int(h / 0.3)):
		_roof_mesh(root, Vector3(0.5, 0.035, 0.05), v + Vector3(0.0, k * 0.3, 0.0), wood)
	_roof_hatch = _roof_mesh(root, Vector3(0.9, 0.05, 0.9), v + Vector3(0.0, h - 0.03, 0.0), wood)
	_roof_chain = _roof_mesh(root, Vector3(0.03, 0.5, 0.03), v + Vector3(0.28, 1.2, 0.0), metal)
	_roof_ia = sqd._create_interactable("EscRoofLadder", v + Vector3(0, 1.1, 0), Vector3(0.9, 2.2, 0.9), I18N.t("A chained ladder. Needs cutters."), _use_roof)
	_roof_ia.remove_meta("enabled_at")   # not an objective marker target
	_roof_prompt()
	print("[Escape] roof route: ladder at %s, ceiling %.2f m, drop at %s" % [str(v.snapped(Vector3.ONE * 0.01)), h, str(drop.snapped(Vector3.ONE * 0.01))])


func _roof_mesh(root: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.position = at
	return mi


func _roof_prompt() -> void:
	if _roof_ia == null or not is_instance_valid(_roof_ia):
		return
	var p := "A chained ladder. Needs cutters."
	if roof_state.ladder and not roof_state.hatch:
		p = "The roof hatch is screwed shut"
	elif roof_state.hatch:
		p = "Climb out onto the roof"
	(_roof_ia as Node).set_meta("prompt", I18N.t(p))


## One interactable at the ladder's foot walks the chain: cut the chain, unscrew the hatch, then climb out.
func _use_roof() -> void:
	if not _roof_built or outside:
		return
	if not roof_state.ladder:
		if not inventory.call("has", "cutters"):
			ItemSfx.play(get_tree(), "locked")
			_noise(_roof_base, 0.3)
			_say("A chain on the ladder. Need something to cut it.")
			return
		roof_state.ladder = true
		ItemSfx.play(get_tree(), "unlock")
		_noise(_roof_base, 0.5)
		_roof_chain_off()
		_roof_prompt()
		refresh_guidance()
		return
	if not roof_state.hatch:
		if not inventory.call("has", "screwdriver"):
			ItemSfx.play(get_tree(), "locked")
			_say("The hatch is screwed shut from above. Need a screwdriver.")
			return
		roof_state.hatch = true
		ItemSfx.play(get_tree(), "load")
		_noise(_roof_base, 0.6)
		_open_roof_hatch(false)
		_roof_prompt()
		refresh_guidance()
		return
	_climb_out_roof()


func _climb_out_roof() -> void:
	var player := sqd.player as Node3D
	if player == null:
		return
	player_left("roof")   # the outside state (refused when already outside or the night is over)
	if not outside:
		return
	player.global_position = _roof_drop + Vector3(0, 0.05, 0)
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO
	if _roof_ia != null and is_instance_valid(_roof_ia):
		(_roof_ia as Node).call("set_enabled", false)
	sqd.show_subtitle("Noor", I18N.t("On the roof. Then down into the yard, and the trees. Don't look back."), 3.6)
	refresh_guidance()


func _open_roof_hatch(silent: bool) -> void:
	if _roof_hatch == null or not is_instance_valid(_roof_hatch):
		return
	var hatch := _roof_hatch
	_roof_hatch = null
	if silent or A11y.reduce_motion:
		hatch.queue_free()
		return
	var tw := hatch.create_tween()
	tw.tween_property(hatch, "position:y", hatch.position.y + 0.9, 0.5)
	tw.tween_callback(hatch.queue_free)


func _roof_chain_off() -> void:
	if _roof_chain != null and is_instance_valid(_roof_chain):
		_roof_chain.queue_free()
	_roof_chain = null


## [P3-05] Route checks for the sweep, from the live state: can this exit still be reached from here?
func gate_route_solvable() -> bool:
	if gate_used.chain and gate_used.padlock and gate_used.winch and bool(gate_used.get("power", false)):
		return true
	var cl := _closure()
	var have: Dictionary = cl.have
	if not gate_used.chain and not have.has("cutters"):
		return false
	if not gate_used.padlock and not have.has("key_padlock"):
		return false
	if not gate_used.winch and not have.has("wrench"):
		return false
	if bool(gate_used.get("power", false)):
		return true
	if fuse_state == 0 and not have.has("screwdriver"):
		return false
	if _fuse_cell == Vector3.INF:
		return false
	var dy := _fuse_cell.y - (cap.get("spawn_pos") as Vector3).y
	if dy < -1.2 and not bool(cl.grille):
		return false
	if dy > 1.2 and not bool(cl.planks):
		return false
	return true


func roof_route_solvable() -> bool:
	if not _roof_built:
		return false
	if outside and _left_via == "roof":
		return true
	if roof_state.ladder and roof_state.hatch:
		return true
	var cl := _closure()
	var have: Dictionary = cl.have
	if not roof_state.ladder and not have.has("cutters"):
		return false
	if not roof_state.hatch and not have.has("screwdriver"):
		return false
	var dy := _roof_base.y - (cap.get("spawn_pos") as Vector3).y
	if dy < -1.2 and not bool(cl.grille):
		return false
	if dy > 1.2 and not bool(cl.planks):
		return false
	return _stand_fits(_roof_base)


func door_route_solvable() -> bool:
	if door_state.open:
		return true
	var have: Dictionary = _closure().have
	if not door_state.boards and not (have.has("hammer") or have.has("crowbar")):
		return false
	if not door_state.lock and not (have.has("key_iron") or have.has("screwdriver")):
		return false
	return true

func player_left(via: String) -> void:
	if outside or _done or car_state.gone:
		return
	outside = true
	_outside_t = 0.0
	_left_via = via
	_pounced = false
	var g := _apply_outside_pressure()
	refresh_guidance()
	if is_instance_valid(_car_ia):
		_say("I'm out... Wait, my car! He parked it right here.")
	if is_instance_valid(g):
		_arm_outside_chase(g, OUTSIDE_CHASE_AFTER)


func _apply_outside_pressure() -> Node3D:
	Engine.set_meta("storm_intensity", minf(float(Engine.get_meta("storm_intensity", 0.75)), 0.45))
	var g := sqd.guest_stalker as Node3D
	if is_instance_valid(g):
		g.call("set_speed_multiplier", 1.2)
	return g


func _arm_outside_chase(g: Node3D, remaining: float) -> void:
	_outside_token += 1
	var token := _outside_token
	_outside_chase_pending = true
	# Share pause behavior with _outside_t, and ignore any timer from a previous excursion.
	get_tree().create_timer(maxf(0.01, remaining), false).timeout.connect(func() -> void:
		if token != _outside_token:
			return
		_outside_chase_pending = false
		if is_instance_valid(g) and outside and not car_state.gone and not bool(sqd.get("_catch_active")):
			var pp := (sqd.player as Node3D).global_position
			if g.global_position.distance_to(pp) > 22.0:
				var back := _roof_drop if _left_via == "roof" else ((cap.get("gate_pos") as Vector3) if _left_via == "gate" else _door_pos)
				g.global_position = _clear_spot(back + Vector3(0, 0.05, 0))
			g.set("state", 2)
			sqd.show_subtitle("Chachu Nadeem", "NOOR!", 1.6))


func _capture_outside_run() -> Dictionary:
	# After the delayed chase/pounce thresholds, additional elapsed time has no gameplay effect.
	return {"via": _left_via if outside else "", "elapsed": clampf(_outside_t, 0.0, OUTSIDE_CHASE_AFTER + 1.0),
		"pounced": _pounced, "chase_pending": _outside_chase_pending}


func restore_outside_run(raw: Variant) -> void:
	# Old checkpoints did not identify a route; leave them at the existing behavior rather than guess.
	if not (raw is Dictionary):
		return
	var state := raw as Dictionary
	var via: Variant = state.get("via", "")
	if not (via is String) or via not in ["gate", "door", "roof"]:
		return
	if (via == "gate" and not bool(cap.get("gate_open"))) or (via == "door" and not door_state.open):
		return
	if via == "roof" and not (_roof_built and bool(roof_state.hatch)):   # [P3-05] out by the roof only once the hatch is open
		return
	outside = true
	_left_via = via
	var elapsed: Variant = state.get("elapsed", 0.0)
	_outside_t = clampf(float(elapsed), 0.0, OUTSIDE_CHASE_AFTER + 1.0) if (elapsed is float or elapsed is int) and is_finite(float(elapsed)) else 0.0
	_pounced = state.get("pounced", false) == true
	var g := _apply_outside_pressure()
	if is_instance_valid(g) and state.get("chase_pending", false) == true:
		_arm_outside_chase(g, OUTSIDE_CHASE_AFTER - _outside_t)


func _tick_outside(delta: float) -> void:
	if not outside or car_state.gone:
		return
	_outside_t += delta
	var p := (sqd.player as Node3D).global_position
	# [20 Nov bug hunt] back in through the side door: no longer outside (the gate is handled by captive_chapter)
	if _left_via == "door" and p.x > _door_pos.x + 0.8 and absf(p.z - _door_pos.z) < 3.0:
		reset_outside()
		return
	# [P3-05] back inside the house after the roof: the same as walking back in through the side door
	if _left_via == "roof" and _house_rect.has_point(Vector2(p.x, p.z)):
		reset_outside()
		return
	var g = sqd.guest_stalker
	# running off into the forest instead of the car: once, he cuts through the trees and comes out behind you
	if not _pounced and _car_spot != Vector3.INF and p.distance_to(_car_spot) > 30.0 and _outside_t > OUTSIDE_CHASE_AFTER:
		if g != null and is_instance_valid(g) and (g as Node3D).global_position.distance_to(p) > 12.0:
			_pounced = true
			(g as Node3D).global_position = _clear_spot(p - (-(sqd.player as Node3D).global_basis.z) * 10.0 + Vector3(0, 0.05, 0))
			g.set("state", 2)
			sqd.show_subtitle("Noor", "He's right behind me - RUN!", 2.0)
	# [20 Nov] on foot all the way: 55 m from the way out and still free - the gate / side-door endings (they could never
	# fire before: the five-ending gallery topped out at three)
	var exit_at: Vector3 = _roof_drop if _left_via == "roof" else ((cap.get("gate_pos") as Vector3) if _left_via == "gate" else _door_pos)
	if not _done and p.distance_to(exit_at) > 55.0 and not bool(sqd.get("_catch_active")) 			and (g == null or not is_instance_valid(g) or (g as Node3D).global_position.distance_to(p) > 3.0):
		_done = true
		# the roof is ENDING C too ("through the trees"); the night card says which way it was
		sqd.select_escape_ending("gate" if _left_via == "gate" else "door")
		if _left_via == "roof":
			sqd.set("_ending_description", I18N.t("Up the ladder and over the roof. Nothing followed you into the trees."))
		sqd._trigger_game_completion_ending()


## Caught outside: back in the house, the next night - not out any more.
func reset_outside() -> void:
	var was_outside := outside
	outside = false
	_pounced = false
	_outside_t = 0.0
	_outside_chase_pending = false
	_outside_token += 1
	var g = sqd.guest_stalker
	if g != null and is_instance_valid(g):
		g.call("set_speed_multiplier", 1.0)
	if was_outside:
		refresh_guidance()


# ---- helpers ----------------------------------------------------------------------------------------------------------
## The plot's AABBs are stored in model space; the house node is only moved (HOUSE_OFFSET), never rotated or scaled.
func _world_aabb(a: AABB) -> AABB:
	return AABB(house.call("to_world", a.position), a.size)


## Things you take, search or open with your hand: the first-person arm reaches for them (player_controller checks the
## "hand_reach" meta - prompts are translated, so their wording cannot be used).
func _tag_hand_reach() -> void:
	for n in sqd.get_children():
		var nm := String(n.name)
		if nm.begins_with("EscItem_") or nm.begins_with("EscSearch") or nm.begins_with("EscFuseBox") or nm.begins_with("EscChest"):
			n.set_meta("hand_reach", true)


# ---- the fourth way out: your phone ------------------------------------------------------------------------------
# He hid it with everything else. 2 % battery and no signal - except upstairs, close to an outside wall, where one bar
# comes and goes. Sub-Inspector Farhan writes first (your mother reported you missing); answer him and the police are
# on their way: survive until they reach the gate, then go to them. The battery dies after his answer.
const POLICE_DELAY := 150.0
const SIREN := "res://assets/audio/real/ambience/police_siren.ogg"   # optional (a recorded siren, when added)
var police_state := 0          # 0 not found, 1 found, 2 Farhan wrote, 3 you answered - they are coming, 4 at the gate
var _police_t := POLICE_DELAY
var _phone_ui: Node = null
var _signal_poll := 0.0
var _police_lights: Array[OmniLight3D] = []
var _flash_t := 0.0


func _phone_found(restoring := false) -> void:
	police_state = maxi(police_state, 1)
	_phone_ui = sqd.get_parent().get_node_or_null("PhoneUI")
	if _phone_ui == null:   # Continue: PhoneStory creates it a few seconds in
		get_tree().create_timer(3.5).timeout.connect(func() -> void:
			if is_instance_valid(self) and is_instance_valid(sqd):
				_phone_found(true))
		return
	_phone_ui.set("available", police_state < 3)
	_phone_ui.set("battery_pct", 2)
	_phone_ui.set("signal_bars", 0)
	_phone_ui.set("clock_text", "4:02 AM")
	# the map: no route any more, just a dot in the trees - wherever he took you
	_phone_ui.call("set_route", PackedVector3Array(), Vector3.ZERO, "")
	_phone_ui.call("set_tracker", sqd.player)
	var hb := _world_aabb(house.get("house_aabb"))
	_phone_ui.call("add_map_label", hb.get_center(), "Unknown location")
	if not _phone_ui.is_connected("replied", _on_phone_replied):
		_phone_ui.connect("replied", _on_phone_replied)
	if not restoring:
		get_tree().create_timer(1.2).timeout.connect(func() -> void:
			if is_instance_valid(self) and is_instance_valid(sqd):
				_say("Phone's at two percent. No signal down here... Upstairs. Maybe near a window."))
	if police_state >= 3:
		_phone_ui.set("available", false)


func _tick_police(delta: float) -> void:
	if police_state == 0 or police_state >= 4:
		_flash_lights(delta)
		return
	if police_state == 3:
		_police_t -= delta
		if _police_t <= 0.0:
			_police_arrive()
		return
	_signal_poll -= delta
	if _signal_poll > 0.0 or _phone_ui == null or not is_instance_valid(_phone_ui):
		return
	_signal_poll = 0.5
	if not bool(inventory.call("has", "phone")):   # he took it back (a catch): no phone, no signal
		_phone_ui.set("available", false)
		return
	_phone_ui.set("available", true)   # PhoneStory hid it when he took it; you have it back now
	var p := (sqd.player as Node3D).global_position
	var hb := _world_aabb(house.get("house_aabb"))
	var edge := minf(minf(absf(p.x - hb.position.x), absf(hb.end.x - p.x)), minf(absf(p.z - hb.position.z), absf(hb.end.z - p.z)))
	var bar := 1 if (p.y > 2.0 and edge < 2.2) else 0
	_phone_ui.set("signal_bars", bar)
	if bar == 1 and police_state == 1:
		police_state = 2
		_noise((sqd.player as Node3D).global_position, 0.16) # A real notification can betray the phone.
		_phone_ui.call("push_message", "farhan", "Sub-Inspector Farhan Ali", "This is Farhan Ali, Gulgasht police. Your mother reported you missing tonight. Where are you?", true)
		var r: Array[String] = ["Help. He's keeping me in a house in the forest. Please hurry."]
		_phone_ui.call("offer_replies", "farhan", r)


func _on_phone_replied(thread_id: String, _choice: int, _text: String) -> void:
	if thread_id != "farhan" or police_state != 2:
		return
	police_state = 3
	_police_t = POLICE_DELAY
	_phone_ui.call("show_typing", "farhan", 3.0)
	await get_tree().create_timer(3.3).timeout
	if not is_instance_valid(_phone_ui):
		return
	_noise((sqd.player as Node3D).global_position, 0.16)
	_phone_ui.call("push_message", "farhan", "Sub-Inspector Farhan Ali", "We're tracing your phone. We're close. Stay hidden - don't let him find you.", true)
	await get_tree().create_timer(4.0).timeout
	if is_instance_valid(_phone_ui):
		if bool(_phone_ui.call("is_open")):
			_phone_ui.call("close_phone")
		_phone_ui.set("battery_pct", 0)
		_phone_ui.set("available", false)
	if bool(sqd.get("game_ended")):
		return
	_say("Phone died. Hide... just stay hidden till they get here.")
	sqd.set_objective("Hide. Survive until the police come.")


var _police_car: Node3D = null


func _police_arrive() -> void:
	police_state = 4
	var gate_pos: Vector3 = cap.get("gate_pos")
	var outward: Vector3 = cap.get("gate_outward")
	for i in 2:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.08, 0.06) if i == 0 else Color(0.1, 0.25, 1.0)
		l.light_energy = 0.0
		l.omni_range = 16.0
		l.shadow_enabled = false
		sqd.get_parent().add_child(l)
		l.global_position = gate_pos + outward * 6.0 + Vector3(float(i) * 1.6 - 0.8, 2.2, 0)
		_police_lights.append(l)
	if ResourceLoader.exists(SIREN):
		var a := AudioStreamPlayer3D.new()
		a.stream = load(SIREN)
		a.unit_size = 20.0
		a.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
		sqd.get_parent().add_child(a)
		a.global_position = gate_pos + outward * 8.0
		a.play()
	# Farhan's own patrol car (police_car.gd) pulls up on the track outside the gate, light bar going, in the rain
	var side := Vector3(-outward.z, 0, outward.x)
	var stop := gate_pos + outward * 6.5
	var hit := (sqd.player as Node3D).get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(stop + Vector3(0, 3, 0), stop - Vector3(0, 4, 0), 1))
	if not hit.is_empty():
		stop.y = (hit["position"] as Vector3).y
	_police_car = (load("res://scripts/world/police_car.gd") as GDScript).new() as Node3D
	sqd.get_parent().add_child(_police_car)
	_police_car.call("drive_in", stop - side * 40.0, stop, 6.0)
	_farhan_out(gate_pos, outward)
	_say("Lights. Red and blue... at the gate!")
	sqd.set_objective("The police are at the gate. Go to them.")
	var g = sqd.guest_stalker
	if g != null and is_instance_valid(g):
		g.set("state", 3)   # he knows; he searches for you one last time


## [20 Nov] Farhan is there: when the patrol car stops he gets out of the driver's door, walks towards the gate and calls
## Noor over (the pickup's "Get in!" had no one standing there).
var _farhan: Node3D = null

func _farhan_out(gate_pos: Vector3, outward: Vector3) -> void:
	await get_tree().create_timer(6.6).timeout
	if not is_instance_valid(_police_car) or bool(sqd.get("game_ended")):
		return
	_police_car.call("door_open")
	await get_tree().create_timer(0.5).timeout
	var Officer := load("res://scripts/characters/officer_actor.gd") as GDScript
	_farhan = sqd.call("_create_officer_mesh") as Node3D
	sqd.get_parent().add_child(_farhan)
	var from: Vector3 = _police_car.call("driver_point")
	_farhan.global_position = from
	var to := gate_pos + outward * 2.4
	var hit := _farhan.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3(0, 3, 0), to - Vector3(0, 4, 0), 1))
	to.y = (hit.position as Vector3).y if not hit.is_empty() else from.y
	var d := Vector3(to.x - from.x, 0, to.z - from.z)
	_farhan.rotation_degrees.y = float(Officer.call("yaw_for_dir", d.normalized())) if d.length() > 0.05 else 0.0
	_farhan.call("play", "walk", 0.2)
	var tw := create_tween()
	tw.tween_property(_farhan, "global_position", to, maxf(0.6, d.length() / 1.5))
	await tw.finished
	if not is_instance_valid(_farhan):
		return
	_farhan.call("play", "idle", 0.3)
	var p := sqd.player as Node3D
	_farhan.call("look_at_world", func() -> Vector3: return p.global_position + Vector3(0, 1.55, 0) if is_instance_valid(p) else Vector3.ZERO)
	if not bool(sqd.get("game_ended")):
		sqd.show_subtitle("Sub-Inspector Farhan Ali", "Noor! Over here - to the gate, now!", 2.6)


func _flash_lights(delta: float) -> void:
	if _police_lights.is_empty():
		return
	_flash_t += delta
	var on := int(_flash_t * 3.0) % 2
	_police_lights[0].light_energy = 3.0 if on == 0 else 0.0
	_police_lights[1].light_energy = 0.0 if on == 0 else 3.0
	if police_state == 4 and not _done and not bool(sqd.get("game_ended")) and not bool(sqd.get("_catch_active")):
		var gate_pos: Vector3 = cap.get("gate_pos")
		if (sqd.player as Node3D).global_position.distance_to(gate_pos) < 3.2:
			_done = true
			sqd.select_escape_ending("police")
			sqd.set("_escape_committed", true)  # prevent a catch during Farhan's pickup sequence
			_police_pickup()


## Out to the car: Farhan throws the door open, Noor gets in, they pull away down the track - then the ending.
func _police_pickup() -> void:
	var p := sqd.player as Node3D
	if _police_car == null or not is_instance_valid(_police_car):
		sqd._trigger_game_completion_ending()
		return
	p.set("cine_lock", true)   # player_controller: no walking while the scene plays
	_police_car.call("door_open")
	sqd.show_subtitle("Sub-Inspector Farhan Ali", "Get in! Get in, Noor - now!", 2.2)
	var seat: Vector3 = _police_car.call("driver_point")
	p.set_physics_process(false)   # [20 Nov] moved by the tween only: physics fought it (and slid him through the gate)
	p.set("velocity", Vector3.ZERO)
	var tw := create_tween()
	tw.tween_property(p, "global_position", seat + Vector3(0, 0.05, 0), 1.2).set_trans(Tween.TRANS_SINE)
	await tw.finished
	var g = sqd.guest_stalker
	if g != null and is_instance_valid(g):
		var gp: Vector3 = cap.get("gate_pos")
		(g as Node3D).global_position = _clear_spot(gp - (cap.get("gate_outward") as Vector3) * 6.0 + Vector3(0, 0.05, 0))
		(g as Node3D).visible = true   # he comes out of the dark to the bars - too late
	_police_car.call("drive_away")
	# ride along: the camera stays with the car as it goes
	var t := 0.0
	var off := p.global_position - _police_car.global_position
	while t < 4.5 and is_instance_valid(_police_car):
		await get_tree().process_frame
		t += get_process_delta_time()
		p.global_position = _police_car.global_position + off
	sqd._trigger_game_completion_ending()


# ---- power: the gate's winch is electric; he cut the house power at the fuse box in the basement ----------------------
# The cover is screwed shut (screwdriver). Throwing the main breaker is LOUD: a clunk through the whole house, every bulb
# flickers - he hears it. Fuse box model: "Gas station" pack by Elbolilloduro (CC0), its Fusible + Fusible_D meshes.
const FUSE_PACK := "res://assets/environment/gas_station/Models/Gas_station_Props.fbx"
var fuse_state := 0            # 0 screwed shut, 1 cover off, 2 power on
var _fuse_ia: Node = null
var _fuse_door: Node3D = null
var _fuse_pos := Vector3.INF
var _fuse_cell := Vector3.INF      # the walkable cell in front of the fuse box (its reachability counts for the gate route)


func _build_fuse_box(cells: Array[Vector3]) -> void:
	# a basement wall (else any interior wall far from the spawn): a walkable cell with a wall within 0.75 m
	var space := (sqd.player as Node3D).get_world_3d().direct_space_state
	var hb := _world_aabb(house.get("house_aabb"))
	var best: Array = []
	var best_score := -INF
	var all_cells: Array = house.get("reachable")   # every walkable cell (the "roomy" ones keep away from walls)
	for c in all_cells:
		var cc: Vector3 = c
		if cc.y >= -2.0 and not Rect2(hb.position.x, hb.position.z, hb.size.x, hb.size.z).has_point(Vector2(cc.x, cc.z)):
			continue   # (the cellar runs out under the yard: no footprint test down there)
		for dv in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var d: Vector3 = dv
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(cc + Vector3(0, 1.3, 0), cc + Vector3(0, 1.3, 0) + d * 0.75, 1))
			if hit.is_empty():
				continue
			var score := (8.0 if cc.y < -2.0 else 0.0) + cc.distance_to(cap.get("spawn_pos")) * 0.05 + rng.randf() * 2.0
			if score > best_score:
				best_score = score
				best = [cc, d, hit.position]
			break
	if best.is_empty():
		gate_used["power"] = true   # nowhere sensible to mount it: the winch simply has power
		return
	var cc2: Vector3 = best[0]
	_fuse_cell = cc2
	var wall_dir: Vector3 = best[1]
	var hitp: Vector3 = best[2]
	var box := PropKit.piece(FUSE_PACK, ["Fusible", "Fusible_D"], 0.55)
	box.name = "FuseBox"
	sqd.get_parent().add_child(box)
	box.rotation.y = atan2(-wall_dir.x, -wall_dir.z)   # its front (+Z) into the room
	box.global_position = Vector3(hitp.x, cc2.y + 1.05, hitp.z) - wall_dir * 0.08
	for n in box.find_children("*", "MeshInstance3D", true, false):
		if String(n.name).begins_with("Fusible_D"):
			_fuse_door = n as Node3D
	_fuse_pos = box.global_position + Vector3(0, 0.3, 0)
	_fuse_ia = sqd._create_interactable("EscFuseBox", _fuse_pos - wall_dir * 0.2, Vector3(0.7, 0.8, 0.7), I18N.t("Fuse box"), _use_fuse_box)
	_fuse_ia.remove_meta("enabled_at")   # not an objective marker target
	_fuse_prompt()
	_build_imran_toolbag(cc2, wall_dir)


func _fuse_prompt() -> void:
	if _fuse_ia == null:
		return
	var p := "Fuse box" if fuse_state == 0 else ("Throw the main breaker" if fuse_state == 1 else "Fuse box (power on)")
	_fuse_ia.set_meta("prompt", I18N.t(p))


func _use_fuse_box() -> void:
	match fuse_state:
		0:
			if not inventory.call("has", "screwdriver"):
				ItemSfx.play(get_tree(), "locked")
				_say("Cover's screwed shut. Four screws.")
				return
			_gate_inspected = true
			fuse_state = 1
			ItemSfx.play(get_tree(), "unlock")
			if _fuse_door != null:
				_fuse_door.visible = false
			_noise(_fuse_pos, 0.3)
			_say("Main breaker's tripped down. Someone flipped it off.")
		1:
			fuse_state = 2
			gate_used["power"] = true
			ItemSfx.play(get_tree(), "boards")
			_noise(_fuse_pos, 1.0)   # the whole house hears it - so does he
			_flicker_house()
			_say("Power's back. Gate winch should work now... Damn, he heard that.")
		_:
			_say("Breaker's up. Power's on.")
	_fuse_prompt()
	refresh_guidance()


func _flicker_house() -> void:
	var lamps: Array = house.get("lamps")
	for l in lamps:
		var lamp := l as OmniLight3D
		if lamp == null:
			continue
		var base := lamp.light_energy
		var tw := create_tween()
		for i in 4:
			tw.tween_property(lamp, "light_energy", base * 2.2, 0.06)
			tw.tween_property(lamp, "light_energy", base * 0.2, 0.09)
		tw.tween_property(lamp, "light_energy", base, 0.2)


func _noise(at: Vector3, loud: float) -> void:
	var g := get_node_or_null("/root/Game")
	if g != null and g.has_method("emit_noise"):
		g.call("emit_noise", at, loud)


func _say(line: String) -> void:
	if sqd != null and sqd.has_method("_play_voice_line"):
		sqd.call("_play_voice_line", "res://assets/audio/voice/%s.wav" % _bark_stem(line), "Noor", line, 3.0)
		return
	if I18N.sub_lang() != "off":
		sqd._show_subtitle_raw(I18N.speaker("Noor"), I18N.sub_str(line), 3.0)
	_play_bark(line)


## Noor's escape lines are voiced by Hydrogen as esc_<first seven words> (tools/build/make_hydrogen_lines.py, same rule).
static func _bark_stem(line: String) -> String:
	var clean := ""
	for ch in line.to_lower():
		clean += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else " "
	var words := clean.split(" ", false)
	return "esc_" + "_".join(words.slice(0, 7))


var _bark_player: AudioStreamPlayer = null

func _play_bark(line: String) -> void:
	var path: String = I18N.voice_path("res://assets/audio/voice/%s.wav" % _bark_stem(line))
	if is_instance_valid(sqd) and sqd.get("player") != null and bool((sqd.get("player") as Node).get("hidden_in_spot")):
		var wh_p: String = path.get_basename() + "_whisper.ogg"
		if ResourceLoader.exists(wh_p):
			path = wh_p
	if not ResourceLoader.exists(path):
		return
	if _bark_player == null:
		_bark_player = AudioStreamPlayer.new()
		_bark_player.bus = "Voice" if AudioServer.get_bus_index("Voice") >= 0 else "Master"
		_bark_player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_bark_player)
	_bark_player.stream = load(path) as AudioStream
	_bark_player.play()


## What is really inside an empty container (developer, 16 Nov: "every search point must be a real container with real
## contents"): a line per kind of container instead of a bare "Nothing".
const EMPTY_LINES := {
	"fridge": ["Spoiled milk. Reeks like a drain.", "Mould over everything. Nothing useful here."],
	"oven": ["Cold, burnt crumbs.", "Just a blackened tray. Nothing else."],
	"wardrobe": ["Old clothes, mothballs. Not his size... not mine either.", "Just empty hangers rattling."],
	"chest": ["Moth-eaten blankets.", "Soggy old papers."],
	"box": ["Old newspapers and rags.", "Broken plates wrapped in newspaper.", "Empty rusted tins."],
	"basket": ["Damp dirty clothes.", "Clothespins and rope."],
	"washing machine": ["One soggy grey sock. Nothing else.", "Empty. Smells like damp rot."],
	"dryer": ["Just lint. Nothing.", "Empty."],
	"cabinet": ["Empty cleaning bottles.", "Old leaking cells."],
	"sideboard": ["Chipped plates.", "Burnt candle stubs and spent matches."],
	"toolbox": ["Bent nails. Nothing I can use."],
	"drawer": ["Old bills.", "Nothing but dust."],
}

func _empty_lines(prompt: String) -> Array:
	var p := prompt.to_lower()
	for k in EMPTY_LINES:
		if p.contains(String(k)):
			return EMPTY_LINES[k]
	return ["Nothing.", "Empty.", "Just dust and old rags.", "Nothing I can use."]


## Where Chachu may be put down: `at` when his capsule (r 0.36, h 1.8) fits there, else the nearest free spot on a small
## ring around it (his teleports - out of the door behind you, behind you outside - landed him half inside walls).
func _clear_spot(at: Vector3) -> Vector3:
	var space := (sqd.player as Node3D).get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1
	for ring in [0.0, 0.5, 1.0, 1.6, 2.4]:
		var steps := 1 if ring == 0.0 else 8
		for k in steps:
			var a := TAU * float(k) / float(steps)
			var p := at + Vector3(cos(a), 0.0, sin(a)) * float(ring)
			q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.95, 0))
			if space.intersect_shape(q, 1).is_empty():
				return p
	return at


## A one-shot from a file at a place; false when the file does not exist yet (the caller plays its stand-in).
func _sfx_file(path: String, at: Vector3) -> bool:
	if path == "" or not ResourceLoader.exists(path):
		return false
	var p := AudioStreamPlayer3D.new()
	p.stream = load(path) as AudioStream
	p.bus = "SFX"
	p.unit_size = 4.0
	p.finished.connect(p.queue_free)
	sqd.get_parent().add_child(p)
	p.global_position = at
	p.play()
	return true


func _pick(a: Array) -> String:
	return String(a[rng.randi() % a.size()])


# ---- save / continue --------------------------------------------------------------------------------------------------
func capture() -> Dictionary:
	var taken := {}
	var where := {}
	for id in placed:
		taken[id] = bool(placed[id].taken)
		where[id] = int(placed[id].spot)
	var searched := []
	var unlocked := []
	for i in containers:
		if containers[i].searched:
			searched.append(int(i))
		if containers[i].has("lock_node") and String(containers[i].get("lock", "")) == "":
			unlocked.append(int(i))
	return {"seed": seed_value, "taken": taken, "where": where, "searched": searched, "unlocked": unlocked, "gate": gate_used.duplicate(), "gate_inspected": _gate_inspected,
		"power": bool(gate_used.get("power", false)), "door": door_state.duplicate(), "fuse": fuse_state, "police": police_state, "police_t": _police_t, "secret": secret != null and bool(secret.get("opened")), "chest": bool(chest_state.open), "barriers": barrier_state.duplicate(), "car": car_state.duplicate(), "inv": inventory.call("capture"), "last": last_taken, "traps": traps.call("capture") if is_instance_valid(traps) else [], "outside_run": _capture_outside_run(), "roof": roof_state.duplicate()}


## After setup() rebuilt the same layout from the saved seed: re-apply what had happened.
func restore(st: Dictionary) -> void:
	for id in st.get("where", {}):
		if placed.has(id) and int(st.where[id]) != int(placed[id].spot):
			_unmaterialise(id)
			placed[id].spot = int(st.where[id])
			_materialise(id)
	for id in st.get("taken", {}):
		if placed.has(id) and bool(st.taken[id]):
			placed[id].taken = true
			_unmaterialise(id)
	for i in st.get("unlocked", []):
		if containers.has(int(i)):
			_unlock_container(int(i))
	for i in st.get("searched", []):
		if containers.has(int(i)):
			containers[int(i)].searched = true
			containers[int(i)].item = ""
			(containers[int(i)].ia as Node).call("set_enabled", false)
	gate_used = (st.get("gate", gate_used) as Dictionary).duplicate()
	fuse_state = int(st.get("fuse", 0))
	# [P0-09] power is saved twice (inside "gate" and on its own); a breaker already thrown or no fuse box this game
	# both mean power, so a restore can never re-lock a powered gate
	gate_used["power"] = bool(gate_used.get("power", false)) or bool(st.get("power", false)) or fuse_state >= 2 or not is_instance_valid(_fuse_ia)
	_gate_inspected = bool(st.get("gate_inspected", fuse_state > 0 or gate_used.chain or gate_used.padlock or gate_used.winch))
	police_state = int(st.get("police", 0))
	_police_t = float(st.get("police_t", POLICE_DELAY))
	if police_state == 2:
		police_state = 1          # the reply offer is not saved: Farhan writes again at the next bar of signal
	if police_state >= 4:
		police_state = 3          # the lights come back at once (the countdown is over)
		_police_t = 0.0
	if police_state >= 1:
		_phone_found(true)
	if fuse_state >= 1 and _fuse_door != null:
		_fuse_door.visible = false
	_fuse_prompt()
	if gate_used.chain and sqd.gate_chain_mesh:
		sqd.gate_chain_mesh.visible = false
	if bool(st.get("chest", false)):
		chest_state.open = true
		if _chest_lock != null:
			_chest_lock.queue_free()
		if _chest_ia != null:
			(_chest_ia as Node).call("set_enabled", false)
	var cs: Dictionary = st.get("car", {})
	for k in ["wheel", "battery", "key"]:
		car_state[k] = bool(cs.get(k, car_state[k]))
	var bs: Dictionary = st.get("barriers", {})
	if bool(bs.get("grille", false)):
		_open_grille()
	if bool(bs.get("planks", false)):
		_open_planks(false)
	var ds: Dictionary = st.get("door", {})
	if bool(ds.get("boards", false)) and _door_planks != null:
		door_state.boards = true
		_door_planks.queue_free()
	door_state.lock = bool(ds.get("lock", false))
	if door_state.boards and not door_state.lock and _door_ia != null:
		_door_ia.set_meta("prompt", I18N.t("A locked door"))
	if bool(ds.get("open", false)):
		door_state.boards = true
		door_state.lock = true
		door_state.open = true
		if _door_block != null:
			_door_block.queue_free()
			_door_block = null
		if _door_ia != null:
			(_door_ia as Node).call("set_enabled", false)
		if _door_leaf != null:
			_door_leaf.rotation_degrees.y += 95.0
	if secret != null and bool(st.get("secret", false)):
		secret.call("open_instant")
	inventory.call("restore", st.get("inv", []))
	last_taken = String(st.get("last", ""))
	if inventory.call("has", "shotgun"):
		_equip_shotgun()
	if is_instance_valid(traps):
		traps.call("restore", st.get("traps", []))
	# [P3-05] the roof ladder: a save from before P3-05 has no "roof" key and gets the untouched ladder
	if _roof_built:
		var rs: Dictionary = st.get("roof", {})
		if bool(rs.get("ladder", false)) and not roof_state.ladder:
			roof_state.ladder = true
			_roof_chain_off()
		if bool(rs.get("hatch", false)) and roof_state.ladder:
			roof_state.hatch = true
			_open_roof_hatch(true)
		_roof_prompt()
	_progress_signature = _progress_key()


func _unmaterialise(id: String) -> void:
	var p: Dictionary = placed[id]
	if p.node != null and is_instance_valid(p.node):
		(p.node as Node3D).queue_free()
	p.node = null
	if p.ia != null and is_instance_valid(p.ia):
		(p.ia as Node).queue_free()
	p.ia = null
	var s := int(p.spot)
	if containers.has(s) and String(containers[s].item) == id:
		containers[s].item = ""


const IMRAN_NOTE: String = "Nadeem sahib wanted the winch disconnected. Said the motor kept waking his mother.\n\nThe breaker feeds the gate. Cover: four screws. Take the screwdriver back from him before leaving.\n\nIf Sana comes asking for her phone, tell her I left it with her things upstairs.\n\n- Imran Shah, electrician"

func _build_imran_toolbag(cell: Vector3, wall_dir: Vector3) -> void:
	var along: Vector3 = Vector3(-wall_dir.z, 0, wall_dir.x)
	var bag: Node3D = Node3D.new()
	bag.name = "ImransToolBag"
	add_child(bag)
	bag.global_position = cell + wall_dir * 0.18 + along * 0.45
	sqd.call("_prop_box", bag, Vector3(0.42, 0.20, 0.25), Vector3(0, 0.10, 0), Color(0.18, 0.14, 0.10))
	for strap: float in [-0.13, 0.13]:
		sqd.call("_prop_box", bag, Vector3(0.025, 0.12, 0.02), Vector3(strap, 0.23, 0), Color(0.07, 0.06, 0.045))
	sqd.call("_prop_box", bag, Vector3(0.28, 0.025, 0.02), Vector3(0, 0.29, 0), Color(0.07, 0.06, 0.045))
	# Cable offcuts and an empty pocket; no duplicate uncollectible version of a usable inventory tool.
	for offcut: int in 3:
		sqd.call("_prop_box", bag, Vector3(0.12, 0.008, 0.008), Vector3(-0.10, 0.21 + float(offcut) * 0.012, 0.03), Color(0.35, 0.17, 0.07))
	var note: Node3D = (load("res://scripts/lore/authored_note.gd") as GDScript).new()
	note.name = "ImransWorkNote"
	note.set("entry", {"id": "imran-toolbag", "title_en": "Imran's work note", "text_en": IMRAN_NOTE})
	var collision: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(0.48, 0.35, 0.35)
	collision.shape = shape
	note.add_child(collision)
	add_child(note)
	note.global_position = bag.global_position + Vector3(0, 0.22, 0)
	note.call("set_available", true)
	note.remove_meta("enabled_at")
	# A folded paper rests on the bag; it is evidence, not another usable item.
	sqd.call("_prop_box", bag, Vector3(0.16, 0.004, 0.12), Vector3(0.10, 0.21, 0), Color(0.67, 0.63, 0.50))
