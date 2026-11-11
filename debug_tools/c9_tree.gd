extends SceneTree
func _dump(n: Node, d: int) -> void:
	var extra := ""
	if n is MeshInstance3D:
		var ab: AABB = (n as MeshInstance3D).get_aabb()
		extra = " mesh surfaces=%d aabb=%s" % [(n as MeshInstance3D).mesh.get_surface_count(), str(ab.size.snapped(Vector3(0.01,0.01,0.01)))]
	print("  ".repeat(d), n.name, " [", n.get_class(), "]", extra)
	for c in n.get_children():
		_dump(c, d + 1)
func _init() -> void:
	for p in ["res://assets/models/vehicles/suv.glb", "res://assets/models/vehicles/suvinterior.glb", "res://assets/models/vehicles/arrival_sedan/arrival_sedan.glb"]:
		print("== ", p)
		var n := (load(p) as PackedScene).instantiate()
		root.add_child(n)
		_dump(n, 0)
	quit()
