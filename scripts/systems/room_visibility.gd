extends Node

## RoomVisibility (P2-01): the phone stand-in for occlusion culling.
## Godot occlusion culling is off on phones (occluder_builder.gd: the GL-thread SIGSEGV), so every room of the house is
## drawn from everywhere. This node hides the static meshes of rooms that cannot be seen from the player's room or the
## Guest's room. A room is visible when it is reachable from one of those rooms through OPEN doors (a door-state graph, BFS).
##
## Rules it keeps:
##  - the player's room and the Guest's room are always visible (they are the BFS seeds);
##  - if the Guest is in no room, or the camera is in no room, every room is shown (fail open);
##  - hysteresis at doorways: a room you are in keeps its box grown by HYSTERESIS, so standing in a doorway keeps both rooms;
##  - a door counts as open from the first frame it starts to open until it is fully closed (no pop mid-swing);
##  - never hidden: anything with a script, a skin, a collision body, a light child, an emissive or non-standard
##    material, or a door/window/lamp-like name. Lights are never touched, so a light in a hidden room still lights a
##    visible room;
##  - only meshes that lie wholly inside one room box are hidden; batches that straddle rooms stay visible;
##  - toggles are instant and only for rooms out of view: there is no fade, so nothing flashes (Reduce Motion and
##    Reduce Flashing need no extra path).
##
## Enabled on every phone. On PC it is off only when Forward+ occlusion is on and the HouseOccluder was built
## (see enabled_for()).
##
## DATA NOT MEASURED YET: layout_boxes() and layout_edges() are empty and LAYOUT_MEASURED is false, so the node does
## nothing and every room stays drawn. Guessing these boxes is unsafe: a wrong box can hide the room the player is standing in.
## Why no layout can be derived yet (re-checked 2026-12-03 by a headless run of the real house.tscn after load_pending
## cleared; evidence/verify/rv_dump.log, not committed):
##  - house_builder.gd builds the procedural rooms (_build_ground_floor, _build_upstairs, _build_basement,
##    _place_exterior_walls, _place_furniture, _place_story_details, _place_hidden_details, _place_interactive_props)
##    but none of them has a live caller. _ready() only places lights, the visual helpers and the lighting. At runtime
##    RoomBuilder holds 8 OmniLight3D and 0 StaticBody3D, so there are no room walls to read.
##  - House.fbx has no ground-floor partition geometry: no wall-named mesh other than wallLight, and no thin tall box
##    collision inside the ground floor. The thin tall boxes nearby are the cellar walls (y -0.65..-1.35, z -21..-26) and
##    perimeter or colony walls, and none of them is a room edge with a rigged door.
##  - The door origins in house-local space (house_door_rig.gd, 10 HouseDoor nodes: Door (2.49,1.94,-1.66), Door_008
##    (1.88,1.90,-7.82), Door_009 (0.82,1.42,-13.75), garden_gate (6.18,1.97,-13.75), upstairs Door_002..Door_006 at
##    y 5.23, ...) give door positions only, not room extents. Boxes built around them would be a guess.
## So the room boxes need the authored floor plan (for example Area3D room volumes placed in the editor), checked
## against the rigged door names by layout_matches(). Then set LAYOUT_MEASURED to true and check a doorway capture on the
## POCO. Until then the node stays inert.

const NODE_NAME := "RoomVisibility"
const LAYOUT_MEASURED := false
const HYSTERESIS := 0.6
const TICK := 0.2
const SKIP_WORDS := ["door", "window", "glass", "curtain", "lamp", "light", "candle", "diya", "chandelier",
	"tv", "screen", "flower", "plant", "tree", "leaf", "fire", "torch"]


## Editor or debug aid. Prints the door meshes and every large mesh in house-local space, to write layout_boxes() from.
static func measure_layout(house: Node3D) -> void:
	if house == null:
		return
	var inv := house.global_transform.affine_inverse()
	for n in house.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var bb := (inv * mi.global_transform) * mi.get_aabb()
		var span := maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
		var lower := String(mi.name).to_lower()
		if lower.begins_with("door") or lower.contains("garden_gate") or span >= 2.2:
			print("[RoomVisibility] %s centre=%s size=%s" % [mi.name, bb.get_center(), bb.size])


## House-local room boxes: name -> AABB. Empty until measured (see the header).
static func layout_boxes() -> Dictionary:
	return {}


## Door edges between rooms: {"a": room, "b": room, "door": door mesh name}. "door" is "" for a permanent opening
## (an archway or the stairwell). Empty until measured (see the header).
static func layout_edges() -> Array:
	return []


## Whether the hiding runs at all. Phones always; PC only when the room hiding is needed, i.e. not when Forward+ occlusion
## culling is already on and the HouseOccluder exists.
static func enabled_for(phone: bool, rendering_method: String, viewport_occlusion: bool, occluder_built: bool) -> bool:
	if phone:
		return true
	return not (rendering_method == "forward_plus" and viewport_occlusion and occluder_built)


## Rooms that contain point. A room already in previous keeps its box grown by margin (hysteresis).
static func members(point: Vector3, boxes: Dictionary, previous: Array, margin: float) -> Array:
	var out: Array = []
	for room in boxes.keys():
		var box: AABB = boxes[room]
		if previous.has(room):
			box = box.grow(margin)
		if box.has_point(point):
			out.append(room)
	return out


## Breadth-first search from the seed rooms through open doors. Returns a set {room: true} of visible rooms.
## A door missing from door_open counts as open (it blocks nothing we can see).
static func reachable(seeds: Array, edges: Array, door_open: Dictionary) -> Dictionary:
	var seen := {}
	var queue: Array = []
	for s in seeds:
		if not seen.has(s):
			seen[s] = true
			queue.append(s)
	var i := 0
	while i < queue.size():
		var room = queue[i]
		i += 1
		for e in edges:
			var other = null
			if e["a"] == room:
				other = e["b"]
			elif e["b"] == room:
				other = e["a"]
			else:
				continue
			if seen.has(other):
				continue
			var door := String(e.get("door", ""))
			if door != "" and not bool(door_open.get(door, true)):
				continue
			seen[other] = true
			queue.append(other)
	return seen


## True when every named door of the layout was found in the house. Guards against the wrong house (for example the
## captive house, which also runs perf_tuner): door_found maps door name -> found-and-placed-right.
static func layout_matches(edges: Array, door_found: Dictionary) -> bool:
	for e in edges:
		var door := String(e.get("door", ""))
		if door != "" and not bool(door_found.get(door, false)):
			return false
	return true


## Returns the failure messages from the logic checks. Empty means every check passed. Uses synthetic data only, so it
## runs whether or not the real layout is measured.
static func self_test() -> PackedStringArray:
	var fails := PackedStringArray()
	var boxes := {
		"A": AABB(Vector3(0, 0, 0), Vector3(4, 3, 4)),
		"B": AABB(Vector3(4, 0, 0), Vector3(4, 3, 4)),
		"C": AABB(Vector3(8, 0, 0), Vector3(4, 3, 4)),
	}
	var edges := [
		{"a": "A", "b": "B", "door": "d1"},
		{"a": "B", "b": "C", "door": ""},
	]
	var closed := {"d1": false}
	var open_d1 := {"d1": true}

	var r := reachable(["A"], edges, closed)
	if not (r.has("A") and not r.has("B") and not r.has("C")):
		fails.append("closed door must block: got %s" % [r.keys()])
	r = reachable(["A"], edges, open_d1)
	if not (r.has("A") and r.has("B") and r.has("C")):
		fails.append("open door must propagate transitively through a permanent archway: got %s" % [r.keys()])
	r = reachable(["C"], edges, closed)
	if not (r.has("C") and r.has("B") and not r.has("A")):
		fails.append("permanent archway must connect with the door closed; A must stay hidden: got %s" % [r.keys()])
	r = reachable(["A", "C"], edges, closed)
	if not (r.has("A") and r.has("C") and r.has("B")):
		fails.append("the Guest's room is a seed and must union in: got %s" % [r.keys()])
	r = reachable(["A"], edges, {})
	if not (r.has("B") and r.has("C")):
		fails.append("a door missing from the state map must count as open: got %s" % [r.keys()])

	var inside_a := members(Vector3(2, 1, 2), boxes, [], HYSTERESIS)
	if inside_a != ["A"]:
		fails.append("point in A must be only A: got %s" % [inside_a])
	var doorway_fresh := members(Vector3(4.3, 1, 2), boxes, [], HYSTERESIS)
	if doorway_fresh != ["B"]:
		fails.append("entering from outside the band must count B only: got %s" % [doorway_fresh])
	var doorway_held := members(Vector3(4.3, 1, 2), boxes, ["A"], HYSTERESIS)
	if not (doorway_held.has("A") and doorway_held.has("B")):
		fails.append("standing in the doorway band from A must keep A and B: got %s" % [doorway_held])
	var outside := members(Vector3(20, 1, 2), boxes, ["A"], HYSTERESIS)
	if not outside.is_empty():
		fails.append("a point in no room must return no rooms (fail open): got %s" % [outside])

	var doors_here := {"d1": true}
	if not layout_matches(edges, doors_here):
		fails.append("layout whose doors are all in the house must match")
	if layout_matches(edges, {}):
		fails.append("layout with a door missing from the house must not match (wrong-house guard)")
	if not layout_matches([{"a": "A", "b": "B", "door": ""}], {}):
		fails.append("permanent openings need no door and must match")

	if enabled_for(false, "forward_plus", true, true):
		fails.append("PC Forward+ with occlusion and the HouseOccluder must be off")
	if not enabled_for(true, "forward_plus", true, true):
		fails.append("phones must always be on")
	if not enabled_for(false, "forward_plus", true, false):
		fails.append("PC without a built HouseOccluder must be on")
	if not enabled_for(false, "forward_plus", false, true):
		fails.append("PC with viewport occlusion off must be on")
	if not enabled_for(false, "gl_compatibility", true, true):
		fails.append("PC Compatibility must be on")
	return fails


static func attach(house: Node3D) -> Node:
	if house == null:
		return null
	var have := house.get_node_or_null(NODE_NAME)
	if have != null:
		return have
	var rv: Node = (load("res://scripts/systems/room_visibility.gd") as GDScript).new()
	rv.name = NODE_NAME
	house.add_child(rv)
	return rv


var _house: Node3D
var _boxes: Dictionary = {}
var _edges: Array = []
var _door_nodes: Dictionary = {}     # door name -> Node3D (found once)
var _room_nodes: Dictionary = {}     # room -> Array[MeshInstance3D] that may be hidden
var _hidden: Dictionary = {}         # room -> Array[MeshInstance3D] this node hid (so it only restores its own)
var _current: Array = []
var _timer := 0.0
var _built := false
var _active := false
var _phone := false
var _batches_at_build := false       # StaticBatches existed when the nodes were scanned
var _door_now: Dictionary = {}       # reused every frame (no per-frame allocation)
var _door_last: Dictionary = {}


func _ready() -> void:
	_house = get_parent() as Node3D
	_phone = bool((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("is_mobile"))


func _process(delta: float) -> void:
	_timer -= delta
	if _house == null or not is_instance_valid(_house) or not _house.is_inside_tree():
		return
	# Door states are read every frame, so a door that starts to swing re-runs the search at once: no pop at the doorway.
	if _built and _active and _poll_doors():
		_timer = 0.0
	if _timer > 0.0:
		return
	_timer = TICK
	var vp := get_viewport()
	var occluder_built := _house.get_node_or_null("HouseOccluder") != null
	if not enabled_for(_phone, RenderingServer.get_current_rendering_method(), vp.use_occlusion_culling, occluder_built):
		_show_all()
		return
	if not _built:
		if not get_tree().get_nodes_in_group("load_pending").is_empty():
			return
		_build()
	elif _active and not _batches_at_build and _house.get_node_or_null("StaticBatches") != null:
		# the batcher merged its meshes after the first scan: restore what we hid, then rescan once
		_show_all()
		_scan_nodes()
		_batches_at_build = true
	if not _active:
		return
	var cam := vp.get_camera_3d()
	if cam == null:
		_show_all()
		return
	var inv := _house.global_transform.affine_inverse()
	var here := members(inv * cam.global_position, _boxes, _current, HYSTERESIS)
	_current = here
	if here.is_empty():
		_show_all()
		return
	var seeds: Array = here.duplicate()
	for g in get_tree().get_nodes_in_group("guest"):
		var gn := g as Node3D
		if gn == null or not gn.is_inside_tree():
			continue
		var guest_rooms := members(inv * gn.global_position, _boxes, [], 0.0)
		if guest_rooms.is_empty():
			_show_all()   # the Guest is outside every room: fail open
			return
		for r in guest_rooms:
			if not seeds.has(r):
				seeds.append(r)
	_apply(reachable(seeds, _edges, _door_now))


func _build() -> void:
	_built = true
	_boxes = layout_boxes()
	_edges = layout_edges()
	_active = LAYOUT_MEASURED and not _boxes.is_empty() and _house != null
	if not _active:
		return
	var inv := _house.global_transform.affine_inverse()
	var found := {}
	for e in _edges:
		var door := String(e.get("door", ""))
		if door == "":
			continue
		if not _door_nodes.has(door):
			_door_nodes[door] = _house.find_child(door, true, false)
		var dn = _door_nodes[door]
		var placed: bool = is_instance_valid(dn)
		if placed and e.has("at"):
			# the house-local door centre must match too, so a same-named door in another house does not pass
			placed = (inv * (dn as Node3D).global_position).distance_to(e["at"]) <= 0.75
		found[door] = placed
	if not layout_matches(_edges, found):
		_active = false   # not this house: do nothing
		return
	_scan_nodes()
	_batches_at_build = _house.get_node_or_null("StaticBatches") != null


func _scan_nodes() -> void:
	_room_nodes.clear()
	if _house == null or _boxes.is_empty():
		return
	var inv := _house.global_transform.affine_inverse()
	for n in _house.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not _hideable(mi, _house):
			continue
		var bb := (inv * mi.global_transform) * mi.get_aabb()
		for room in _boxes.keys():
			var box: AABB = _boxes[room]
			if box.encloses(bb):
				if not _room_nodes.has(room):
					_room_nodes[room] = []
				_room_nodes[room].append(mi)
				break


static func _hideable(mi: MeshInstance3D, house: Node3D) -> bool:
	if mi.mesh == null or mi.skin != null or mi.get_script() != null:
		return false
	if mi.is_in_group("static_batch_exclude") or mi.has_meta("static_batch_exclude"):
		return false
	var nm := String(mi.name).to_lower()
	for w in SKIP_WORDS:
		if nm.contains(w):
			return false
	for c in mi.get_children():
		if c is Light3D or c is CollisionObject3D:
			return false
	var a := mi.get_parent()
	while a != null and a != house:
		if a.get_script() != null or a is CollisionObject3D or a.is_in_group("static_batch_exclude"):
			return false
		a = a.get_parent()
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s)
		if not (m is BaseMaterial3D):
			return false
		if (m as BaseMaterial3D).emission_enabled:
			return false
	return true


## Reads every door's state into out (cleared first). A door counts as open from the moment it starts to open.
func _door_states(out: Dictionary) -> void:
	out.clear()
	for door in _door_nodes.keys():
		var dn = _door_nodes[door]
		var body: Node = null
		if is_instance_valid(dn):
			body = (dn as Node).get_node_or_null("HouseDoor")
		if body == null:
			out[door] = true   # no interactable door: treat as open so nothing is blocked by mistake
		else:
			var ratio: Variant = body.get("_open_ratio")
			out[door] = bool(body.get("is_open")) or (ratio != null and float(ratio) > 0.001)


## True when any door state changed since the last poll (the dictionaries are compared, not reallocated per frame).
func _poll_doors() -> bool:
	_door_states(_door_now)
	if _door_now == _door_last:
		return false
	_door_last = _door_now.duplicate()
	return true


func _show_all() -> void:
	var all := {}
	for room in _boxes.keys():
		all[room] = true
	_apply(all)
	_current = []


func _apply(seen: Dictionary) -> void:
	for room in _room_nodes.keys():
		var want_hidden: bool = not seen.has(room)
		var is_hidden: bool = _hidden.has(room)
		if want_hidden == is_hidden:
			continue
		if want_hidden:
			var list: Array = []
			for mi in _room_nodes[room]:
				if is_instance_valid(mi) and mi.visible:
					mi.visible = false
					list.append(mi)
			_hidden[room] = list
		else:
			for mi in _hidden[room]:
				if is_instance_valid(mi):
					mi.visible = true
			_hidden.erase(room)
