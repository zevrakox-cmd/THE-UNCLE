extends Node3D
## OfficerActor: Sub-Inspector Farhan Ali. A properly skinned, textured police character (TheUncle_Assets 02_Characters, rigged
## male police model) driven by the same Mixamo clips as the Uncle (retargeted: the clips were exported lying down, so the hips
## track gets a 90 degree correction), plus the ActorActing layer (breathing, glances, speech gestures).
## The rig faces +X at yaw 0. Clips: "idle", "walk".

const MODEL := "res://assets/characters/police/Character_17_Police.fbx"
const ActorActing := preload("res://scripts/characters/actor_acting.gd")

## Other people of the same character pack reuse this rig + clips (the petrol-station attendant): set before add_child.
var model_path := MODEL
var texture_path := "res://assets/characters/police/Character_17_farhan_baked.png"
var actor_name := "SubInspectorFarhanAli"
var anim: AnimationPlayer
var skeleton: Skeleton3D
var acting: Node
var face: Node
var current_clip: String = ""


static func retarget(src_glb: String, clip_name: String) -> Animation:
	var packed := load(src_glb) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate()
	var sap := inst.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var a: Animation = sap.get_animation(sap.get_animation_list()[0]).duplicate()
	inst.free()
	var c := Basis(Vector3.RIGHT, PI * 0.5)
	for t in a.get_track_count():
		var p := String(a.track_get_path(t))
		a.track_set_path(t, NodePath(p.replace("Armature/Skeleton3D", "Skeleton3D")))
		if p.ends_with("mixamorig_Hips"):
			for k in a.track_get_key_count(t):
				var v = a.track_get_key_value(t, k)
				if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
					a.track_set_key_value(t, k, (c * Basis(v as Quaternion)).get_rotation_quaternion())
				elif a.track_get_type(t) == Animation.TYPE_POSITION_3D:
					a.track_set_key_value(t, k, c * (v as Vector3))
	a.loop_mode = Animation.LOOP_LINEAR
	a.resource_name = clip_name
	return a


## A neutral upright "stand" clip built from the REST (T-)pose of the police rig (a clean, symmetric Mixamo pose). The arms are lowered at
## runtime by ActorActing (neutral_arms) so nothing in the standing pose leans: the creepy guest idle clip is not used for standing.
##   prefix: track prefix of the target skeleton ("Skeleton3D" for the FBX rigs, "Armature/Skeleton3D" for the guest glbs)
##   guest_rig: the guest glbs were exported lying down, so their hips track carries the inverse of the +90 degree X correction
static func stand_clip(prefix: String, guest_rig: bool) -> Animation:
	var packed := load(MODEL) as PackedScene
	var inst := packed.instantiate() as Node3D
	var sk := inst.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var a := Animation.new()
	a.length = 1.0
	a.loop_mode = Animation.LOOP_LINEAR
	a.resource_name = "stand"
	var c_inv := Basis(Vector3.RIGHT, -PI * 0.5)
	for i in sk.get_bone_count():
		var nm := sk.get_bone_name(i)
		var rest := sk.get_bone_rest(i)
		var rot := rest.basis.get_rotation_quaternion()
		var pos := rest.origin
		if nm == "mixamorig_Hips":
			# the rest pose faces +Z; every clip (walk...) faces +X, so turn the stand pose to face +X as well
			var face_x := Basis(Vector3.UP, PI * 0.5)
			rot = (face_x * Basis(rot)).get_rotation_quaternion()
			pos = face_x * pos
			if guest_rig:
				rot = (c_inv * Basis(rot)).get_rotation_quaternion()
				pos = c_inv * pos
		var t := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, NodePath("%s:%s" % [prefix, nm]))
		a.rotation_track_insert_key(t, 0.0, rot)
		a.rotation_track_insert_key(t, 1.0, rot)
		if nm == "mixamorig_Hips":
			var tp := a.add_track(Animation.TYPE_POSITION_3D)
			a.track_set_path(tp, NodePath("%s:%s" % [prefix, nm]))
			a.position_track_insert_key(tp, 0.0, pos)
			a.position_track_insert_key(tp, 1.0, pos)
	inst.free()
	return a


func _ready() -> void:
	name = actor_name
	var model := (load(model_path) as PackedScene).instantiate() as Node3D
	model.name = "Model"
	add_child(model)
	preload("res://scripts/characters/character_appearance.gd").apply(model, texture_path)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	anim = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var lib := anim.get_animation_library("")
	if lib.has_animation("mixamo_com"):
		lib.remove_animation("mixamo_com")
	for clip in ["idle", "walk", "talk", "sit_down", "sit", "stand_up", "open_door", "pick_up", "run", "hit", "crouch_idle"]:
		var a := load("res://assets/animations/retargeted/officer_%s.tres" % clip) as Animation
		if lib.has_animation(clip):
			lib.remove_animation(clip)
		lib.add_animation(clip, a)
	# the villain's clips are long, slow creeps; a cop on a house call stands relaxed and walks briskly
	anim.speed_scale = 1.0
	acting = ActorActing.new()
	model.add_child(acting)
	acting.call("setup", model, skeleton)
	acting.set("gesture_hand", "Right")
	acting.set("anim", anim)
	acting.set("authored_posture", true)
	face = (load("res://scripts/characters/face_rig.gd") as GDScript).new()
	model.add_child(face)
	face.call("setup", model, skeleton, texture_path)
	face.set("expression", "neutral")
	acting.set("face", face)
	play("idle", 0.0)


func play(clip: String, blend: float = 0.25) -> void:
	if anim != null and anim.has_animation(clip) and (current_clip != clip or not anim.is_playing()):
		current_clip = clip
		anim.play(clip, blend)
		anim.speed_scale = 1.0


func set_speaking(on: bool) -> void:
	if acting != null:
		acting.set("speaking", on)


func set_expression(e: String) -> void:
	if face != null:
		face.set("expression", e)


func look_at_world(fn: Callable) -> void:
	if acting != null:
		acting.set("look_fn", fn)


## Yaw (degrees) that makes the +X-facing rig face along a world direction.
static func yaw_for_dir(d: Vector3) -> float:
	return rad_to_deg(atan2(-d.z, d.x))
