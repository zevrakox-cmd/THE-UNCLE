extends SceneTree
func _init() -> void:
	var m: Node3D = (load("res://assets/environment/house/Models/House.fbx") as PackedScene).instantiate()
	root.add_child(m)
	var STRUCT := ["home","floor","ceiling","railing_ladders","frame","concretebare","plasterwhite","fence","railing","stairs","step","porch","balcony","roof","pillar","column"]
	var SOLID := ["armchair","bed","table","chest_drawers","cupboard","kitchen","refrigerator","stove","washing_machine","toilet","bathtub","washbasin","wardrobe","shelving","shelf","tool_cabinet","mower","chair","basket","tool_table","video_player","sofa","couch","desk","television","tv","stand","piano"]
	var out := {}
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name).to_lower()
		var covered := false
		for p in STRUCT + SOLID:
			if n.begins_with(p): covered = true
		if covered: continue
		var bb: AABB = mi.global_transform * mi.get_aabb()
		var key := n.rstrip("0123456789_")
		if not out.has(key): out[key] = []
		out[key].append("%s sz=(%.1f,%.1f,%.1f) c=(%.1f,%.1f,%.1f)" % [mi.name, bb.size.x, bb.size.y, bb.size.z, bb.get_center().x, bb.get_center().y, bb.get_center().z])
	for k in out:
		print("GROUP ", k, " x", out[k].size(), " e.g. ", out[k][0])
	quit()
