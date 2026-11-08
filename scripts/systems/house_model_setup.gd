@tool
extends Node3D

## HouseModelSetup — attached to the HouseModel node in house.tscn.
## Disables any colliders that came with the FBX import (the "magnet" bug)
## and lets the HouseCollisionBuilder create fresh trimesh colliders
## from the visible meshes at runtime.
## Also overrides TV green screens with realistic CRT glass.

func _ready() -> void:
	visible = true
	_disable_imported_colliders()
	_fix_tv_green_screens()
	_reposition_table_obstructions()

func _reposition_table_obstructions() -> void:
	for child in get_children():
		if "flower" in child.name.to_lower() and "table" in child.name.to_lower():
			child.position.z = -7.75
			child.scale = child.scale * 0.25
			print("[HouseModelSetup] Repositioned: ", child.name, " to Z=-7.75 scale=", child.scale)




func _disable_imported_colliders() -> void:
	for child in get_children():
		_strip_colliders(child)

func _strip_colliders(node: Node) -> void:
	if node is StaticBody3D:
		(node as StaticBody3D).collision_layer = 0
		(node as StaticBody3D).collision_mask = 0
		# Also disable any CollisionShape3D children
		for col in (node as StaticBody3D).get_children():
			if col is CollisionShape3D:
				col.disabled = true
	for child in node.get_children():
		_strip_colliders(child)

## Replaces bright green emissive screen materials from the FBX import
## on TV meshes (TV_03, TV_03_001, TV_04) with dark CRT screen glass.
func _fix_tv_green_screens() -> void:
	var dark_glass := StandardMaterial3D.new()
	dark_glass.resource_name = "TVScreenOff"
	dark_glass.albedo_color = Color(0.02, 0.02, 0.03, 1.0)
	dark_glass.roughness = 0.2
	dark_glass.metallic = 0.1
	dark_glass.emission_enabled = false

	for child in get_children():
		_check_and_fix_tv_mesh(child, dark_glass)

func _check_and_fix_tv_mesh(node: Node, dark_glass: Material) -> void:
	if node is MeshInstance3D and "tv" in node.name.to_lower():
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_surface_override_material(s)
				if mat == null:
					mat = mi.mesh.surface_get_material(s)
				if mat is StandardMaterial3D:
					var sm := mat as StandardMaterial3D
					if sm.resource_name == "Emissor" or (sm.emission_enabled and sm.emission.g > 0.5 and sm.emission.r < 0.3):
						mi.set_surface_override_material(s, dark_glass)
						if not mi.is_in_group("tv_screens"):
							mi.add_to_group("tv_screens")
	for child in node.get_children():
		_check_and_fix_tv_mesh(child, dark_glass)
