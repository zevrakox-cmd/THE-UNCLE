extends Node3D

var uncle_root: Node3D = null
var skeleton: Skeleton3D = null
var bone_head := -1
var bone_neck := -1
var bone_spine2 := -1
var bone_l_forearm := -1
var bone_r_arm := -1
var bone_l_shoulder := -1
var bone_r_shoulder := -1

var rest_head := Quaternion.IDENTITY
var rest_neck := Quaternion.IDENTITY
var rest_spine2 := Quaternion.IDENTITY
var rest_l_forearm := Quaternion.IDENTITY
var rest_r_arm := Quaternion.IDENTITY
var rest_l_shoulder := Quaternion.IDENTITY
var rest_r_shoulder := Quaternion.IDENTITY

var time := 0.0

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.1, 0.1, 0.12)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.4, 0.38, 0.35)
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, -35, 0)
	sun.light_energy = 1.6
	sun.light_color = Color(1.0, 0.85, 0.7)
	add_child(sun)

	var uncle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
	uncle_root = uncle_scene.instantiate()
	uncle_root.position = Vector3(0.55, 0.0, 0.1)
	uncle_root.rotation_degrees = Vector3(0, -92.0, 0)
	add_child(uncle_root)

	# Find Skeleton3D
	for s in uncle_root.find_children("*", "Skeleton3D", true, false):
		skeleton = s
		break

	if skeleton:
		bone_head = skeleton.find_bone("mixamorig_Head")
		bone_neck = skeleton.find_bone("mixamorig_Neck")
		bone_spine2 = skeleton.find_bone("mixamorig_Spine2")
		bone_l_forearm = skeleton.find_bone("mixamorig_LeftForeArm")
		bone_r_arm = skeleton.find_bone("mixamorig_RightArm")
		bone_l_shoulder = skeleton.find_bone("mixamorig_LeftShoulder")
		bone_r_shoulder = skeleton.find_bone("mixamorig_RightShoulder")

		if bone_head != -1: rest_head = skeleton.get_bone_rest(bone_head).basis.get_rotation_quaternion()
		if bone_neck != -1: rest_neck = skeleton.get_bone_rest(bone_neck).basis.get_rotation_quaternion()
		if bone_spine2 != -1: rest_spine2 = skeleton.get_bone_rest(bone_spine2).basis.get_rotation_quaternion()
		if bone_l_forearm != -1: rest_l_forearm = skeleton.get_bone_rest(bone_l_forearm).basis.get_rotation_quaternion()
		if bone_r_arm != -1: rest_r_arm = skeleton.get_bone_rest(bone_r_arm).basis.get_rotation_quaternion()
		if bone_l_shoulder != -1: rest_l_shoulder = skeleton.get_bone_rest(bone_l_shoulder).basis.get_rotation_quaternion()
		if bone_r_shoulder != -1: rest_r_shoulder = skeleton.get_bone_rest(bone_r_shoulder).basis.get_rotation_quaternion()

	var cam := Camera3D.new()
	cam.fov = 43.0
	cam.position = Vector3(0.0, 1.15, 2.65)
	cam.current = true
	add_child(cam)

func _process(delta: float) -> void:
	time += delta
	if skeleton == null:
		return

	# Natural procedural breathing
	var breath_phase := sin(time * 1.8)
	var breath_spine := Quaternion(Vector3.RIGHT, deg_to_rad(breath_phase * 1.5))
	var breath_neck := Quaternion(Vector3.RIGHT, deg_to_rad(-breath_phase * 0.8))
	var breath_l_sh := Quaternion(Vector3.FORWARD, deg_to_rad(breath_phase * 1.0))
	var breath_r_sh := Quaternion(Vector3.FORWARD, deg_to_rad(-breath_phase * 1.0))

	# New game head turn offset: -24 deg yaw, +6 deg pitch
	var turn_head := Quaternion(Vector3.UP, deg_to_rad(-24.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(6.0))
	var turn_neck := Quaternion(Vector3.UP, deg_to_rad(-12.0))

	if bone_head != -1:
		skeleton.set_bone_pose_rotation(bone_head, rest_head * turn_head)
	if bone_neck != -1:
		skeleton.set_bone_pose_rotation(bone_neck, rest_neck * breath_neck * turn_neck)
	if bone_spine2 != -1:
		skeleton.set_bone_pose_rotation(bone_spine2, rest_spine2 * breath_spine)
	if bone_l_shoulder != -1:
		skeleton.set_bone_pose_rotation(bone_l_shoulder, rest_l_shoulder * breath_l_sh)
	if bone_r_shoulder != -1:
		skeleton.set_bone_pose_rotation(bone_r_shoulder, rest_r_shoulder * breath_r_sh)

	if time >= 0.5:
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_png("res://evidence/baseline/test_procedural_head_turn.png")
			print("Saved test_procedural_head_turn.png!")
		get_tree().quit()
