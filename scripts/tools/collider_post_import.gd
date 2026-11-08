@tool
extends EditorScenePostImport

## EditorScenePostImport script for House_Colliders.fbx
## Converts every MeshInstance3D child into a CollisionShape3D
## under a single StaticBody3D root on Layer 1 (World).
##
## HOW IT WORKS:
## 1. Godot imports House_Colliders.fbx as a tree of MeshInstance3D nodes
## 2. This script runs automatically after import
## 3. It creates a StaticBody3D root with collision_layer = 1
## 4. For each MeshInstance3D, it extracts the mesh and creates a
##    ConvexPolygonShape3D (convex hull) as a CollisionShape3D child
## 5. The original MeshInstance3D nodes are removed (collision-only)

func _post_import(scene: Node) -> Object:
	# Create the StaticBody3D that will hold all collision shapes
	var static_body := StaticBody3D.new()
	static_body.name = "House_Colliders"
	static_body.collision_layer = 1  # Layer 1 = World
	static_body.collision_mask = 0   # Static bodies don't need to scan

	# Collect all MeshInstance3D nodes from the imported scene
	var mesh_instances: Array[MeshInstance3D] = []
	_find_mesh_instances(scene, mesh_instances)

	print("[ColliderPostImport] Found ", mesh_instances.size(), " mesh instances to convert")

	for mesh_inst in mesh_instances:
		if mesh_inst.mesh == null:
			continue

		# Get the global transform of this mesh relative to the scene root
		var xform: Transform3D = _get_relative_transform(mesh_inst, scene)

		# Generate a convex collision shape from the mesh
		var shape := mesh_inst.mesh.create_convex_shape()
		if shape == null:
			print("[ColliderPostImport] WARNING: Could not create convex shape for: ", mesh_inst.name)
			continue

		# Create CollisionShape3D node
		var col_shape := CollisionShape3D.new()
		col_shape.name = mesh_inst.name + "_col"
		col_shape.shape = shape
		col_shape.transform = xform

		# DEBUG: print collider size in meters — a wall should be ~0.2-0.5m thick,
		# anything over ~10m means the shape scale is wrong (unit scale bug)
		var aabb: AABB = shape.get_debug_mesh().get_aabb()
		print("[ColliderPostImport] ", col_shape.name, " size: ", aabb.size)

		static_body.add_child(col_shape)
		col_shape.owner = static_body

	print("[ColliderPostImport] Created ", static_body.get_child_count(), " collision shapes")

	return static_body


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
