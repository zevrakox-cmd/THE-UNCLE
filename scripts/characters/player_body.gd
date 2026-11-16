extends Node3D
## Arham's supplied skinned humanoid. The same identity is used by SleepSequence.
## In first person it casts the entire animated silhouette without clipping the camera.
const MODEL := "res://assets/characters/aarav/Character_12.fbx"
const Officer := preload("res://scripts/characters/officer_actor.gd")
var skeleton: Skeleton3D
var anim: AnimationPlayer
var model: Node3D
var controller: CharacterBody3D
var _crouch := 0.0
var _posture: SkeletonModifier3D

func _ready() -> void:
	controller = get_parent() as CharacterBody3D
	model = (load(MODEL) as PackedScene).instantiate() as Node3D
	add_child(model)
	preload("res://scripts/characters/character_appearance.gd").apply(model, "res://assets/characters/aarav/Character_12_aarav_baked.png")
	# Supplied clips face +X; the controller faces -Z.
	model.rotation.y = PI * 0.5
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	anim = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var lib := AnimationLibrary.new()
	for pair in [["stand", "idle"], ["walk", "walk"], ["run", "run"], ["crouch", "crouch_idle"], ["crouch_walk", "crouch_walk_forward"]]:
		lib.add_animation(pair[0], load("res://assets/animations/retargeted/player_%s.tres" % pair[1]) as Animation)
	for key in anim.get_animation_library_list():
		anim.remove_animation_library(key)
	anim.add_animation_library("", lib)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	anim.play("stand")
	_build_first_person_body(lib)
	_posture = preload("res://scripts/characters/viewmodel_grip.gd").new()
	_posture.set("bones",{"R":["mixamorig_RightArm","mixamorig_RightForeArm","mixamorig_RightHand"],"L":["mixamorig_LeftArm","mixamorig_LeftForeArm","mixamorig_LeftHand"]})
	_posture.set("fingers",{"R":["mixamorig_RightHandMiddle1","mixamorig_RightHandIndex1","mixamorig_RightHandPinky1"],"L":["mixamorig_LeftHandMiddle1","mixamorig_LeftHandIndex1","mixamorig_LeftHandPinky1"]})
	_posture.active = false
	skeleton.add_child(_posture)

func _process(delta: float) -> void:
	if controller == null or anim == null:
		return
	var speed := Vector2(controller.velocity.x, controller.velocity.z).length()
	var frozen := bool(controller.get("seated")) or bool(controller.get("cine_lock"))
	var clip := "walk" if speed > 0.15 and not frozen else "stand"
	if bool(controller.get("is_crouching")):
		clip = "crouch_walk" if speed > 0.15 and not frozen else "crouch"
	elif bool(controller.get("is_sprinting")) and speed > 2.0 and not frozen:
		clip = "run"
	if anim.current_animation != clip:
		anim.play(clip, 0.18)
		if _fp_anim != null:
			_fp_anim.play(clip, 0.18)
	var nominal_speed := 4.0 if clip == "run" else (0.8 if clip == "crouch_walk" else 1.8)
	var target_rate := clampf(speed / nominal_speed, 0.65, 1.7) if clip in ["walk", "run", "crouch_walk"] else 1.0
	anim.speed_scale = lerpf(anim.speed_scale, target_rate, 1.0 - exp(-8.0 * delta))
	if _fp_anim != null:
		_fp_anim.speed_scale = anim.speed_scale
		if absf(_fp_anim.current_animation_position - anim.current_animation_position) > 0.08 and anim.current_animation == _fp_anim.current_animation:
			_fp_anim.seek(anim.current_animation_position, true)
		# never in the shot during seated / cinematic camera moves (the camera leaves the body)
		_fp_model.visible = not frozen
	if _posture != null:
		var weapon := bool(controller.get("weapon_raised"))
		var torch := bool(controller.call("is_flashlight_on"))
		_posture.active = weapon or torch
		_posture.set("view_camera",controller.get("camera"))
		_posture.set("target_root",controller.get("weapon_target") if weapon else controller.get("flashlight_model"))
		_posture.set("anchors",{"R":Vector3(.01,-.01,.22),"L":Vector3(-.10,-.005,-.055)} if weapon else {"R":Vector3.ZERO})



## Looking down shows Noor's own chest, legs and feet (playtest 16 Nov: "the player has no body"). A second copy of the
## model, drawn but casting no shadow, with the head and arms shrunk away (fp_hide_bones.gd), 12 cm behind the eyes
## so the near plane never cuts into the chest. Phones keep the shadow body only (a second skinned mesh costs too much).
var _fp_model: Node3D = null
var _fp_anim: AnimationPlayer = null

func _build_first_person_body(lib: AnimationLibrary) -> void:
	var gs := load("res://scripts/systems/graphics_settings.gd") as GDScript
	if gs != null and bool(gs.call("is_mobile")):
		return
	_fp_model = (load(MODEL) as PackedScene).instantiate() as Node3D
	_fp_model.name = "FirstPersonBody"
	add_child(_fp_model)
	preload("res://scripts/characters/character_appearance.gd").apply(_fp_model, "res://assets/characters/aarav/Character_12_aarav_baked.png")
	_fp_model.rotation.y = PI * 0.5
	_fp_model.position = Vector3(0, 0, 0.12)   # +Z is behind the player (the controller faces -Z)
	var sk := _fp_model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var hide: SkeletonModifier3D = (load("res://scripts/characters/fp_hide_bones.gd") as GDScript).new()
	sk.add_child(hide)
	_fp_anim = _fp_model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for key in _fp_anim.get_animation_library_list():
		_fp_anim.remove_animation_library(key)
	_fp_anim.add_animation_library("", lib)
	_fp_anim.play("stand")
	for node in _fp_model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 0.5
