@tool
extends Node3D

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.04, 0.04, 0.05)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.25, 0.22, 0.20)
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, -35, 0)
	sun.light_energy = 1.6
	sun.light_color = Color(1.0, 0.85, 0.7)
	add_child(sun)

	var uncle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	var uncle: Node3D = uncle_scene.instantiate()
	uncle.position = Vector3(0.55, 0.0, 0.1)
	uncle.rotation_degrees = Vector3(0, -90.0, 0)
	add_child(uncle)

	var ap: AnimationPlayer = uncle.find_children("*", "AnimationPlayer", true, false)[0]

	# Load Breathing_Idle.fbx animation
	var idle_fbx: PackedScene = load("res://assets/raw_animations/Breathing_Idle.fbx")
	var idle_inst: Node = idle_fbx.instantiate()
	var fbx_ap: AnimationPlayer = idle_inst.find_children("*", "AnimationPlayer", true, false)[0]
	var anim: Animation = fbx_ap.get_animation("mixamo_com").duplicate()
	anim.loop_mode = Animation.LOOP_LINEAR
	idle_inst.free()

	# Add to Uncle's AnimationPlayer as "breathing_idle"
	var lib: AnimationLibrary = ap.get_animation_library("")
	lib.add_animation("breathing_idle", anim)
	ap.play("breathing_idle")

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.15, 2.65)
	cam.current = true
	add_child(cam)

	# Process 15 frames
	for i in range(15):
		await get_tree().process_frame

	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png("res://evidence/baseline/test_breathing_idle.png")
		print("Saved test_breathing_idle.png!")
	get_tree().quit()
