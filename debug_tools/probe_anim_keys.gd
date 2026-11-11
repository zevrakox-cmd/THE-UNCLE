@tool
extends SceneTree

func _init() -> void:
	var s: PackedScene = load("res://assets/animations/guest_idle.glb")
	var inst = s.instantiate()
	var ap: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false)[0]
	var anim: Animation = ap.get_animation("guest_idle")
	for i in range(anim.get_track_count()):
		var path := str(anim.track_get_path(i))
		if "Hips" in path or "Arm" in path or "Spine" in path:
			print(path, " type:", anim.track_get_type(i))
			if anim.track_get_key_count(i) > 0:
				print("  key 0 val: ", anim.track_get_key_value(i, 0))
	quit(0)
