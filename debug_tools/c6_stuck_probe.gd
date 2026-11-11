extends Node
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
	player.set_physics_process(false)
	player.global_position = Vector3(366.91, -0.476, -138.61)
	await get_tree().physics_frame
	for dir in [Vector3(0,0,0.6), Vector3(0,0,-0.6), Vector3(0.6,0,0), Vector3(-0.6,0,0), Vector3(-0.6,0.4,0)]:
		var col := KinematicCollision3D.new()
		var hit := player.test_move(player.global_transform, dir, col)
		var cn := ""
		if hit and col.get_collider() != null:
			var c: Object = col.get_collider()
			cn = "%s (parent %s) normal=%s depth=%.3f" % [c.name, c.get_parent().name if c is Node else "", str(col.get_normal()), col.get_depth()]
		print("PROBE dir=", dir, " blocked=", hit, " ", cn)
	print("PROBE capsule h=", (player.get("collision_shape").shape as CapsuleShape3D).height, " r=", (player.get("collision_shape").shape as CapsuleShape3D).radius, " floor_max_angle=", player.floor_max_angle, " snap=", player.floor_snap_length)
	get_tree().quit()

