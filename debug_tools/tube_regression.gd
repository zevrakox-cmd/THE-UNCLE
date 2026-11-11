extends Node3D
const Tube := preload("res://scripts/fx/tube_light_fx.gd")
var failures := 0

func _ready() -> void:
	var table := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, .2, 8)
	shape.shape = box
	table.add_child(shape)
	add_child(table)
	table.position.y = 1.0 # deliberately above the old hardcoded floor target
	A11y.reduce_flashing = true
	var tube := Tube.new()
	add_child(tube)
	tube.setup(Vector3(0,3,0), Vector3(1,1.5,0), 0)
	await tube.flip()
	await get_tree().create_timer(4.0).timeout
	var shards := get_tree().get_nodes_in_group("tube_debris")
	check(shards.size() == 24, "bounded real-physics fragment count")
	for shard: RigidBody3D in shards:
		check(shard.global_position.y > 1.04 and shard.global_position.y < 1.3, "fragment settles on actual raised collision")
		check(shard.collision_layer == 0, "fragment cannot block player or interactions")
	check(not tube._tube.visible and tube._glow.light_energy < .01, "burst leaves broken dark tube")
	await tube.flip()
	check(get_tree().get_nodes_in_group("tube_debris").size() == 24, "second switch press cannot duplicate burst")
	for shard: Node in shards: shard.queue_free()
	tube.queue_free()
	table.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("[TUBE] FINISHED failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)

func check(ok: bool, message: String) -> void:
	print("[TUBE] ", "PASS " if ok else "FAIL ", message)
	if not ok: failures += 1
