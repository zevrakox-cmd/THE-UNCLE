@tool
extends SceneTree

func _init() -> void:
	var s_raw: PackedScene = load("res://assets/raw_animations/Breathing_Idle.fbx")
	var inst_raw = s_raw.instantiate()
	var sk_raw: Skeleton3D = inst_raw.find_children("*", "Skeleton3D", true, false)[0]

	var s_guest: PackedScene = load("res://assets/animations/guest_idle.glb")
	var inst_guest = s_guest.instantiate()
	var sk_guest: Skeleton3D = inst_guest.find_children("*", "Skeleton3D", true, false)[0]

	print("Raw bones count: ", sk_raw.get_bone_count())
	print("Guest bones count: ", sk_guest.get_bone_count())

	var match_count := 0
	for i in range(sk_guest.get_bone_count()):
		var b_name := sk_guest.get_bone_name(i)
		var raw_idx = sk_raw.find_bone(b_name)
		if raw_idx != -1:
			match_count += 1
		else:
			print("Missing in raw: ", b_name)

	print("Matched bones: ", match_count, " / ", sk_guest.get_bone_count())
	quit(0)
