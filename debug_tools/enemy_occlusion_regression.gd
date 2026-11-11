extends Node3D
## Isolated physics fixture: uses real production sight/catch code, no story skips.
var failures := 0

func _ready() -> void:
	var player := (load("res://scenes/player/Player.tscn") as PackedScene).instantiate() as CharacterBody3D
	add_child(player)
	player.set_physics_process(false)
	player.position = Vector3(0, 0, -1.4)
	var guest := (load("res://scenes/enemy/Guest.tscn") as PackedScene).instantiate() as CharacterBody3D
	add_child(guest)
	guest.set_physics_process(false)
	guest.set_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(guest.call("_has_clear_line_to_player"), "clear nearby player is visible")
	check(guest.call("_can_see_player"), "clear player inside facing cone is detected")
	var wall := StaticBody3D.new()
	wall.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 3, 0.2)
	shape.shape = box
	wall.add_child(shape)
	add_child(wall)
	wall.position = Vector3(0, 1.5, -0.7)
	for layer: int in [1, Interactable.SOLID_BLOCK_LAYER]:
		wall.collision_layer = layer
		await get_tree().physics_frame
		await get_tree().physics_frame
		check(not guest.call("_has_clear_line_to_player"), "layer %d blocks chase sight" % layer)
		check(not guest.call("_can_see_player"), "layer %d blocks patrol sight" % layer)
		guest.call("_catch_player")
		check(not bool(guest.get("_catch_recovery_pending")), "layer %d blocks proximity grab" % layer)
	wall.collision_layer = 0
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(guest.call("_has_clear_line_to_player"), "opening door restores sight")
	player.set("hidden_in_spot", true)
	check(not guest.call("_has_clear_line_to_player"), "hidden player stays concealed")
	guest.call("_catch_player")
	check(not bool(guest.get("_catch_recovery_pending")), "hidden player cannot be grabbed")
	guest.queue_free()
	player.queue_free()
	wall.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("[OCCLUSION] FINISHED failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)

func check(ok: bool, message: String) -> void:
	print("[OCCLUSION] ", "PASS " if ok else "FAIL ", message)
	if not ok: failures += 1
