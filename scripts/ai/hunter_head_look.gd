extends Node3D
## HunterHeadLook: Chacha's head is alive while he hunts (Godot LookAtModifier3D on the head bone, applied after the clip,
## smoothed and limited so the neck never breaks):
##   CHASE   -> eyes on you
##   SEARCH  -> slow sweeps left and right ahead of him, a pause on each side
##   PATROL  -> mostly ahead, an occasional glance aside; if you are close and he has not seen you, he looks your way
##             for a moment anyway (he "feels" you)
##   STAGGER / one-shot clips -> the modifier lets go
## Created by CaptiveChapter next to ChachaVoice.

const CHASE := 2
const SEARCH := 3
const PATROL := 1

var guest: Node3D = null
var sqd: Node = null
var _look: LookAtModifier3D = null
var _target: Node3D = null
var _t := 0.0
var _glance_t := 6.0
var _glance := 0.0
var _feel_t := 0.0


func setup(g: Node3D, director: Node) -> void:
	guest = g
	sqd = director
	name = "HunterHeadLook"
	var sk := g.find_children("*", "Skeleton3D", true, false)
	if sk.is_empty():
		return
	var skel := sk[0] as Skeleton3D
	var head := skel.find_bone("mixamorig_Head")
	if head < 0:
		return
	_target = Node3D.new()
	_target.name = "HunterLookTarget"
	director.get_parent().add_child(_target)
	_look = LookAtModifier3D.new()
	_look.name = "HeadLook"
	_look.bone_name = "mixamorig_Head"
	_look.forward_axis = SkeletonModifier3D.BONE_AXIS_PLUS_Z
	_look.primary_rotation_axis = Vector3.AXIS_Y
	_look.use_secondary_rotation = true
	_look.use_angle_limitation = true
	_look.symmetry_limitation = true
	_look.primary_limit_angle = deg_to_rad(140.0)
	_look.secondary_limit_angle = deg_to_rad(70.0)
	_look.primary_damp_threshold = 0.7
	_look.secondary_damp_threshold = 0.7
	_look.duration = 0.45
	_look.transition_type = Tween.TRANS_SINE
	_look.ease_type = Tween.EASE_IN_OUT
	_look.influence = 0.0
	skel.add_child(_look)
	_look.target_node = _look.get_path_to(_target)


func _process(delta: float) -> void:
	if _look == null or guest == null or not is_instance_valid(guest) or not guest.visible:
		return
	_t += delta
	var st := int(guest.get("state"))
	var stag := float(guest.get("_stagger_t")) if guest.get("_stagger_t") != null else 0.0
	var cur := String(guest.get("_anim_current")).to_lower()
	var busy := stag > 0.0 or cur.contains("grab") or cur.contains("attack") or cur.contains("search_") or cur.contains("flinch") or bool(sqd.get("_catch_active"))
	var player := sqd.get("player") as Node3D
	var head_pos := guest.global_position + Vector3(0, 1.62, 0)
	var fwd := -guest.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var right := Vector3(-fwd.z, 0, fwd.x)
	var want_w := 0.0
	var tp := head_pos + fwd * 4.0
	if busy:
		want_w = 0.0
	elif st == CHASE and player != null:
		tp = player.global_position + Vector3(0, 1.5, 0)
		want_w = 0.9
	elif st == SEARCH:
		# slow sweep with a hold at each side
		var s := sin(_t * 0.9)
		s = signf(s) * pow(absf(s), 0.45)
		tp = head_pos + fwd * 3.0 + right * (s * 2.6) + Vector3(0, -0.25, 0)
		want_w = 0.85
	else:
		_glance_t -= delta
		if _glance_t <= 0.0:
			_glance = randf_range(-1.0, 1.0)
			_glance_t = randf_range(4.0, 9.0)
		_glance = move_toward(_glance, 0.0, delta * 0.35)
		tp = head_pos + fwd * 4.0 + right * (_glance * 3.0)
		want_w = 0.55
		# he feels you: close, unseen, behind a wall or not - his head turns your way for a moment
		if player != null and player.global_position.distance_to(guest.global_position) < 7.0:
			_feel_t += delta
			if _feel_t > 1.5 and _feel_t < 3.2:
				tp = player.global_position + Vector3(0, 1.4, 0)
				want_w = 0.75
			elif _feel_t > 9.0:
				_feel_t = 0.0
		else:
			_feel_t = 0.0
	_target.global_position = _target.global_position.lerp(tp, clampf(delta * 5.0, 0.0, 1.0)) if _target.global_position != Vector3.ZERO else tp
	_look.influence = move_toward(_look.influence, want_w, delta * 2.0)
