extends Node
## HunterBody: Chacha's body layers that the clips cannot do.
##   - breathing / hunch while he stands, panting after a chase (HunterBreath modifier)
##   - the grab: both arms reach for your face with real two-bone IK (TwoBoneIK3D), hands filling the frame, elbows
##     out and down; reach(cam) at the catch, release() after the cut.
## Created by CaptiveChapter (and on demand by the catch). Lives as a child of the guest, named "HunterBody".

var guest: Node3D = null
var _ik: TwoBoneIK3D = null
var _targets: Array[Node3D] = []
var _poles: Array[Node3D] = []
var _cam: Camera3D = null
var _tw: Tween = null


static func ensure(g: Node3D) -> Node:
	if g == null or not is_instance_valid(g):
		return null
	var hb := g.get_node_or_null("HunterBody")
	if hb == null:
		hb = (load("res://scripts/ai/hunter_body.gd") as GDScript).new()
		g.add_child(hb)
		hb.call("setup", g)
	return hb


func setup(g: Node3D) -> void:
	guest = g
	name = "HunterBody"
	var sks := g.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return
	var skel := sks[0] as Skeleton3D
	if skel.find_bone("mixamorig_LeftArm") < 0:
		return
	preload("res://scripts/characters/uncle_posture.gd").install(skel)
	var br: SkeletonModifier3D = (load("res://scripts/ai/hunter_breath.gd") as GDScript).new()
	br.name = "HunterBreath"
	skel.add_child(br)
	skel.move_child(br, 0)   # before the head look, which then keeps the eyes where they should be
	br.call("bind", g)
	_ik = TwoBoneIK3D.new()
	_ik.name = "GrabIK"
	_ik.influence = 0.0
	_ik.active = true   # stays active (influence 0 = off): toggling active later never re-initialises the chain in 4.7
	skel.add_child(_ik)
	_ik.setting_count = 2
	var sides := [["Left", 1.0], ["Right", -1.0]]
	for i in 2:
		var s: String = sides[i][0]
		_ik.set_root_bone_name(i, "mixamorig_%sArm" % s)
		_ik.set_middle_bone_name(i, "mixamorig_%sForeArm" % s)
		_ik.set_end_bone_name(i, "mixamorig_%sHand" % s)
		var t := Node3D.new()
		t.name = "GrabTarget%s" % s
		g.add_child(t)
		var p := Node3D.new()
		p.name = "GrabPole%s" % s
		g.add_child(p)
		_targets.append(t)
		_poles.append(p)
		_ik.set_target_node(i, _ik.get_path_to(t))
		_ik.set_pole_node(i, _ik.get_path_to(p))


## Both hands come at the camera: just in front of the lens, a little apart and low, so they fill the frame.
func reach(cam: Camera3D, seconds := 0.18) -> void:
	if _ik == null or cam == null:
		return
	_cam = cam
	_place()
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_tw = create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_tw.tween_property(_ik, "influence", 1.0, seconds)


func release(seconds := 0.25) -> void:
	_cam = null
	if _ik == null:
		return
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(_ik, "influence", 0.0, seconds)


func _process(_delta: float) -> void:
	if _cam != null and is_instance_valid(_cam):
		_place()


func _place() -> void:
	var b := _cam.global_basis
	var fwd := -b.z
	var right := b.x
	var up := b.y
	var eye := _cam.global_position
	# his LEFT hand is on the camera's RIGHT (he faces you)
	var side: Array[float] = [1.0, -1.0]
	for i in 2:
		var hand: Vector3 = eye + fwd * 0.24 + right * (0.15 * side[i]) - up * 0.1
		_targets[i].global_position = hand
		# elbows down, a little out, back toward him (arms reaching forward, not winged)
		_poles[i].global_position = hand + right * (0.22 * side[i]) - up * 0.7 + fwd * 0.25
