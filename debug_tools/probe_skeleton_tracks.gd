@tool
extends SceneTree

func _init() -> void:
	var s: PackedScene = load("res://assets/animations/guest_idle.glb")
	var inst = s.instantiate()
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	print("--- 33 Bones of Skeleton3D ---")
	for i in range(sk.get_bone_count()):
		print(i, ": ", sk.get_bone_name(i))

	var ap: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false)[0]
	var anim: Animation = ap.get_animation("guest_idle")
	print("--- Tracks in guest_idle (total: ", anim.get_track_count(), ") ---")
	for i in range(min(15, anim.get_track_count())):
		print("Track ", i, ": ", anim.track_get_path(i), " type: ", anim.track_get_type(i))
	quit(0)
