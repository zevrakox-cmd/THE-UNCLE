extends Node
## IntroLauncher (child of house.tscn). When the main menu starts a NEW game it sets Game.play_intro = true; this node then
## plays the car-arrival cinematic inside the same scene (no second scene, no loading screen, colony loaded once).
## For every other start (Continue, tests, direct launches) it frees itself immediately and costs nothing.

const INTRO_SCENE := "res://scenes/cinematics/intro_embedded.tscn"

var _player: Node = null
var _intro: Node = null
var _hidden_uis: Array = []
var _car: Node3D = null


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
	# freeze the player and hide the HUD while the car drives in
	if _player != null:
		_player.set_physics_process(false)
		_player.set_process_input(false)
	var g := get_node_or_null("/root/Game")
	if g != null:
		var ui = g.get("_ui")
		if ui != null and "visible" in ui:
			ui.visible = false
			_hidden_uis.append(ui)
	var sqd := house.get_node_or_null("StoryQuestDirector")
	if sqd != null:
		for c in sqd.get_children():
			if c is CanvasLayer and (c as CanvasLayer).visible:
				(c as CanvasLayer).visible = false
				_hidden_uis.append(c)
	# the parked SUV would overlap the cinematic car; it comes back at the end under the black overlay
	_car = house.get_node_or_null("CarModel") as Node3D
	if _car != null:
		_car.visible = false
	house.add_child(_intro)
	_intro.connect("finished", _on_finished)


func _on_finished() -> void:
	if _car != null and is_instance_valid(_car):
		_car.visible = true
	for u in _hidden_uis:
		if is_instance_valid(u):
			u.visible = true
	if _player != null and is_instance_valid(_player):
		_player.set_physics_process(true)
		_player.set_process_input(true)
		var cam := _player.get_node_or_null("Head/Camera3D") as Camera3D
		if cam != null:
			cam.make_current()
	queue_free()
