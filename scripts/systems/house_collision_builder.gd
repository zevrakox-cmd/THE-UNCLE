extends Node3D

## HouseCollisionBuilder
## Builds FULL collision at runtime from the visible house model (House.fbx).
##  * Structure (walls, floors, ceilings, stairs, railings): exact trimesh.
##  * Solid furniture / appliances: world-space AABB boxes (WHITELIST — so
##    plants, flowers, clutter and door frames can never snag the player).
##  * Doors are NOT built here: HouseDoorRig gives every real door its own
##    swinging collider.
##  * A perimeter wall + ground slab keep the player on the property.

@export var house_path: NodePath = ^"House"

const STRUCT_PREFIXES: Array[String] = [
	"home", "floor", "ceiling", "railing_ladders", "frame",
	"concretebare", "plasterwhite", "fence", "railing",
	"stairs", "step", "porch", "balcony", "roof", "pillar", "column",
	"house",   # C.5: neighbouring colony houses were walk-through
	"window", "glass", # exact pane/frame geometry; never a box spanning several window openings
]
## C.5 colony props that were walk-through: thin trunks/poles get a slim box, bins/hedges a full AABB box.
const TRUNK_PREFIXES: Array[String] = ["tree", "lamppost"]
const COLONY_BOX_PREFIXES: Array[String] = ["trash_can", "hedges", "mailbox", "bench", "car_", "garbage_bags"]
const SOLID_PREFIXES: Array[String] = [
	"armchair", "bed", "table", "chest_drawers", "cupboard",
	"kitchen", "refrigerator", "stove", "washing_machine", "toilet",
	"bathtub", "washbasin", "wardrobe", "shelving", "shelf",
	"tool_cabinet", "mower", "chair", "basket", "tool_table",
	"video_player", "sofa", "couch", "desk", "television", "tv", "stand", "piano",
	"closet", "bathroom_cabinet",   # 16 Nov: the closets and bathroom cabinets were walk-through
]
## Furniture this wide (m, either horizontal axis) is L-shaped or open (the kitchen counter run, the U-shaped sofa set,
## wardrobes with an open recess): its bounding box filled the open floor in front of it, so the player hit air and
## could climb onto invisible blocks (playtest 16 Nov). These get their exact triangle mesh instead of a box.
const EXACT_ABOVE_M := 1.15
## Only these are L / U-shaped or open: rectangles (the kitchen island, tables, beds) keep their box.
const EXACT_SHAPED: Array[String] = ["armchair", "sofa", "couch", "wardrobe", "closet", "cupboard", "shelving"]
const SKIP_EXACT: Array[String] = [
	"refrigerator_door_001", "refrigerator_door_01_001", "microwave_door_02",
	"tool_table_01", "toilet_tapa_01", "toilet_tapa_02", "toilet_tapa_01_001",
	"toilet_tapa_02_001", "toilet_tapa_01_003", "toilet_tapa_02_003",
	"basket_tapa", "washing_machine_d", "washing_machine_d_02", "table_35",
]

var collision_body: StaticBody3D = null
const Slice := preload("res://scripts/systems/load_slice.gd")
## [Enter House stutter] emitted once HouseCollision is in the tree (meta "collision_ready" set at the same moment)
signal built

func _ready() -> void:
	# [Enter House stutter] the trimesh build took ~270 ms in the frame after the scene switch. It is time-sliced over the
	# next frames now, under the loading screen (group "load_pending"); the shapes arrive over those frames, and the
	# start-up steps that need it (story set-up, the batcher, the uncle at the window) wait for until_built().
	add_to_group("load_pending")
	call_deferred("_build")

func _build() -> void:
	var t0 := Time.get_ticks_msec()
	# nothing may fall through the floor while it is missing: the player holds still until the body is in
	var player := get_parent().get_node_or_null("Player") if get_parent() != null else null
	var held := player != null and player.is_physics_processing()
	if held:
		player.set_physics_process(false)
	# [P0-01] the hold is decided here, as before (after the intro's freeze); the building starts in the next frame,
	# not in the scene's first one (its whole _ready chain runs there)
	await get_tree().process_frame
	await Slice.step(get_tree())   # [P0-01] not in the frame after the switch either (load_slice.gd quiet_next_frame)
	if not is_inside_tree():
		return
	await _build_inner()
	if held and is_instance_valid(player) and not player.is_physics_processing():
		player.set_physics_process(true)
	set_meta("collision_ready", true)
	remove_from_group("load_pending")
	built.emit()
	print("[Timing] house collision %d ms (time-sliced)" % (Time.get_ticks_msec() - t0))


## Awaitable: returns once the house collision is in the tree (at once when it already is, or there is no builder).
static func until_built(house: Node) -> void:
	var b := house.get_node_or_null("CollisionBuilder") if house != null and is_instance_valid(house) else null
	if b != null and not b.has_meta("collision_ready") and b.has_signal("built") and b.is_in_group("load_pending"):
		await b.built


func _build_inner() -> void:
	var house_root := get_node_or_null(house_path) as Node3D
	if house_root == null:
		push_warning("[HouseCollision] No house node found at " + str(house_path))
		return

	# [Enter House stutter] in the tree from the start, filled over several frames: Jolt builds each new trimesh as it
	# arrives (adding all ~500 shapes at once cost ~75 ms in one frame). Everything that needs it waits for until_built().
	var body := StaticBody3D.new()
	body.name = "HouseCollision"
	body.collision_layer = 1  # World
	body.collision_mask = 0

	add_child(body)
	collision_body = body
	_add_ground_and_boundary(body)

	# (the kitchen island assembly is placed by HouseModelSetup before this runs)
	var meshes: Array[MeshInstance3D] = []
	_find_meshes(house_root, meshes)

	var struct_count := 0
	var solid_count := 0
	for mi in meshes:
		if Slice.due():
			await get_tree().process_frame
			if not is_inside_tree() or not is_instance_valid(house_root):
				return
		if not is_instance_valid(mi) or mi.mesh == null:
			continue
		var lname := String(mi.name).to_lower()
		if SKIP_EXACT.has(lname) or lname.begins_with("door"):
			continue
		var aabb: AABB = mi.mesh.get_aabb()
		if aabb.size.length() < 0.001:
			continue
		var xf := _relative_transform(mi, house_root)

		# Structure (walls, floors, ceilings, stairs, railings, fences): exact trimesh
		if _matches(lname, STRUCT_PREFIXES):
			var tt := Time.get_ticks_usec()
			var trimesh_shape: Shape3D = mi.mesh.create_trimesh_shape()
			if trimesh_shape != null:
				var col := CollisionShape3D.new()
				col.shape = trimesh_shape
				col.transform = xf
				col.name = String(mi.name)
				body.add_child(col)
				struct_count += 1
			Slice.lap("collision trimesh " + lname, tt)
			continue

		# Colony props: tree trunks / lamp posts (slim box at the footprint centre), bins / hedges (AABB box)
		if _matches(lname, TRUNK_PREFIXES) or _matches(lname, COLONY_BOX_PREFIXES):
			var cb: AABB = xf * aabb
			if cb.size.y < 0.5:
				continue
			var trunk := _matches(lname, TRUNK_PREFIXES)
			var csz: Vector3 = cb.size
			if trunk:
				csz.x = minf(csz.x, 0.55 if lname.begins_with("tree") else 0.3)
				csz.z = minf(csz.z, 0.55 if lname.begins_with("tree") else 0.3)
			if csz.x < 0.08 and csz.z < 0.08:
				continue
			var tb := BoxShape3D.new()
			tb.size = csz
			var tcol := CollisionShape3D.new()
			tcol.shape = tb
			tcol.position = cb.get_center()
			tcol.name = "Colony_" + String(mi.name)
			body.add_child(tcol)
			solid_count += 1
			continue

		# Solid furniture / appliances: world-space AABB boxes
		if _matches(lname, SOLID_PREFIXES):
			var wb: AABB = xf * aabb
			if wb.size.x < 0.15 and wb.size.z < 0.15:
				continue
			if wb.size.y < 0.05:
				continue
			var shaped := lname == "kitchen" or _matches(lname, EXACT_SHAPED)
			if (shaped and maxf(wb.size.x, wb.size.z) > EXACT_ABOVE_M) or lname.begins_with("closet"):
				var exact: Shape3D = mi.mesh.create_trimesh_shape()
				if exact != null:
					(exact as ConcavePolygonShape3D).backface_collision = true   # open-backed furniture meshes block from both sides
					var ecol := CollisionShape3D.new()
					ecol.shape = exact
					ecol.transform = xf
					ecol.name = String(mi.name)
					body.add_child(ecol)
					solid_count += 1
					continue
			var box := BoxShape3D.new()
			var bsize: Vector3 = wb.size
			var bpos: Vector3 = wb.get_center()
			# (the kitchen island used to get a 0.6 m trimmed collider because the gaps beside it were too narrow;
			# it now keeps its exact box and the island plus its top clutter is shifted west instead, see _shift_kitchen_island)
			# The imported kitchen counter run (mesh "Kitchen") is 0.64..2.04 m tall in its AABB (backsplash/hood geometry), but the usable counter
			# top is ~1.66 m: a full-height box swallowed the microwave and every other appliance standing on it and blocked interaction rays.
			if lname == "kitchen":
				var top := 1.66
				bsize.y = top - wb.position.y
				bpos.y = wb.position.y + bsize.y * 0.5
			box.size = bsize
			var bcol := CollisionShape3D.new()
			bcol.shape = box
			bcol.position = bpos
			bcol.name = String(mi.name)
			body.add_child(bcol)
			solid_count += 1
	
	_add_stair_ramps(body)
	print("[HouseCollision] %d trimesh structures + %d furniture boxes + boundary" % [struct_count, solid_count])
	
	# Ensure all real doors inside HouseModel have interactive hinge swing rigs
	if get_parent() != null and not get_parent().has_node("DoorRig") and not has_node("HouseDoorRig_Auto"):
		var door_rig := HouseDoorRig.new()
		door_rig.name = "HouseDoorRig_Auto"
		add_child(door_rig)
		door_rig.rig_doors_now(house_root)

## C.4 constants shared with StoryQuestDirector (cellar shaft in the ground slab, gate gap in the front wall).
const CELLAR_HOLE_X := Vector2(4.0, 6.0)
const CELLAR_HOLE_Z := Vector2(-23.2, -19.2)
const GATE_GAP_X := Vector2(0.54, 3.54)

func _add_box(body: StaticBody3D, pos: Vector3, size: Vector3, nm: String = "") -> void:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.position = pos
	if nm != "":
		c.name = nm
	body.add_child(c)

func _add_ground_and_boundary(body: StaticBody3D) -> void:
	# Ground slab (top y=0.4, x -57..63, z -68..52) with a rectangular shaft hole for the cellar stairs. The
	# hole is closed by the director's cellar lid collider until the hatch is opened.
	var gx0 := -57.0
	var gx1 := 63.0
	var gz0 := -68.0
	var gz1 := 52.0
	_add_box(body, Vector3((gx0 + CELLAR_HOLE_X.x) * 0.5, 0.2, (gz0 + gz1) * 0.5), Vector3(CELLAR_HOLE_X.x - gx0, 0.4, gz1 - gz0), "GroundWest")
	_add_box(body, Vector3((CELLAR_HOLE_X.y + gx1) * 0.5, 0.2, (gz0 + gz1) * 0.5), Vector3(gx1 - CELLAR_HOLE_X.y, 0.4, gz1 - gz0), "GroundEast")
	_add_box(body, Vector3((CELLAR_HOLE_X.x + CELLAR_HOLE_X.y) * 0.5, 0.2, (gz0 + CELLAR_HOLE_Z.x) * 0.5), Vector3(CELLAR_HOLE_X.y - CELLAR_HOLE_X.x, 0.4, CELLAR_HOLE_Z.x - gz0), "GroundNorthOfShaft")
	_add_box(body, Vector3((CELLAR_HOLE_X.x + CELLAR_HOLE_X.y) * 0.5, 0.2, (CELLAR_HOLE_Z.y + gz1) * 0.5), Vector3(CELLAR_HOLE_X.y - CELLAR_HOLE_X.x, 0.4, gz1 - CELLAR_HOLE_Z.y), "GroundSouthOfShaft")
	# Colony exploration: the artificial 10 m property walls and the house-front gate gap are gone. Only a far outer limit remains, just
	# inside the ground slab edge, so the player cannot walk off the world. (The real captive-house gate is a separate story prop.)
	_add_box(body, Vector3(3.0, 6.0, 51.0), Vector3(120.0, 14.0, 1.0), "OuterLimitSouth")
	_add_box(body, Vector3(3.0, 6.0, -67.5), Vector3(120.0, 14.0, 1.0), "OuterLimitNorth")
	_add_box(body, Vector3(-56.0, 6.0, -8.0), Vector3(1.0, 14.0, 120.0), "OuterLimitWest")
	_add_box(body, Vector3(62.0, 6.0, -8.0), Vector3(1.0, 14.0, 120.0), "OuterLimitEast")

func _add_stair_ramps(body: StaticBody3D) -> void:
	# Porch entrance steps (front of house).
	# C.1 FIX: this ramp used to climb to Y=1.05, but the rendered porch deck is only ~0.75 (visual
	# triangles measured: risers at 0.45 / 0.595 / 0.75, deck 0.75 -> foyer floor 0.73). The
	# collider sat ~0.35 m above the visible floor for the last 1.2 m, then dropped off a cliff at the
	# threshold. The ramp now follows the real stair nosing: (z=2.1, y=0.40) up to (z=1.4, y=0.75).
	var porch_ramp := CollisionShape3D.new()
	porch_ramp.name = "StairRamp_Porch"
	var p_box := BoxShape3D.new()
	var rise := 0.35
	var run := 0.70
	var ang := atan2(rise, run)
	var thick := 0.15
	p_box.size = Vector3(2.2, thick, sqrt(rise * rise + run * run) + 0.08)
	porch_ramp.shape = p_box
	var top_mid := Vector3(0.0, 0.615, 1.75)   # C.3: +4 cm so the ramp clears the visual stair risers (the Guest cannot step up)
	var normal := Vector3(0.0, cos(ang), sin(ang))
	porch_ramp.position = Vector3(2.2, top_mid.y, top_mid.z) - normal * (thick * 0.5)
	porch_ramp.rotation.x = ang   # +X rotation tips the +Z end down (rises toward -Z)
	body.add_child(porch_ramp)

	# Garage front door threshold ramp
	var g_front := CollisionShape3D.new()
	g_front.name = "GarageFrontThreshold"
	var gf_box := BoxShape3D.new()
	gf_box.size = Vector3(3.4, 0.10, 0.6)
	g_front.shape = gf_box
	g_front.position = Vector3(-1.6, 0.22, -1.75)
	body.add_child(g_front)

	# Garage rear door threshold ramp
	var g_rear := CollisionShape3D.new()
	g_rear.name = "GarageRearThreshold"
	var gr_box := BoxShape3D.new()
	gr_box.size = Vector3(2.2, 0.10, 0.6)
	g_rear.shape = gr_box
	g_rear.position = Vector3(-2.1, 0.15, -13.72)
	body.add_child(g_rear)

	# Flight 1 (Lower flight): climbs from ground floor (4.55, 0.55, -6.65) up to landing (1.35, 2.30, -6.65)
	# Ladders mesh is centered at Z=-6.58 (separated from Flight 2 by Home_010 dividing wall at Z=-6.05)
	var f1 := CollisionShape3D.new()
	f1.name = "StairRamp_Flight1"
	var f1_box := BoxShape3D.new()
	f1_box.size = Vector3(3.68, 0.15, 1.15)
	f1.shape = f1_box
	f1.position = Vector3(2.95, 1.45, -6.65)
	f1.rotation.z = deg_to_rad(-28.2)
	body.add_child(f1)

	# C.3: flight 1's ramp stops ~0.27 m below the turn landing (x 1.9 edge): the player steps up it, but the
	# Guest (a CharacterBody3D with no step-up) could never climb the stairs. Bridge the gap with a short ramp.
	var bridge := CollisionShape3D.new()
	bridge.name = "StairRamp_LandingBridge"
	var br_box := BoxShape3D.new()
	br_box.size = Vector3(0.9, 0.15, 1.15)
	bridge.shape = br_box
	bridge.position = Vector3(2.102, 1.992, -6.65)
	bridge.rotation.z = deg_to_rad(-39.8)
	body.add_child(bridge)

	# Intermediate landing between flights:
	# 1. Turn landing at western end: X in [0.9, 1.8], Z spanning both flights [-7.2, -4.8], Y = 2.22
	var landing := CollisionShape3D.new()
	landing.name = "StairLanding_Turn"
	var l_box := BoxShape3D.new()
	l_box.size = Vector3(1.0, 0.15, 2.30)
	landing.shape = l_box
	landing.position = Vector3(1.40, 2.22, -6.05)
	body.add_child(landing)

	# 2. Flight 2 approach flat: on north side ONLY (Z = -5.42), X in [1.8, 2.75]
	var l_f2 := CollisionShape3D.new()
	l_f2.name = "StairLanding_F2Approach"
	var lf2_box := BoxShape3D.new()
	lf2_box.size = Vector3(1.20, 0.15, 1.15)
	l_f2.shape = lf2_box
	l_f2.position = Vector3(2.30, 2.22, -5.42)
	body.add_child(l_f2)

	# Flight 2 (Upper flight): climbs from landing (2.75, 2.25, -5.42) up to 2nd floor (4.75, 3.95, -5.42)
	# Ramp center: (3.75, 3.10, -5.42), slope angle ~39.7 deg upwards to the right (positive Z rotation)
	var f2 := CollisionShape3D.new()
	f2.name = "StairRamp_Flight2"
	var f2_box := BoxShape3D.new()
	f2_box.size = Vector3(2.65, 0.15, 1.15)
	f2.shape = f2_box
	f2.position = Vector3(3.75, 3.10, -5.42)
	f2.rotation.z = deg_to_rad(39.7)
	body.add_child(f2)

## The island (Kitchen_01, 1.15 m wide) left only ~0.4 m between it and the counters (the player capsule is 0.56 m), which is why its
## collider had to be hacked narrower and then no longer matched the visible table. Moving the island and everything standing on it
## 0.3 m west gives ~0.7 m on both sides, so the collider can match the visible geometry exactly.
func _shift_kitchen_island(house_root: Node3D) -> void:
	for nm in ["Kitchen_01", "Box_Pizza_002", "Blender", "Blender_Vaso", "Cutlery", "Radio_01_001"]:
		var n := house_root.find_child(nm, true, false) as Node3D
		if n == null or n.has_meta("island_shifted"):
			continue
		var anc := n.get_parent()
		var under_shifted := false
		while anc != null and anc != house_root:
			if anc.has_meta("island_shifted"):
				under_shifted = true   # a child of an already shifted node (e.g. the blender jar) moves with its parent
			anc = anc.get_parent()
		if not under_shifted:
			n.global_position.x -= 0.3
		n.set_meta("island_shifted", true)


static func _matches(lname: String, prefixes: Array[String]) -> bool:
	for p in prefixes:
		if lname.begins_with(p):
			return true
	return false

func _find_meshes(node: Node, result: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		result.append(node as MeshInstance3D)
	for child in node.get_children():
		_find_meshes(child, result)

func _relative_transform(node: Node3D, root: Node3D) -> Transform3D:
	var xform := Transform3D.IDENTITY
	var current: Node = node
	var stop_at: Node = root.get_parent() if root != null else null
	while current != null and current != stop_at:
		if current is Node3D:
			xform = (current as Node3D).transform * xform
		current = current.get_parent()
	return xform
