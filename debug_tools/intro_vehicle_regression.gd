extends Node3D
const OUT := "res://evidence/codex_2026_11_11/"
var failures := 0

func _ready() -> void:
	Game.play_intro = true
	Game.selected_difficulty = "practice"
	var house := (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(house)
	var intro: Node
	for frame in 120:
		await get_tree().process_frame
		intro = house.get_node_or_null("IntroSequence")
		if intro != null: break
	check(intro != null,"real embedded arrival starts")
	if intro == null:
		get_tree().quit(1)
		return
	var parked := house.get_node("CarModel") as Node3D
	check(not parked.visible,"parked copy hidden during arrival")
	await get_tree().create_timer(3).timeout
	var independent := true
	for mesh: MeshInstance3D in parked.find_children("*","MeshInstance3D",true,false):
		independent = independent and mesh.layers != 0
	check(independent,"all parked-car surfaces retain visibility ownership outside static batches")
	var cinematic := intro.get_node("RoadPath/PathFollow3D/Car") as Node3D
	var handoff := {"seen":false,"single":false,"distance":0.0}
	intro.connect("finished",func() -> void:
		handoff.seen = true
		handoff.single = not cinematic.visible and parked.visible
		handoff.distance = cinematic.global_position.distance_to(parked.global_position))
	await get_tree().create_timer(7).timeout
	await shot("arrival_single_cabin")
	var waited := 0.0
	while is_instance_valid(intro) and not bool(handoff.seen) and waited < 75:
		await get_tree().create_timer(.25).timeout
		waited += .25
	check(bool(handoff.seen),"arrival completes within deadline")
	check(bool(handoff.single),"only parked car visible at actual handoff")
	print("[INTRO-VEHICLE] authored parking root difference=",handoff.distance)
	check(float(handoff.distance) < .05,"parked car exactly matches the driven parking stop")
	await get_tree().create_timer(2).timeout
	check(house.get_node_or_null("IntroSequence") == null,"cinematic car and UI cleaned up")
	var player := house.get_node("Player") as CharacterBody3D
	check(player.is_physics_processing() and (player.get("camera") as Camera3D).current,"first-person controls and camera restored")
	var observer := Camera3D.new()
	house.add_child(observer)
	observer.look_at_from_position(parked.global_position+Vector3(-4,2,3),parked.global_position+Vector3(0,.7,0))
	observer.make_current()
	await shot("arrival_single_parked")
	house.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("[INTRO-VEHICLE] FINISHED failures=",failures)
	get_tree().quit(0 if failures == 0 else 1)

func shot(name_: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT+name_+".png")

func check(ok: bool, label: String) -> void:
	print("[INTRO-VEHICLE] ","PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
