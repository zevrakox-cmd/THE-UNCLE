extends Node
## SleepSequence: going to bed and waking up in the guest bed.
##   play():    walk to the bed edge, sit down, swing round and lie back (first person, eye height / yaw / pitch animated), the eyes drift to
##              the ceiling and close; slow overhead shot of the sleeper (a real rigged character, Character_12 from TheUncle_Assets,
##              laid on the mattress under a blanket and breathing); fade to black.
##   wake_up(): eyelids flutter open on the ceiling, the dialogue starts, Arham pushes up, turns and sits on the bed edge, then stands.
## Bed_03: x 3.36..5.86, z -2.30..-0.63, mattress top y ~4.66, headboard / pillow at the -X end. Floor of the room y ~3.97.

signal finished

const MATTRESS_Y := 4.66
const BED_CENTER := Vector3(4.72, 4.70, -1.48)
const HEAD_SPOT := Vector3(4.02, 0.0, -1.5)      # x/z of the head on the pillow (y comes from the floor)
const EDGE_SIT := Vector3(4.45, 0.0, -2.34)     # sitting on the south edge
const STAND_SPOT := Vector3(4.55, 0.0, -2.80)   # on the floor beside the bed
const MODEL := "res://assets/characters/aarav/Character_12.fbx"
const LIE_PITCH := 1.42                         # lying on the back: the view straight up at the ceiling (a touch short of 90)

var _cam: Camera3D
var _figure: Node3D
var _chest: MeshInstance3D
var _moon: OmniLight3D
var _breath_t: float = 0.0
var _breathing: bool = false
var _floor_y: float = 3.97


func _mat(col: Color, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _scene_root() -> Node:
	return get_parent().get_parent()


func _build_figure() -> void:
	_figure = Node3D.new()
	_figure.name = "SleepFigure"
	# the sleeper: a rigged character laid on his back on the bed's own bedding, head on the bed's own pillow (nothing extra is added:
	# the old pillow/blanket blobs are gone). The rig faces +X; rotating about Z by 90 degrees puts the head at -X with the face up.
	var pivot := Node3D.new()
	pivot.name = "Lying"
	pivot.position = Vector3(5.5, MATTRESS_Y + 0.14, -1.5)
	pivot.rotation_degrees = Vector3(0, 0, 90)
	_figure.add_child(pivot)
	if ResourceLoader.exists(MODEL):
		var model := (load(MODEL) as PackedScene).instantiate() as Node3D
		pivot.add_child(model)
		preload("res://scripts/characters/character_appearance.gd").apply(model, "res://assets/characters/aarav/Character_12_aarav_sleep.png")   # Argon: sleepwear in bed
		var ap := model.find_children("*", "AnimationPlayer", true, false)
		var skel := model.find_children("*", "Skeleton3D", true, false)
		if not ap.is_empty():
			var player_ap := ap[0] as AnimationPlayer
			var lib := player_ap.get_animation_library("")
			if lib.has_animation("mixamo_com"):
				lib.remove_animation("mixamo_com")
			var a: Animation = (load("res://scripts/characters/officer_actor.gd") as GDScript).call("stand_clip", "Skeleton3D", false)
			if a != null:
				lib.add_animation("idle", a)
				player_ap.play("idle")
				player_ap.speed_scale = 1.0
		if not skel.is_empty():
			# posture straightened + eyes closed, neutral resting mouth (scripts/characters/face_rig.gd / actor_acting.gd)
			var acting: Node = (load("res://scripts/characters/actor_acting.gd") as GDScript).new()
			model.add_child(acting)
			acting.call("setup", model, skel[0] as Skeleton3D)
			acting.set("intensity", 0.0)
			acting.set("anim", ap[0] as AnimationPlayer)
			var face: Node = (load("res://scripts/characters/face_rig.gd") as GDScript).new()
			model.add_child(face)
			face.call("setup", model, skel[0] as Skeleton3D, "res://assets/characters/aarav/Character_12_aarav_baked.png")
			face.set("eyes_closed", true)
			face.set("expression", "rest")
			# slow, deep sleeping breaths in the chest (not the whole body bobbing), head turned a little on the pillow
			var br: SkeletonModifier3D = (load("res://scripts/ai/hunter_breath.gd") as GDScript).new()
			br.set("hunch_on", false)
			br.set("amp_scale", 1.6)
			br.set("head_turn_deg", 16.0)
			br.set("arms_down_deg", 0.0)
			(skel[0] as Skeleton3D).add_child(br)
			# the sleeping body itself: a hand on the belly, the other arm loose, knees a little up (developer, 16 Nov)
			var sp: SkeletonModifier3D = (load("res://scripts/characters/sleep_pose.gd") as GDScript).new()
			sp.name = "SleepPose"
			sp.set("breath_deg", 1.2)   # hunter_breath already breathes in the chest
			(skel[0] as Skeleton3D).add_child(sp)
	_scene_root().add_child(_figure)


func _sfx(path: String, db: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.bus = "SFX"
	p.volume_db = db
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


func _process(delta: float) -> void:
	if _breathing and _figure != null and is_instance_valid(_figure):
		_breath_t += delta   # (the chest breathes through the HunterBreath modifier on the sleeper's rig)


# ---- helpers on the player (CharacterBody3D with Head child) ----------------------------------------------------------------------
func _lock(player: Node3D, on: bool) -> void:
	player.set("cine_lock", on)
	if on:
		player.set("velocity", Vector3.ZERO)
	else:
		player.set("_pitch", (player.get("head") as Node3D).rotation.x)


func _eye(player: Node3D, local_y: float) -> void:
	if player.has_method("set_seated"):
		player.call("set_seated", true, local_y)


func _move(player: Node3D, pos: Vector3, yaw: float, pitch: float, secs: float) -> Tween:
	var head := player.get("head") as Node3D
	yaw = player.rotation.y + wrapf(yaw - player.rotation.y, -PI, PI)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(player, "global_position", pos, secs)
	tw.tween_property(player, "rotation:y", yaw, secs)
	tw.tween_property(head, "rotation:x", pitch, secs)
	return tw


## Going to bed. player: Player node, fade: black ColorRect (alpha animated). Ends in black with the figure removed.
## tv_on: called when she/he sits down and the bedroom TV comes on; beat(text): optional subtitle/hint callback for the little eating scene.
func play(player: Node3D, fade: ColorRect, tv_on: Callable = Callable(), beat: Callable = Callable()) -> void:
	_floor_y = player.global_position.y
	var fy := _floor_y
	if player.has_method("cine_release"):
		player.call("cine_release")
	_lock(player, true)
	# 1) walk up to the bed, slowly, looking at the mattress
	var t1 := _move(player, Vector3(EDGE_SIT.x + 0.1, fy, EDGE_SIT.z - 0.28), PI, -0.30, 1.8)
	await t1.finished
	# 2) sit down on the edge - the eyes lower, the mattress gives, a long breath out
	_sfx("res://assets/audio/sfx/fabric_blanket.tres", -6.0)
	_eye(player, 1.30)
	var t2 := _move(player, Vector3(EDGE_SIT.x, fy, EDGE_SIT.z), PI, -0.12, 1.6)
	await t2.finished
	_sfx("res://assets/audio/amb_breath_own.tres", -12.0)
	await get_tree().create_timer(0.9).timeout
	# 2b) a calm look round the dark room - the TV flickers on - back to the floor between the feet
	var tv_dir := Vector3(7.42, 0, -1.54) - Vector3(EDGE_SIT.x, 0, EDGE_SIT.z)
	var tv_yaw := atan2(-tv_dir.x, -tv_dir.z)
	var t2b := _move(player, Vector3(EDGE_SIT.x, fy, EDGE_SIT.z), tv_yaw, 0.02, 2.4)
	await t2b.finished
	if tv_on.is_valid():
		tv_on.call()
	await get_tree().create_timer(2.2).timeout
	var t2c := _move(player, Vector3(EDGE_SIT.x, fy, EDGE_SIT.z), PI + 0.25, -0.38, 2.0)   # the head hangs, tired
	await t2c.finished
	if beat.is_valid():
		beat.call("So tired... just a minute.")
	# heavy eyelids: two slow sags while sitting
	for lid in [[0.45, 1.1], [0.05, 0.8], [0.6, 1.2], [0.1, 0.9]]:
		var dz := create_tween()
		dz.tween_property(fade, "color:a", float(lid[0]), float(lid[1])).set_trans(Tween.TRANS_SINE)
		await dz.finished
	# 3) lie back in ONE continuous movement: the body turns to lie along the bed, the eyes lower to pillow height and
	#    the view rolls up to the ceiling - slow at the start, slower at the end (the head sinks into the pillow)
	_sfx("res://assets/audio/sfx/fabric_blanket.tres", -7.0)
	var head2 := player.get("head") as Node3D
	var p0 := player.global_position
	var yaw0 := player.rotation.y
	var pitch0 := head2.rotation.x if head2 != null else 0.0
	var lie := create_tween()
	lie.tween_method(func(k: float) -> void:
		var e := k * k * (3.0 - 2.0 * k)
		player.global_position = p0.lerp(Vector3(HEAD_SPOT.x, fy, HEAD_SPOT.z), e)
		player.rotation.y = lerp_angle(yaw0, 1.5 * PI, e)
		_eye(player, lerpf(1.30, 0.86, e))
		if head2 != null:
			head2.rotation.x = lerpf(pitch0, LIE_PITCH, pow(e, 1.4)), 0.0, 1.0, 3.2)
	await lie.finished
	_sfx("res://assets/audio/sfx/fabric_cloth.tres", -12.0)
	_sfx("res://assets/audio/amb_breath_own.tres", -13.0)
	# 4) a moment on the ceiling, then the lids close
	await get_tree().create_timer(1.1).timeout
	var t4 := create_tween()
	t4.tween_property(fade, "color:a", 1.0, 1.2)
	await t4.finished
	# 5) overhead shot of the sleeper
	_build_figure()
	var shadow := player.get_node_or_null("BodyShadow") as Node3D
	if shadow != null:
		shadow.visible = false
	_cam = Camera3D.new()
	_cam.name = "SleepOverheadCam"
	_cam.fov = 58.0
	_cam.near = 0.05
	_scene_root().add_child(_cam)
	_cam.global_position = BED_CENTER + Vector3(0.1, 1.65, 0.0)
	_cam.look_at(BED_CENTER, Vector3(0, 0, -1))
	_cam.current = true
	_moon = OmniLight3D.new()
	_moon.light_color = Color(0.5, 0.6, 1.0)
	_moon.light_energy = 0.9
	_moon.omni_range = 4.0
	_moon.shadow_enabled = false
	_scene_root().add_child(_moon)
	_moon.global_position = BED_CENTER + Vector3(0.4, 1.0, 0.7)
	_breathing = true
	_sfx("res://assets/audio/amb_breath_own.tres", -9.0)
	var t5 := create_tween()
	t5.tween_property(fade, "color:a", 0.0, 1.4)
	var dolly := create_tween()
	dolly.set_parallel(true)
	dolly.tween_property(_cam, "global_position:y", BED_CENTER.y + 1.2, 7.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	dolly.tween_property(_cam, "rotation_degrees:z", _cam.rotation_degrees.z + 5.0, 7.0)
	await get_tree().create_timer(6.2).timeout
	var t6 := create_tween()
	t6.tween_property(fade, "color:a", 1.0, 1.4)
	await t6.finished
	_breathing = false
	if is_instance_valid(_figure):
		_figure.visible = false
	if is_instance_valid(_moon):
		_moon.visible = false
	await get_tree().process_frame
	if is_instance_valid(_cam):
		_cam.queue_free()
	if is_instance_valid(_figure):
		_figure.queue_free()
	if is_instance_valid(_moon):
		_moon.queue_free()
	if shadow != null:
		shadow.visible = true
	# back into the sleeper's eyes: lying on the pillow, looking at the ceiling (still black)
	player.global_position = Vector3(HEAD_SPOT.x, fy, HEAD_SPOT.z)
	player.rotation.y = 1.5 * PI
	(player.get("head") as Node3D).rotation.x = LIE_PITCH
	var pc := player.get_node_or_null("Head/Camera3D") as Camera3D
	if pc != null:
		pc.make_current()
	finished.emit()


## Waking up: blinks, dialogue while rising, turn and sit on the edge, stand. on_rise is called when the first word should start.
func wake_up(player: Node3D, fade: ColorRect, on_rise: Callable, tv_static: Callable = Callable(), tv_dead: Callable = Callable()) -> void:
	var fy: float = _floor_y
	var head := player.get("head") as Node3D
	_lock(player, true)
	player.global_position = Vector3(HEAD_SPOT.x, fy, HEAD_SPOT.z)
	player.rotation.y = 1.5 * PI
	head.rotation.x = LIE_PITCH
	_eye(player, 0.86)
	# the TV loses its signal: a burst of static noise wakes him (heard before anything is seen)
	if tv_static.is_valid():
		tv_static.call()
	await get_tree().create_timer(0.8).timeout
	# eyelids flutter open (alpha of the black cover): half open, shut, open a bit, blink, open
	for step in [[0.55, 0.7], [1.0, 0.25], [0.3, 0.6], [0.8, 0.18], [0.0, 0.7]]:
		var tb := create_tween()
		tb.tween_property(fade, "color:a", float(step[0]), float(step[1])).set_trans(Tween.TRANS_SINE)
		await tb.finished
		await get_tree().create_timer(0.12).timeout
	# static still hissing; then the screen dies with the power
	if tv_dead.is_valid():
		tv_dead.call()
	# dialogue starts as he pushes up: eye rises, view comes down from the ceiling, a little forward
	if on_rise.is_valid():
		on_rise.call()
	# a beat of listening, eyes on the ceiling, the head rolling toward the dark doorway
	var look := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	look.tween_property(head, "rotation:x", LIE_PITCH - 0.25, 1.1)
	await look.finished
	# up on the elbows (fast, frightened), then upright
	_eye(player, 1.05)
	var t0 := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t0.tween_property(head, "rotation:x", 0.55, 0.8)
	t0.tween_property(player, "global_position", Vector3(HEAD_SPOT.x + 0.15, fy, HEAD_SPOT.z - 0.05), 0.8)
	await t0.finished
	_sfx("res://assets/audio/sfx/fabric_blanket.tres", -8.0)
	_eye(player, 1.30)
	var t1 := _move(player, Vector3(HEAD_SPOT.x + 0.3, fy, HEAD_SPOT.z - 0.1), 1.5 * PI, 0.2, 1.4)
	await t1.finished
	# turn and sit on the edge, facing the room
	var t2 := _move(player, Vector3(EDGE_SIT.x, fy, EDGE_SIT.z), 2.0 * PI, 0.05, 2.0)
	await t2.finished
	await get_tree().create_timer(0.9).timeout
	# stand up and step onto the floor beside the bed
	if player.has_method("set_seated"):
		player.call("set_seated", false)
	var t3 := _move(player, Vector3(STAND_SPOT.x, fy, STAND_SPOT.z), 2.0 * PI, 0.0, 1.0)
	await t3.finished
	player.rotation.y = 0.0
	player.set("velocity", Vector3.ZERO)
	_lock(player, false)
	finished.emit()


## A bounded first-minute after-effect, below story HUD/subtitles; no renderer-specific DOF dependency.
static func make_drowsy_overlay(parent_node: Node) -> CanvasLayer:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "MealDrowsiness"
	layer.layer = 90
	var rect: ColorRect = ColorRect.new()
	rect.name = "Blur"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material: ShaderMaterial = ShaderMaterial.new()
	var shader: Shader = Shader.new()
	shader.code = """shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
void fragment() {
 vec2 d = SCREEN_PIXEL_SIZE * 2.0 * strength;
 vec4 sharp = texture(screen_tex, SCREEN_UV);
 vec4 soft = (sharp * 2.0 + texture(screen_tex, SCREEN_UV + vec2(d.x, 0.0))
 + texture(screen_tex, SCREEN_UV - vec2(d.x, 0.0)) + texture(screen_tex, SCREEN_UV + vec2(0.0, d.y))
 + texture(screen_tex, SCREEN_UV - vec2(0.0, d.y))) / 6.0;
 COLOR = vec4(mix(sharp.rgb, soft.rgb * vec3(0.94, 0.93, 0.90), strength * 0.65), 1.0);
}"""
	material.shader = shader
	rect.material = material
	layer.add_child(rect)
	parent_node.add_child(layer)
	return layer
