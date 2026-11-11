extends Node3D
var failures := 0

func _ready() -> void:
	Game.selected_difficulty = "normal"
	var player := (load("res://scenes/player/Player.tscn") as PackedScene).instantiate() as CharacterBody3D
	add_child(player)
	player.set_physics_process(false)
	player.position = Vector3(0,0,-1.4)
	var guest := (load("res://scenes/enemy/Guest.tscn") as PackedScene).instantiate() as CharacterBody3D
	add_child(guest)
	guest.set_physics_process(false)
	guest.set_process(false)
	(guest.get("_nav") as Node).set_physics_process(false)
	var spot := preload("res://scripts/systems/story_hide_spot.gd").new()
	add_child(spot)
	spot.position = player.position
	spot.search_point = Vector3(0,0,-.5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var before := player.global_position
	spot.enter_hide(player)
	check(spot.inside and bool(player.get("hidden_in_spot")) and bool(player.get("seated")),"actual closet conceals and seats the real player")
	check(player.global_position.distance_to(before) < .01,"hiding does not teleport through geometry")
	check(bool(guest.get("_saw_hide_entry")),"hunter witnesses entry in its facing cone")
	check(not bool(guest.call("_has_clear_line_to_player")),"concealed player drops normal chase sight")
	guest.set("search_check_chance",1.0) # deterministic inspection fixture only
	guest.set("_spot_queue",[spot])
	guest.call("_tick_spot_check",20.0)
	check(not spot.inside and not bool(player.get("hidden_in_spot")),"real close inspection reveals occupied closet")
	check(not bool(player.get("seated")),"reveal restores standing controller")
	guest.rotation.y = PI
	spot.enter_hide(player)
	check(not bool(guest.get("_saw_hide_entry")),"hunter cannot witness entry behind its back")
	check(not bool(guest.call("_can_see_player_through_hide")),"unseen concealment does not grant remote x-ray sight")
	spot.exit_hide()
	guest.rotation.y = 0
	var wall := StaticBody3D.new()
	wall.collision_layer = 16
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3,3,.1)
	shape.shape = box
	wall.add_child(shape)
	add_child(wall)
	wall.position = Vector3(0,1.5,-.7)
	await get_tree().physics_frame
	await get_tree().physics_frame
	spot.enter_hide(player)
	check(not bool(guest.get("_saw_hide_entry")),"closed leaf occludes hiding-entry memory")
	spot.toggle(player)
	check(not spot.inside and not bool(player.get("seated")),"normal closet toggle exits and restores movement")
	check((player.get("camera") as Camera3D).current,"closet lifecycle preserves player camera")
	for node in [player,guest,spot,wall]: node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("[HIDING] FINISHED failures=",failures)
	get_tree().quit(0 if failures == 0 else 1)

func check(ok: bool, label: String) -> void:
	print("[HIDING] ","PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
