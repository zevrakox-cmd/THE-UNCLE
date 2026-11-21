extends Node

const Gate := preload("res://scripts/systems/blackout_scare_gate.gd")
const LONG_HIDE_SECONDS := 18.0

var fired := false
var _hidden_for := 0.0
var _after_exit := 0.0
var _spot: Node3D


func _physics_process(delta: float) -> void:
	var director := get_parent()
	if int(director.current_stage) != int(director.StoryStage.CAPTIVE_ESCAPE):
		_hidden_for = 0.0
		_after_exit = 0.0
		return
	var current_spot := director.get("_active_hide") as Node3D
	if is_instance_valid(current_spot) and bool(current_spot.call("is_player_inside")):
		if _spot != current_spot:
			_hidden_for = 0.0
			_spot = current_spot
		_hidden_for += delta
		_after_exit = 0.0
		return
	if _hidden_for < LONG_HIDE_SECONDS:
		_hidden_for = 0.0
		return
	_after_exit += delta
	if _after_exit > 3.0:
		_hidden_for = 0.0
		return
	if _after_exit >= 0.75 and Gate.allows(director):
		fired = Game.jumpscare_variant("door")
		if fired:
			print("[LongHideScare] fired after %.1f s concealed" % _hidden_for)
			set_physics_process(false)
