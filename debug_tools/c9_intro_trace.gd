extends Node
## Intro telemetry (car world pos / yaw every 0.2 s + the parked CarModel pose at the end).
func _ready() -> void:
	await get_tree().process_frame
	get_node("/root/Game").set("play_intro", true)
	var house: Node = (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(house)
	get_tree().current_scene = house
	for i in 5: await get_tree().process_frame
	var intro := house.get_node_or_null("IntroSequence")
	var parked := house.get_node_or_null("CarModel") as Node3D
	var t := 0.0
	var prev := Vector3.ZERO
	while intro != null and is_instance_valid(intro) and t < 110.0:
		await get_tree().create_timer(0.2).timeout
		t += 0.2
		var car := intro.get_node_or_null("RoadPath/PathFollow3D/Car") as Node3D
		if car == null: break
		var g := car.global_transform
		var yaw := rad_to_deg(atan2(-g.basis.z.x, -g.basis.z.z))
		var step := g.origin.distance_to(prev) / 0.2
		prev = g.origin
		print("T %.1f st=%s pos=(%.2f,%.2f,%.2f) yaw=%.1f speed=%.1f" % [t, str(intro.get("_current_state")), g.origin.x, g.origin.y, g.origin.z, yaw, step])
	if parked != null:
		var pg := parked.global_transform
		print("PARKED pos=", pg.origin, " yaw=", rad_to_deg(atan2(-pg.basis.z.x, -pg.basis.z.z)), " visible=", parked.visible)
	get_tree().quit()
