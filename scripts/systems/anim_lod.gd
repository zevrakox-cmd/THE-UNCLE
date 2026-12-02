extends Node
## AnimLOD: throttles one character's AnimationTree and gates its modifiers by distance and screen visibility
## (plan P1-07 step 11, research 03 step 11). Not an autoload: add one per character under the character root.
##
##   T0  under 8 m and on screen: tree at 60 Hz, foot IK and head look on
##   T1  8-20 m on screen, or any distance while a one-shot plays: tree at 30 Hz, foot IK off, head look on
##   T2  beyond 20 m on screen: tree at 10 Hz, foot IK and head look off
##   T3  off screen and no one-shot: tree inactive (frozen, no skinning cost); the AI and collisions are not throttled
##
## A one-shot forces at least T1 so that a clip is never frozen mid-play when it is off screen.

const NEAR_M := 8.0
const MID_M := 20.0
const TIER_HZ := [60.0, 30.0, 10.0, 0.0]

var driver: Node = null                  # uncle_anim_driver.gd
var foot_ik: SkeletonModifier3D = null   # foot_ik.gd (optional, P1-08)
var head_look: SkeletonModifier3D = null # head look modifier (optional)
var host: Node3D = null                  # the character; distance origin
var viewer: Node3D = null                # optional; defaults to the active camera
var tier := 0
var _acc := 0.0
var _notifier: VisibleOnScreenNotifier3D = null


## Pure tier choice. dist is metres from the viewer. on_screen comes from VisibleOnScreenNotifier3D.
static func pick_tier(dist: float, on_screen: bool, one_shot: bool) -> int:
	if one_shot:
		return 0 if (on_screen and dist < NEAR_M) else 1
	if not on_screen:
		return 3
	if dist < NEAR_M:
		return 0
	if dist < MID_M:
		return 1
	return 2


func setup(p_driver: Node, p_host: Node3D, p_foot_ik: SkeletonModifier3D = null,
		p_head_look: SkeletonModifier3D = null,
		bounds: AABB = AABB(Vector3(-0.7, 0.0, -0.7), Vector3(1.4, 2.0, 1.4))) -> void:
	driver = p_driver
	host = p_host
	foot_ik = p_foot_ik
	head_look = p_head_look
	_notifier = VisibleOnScreenNotifier3D.new()
	_notifier.name = "AnimLODScreen"
	_notifier.aabb = bounds
	host.add_child(_notifier)


func _process(delta: float) -> void:
	if driver == null or host == null or not is_instance_valid(host):
		return
	var cam := _camera()
	var dist := host.global_position.distance_to(cam.global_position) if cam != null else 0.0
	var on_screen := _notifier.is_on_screen() if _notifier != null else true
	var one_shot: bool = driver.call("is_oneshot_playing")
	var t := pick_tier(dist, on_screen, one_shot)
	_apply(t)
	var hz: float = TIER_HZ[t]
	if hz <= 0.0:
		_acc = 0.0
		return
	_acc += delta
	if _acc >= 1.0 / hz:
		driver.call("advance_by", _acc)
		_acc = 0.0


func _apply(t: int) -> void:
	tier = t
	driver.call("set_active", t != 3)
	if foot_ik != null:
		foot_ik.active = (t == 0)
	if head_look != null:
		head_look.active = (t <= 1)


func _camera() -> Node3D:
	if viewer != null and is_instance_valid(viewer):
		return viewer
	if host == null or not host.is_inside_tree():
		return null
	return host.get_viewport().get_camera_3d()
