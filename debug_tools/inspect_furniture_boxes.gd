extends Node

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	var hcol = house.get_node_or_null("HouseCollision")
	var out: Array[String] = []

	if hcol != null:
		var sb: StaticBody3D = hcol.get_node_or_null("StaticBody3D")
		if sb != null:
			for child in sb.get_children():
				if child is CollisionShape3D and child.shape is BoxShape3D:
					var b: BoxShape3D = child.shape as BoxShape3D
					out.append("%s: pos=%s size=%s" % [child.name, str(child.position), str(b.size)])

	var fa = FileAccess.open("res://debug_tools/furniture_boxes.txt", FileAccess.WRITE)
	if fa:
		fa.store_string("\n".join(out))
		fa.close()
	print("SAVED furniture_boxes.txt WITH %d BOXES" % out.size())
	get_tree().quit(0)
