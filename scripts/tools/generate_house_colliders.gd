@tool
extends Node3D

## Collision Generator Tool Script
## Attach this to the House_Colliders node in the scene tree.
## It will scan all MeshInstance3D children, create convex CollisionShape3D
## nodes, and wrap them in a StaticBody3D on Layer 1 (World).
##
## HOW TO USE:
## 1. In house.tscn, select the House_Colliders node
## 2. Right-click -> Attach Script
## 3. Choose this script: res://scripts/tools/generate_house_colliders.gd
## 4. In the Inspector, check the "Generate" checkbox
## 5. Collision shapes will be created automatically
## 6. Save the scene (Ctrl+S)
## 7. You can then remove this script if you want

@export var generate: bool = false:
	set(value):
		generate = false  # Always reset to false (button behavior)
		if value and Engine.is_editor_hint():
			_generate_collisions()

@export var clear_generated: bool = false:
	set(value):
		clear_generated = false
		if value and Engine.is_editor_hint():
			_clear_generated()


func _generate_collisions() -> void:
	# First clear any previously generated collision children
	_clear_generated()

	# Find all MeshInstance3D children (recursively)
	var mesh_instances: Array[MeshInstance3D] = []
	_find_mesh_instances(self, mesh_instances)

	if mesh_instances.is_empty():
		push_warning("[CollisionGen] No MeshInstance3D nodes found as children!")
		return

	print("[CollisionGen] Found ", mesh_instances.size(), " meshes. Generating collisions...")

	# Create a StaticBody3D to hold all collision shapes
	var body := StaticBody3D.new()
	body.name = "GeneratedCollision"
	body.collision_layer = 1  # Layer 1 = World
	body.collision_mask = 0   # Static = doesn't scan
	add_child(body)
	body.owner = get_tree().edited_scene_root

	var count := 0
	for mesh_inst in mesh_instances:
		if mesh_inst.mesh == null:
			continue

		# Get the transform of this mesh relative to our node
		var xform: Transform3D = _get_relative_transform(mesh_inst, self)

		# Generate convex collision shape
		var shape := mesh_inst.mesh.create_convex_shape(true, false)
		if shape == null:
			push_warning("[CollisionGen] Could not create shape for: " + mesh_inst.name)
			continue

		# Create CollisionShape3D
		var col := CollisionShape3D.new()
		col.name = mesh_inst.name + "_col"
		col.shape = shape
		col.transform = xform
		body.add_child(col)
		col.owner = get_tree().edited_scene_root
		count += 1

	print("[CollisionGen] Generated ", count, " collision shapes inside 'GeneratedCollision'")
	print("[CollisionGen] Save the scene now (Ctrl+S)!")


func _clear_generated() -> void:
	for child in get_children():
		if child.name == "GeneratedCollision":
			child.queue_free()
			print("[CollisionGen] Cleared previous generated collisions")


func _find_mesh_instances(node: Node, result: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		result.append(node as MeshInstance3D)
	for child in node.get_children():
		_find_mesh_instances(child, result)


func _get_relative_transform(node: Node3D, root: Node) -> Transform3D:
	var xform := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != root:
		if current is Node3D:
			xform = (current as Node3D).transform * xform
		current = current.get_parent()
	return xform
