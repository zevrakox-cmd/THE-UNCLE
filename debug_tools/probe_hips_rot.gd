@tool
extends SceneTree

func _init() -> void:
	var fbx_scene: PackedScene = load("res://assets/raw_animations/Breathing_Idle.fbx")
	var fbx_inst: Node = fbx_scene.instantiate()
	var fbx_ap: AnimationPlayer = fbx_inst.find_children("*", "AnimationPlayer", true, false)[0]
	var anim: Animation = fbx_ap.get_animation("mixamo_com")
	print("Track 1 (Hips rot) key 0: ", anim.track_get_key_value(1, 0))
	quit(0)
