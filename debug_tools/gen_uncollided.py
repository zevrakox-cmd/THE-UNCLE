import os, re

# Read list of all meshes from House.fbx
with open("G:/Games For Playstore/the-uncle/debug_tools/list_all_meshes.gd", "r") as f:
    # Let's inspect the meshes we dumped earlier
    pass

# We have the 918 mesh names from task-5357. Let's run a script inside Godot to test house_collision_builder logic on all 918 meshes
code = """extends SceneTree

const STRUCT_PREFIXES: Array[String] = [
	"home", "floor", "ceiling", "railing_ladders", "frame",
	"concretebare", "plasterwhite", "fence", "railing",
	"stairs", "step", "porch", "balcony", "roof", "pillar", "column", "sidewalk", "asphaltdamaged", "brick"
]
const SOLID_PREFIXES: Array[String] = [
	"armchair", "bed", "table", "chest_drawers", "cupboard",
	"kitchen", "refrigerator", "stove", "washing_machine", "toilet",
	"bathtub", "washbasin", "wardrobe", "shelving", "shelf",
	"tool_cabinet", "mower", "chair", "basket", "tool_table",
	"video_player", "sofa", "couch", "desk", "tv", "television", "bookcase", "stand", "piano"
]

func _init():
	var h_scene = load("res://assets/environment/house/Models/House.fbx")
	var h = h_scene.instantiate()
	var uncollided: Array[String] = []
	_test(h, uncollided)
	print("--- POTENTIALLY UNCOLLIDED LARGE OBJECTS ---")
	for u in uncollided:
		print("UNCOLLIDED: ", u)
	quit(0)

func _test(node: Node, uncollided: Array[String]):
	if node is MeshInstance3D:
		var lname = node.name.to_lower()
		var aabb = node.mesh.get_aabb()
		var is_struct = false
		for p in STRUCT_PREFIXES:
			if lname.begins_with(p):
				is_struct = true
				break
		var is_solid = false
		for p in SOLID_PREFIXES:
			if lname.begins_with(p):
				is_solid = true
				break
		if not is_struct and not is_solid:
			# Check size
			if aabb.size.x >= 0.5 and aabb.size.z >= 0.5 and aabb.size.y >= 0.4:
				uncollided.append(node.name + " size=" + str(aabb.size))
	for c in node.get_children():
		_test(c, uncollided)
"""
with open("G:/Games For Playstore/the-uncle/debug_tools/find_uncollided_furniture.gd", "w", encoding="utf-8") as f:
    f.write(code)
print("Wrote find_uncollided_furniture.gd")
