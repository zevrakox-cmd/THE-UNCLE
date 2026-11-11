extends Node
## Builds the abandoned house, floods it and places the chapter objects (skipping the abduction cutscene), then screenshots.
func _ready() -> void:
	var house: Node = (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	add_child(house)
	for i in 30: await get_tree().process_frame
	var sqd = house.find_child("StoryQuestDirector", true, false)
	var player = house.find_child("Player", true, false)
	sqd.knock_interactable.call("set_enabled", false)
	var cc = (load("res://scripts/systems/captive_chapter.gd") as GDScript).new()
	sqd.add_child(cc)
	cc.setup(sqd)
	var t0 := Time.get_ticks_msec()
	cc.begin_door_appears()
	print("CAPT built in %d ms: kept meshes=%d lamps=%d house_aabb=%s patio=%s" % [Time.get_ticks_msec() - t0, cc.house.kept_meshes, cc.house.lamps.size(), str(cc.house.house_aabb), str(cc.house.patio_aabb)])
	for i in 10: await get_tree().physics_frame
	var t1 := Time.get_ticks_msec()
	cc._start_captive()
	await get_tree().create_timer(0.5).timeout
	print("CAPT flood %d ms: cells=%d spawn=%s gate=%s guest=%s" % [Time.get_ticks_msec() - t1, cc.house.reachable.size(), str(cc.spawn_pos), str(cc.gate_pos), str(cc.guest_start)])
	for id in cc.items: print("CAPT item ", id, " at ", cc.items[id]["mesh"].global_position)
	print("CAPT hide spots: ", cc.hide_spots.size(), " guest state=", sqd.guest_stalker.get("state"), " patrol pts=", sqd.guest_stalker.get("patrol_override").size())
	# stage the camera for screenshots
	var cam: Camera3D = player.get_node("Head/Camera3D")
	player.set_physics_process(false)
	await get_tree().create_timer(5.5).timeout
	var views := {"spawn": cc.spawn_pos, "gate": cc.gate_pos, "item0": cc.items["cutters"]["mesh"].global_position, "guest": cc.guest_start}
	for k in views:
		var p: Vector3 = views[k]
		player.global_position = p + Vector3(0, 0.05, 0)
		player.rotation.y = 0.0
		await get_tree().create_timer(0.4).timeout
		for a in [0, 1]:
			player.rotation.y = a * PI * 0.5
			await get_tree().process_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://evidence/captive_%s_%d.png" % [k, a]))
	print("CAPT done")
	get_tree().quit()
