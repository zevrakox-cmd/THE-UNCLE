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
]
const SOLID_PREFIXES: Array[String] = [
	"armchair", "bed", "table", "chest_drawers", "cupboard",
	"kitchen", "refrigerator", "stove", "washing_machine", "toilet",
	"bathtub", "washbasin", "wardrobe", "shelving", "shelf",
	"tool_cabinet", "mower", "chair", "basket", "tool_table",
	"video_player", "sofa", "couch", "desk", "television", "tv", "stand", "piano",
]
const SKIP_EXACT: Array[String] = [
	"refrigerator_door_001", "refrigerator_door_01_001", "microwave_door_02",
	"tool_table_01", "toilet_tapa_01", "toilet_tapa_02", "toilet_tapa_01_001",
	"toilet_tapa_02_001", "toilet_tapa_01_003", "toilet_tapa_02_003",
	"basket_tapa", "washing_machine_d", "washing_machine_d_02", "table_35",
]

var collision_body: StaticBody3D = null

func _ready() -> void:
	call_deferred("_build")

func _build() -> void:
	var house_root := get_node_or_null(house_path) as Node3D
	if house_root == null:
		push_warning("[HouseCollision] No house node found at " + str(house_path))
		return

	var body := StaticBody3D.new()
	body.name = "HouseCollision"
	body.collision_layer = 1  # World
	body.collision_mask = 0
	add_child(body)
	collision_body = body

	_add_ground_and_boundary(body)

	var meshes: Array[MeshInstance3D] = []
	_find_meshes(house_root, meshes)

	var struct_count := 0
	var solid_count := 0
	for mi in meshes:
		if mi.mesh == null:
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
			var trimesh_shape: Shape3D = mi.mesh.create_trimesh_shape()
			if trimesh_shape != null:
				var col := CollisionShape3D.new()
				col.shape = trimesh_shape
				col.transform = xf
				col.name = String(mi.name)
				body.add_child(col)
				struct_count += 1
			continue

		# Solid furniture / appliances: world-space AABB boxes
		if _matches(lname, SOLID_PREFIXES):
			var wb: AABB = xf * aabb
			if wb.size.x < 0.15 and wb.size.z < 0.15:
				continue
			if wb.size.y < 0.05:
				continue
			var box := BoxShape3D.new()
			var bsize: Vector3 = wb.size
			var bpos: Vector3 = wb.get_center()
			if lname == "kitchen_01":
				# Kitchen island: trim width so player can easily pass through the walkway on both sides
				bsize.x = 0.60
				bpos.x = 6.75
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

func _add_ground_and_boundary(body: StaticBody3D) -> void:
	var ground := CollisionShape3D.new()
	var gbox := BoxShape3D.new()
	gbox.size = Vector3(120.0, 0.4, 120.0)
	ground.shape = gbox
	ground.position = Vector3(3.0, 0.2, -8.0)
	body.add_child(ground)
	# Perimeter walls (invisible) around the property.
	var walls := [
		[Vector3(3.0, 4.0, 6.5), Vector3(40.0, 10.0, 1.0)],    # front (south)
		[Vector3(3.0, 4.0, -27.0), Vector3(40.0, 10.0, 1.0)],  # rear
		[Vector3(-11.5, 4.0, -10.0), Vector3(1.0, 10.0, 40.0)],
		[Vector3(17.5, 4.0, -10.0), Vector3(1.0, 10.0, 40.0)],
	]
	for w in walls:
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = w[1]
		c.shape = b
		c.position = w[0]
		body.add_child(c)

func _add_stair_ramps(body: StaticBody3D) -> void:
	# Porch entrance steps (front of house): climbs from driveway ground (Y=0.35, Z=2.4) to porch (Y=1.05, Z=0.45)
	# Ramp center: (2.2, 0.70, 1.40), size: (2.2, 0.15, 2.1), sloped ~19.7 deg around X axis (+X tilts +Z down, -Z up)
	var porch_ramp := CollisionShape3D.new()
	porch_ramp.name = "StairRamp_Porch"
	var p_box := BoxShape3D.new()
	p_box.size = Vector3(2.2, 0.15, 2.1)
	porch_ramp.shape = p_box
	porch_ramp.position = Vector3(2.2, 0.70, 1.40)
	porch_ramp.rotation.x = deg_to_rad(19.7)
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
