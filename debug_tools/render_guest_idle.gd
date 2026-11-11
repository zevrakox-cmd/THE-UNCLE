@tool
extends SceneTree

func _init() -> void:
	var s: PackedScene = load("res://assets/animations/guest_idle.glb")
	var node: Node3D = s.instantiate()
	var ap: AnimationPlayer = node.find_children("*", "AnimationPlayer", true, false)[0]
	var anim: Animation = ap.get_animation("guest_idle")
	anim.loop_mode = Animation.LOOP_LINEAR
	ap.play("guest_idle")

	var root := Node3D.new()
	root.add_child(node)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.2, 2.4)
	cam.look_at(Vector3(0.0, 1.0, 0.0))
	cam.current = true
	root.add_child(cam)

	var light := DirectionalLight3D.new()
	light.position = Vector3(1.0, 2.0, 2.0)
	light.look_at(Vector3.ZERO)
	root.add_child(light)

	get_root().add_child(root)

	for i in range(15):
		await process_frame

	var img: Image = get_root().get_viewport().get_texture().get_image()
	img.save_png("res://evidence/baseline/test_idle_render.png")
	print("Rendered test_idle_render.png")
	quit(0)
