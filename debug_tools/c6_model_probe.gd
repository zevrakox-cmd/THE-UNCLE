extends Node3D
func _ready() -> void:
	var m: Node3D = (load("res://assets/environment/abandoned/Abandoned_House.glb") as PackedScene).instantiate()
	add_child(m)
	await get_tree().process_frame
	var keys := ["piso_sotano","puerta_fron","puerta_late","puerta_tra","puerta_r","cama","closet","refrigerador","generador","estufa","fusil","caja_fusiles","palanca","escalera","pisina","patio","casa","telefono","radio","monitor","mesa_trabajo","poste_luz","ventana","muro","piso","pizarra","cofre"]
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var n := mi as MeshInstance3D
		var nm := String(n.name).to_lower()
		for k in keys:
			if nm.begins_with(k):
				var wb: AABB = n.global_transform * n.mesh.get_aabb()
				print("NODE %s center=(%.1f,%.1f,%.1f) size=(%.1f,%.1f,%.1f)" % [n.name, wb.get_center().x, wb.get_center().y, wb.get_center().z, wb.size.x, wb.size.y, wb.size.z])
				break
	get_tree().quit()
