extends Node
func _press() -> void:
	var ev := InputEventAction.new(); ev.action = "interact"; ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var up := InputEventAction.new(); up.action = "interact"; up.pressed = false
	Input.parse_input_event(up)
	await get_tree().physics_frame
func _ready() -> void:
	var house: Node = (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	add_child(house)
	for i in 30: await get_tree().process_frame
	var sqd = house.find_child("StoryQuestDirector", true, false)
	var player: CharacterBody3D = house.find_child("Player", true, false)
	sqd.knock_interactable.call("set_enabled", false)
	var cc = (load("res://scripts/systems/captive_chapter.gd") as GDScript).new()
	sqd.add_child(cc); cc.setup(sqd); cc.begin_door_appears()
	for i in 10: await get_tree().physics_frame
	cc._start_captive()
	await get_tree().create_timer(6.5).timeout
	for id in cc.items: cc._pickup(id)
	var gp: Vector3 = cc.gate_pos
	var ia: Node3D = cc.gate_ia
	print("PROBE gate_pos=", gp, " ia=", ia.global_position, " ia layer=", cc.gate_ia.collision_layer)
	# stand 1.6 m inside from the gate, facing it
	var inward := (Vector3(gp.x, 0, gp.z) - Vector3(ia.global_position.x, 0, ia.global_position.z))
	for dist in [1.2, 1.6, 2.2]:
		var dir := Vector3(ia.global_position.x - gp.x, 0, ia.global_position.z - gp.z).normalized()
		player.global_position = gp - dir * dist * 0 + Vector3(0, 0.05, 0)
		print("PROBE -- standing at gate cell, ia center offset from player = ", ia.global_position - player.global_position)
		break
	var cam: Camera3D = player.get_node("Head/Camera3D")
	var d := ia.global_position - cam.global_position
	player.rotation.y = atan2(-d.x, -d.z)
	player.set("_pitch", atan2(d.y, Vector2(d.x, d.z).length()))
	player.get("head").rotation.x = player.get("_pitch")
	await get_tree().create_timer(0.5).timeout
	var t = player.call("_interact_target")
	print("PROBE target=", t, " prompt=", t.get_prompt() if t != null and t.has_method("get_prompt") else "-")
	for i in 3:
		await _press()
		await get_tree().create_timer(0.8).timeout
		print("PROBE press ", i + 1, " used=", cc.used, " open=", cc.gate_open)
	get_tree().quit()
