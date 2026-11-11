extends SceneTree
func _initialize() -> void:
	var inst := (load("res://assets/environment/house/Models/House.fbx") as PackedScene).instantiate()
	var counts := {"total": 0, "skin": 0, "emit": 0, "transparent": 0}
	var samples := 0
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		counts.total += 1
		if mi.skin != null:
			counts.skin += 1
		var m := mi.get_active_material(0) as BaseMaterial3D
		if m != null:
			if m.emission_enabled:
				counts.emit += 1
			if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				counts.transparent += 1
		if samples < 12:
			print("[BATCHPROBE] ", mi.name, " skin=", mi.skin, " emission=", m.emission if m else "none", " enabled=", m.emission_enabled if m else false, " transparent=", m.transparency if m else -1)
			samples += 1
	print("[BATCHPROBE] ", counts)
	inst.free()
	quit()
