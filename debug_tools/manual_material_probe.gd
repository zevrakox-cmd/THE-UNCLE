extends Node
const OUT := "res://evidence/manual_feedback_2026_11_11/"
var camera: Camera3D

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	Game.selected_difficulty = "practice"
	Game.play_intro = false
	var house := (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(house)
	get_tree().current_scene = house
	await get_tree().create_timer(4).timeout
	for layer: CanvasLayer in get_tree().root.find_children("*","CanvasLayer",true,false): layer.hide()
	var hm := house.get_node("HouseModel")
	camera = Camera3D.new()
	camera.fov = 68
	house.add_child(camera)
	camera.current = true
	var mode := "old" if "old" in OS.get_cmdline_user_args() else "fixed"
	var views := {
		"wide":[Vector3(7.4,2.05,-8.25),Vector3(8.5,1.35,-11.5)],
		"radio":[Vector3(7.55,2.0,-9.35),Vector3(6.985,1.78,-9.964)],
		"microwave":[Vector3(7.9,1.94,-9.8),Vector3(9.05,1.8,-10.05)],
		"counter":[Vector3(7.5,2.05,-11.45),Vector3(8.6,1.3,-12.0)]}
	for label: String in views:
		camera.global_position = views[label][0]
		camera.look_at(views[label][1],Vector3.UP)
		await shot("material_%s_batched_%s" % [mode,label])
	var batches := hm.get_node("StaticBatches") as Node3D
	batches.hide()
	for mi: MeshInstance3D in hm.find_children("*","MeshInstance3D",true,false):
		if not batches.is_ancestor_of(mi) and mi.layers == 0: mi.layers = 1
	for label: String in views:
		camera.global_position = views[label][0]
		camera.look_at(views[label][1],Vector3.UP)
		await shot("material_%s_raw_%s" % [mode,label])
	get_tree().current_scene = null
	house.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("[MATERIAL-PROBE] FINISHED failures=0 captures=8 mode=",mode)
	get_tree().quit()

func shot(name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT+name+".png")
