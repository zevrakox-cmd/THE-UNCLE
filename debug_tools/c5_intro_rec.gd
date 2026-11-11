extends Node
## Records telemetry for the intro prologue while Godot's movie writer captures the video (run with
## --write-movie ... --fixed-fps 30). One CSV row per frame: time, state, progress, car position/yaw, camera position/yaw.
var intro: Node
var house: Node
var started := false
var rows: PackedStringArray = ["frame,t,state,progress,car_x,car_y,car_z,car_yaw_deg,cam_x,cam_y,cam_z,cam_yaw_deg"]
var frame := 0
var out_name := "intro_before"

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out_name = args[0]
	await get_tree().process_frame
	# the cinematic now plays inside house.tscn: flag it the way the main menu does, then load the house
	get_node("/root/Game").set("play_intro", true)
	house = (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(house)
	get_tree().current_scene = house
	for i in 5: await get_tree().process_frame
	intro = house.get_node_or_null("IntroSequence")
	started = true

func _process(delta: float) -> void:
	if not started:
		return
	if intro == null or not is_instance_valid(intro):
		_finish("intro sequence freed (embedded cinematic finished)")
		return
	frame += 1
	var pf: PathFollow3D = intro.get_node_or_null("RoadPath/PathFollow3D")
	var cam: Camera3D = intro.get_node_or_null("RoadPath/PathFollow3D/Car/CarCamera")
	if pf != null and cam != null:
		var car: Node3D = pf.get_node("Car")
		var cg := car.global_transform
		var yaw := rad_to_deg(atan2(-cg.basis.z.x, -cg.basis.z.z))
		var camg := cam.global_transform
		var cyaw := rad_to_deg(atan2(-camg.basis.z.x, -camg.basis.z.z))
		rows.append("%d,%.3f,%s,%.5f,%.3f,%.3f,%.3f,%.2f,%.3f,%.3f,%.3f,%.2f" % [frame, frame / 30.0, str(intro.get("_current_state")), pf.progress_ratio, cg.origin.x, cg.origin.y, cg.origin.z, yaw, camg.origin.x, camg.origin.y, camg.origin.z, cyaw])
	if frame > 30 * 70:
		_finish("timeout")

func _finish(why: String) -> void:
	set_process(false)
	var f := FileAccess.open("res://evidence/intro/%s_telemetry.csv" % out_name, FileAccess.WRITE)
	f.store_string("\n".join(rows))
	f.close()
	print("[INTRO] done: ", why, " frames=", frame)
	get_tree().quit()
