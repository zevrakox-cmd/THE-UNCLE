@tool
extends SceneTree

func _init() -> void:
	var s_raw: PackedScene = load("res://assets/raw_animations/Breathing_Idle.fbx")
	var inst_raw = s_raw.instantiate()
	var ap_raw: AnimationPlayer = inst_raw.find_children("*", "AnimationPlayer", true, false)[0]
	var anim_src: Animation = ap_raw.get_animation("mixamo_com")

	var s_guest: PackedScene = load("res://assets/animations/guest_idle.glb")
	var inst_guest = s_guest.instantiate()
	var ap_guest: AnimationPlayer = inst_guest.find_children("*", "AnimationPlayer", true, false)[0]
	var anim_guest: Animation = ap_guest.get_animation("guest_idle")

	for t in range(anim_src.get_track_count()):
		var p := str(anim_src.track_get_path(t))
		if "Hips" in p:
			print("RAW track: ", p, " type:", anim_src.track_get_type(t))
			if anim_src.track_get_key_count(t) > 0:
				print("  RAW key 0: ", anim_src.track_get_key_value(t, 0))

	for t in range(anim_guest.get_track_count()):
		var p := str(anim_guest.track_get_path(t))
		if "Hips" in p:
			print("GUEST track: ", p, " type:", anim_guest.track_get_type(t))
			if anim_guest.track_get_key_count(t) > 0:
				print("  GUEST key 0: ", anim_guest.track_get_key_value(t, 0))

	quit(0)
