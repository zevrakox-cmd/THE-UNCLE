extends Node
## IntroLauncher (child of house.tscn). When the main menu starts a NEW game it sets Game.play_intro = true; this node then
## plays the car-arrival cinematic inside the same scene (no second scene, no loading screen, colony loaded once).
## For every other start (Continue, tests, direct launches) it frees itself immediately and costs nothing.

const INTRO_SCENE := "res://scenes/cinematics/intro_embedded.tscn"
## The new opening: on foot at the petrol station first (scripts/cinematics/station_opening.gd), then the drive.
const STATION_PACK := "res://assets/environment/gas_station/Models/Gas_station.fbx"
var _station: Node = null
var _saved_objective := ""

var _player: Node = null
var _intro: Node = null
var _hidden_uis: Array = []
var _car: Node3D = null
var _uncle_saved := {}
## While the car drives in, Chacha stands in the lit upstairs window over the porch, watching the road: it marks the house the
## car is going to (the only lit porch, a man in the window) and it is the first wrong note of the night. Gone when you get out.
const WINDOW_WATCH := Vector3(5.15, 0.0, 0.2)   # behind the front window above the porch (front wall z 0.7)


func _ready() -> void:
	var g := get_node_or_null("/root/Game")
	if g == null or not bool(g.get("play_intro")):
		queue_free()
		return
	g.set("play_intro", false)
	if not ResourceLoader.exists(INTRO_SCENE):
		queue_free()
		return
	call_deferred("_begin")


func _begin() -> void:
	var house := get_parent()
	_player = house.get_node_or_null("Player")
	var packed := load(INTRO_SCENE) as PackedScene
	_intro = packed.instantiate()
	var sqd := house.get_node_or_null("StoryQuestDirector")
	var station := ResourceLoader.exists(STATION_PACK) and sqd != null and _player != null
	if station:
		_intro.set("station_mode", true)
		# the drive in first: no HUD, no walking until Arham steps out at the pump
		_player.set_physics_process(false)
		_player.set_process_input(false)
		_hide_hud(sqd)
	else:
		# freeze the player and hide the HUD while the car drives in
		if _player != null:
			_player.set_physics_process(false)
			_player.set_process_input(false)
		_hide_hud(sqd)
	# the parked SUV would overlap the cinematic car; it comes back at the end under the black overlay
	_car = house.get_node_or_null("CarModel") as Node3D
	if _car != null:
		_car.visible = false
	_uncle_to_window(sqd)
	house.add_child(_intro)
	_intro.connect("finished", _on_finished)
	# phones: the light / shadow budget from the very first frame (not after the 2.5 s tuner)
	var GS := load("res://scripts/systems/graphics_settings.gd") as GDScript
	if bool(GS.call("is_mobile")):
		print("[Intro] phone light budget: %d shadows off" % int(GS.call("mobile_light_budget", house)))
	if station:
		# on foot at the pump with the normal HUD / touch controls; the HUD goes when Arham sits in the car
		_saved_objective = String(sqd.get("_objective_source"))
		_station = (load("res://scripts/cinematics/station_opening.gd") as GDScript).new()
		house.add_child(_station)
		_station.call("setup", sqd, _intro, _player)
		_station.connect("entered_car", _hide_hud.bind(sqd))
		_station.connect("on_foot", _show_hud)


func _show_hud() -> void:
	for u in _hidden_uis:
		if is_instance_valid(u):
			u.visible = true
	_hidden_uis.clear()


func _hide_hud(sqd: Node) -> void:
	var g := get_node_or_null("/root/Game")
	if g != null:
		var ui = g.get("_ui")
		if ui != null and "visible" in ui and ui.visible:
			ui.visible = false
			_hidden_uis.append(ui)
	if sqd != null:
		for c in sqd.get_children():
			if c is CanvasLayer and (c as CanvasLayer).visible:
				(c as CanvasLayer).visible = false
				_hidden_uis.append(c)


func _uncle_to_window(sqd: Node) -> void:
	if sqd == null:
		return
	# the director builds him a moment after the scene starts and poses him for the porch scene: wait for that, then move him
	var u: Node3D = null
	for i in 240:
		u = sqd.get("uncle_actor") as Node3D
		if u != null and i > 30:
			break
		await get_tree().process_frame
	if u == null or not is_instance_valid(_intro):
		return
	_uncle_saved = {"node": u, "xf": u.global_transform, "vis": u.visible, "snap": sqd.get("_uncle_snap_ground")}
	if sqd.has_method("_reset_uncle_skeletal_pose"):
		sqd.call("_reset_uncle_skeletal_pose")
	if sqd.has_method("_play_uncle_anim"):
		sqd.call("_play_uncle_anim", "guest_idle", 0.0)
	var anim = sqd.get("_uncle_anim")
	if anim != null:
		(anim as AnimationPlayer).pause()   # not even breathing
	sqd.set("_uncle_snap_ground", false)
	var p := WINDOW_WATCH
	p.y = float(sqd.call("_floor_y_at", p.x, p.z, 4.6, 3.37)) if sqd.has_method("_floor_y_at") else 3.37
	u.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-90.0)), p)   # the rig faces +X at yaw 0; -90 = toward the street
	u.visible = true


func _restore_uncle() -> void:
	if _uncle_saved.is_empty():
		return
	var u := _uncle_saved.node as Node3D
	if is_instance_valid(u):
		u.global_transform = _uncle_saved.xf
		u.visible = bool(_uncle_saved.vis)
		var sqd := get_parent().get_node_or_null("StoryQuestDirector")
		if sqd != null:
			sqd.set("_uncle_snap_ground", _uncle_saved.snap)
			var anim = sqd.get("_uncle_anim")
			if anim != null:
				(anim as AnimationPlayer).play()
	_uncle_saved = {}


func _on_finished() -> void:
	_restore_uncle()
	if _car != null and is_instance_valid(_car):
		# the player parks where they like now (free driving): the parked copy takes the cinematic car's exact pose
		var suv := _intro.get("suv_model") as Node3D if _intro != null and is_instance_valid(_intro) else null
		if suv != null and is_instance_valid(suv) and suv.global_position.distance_to(_car.global_position) > 0.3:
			_car.global_transform = suv.global_transform
		_car.visible = true
	for u in _hidden_uis:
		if is_instance_valid(u):
			u.visible = true
	if _station != null and is_instance_valid(_station):
		_station.call("shut_down")
		_station.queue_free()
		var sqd := get_parent().get_node_or_null("StoryQuestDirector")
		if sqd != null:
			sqd.call("set_objective", _saved_objective)
		var phone := get_parent().get_node_or_null("PhoneUI")
		if phone != null:
			phone.set("available", true)
			phone.call("set_tracker", _player)
	if _player != null and is_instance_valid(_player):
		_player.visible = true
		_player.set_physics_process(true)
		_player.set_process_input(true)
		var cam := _player.get_node_or_null("Head/Camera3D") as Camera3D
		if cam != null:
			cam.make_current()
	queue_free()
