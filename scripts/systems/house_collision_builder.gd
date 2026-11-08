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
	"home", "floor", "ceiling", "ladders", "railing_ladders", "frame",
	"concretebare", "garden_gate", "plasterwhite", "fence", "railing",
	"stairs", "step", "porch", "balcony", "roof", "pillar", "column",
]
const SOLID_PREFIXES: Array[String] = [
	"armchair_17", "armchair_15", "bed_", "table", "chest_drawers", "cupboard",
	"kitchen", "refrigerator_001", "stove", "washing_machine", "toilet_01",
	"bathtub", "washbasin_03", "washbasin_07", "wardrobe", "shelving",
	"tool_cabinet", "mower", "chair_", "ladder", "basket", "tool_table",
	"video_player",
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
			box.size = wb.size
			var bcol := CollisionShape3D.new()
			bcol.shape = box
			bcol.position = wb.get_center()
			bcol.name = String(mi.name)
			body.add_child(bcol)
			solid_count += 1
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
