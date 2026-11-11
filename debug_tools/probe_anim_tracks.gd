@tool
extends SceneTree

func _init() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.own_world_3d = true
	root.add_child(vp)

	var scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = scene.instantiate()
	vp.add_child(uncle)

	var ap: AnimationPlayer = null
	for a in uncle.find_children("*", "AnimationPlayer", true, false):
		ap = a
		break

	var anim: Animation = ap.get_animation("guest_idle")
	print("Track count before: ", anim.get_track_count())
	for t in range(anim.get_track_count()):
		print(t, ": ", anim.track_get_path(t), " type=", anim.track_get_type(t))

	quit(0)
