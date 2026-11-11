extends Node3D
var failures := 0

func _ready() -> void:
	var player := Node3D.new()
	add_child(player)
	var roof := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20,.2,20)
	shape.shape = box
	roof.add_child(shape)
	add_child(roof)
	for position_: Vector3 in [Vector3(0,.5,0),Vector3(360,.5,-150)]:
		player.position = position_
		roof.position = Vector3(position_.x,4,position_.z)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var rain := preload("res://scripts/fx/rain_fx.gd").new()
		add_child(rain)
		rain.setup(player)
		check(is_equal_approx(float(rain.call("_end_height",position_.x,position_.z)),4.1),"world roof bounds drops at "+str(position_))
		check((rain.get("_mmi") as MultiMeshInstance3D).custom_aabb.has_point(position_+Vector3(0,6,0)),"visibility bounds contain local rain at "+str(position_))
		var stops := true
		for frame in 45:
			rain.call("_process",1.0/60.0)
			for point: Vector3 in rain.get("_pos"):
				if absf(point.x-position_.x) < 8 and absf(point.z-position_.z) < 8 and point.y < 4.08: stops = false
		check(stops,"no streak crosses the covered interior in 45 frames")
		rain.queue_free()
		await get_tree().process_frame
	roof.queue_free()
	player.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("[RAIN] FINISHED failures=",failures)
	get_tree().quit(0 if failures == 0 else 1)

func check(ok: bool,label: String) -> void:
	print("[RAIN] ","PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
