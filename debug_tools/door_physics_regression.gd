extends Node3D
## Real production door/body APIs in a controlled physical fixture.
var failures := 0

func _ready() -> void:
	Game.selected_difficulty = "normal"
	var guest := (load("res://scenes/enemy/Guest.tscn") as PackedScene).instantiate() as CharacterBody3D
	add_child(guest)
	guest.set_physics_process(false)
	guest.set_process(false)
	guest.set("state",1)
	var nav := guest.get("_nav") as GuestNavigation
	nav.set_physics_process(false)
	var door := HouseDoor.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5,2.2,.16)
	shape.shape = box
	door.add_child(shape)
	var leaf := Node3D.new()
	add_child(leaf)
	add_child(door)
	door.position = Vector3(0,1.1,-1.0)
	door.setup(leaf,95)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(guest.collision_mask == 17,"normal hunter respects world and closed-door solidity")
	check(guest.test_move(guest.global_transform,Vector3(0,0,-1.5)),"real closed leaf blocks hunter body")
	nav.call("_tick_solid_doors",.2)
	check(door.is_open and not door.is_blocking_player(),"unlocked interior door opens through real API")
	check(nav.should_hold_velocity(),"hunter waits while hinge swings")
	await get_tree().create_timer(.7).timeout
	check(absf(leaf.rotation.y) > 1,"real leaf completes hinged opening")
	check(not guest.test_move(guest.global_transform,Vector3(0,0,-1.5)),"opened leaf releases physical passage")
	door.close()
	await get_tree().create_timer(.7).timeout
	door.locked = true
	guest.set("state",2)
	nav.set("_door_wait_t",0)
	nav.set("_door_scan_t",0)
	nav.call("_tick_solid_doors",.2)
	check(nav.is_door_break_active() and not door.is_open,"locked door starts windup before release")
	nav.call("_physics_process",.1)
	check(nav.should_hold_velocity(),"behavior reset does not erase break hold")
	nav.call("_tick_door_break",.5)
	await get_tree().create_timer(.7).timeout
	check(not door.locked and door.is_open and not door.is_blocking_player(),"strike unlocks and releases real collision")
	check(absf(leaf.rotation.y) > 1,"break also animates real leaf")
	nav.call("_tick_door_break",2.0)
	nav.call("_tick_door_break",.3)
	door.close()
	await get_tree().create_timer(.7).timeout
	door.is_front_door = true
	door.locked = true
	nav.set("_break_cooldown",0)
	nav.set("_door_scan_t",0)
	nav.call("_tick_solid_doors",.2)
	check(not door.is_open and not nav.is_door_break_active(),"front escape gate cannot be opened by hunter")
	door.is_front_door = false
	door.locked = false
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(4,3,.1)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	add_child(wall)
	wall.position = Vector3(0,1.5,-.5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	nav.set("_door_scan_t",0)
	nav.call("_tick_solid_doors",.2)
	check(not door.is_open,"world wall prevents operating remote door")
	var player := (load("res://scenes/player/Player.tscn") as PackedScene).instantiate() as CharacterBody3D
	add_child(player)
	player.set_physics_process(false)
	wall.collision_layer = 16
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(not player.call("_has_line_of_sight",Vector3(0,1.5,-2)),"closed solid leaf also occludes pickup targeting")
	wall.collision_layer = 0
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(player.call("_has_line_of_sight",Vector3(0,1.5,-.3)),"clear surface remains interactable")
	guest.queue_free()
	player.queue_free()
	door.queue_free()
	leaf.queue_free()
	wall.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("[DOOR-PHYSICS] FINISHED failures=",failures)
	get_tree().quit(0 if failures == 0 else 1)

func check(ok: bool, label: String) -> void:
	print("[DOOR-PHYSICS] ","PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
