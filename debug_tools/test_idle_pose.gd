@tool
extends SceneTree

func _init() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.own_world_3d = true
	root.add_child(vp)

	var scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle = scene.instantiate()
	vp.add_child(uncle)

	var anim_player: AnimationPlayer = null
	for a in uncle.find_children("*", "AnimationPlayer", true, false):
		anim_player = a
		break

	print("Anim player: ", anim_player)
	if anim_player:
		print("Animations list: ", anim_player.get_animation_list())
		anim_player.play("guest_idle")

	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.2, 2.5)
	cam.look_at(Vector3(0, 1.0, 0))
	vp.add_child(cam)

	var light := DirectionalLight3D.new()
	light.position = Vector3(1, 2, 2)
	vp.add_child(light)

	for i in range(10):
		await process_frame

	var img := vp.get_texture().get_image()
	img.save_png("res://evidence/baseline/test_idle_pose.png")
	print("Saved test_idle_pose.png")
	quit(0)
