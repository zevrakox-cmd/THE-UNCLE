# Let's inspect HouseModel meshes by running a gdscript in Godot that prints the exact transforms and bounds of all porch and stair meshes!
gdscript_code = """extends SceneTree

func _init():
	var h_scene = load("res://assets/environment/house/Models/House.fbx")
	var h = h_scene.instantiate()
	print("--- PORCH AND STAIR MESHES ---")
	_scan(h, Transform3D.IDENTITY)
	quit(0)

func _scan(node: Node, parent_xf: Transform3D):
	var cur_xf = parent_xf
	if node is Node3D:
		cur_xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var lname = node.name.to_lower()
		if "porch" in lname or "step" in lname or "stair" in lname or "garage" in lname:
			var aabb = node.mesh.get_aabb()
			var wb = cur_xf * aabb
			print(node.name, " -> min=", wb.position, " max=", wb.end, " size=", wb.size, " center=", wb.get_center())
	for c in node.get_children():
		_scan(c, cur_xf)
"""
with open("G:/Games For Playstore/the-uncle/debug_tools/find_stair_bounds.gd", "w", encoding="utf-8") as f:
    f.write(gdscript_code)
print("Wrote find_stair_bounds.gd")
