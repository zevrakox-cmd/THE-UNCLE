class_name HouseDoorRig
extends Node

## HouseDoorRig
## Discovers all real door meshes inside HouseModel (House.fbx) and attaches
## HouseDoor interactable bodies with matching collision boxes.
## Guarantees 0 duplicate door meshes, authentic hinge-swing opening animations,
## and full doorway collision clearing when doors are opened.

@export var house_model_path: NodePath = ^"../HouseModel"

const DOOR_CONFIGS: Dictionary = {
	"Door": {
		"angle": 95.0,
		"front": true,
		"locked": false,
		"key": "",
		"name": "Front Door",
	},
	"Door_008": {
		"angle": 90.0,
		"front": false,
		"locked": false,
		"key": "",
		"name": "Bathroom Door",
	},
	# Door_009 is the garage's solid REAR door (centre ~(0.36, 1.42, -13.75)), an ordinary hinged door.
	"Door_009": {
		"angle": 90.0,
		"front": false,
		"locked": false,
		"key": "",
		"name": "Garage Back Door",
	},
	# The kitchen patio slider is the pair garden_gate (west leaf, x 5.61-6.75) / garden_gate_01 (east leaf) in Door_frame_003:
	# ONE leaf (the west one) slides laterally east, behind the fixed leaf, leaving a ~1.1 m opening. Never hinged.
	"garden_gate": {
		"angle": 0.0,
		"front": false,
		"locked": false,
		"key": "",
		"name": "Patio Door",
		"sliding": true,
		"slide_offset": Vector3(1.12, 0, -0.14),
	},
	"Door_001": {
		"angle": 90.0,
		"front": false,
		"locked": false,
		"key": "",
		"name": "Bedroom Door",
	},
	"Door_002": {
		"angle": 90.0,
		"front": false,
		"locked": false,
		"key": "",
		"name": "Bedroom Door",
	},
	"Door_003": {
		"angle": 90.0,
		"front": false,
		"locked": false,
		"key": "",
		"name": "Upstairs Bathroom Door",
	},
	"Door_004": {
		"angle": 90.0,
		"front": false,
		"locked": false,
		"key": "",
		"name": "Hallway Door",
	},
	"Door_005": {
		"angle": 90.0,
		"front": false,
		"locked": false,
		"key": "",
		"name": "Guest Room Door",
	},
	"Door_006": {
		"angle": 90.0,
		"front": false,
		"locked": false,
		"key": "",
		"name": "Master Bedroom Door",
	},
}

func _ready() -> void:
	_rig_doors()

func rig_doors_now(target_model: Node = null) -> void:
	_rig_doors(target_model)

func _rig_doors(explicit_root: Node = null) -> void:
	var house_root: Node = explicit_root
	if house_root == null:
		house_root = get_node_or_null(house_model_path)
	if house_root == null and get_parent() != null:
		house_root = get_parent().get_node_or_null("HouseModel")
	if house_root == null and get_parent() != null:
		house_root = get_parent().find_child("HouseModel", true, false)
	if house_root == null:
		return
	
	var count: int = 0
	for door_name: String in DOOR_CONFIGS.keys():
		var door_mesh := house_root.get_node_or_null(door_name) as MeshInstance3D
		if door_mesh == null:
			continue
		
		# Check if already rigged
		if door_mesh.has_node("HouseDoor"):
			continue
		
		var cfg: Dictionary = DOOR_CONFIGS[door_name]
		
		# Create interactable StaticBody3D child on the door mesh
		var body := StaticBody3D.new()
		body.name = "HouseDoor"
		body.set_script(load("res://scripts/interactables/house_door.gd"))
		
		# Create collision shape that matches the door mesh leaf
		var col := CollisionShape3D.new()
		col.name = "DoorCollision"
		var box := BoxShape3D.new()
		var aabb: AABB = door_mesh.mesh.get_aabb() if door_mesh.mesh != null else AABB(Vector3(-0.0045, 0.0, -0.013), Vector3(0.009, 0.002, 0.026))
		box.size = Vector3(maxf(aabb.size.x, 0.008), maxf(aabb.size.y, 0.002), maxf(aabb.size.z, 0.020))
		col.shape = box
		col.position = aabb.get_center()
		body.add_child(col)
		
		door_mesh.add_child(body)
		
		# Initialize setup
		var is_slid: bool = bool(cfg.get("sliding", false))
		var slid_off: Vector3 = cfg.get("slide_offset", Vector3.ZERO)
		body.call("setup", door_mesh, float(cfg["angle"]), bool(cfg["front"]), bool(cfg["locked"]), String(cfg["key"]), is_slid, slid_off)
		if door_name == "Door_008":
			body.add_to_group("bathroom_door")
		count += 1
	
	print("[HouseDoorRig] Rigged %d real house doors with hinge swing colliders" % count)
