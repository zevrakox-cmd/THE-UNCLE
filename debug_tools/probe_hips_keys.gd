@tool
extends SceneTree

func _init() -> void:
	var scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = scene.instantiate()
	var ap: AnimationPlayer = uncle.find_children("*", "AnimationPlayer", true, false)[0]
	var anim: Animation = ap.get_animation("guest_idle")
	for k in range(anim.track_get_key_count(0)):
		print(k, ": ", anim.track_get_key_value(0, k))
	quit(0)
