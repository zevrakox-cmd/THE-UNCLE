extends Node
## UncleAnimDriver: AnimationTree wiring for the Guest / Uncle rig (plan P1-07, research 03 steps 2-3).
##
## The AnimationTree owns playback. This node maps the AI state to a state-machine node (the mapping is static, so it
## is unit-tested without a scene), sets the speed blend, scales the gait clock and runs the one-shots (grab, attack,
## search, flinch) through the same playback object. Time is advanced by anim_lod.gd (manual callback mode), which
## lets the LOD tiers throttle the tree.
##
## Tree (scenes/characters/uncle_anim_tree.tres, built by tools/bake_retargets.gd):
##   Locomotion  BlendSpace1D on speed (idle 0, walk 1.27, chase 2.94 m/s), sync on
##   Lurk        crouch idle
##   Grab, Attack, SearchDoor, SearchLow, Flinch  one-shot states; AUTO back to Locomotion when the clip ends
## Clip names are the library keys in assets/animations/retargeted/uncle_library.tres (no substring search).

## Emitted once when a one-shot ends. shot is the clip name passed to play_oneshot (grab, attack, ...).
signal oneshot_finished(shot: StringName)

const TREE_RES := "res://scenes/characters/uncle_anim_tree.tres"
const LIBRARY_RES := "res://assets/animations/retargeted/uncle_library.tres"

const LOCO := &"Locomotion"
const LURK := &"Lurk"
const SHOT_NODE := {
	&"grab": &"Grab",
	&"attack": &"Attack",
	&"search_door": &"SearchDoor",
	&"search_low": &"SearchLow",
	&"flinch": &"Flinch",
}
const WALK_REF := 1.27
const RUN_REF := 2.94
const SCALE_MIN := 0.55
const SCALE_MAX := 1.75
const SCALE_EASE := 6.0
const STILL_SPEED := 0.12
const ROOT_TRACK := NodePath("Armature/Skeleton3D:mixamorig_Hips")
## One-shots whose clip carries authored hips translation (research 03 step 4). Empty on purpose. Measured on the
## retargeted library (hips position track, net start-to-end displacement in the bone frame, excursion from start):
##   attack       net 0, sways 0.31 m on Y and 0.16 m on X and returns (a lunge that comes back is not root motion)
##   grab         net 0.00 m, excursion under 0.02 m
##   search_door  net 0, excursion 0.07 m on X
##   search_low   net 0, drops 0.45 m on the vertical axis (a stoop, not travel)
##   flinch       net 0, excursion 0.06 m on X
## No one-shot moves the Guest forward, so root motion would only add the sway as physical wobble. A shot joins this
## list only after its clip is re-authored with real forward travel and a flat hips height. Until then the root-motion
## path returns zero and changes nothing.
const ROOT_MOTION_SHOTS: Array[StringName] = []
## Root motion is clamped to this speed (m/s), so a bad clip can never throw the Guest across a room. Above run speed.
const ROOT_MOTION_MAX_SPEED := 3.0
## Authored travel for the four P1-08 one-shots: [metres along the Guest's forward axis, seconds]. Positive is forward
## (lunge, grab reach), negative is a step back (stagger). The clips carry no net hips travel (measured above), so this
## curve is the travel. It is applied through velocity, never through the clip's sway. The lunge peaks at 2.5 m/s.
const SHOT_TRAVEL := {
	&"grab": [0.25, 0.5],
	&"attack": [0.8, 0.5],
	&"search_door": [0.1, 0.6],
	&"flinch": [-0.15, 0.4],
}
## The state machine keeps the old node current during the cross-fade into a shot, so a one-shot counts as
## playing for this long after play_oneshot() even before the shot node shows up as current.
const SHOT_PENDING_SEC := 0.6

var tree: AnimationTree = null
var _playback: AnimationNodeStateMachinePlayback = null
var _started := false
var _gait_mult := 1.0
var _target_scale := 1.0
var _scale := 1.0
var _last_shot: StringName = &""
var _shot_seen := false
var _pending := 0.0
## Seconds since play_oneshot() for the travel curve; -1 when no shot is travelling.
var _shot_age := -1.0


## Pure mapping from the AI state key to a state-machine node. state_key is one of &"chase", &"search", &"patrol",
## &"dormant", &"encounter". current is the node we are in now (hysteresis: a crouch-stalk or a slow chase keeps its
## node until the speed clearly changes). stalk is true while the Guest is crouch-stalking (patience or stalking).
static func node_for_state(state_key: StringName, speed: float, current: StringName, stalk: bool) -> StringName:
	match state_key:
		&"chase":
			var thresh := 0.2 if current == LOCO else 0.45
			return LURK if speed < thresh else LOCO
		&"search", &"patrol":
			if stalk:
				return LURK if speed < 0.35 else LOCO
			return LOCO
		_:
			return LOCO


## The value the speed blend sees. Dormant and encounter stand still whatever the velocity says (the old idle rule).
static func blend_speed_for(state_key: StringName, speed: float) -> float:
	if state_key == &"dormant" or state_key == &"encounter":
		return 0.0
	return clampf(speed, 0.0, RUN_REF)


## Walk-to-run reference speed for a given speed, interpolated between the two clip speeds.
static func gait_reference(speed: float) -> float:
	var t := clampf((speed - WALK_REF) / (RUN_REF - WALK_REF), 0.0, 1.0)
	return lerpf(WALK_REF, RUN_REF, t)


## Clock scale that keeps the feet on the ground: the clip plays at the speed he really moves.
static func gait_target_scale(speed: float) -> float:
	if speed <= STILL_SPEED:
		return 1.0
	return clampf(speed / gait_reference(speed), SCALE_MIN, SCALE_MAX)


static func oneshot_node_for(clip_name: StringName) -> StringName:
	return SHOT_NODE.get(clip_name, &"")


static func is_shot_node(node: StringName) -> bool:
	return SHOT_NODE.values().has(node)


## Builds the AnimationTree under this node and points it at anim_player (both must be in the same scene).
## The player's default library is replaced by the shared Uncle library, so clips are not instanced per GLB.
func setup(anim_player: AnimationPlayer) -> bool:
	if anim_player == null or not is_inside_tree():
		return false
	var root := load(TREE_RES) as AnimationNodeStateMachine
	var lib := load(LIBRARY_RES) as AnimationLibrary
	if root == null or lib == null:
		push_warning("UncleAnimDriver: missing %s or %s" % [TREE_RES, LIBRARY_RES])
		return false
	if anim_player.has_animation_library(""):
		anim_player.remove_animation_library("")
	anim_player.add_animation_library("", lib)
	tree = AnimationTree.new()
	tree.name = "UncleAnimTree"
	add_child(tree)
	tree.tree_root = root
	tree.anim_player = tree.get_path_to(anim_player)
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.active = true
	return true


func set_active(on: bool) -> void:
	if tree != null:
		tree.active = on


func set_gait_multiplier(m: float) -> void:
	_gait_mult = clampf(m, 0.5, 2.0)


## True while a one-shot is pending or in its shot node. This holds even while the tree is inactive (anim_lod T3), so a shot
## started off screen still wakes the tree to T1 and is not left frozen with drive() locked out.
func is_oneshot_playing() -> bool:
	if tree == null:
		return false
	return _pending > 0.0 or is_shot_node(_current_node())


## True while the locomotion blend is walking or running: Locomotion is current, no one-shot is pending, and the blend is
## above a standstill. The uncle gait reads this for the limp, since an AnimationTree does not set current_animation.
func is_locomotion_walking() -> bool:
	if tree == null or not tree.active or _pending > 0.0 or _current_node() != LOCO:
		return false
	return float(tree.get("parameters/%s/blend_position" % LOCO)) > STILL_SPEED


## Called every AI tick. It does not interrupt a one-shot that is playing (the AI waits for it to finish).
func drive(state_key: StringName, speed: float, stalk: bool) -> void:
	var pb := _pb()
	if pb == null:
		return
	_ensure_started()
	var cur := pb.get_current_node()
	if is_shot_node(cur) or _pending > 0.0:
		return
	var want := node_for_state(state_key, speed, cur, stalk)
	if want != cur:
		pb.travel(want)
	var blend := blend_speed_for(state_key, speed)
	tree.set("parameters/%s/blend_position" % LOCO, blend)
	_target_scale = gait_target_scale(blend) * _gait_mult if (want == LOCO and blend > STILL_SPEED) else 1.0


## Starts a one-shot (grab, attack, search_door, search_low, flinch). False for an unknown name.
func play_oneshot(clip_name: StringName) -> bool:
	var pb := _pb()
	var node := oneshot_node_for(clip_name)
	if pb == null or node == &"":
		return false
	_ensure_started()
	pb.travel(node)
	_last_shot = clip_name
	_shot_seen = false
	_pending = SHOT_PENDING_SEC
	_shot_age = 0.0
	_target_scale = 1.0
	tree.root_motion_track = ROOT_TRACK if ROOT_MOTION_SHOTS.has(clip_name) else NodePath()
	return true


## Horizontal world velocity (m/s) of the root motion from the last advance. model_basis is the skeleton's global
## basis and dt the time that advance covered. Y is dropped: the Guest's height comes from gravity and the floor.
## Zero unless the playing one-shot opted in through ROOT_MOTION_SHOTS.
func root_motion_velocity(model_basis: Basis, dt: float) -> Vector3:
	if tree == null or dt <= 0.0 or String(tree.root_motion_track) == "":
		return Vector3.ZERO
	var rm: Vector3 = tree.get_root_motion_position()
	var v := model_basis * rm / dt
	return clamp_root_speed(Vector3(v.x, 0.0, v.z))


## Scales a horizontal velocity down to ROOT_MOTION_MAX_SPEED, keeping its direction. Pure, so the test checks it.
static func clamp_root_speed(v: Vector3, max_speed: float = ROOT_MOTION_MAX_SPEED) -> Vector3:
	var l := v.length()
	return v if l <= max_speed else v * (max_speed / l)


## Forward speed (m/s, negative = back) of a shot's travel curve at t seconds after it started. A sine hump whose
## integral over the duration is exactly the authored distance. Zero outside the shot, and for unknown shots.
static func shot_travel_speed(shot: StringName, t: float) -> float:
	if not SHOT_TRAVEL.has(shot):
		return 0.0
	var row: Array = SHOT_TRAVEL[shot]
	var dist: float = row[0]
	var dur: float = row[1]
	if t < 0.0 or t >= dur:
		return 0.0
	return dist * PI * 0.5 / dur * sin(PI * t / dur)


## Horizontal world velocity (m/s) of the playing shot's travel, for the caller to set on velocity before
## move_and_slide. forward is the Guest's world facing (Y ignored). Clamped like root motion. Zero when no shot plays.
func shot_travel_velocity(forward: Vector3) -> Vector3:
	if not is_oneshot_playing() or _shot_age < 0.0:
		return Vector3.ZERO
	var f := Vector3(forward.x, 0.0, forward.z)
	if f.length_squared() < 0.000001:
		return Vector3.ZERO
	var speed := shot_travel_speed(_last_shot, _shot_age)
	return clamp_root_speed(f.normalized() * speed)


## False when p is more than max_off metres from the navmesh, or when there is no map. The caller cancels root
## motion that would leave the mesh (research 03 section 6: a grab must never put him off the navmesh).
static func on_navmesh(map: RID, p: Vector3, max_off: float = 0.35) -> bool:
	if not map.is_valid():
		return false
	return NavigationServer3D.map_get_closest_point(map, p).distance_to(p) <= max_off


## Cuts a playing one-shot and returns to Locomotion at once (guest_ai.gd stops the attack this way when the target
## is gone). Emits nothing: the shot did not finish.
func stop_oneshot() -> void:
	var pb := _pb()
	if pb == null or not is_oneshot_playing():
		return
	pb.start(LOCO)
	_pending = 0.0
	_shot_age = -1.0
	_last_shot = &""
	_shot_seen = false


## Advances the tree by dt seconds of real time. anim_lod.gd calls this at the tier rate.
func advance_by(dt: float) -> void:
	if tree == null or not tree.active or dt <= 0.0:
		return
	_ensure_started()
	_scale = lerpf(_scale, _target_scale, clampf(SCALE_EASE * dt, 0.0, 1.0))
	tree.advance(dt * _scale)
	_pending = maxf(_pending - dt, 0.0)
	if _shot_age >= 0.0:
		_shot_age += dt
	_check_shot_done()


## Emits oneshot_finished once a shot that was seen as current has returned to the locomotion or lurk node.
## A shot that never became current inside the pending window is dropped without a signal.
func _check_shot_done() -> void:
	var cur := _current_node()
	if is_shot_node(cur):
		_shot_seen = true
		_pending = 0.0
	elif _shot_seen:
		var done := _last_shot
		_shot_seen = false
		_shot_age = -1.0
		_last_shot = &""
		oneshot_finished.emit(done)
	elif _pending <= 0.0:
		_last_shot = &""
		_shot_age = -1.0


## shot_travel_velocity() cut to zero when the step it would cover leaves the navmesh (research 03 section 6). from is
## the Guest's global position and dt the physics step the caller will move by. The caller uses this, not the raw curve.
func safe_shot_travel(forward: Vector3, map: RID, from: Vector3, dt: float) -> Vector3:
	var travel := shot_travel_velocity(forward)
	if travel == Vector3.ZERO or dt <= 0.0:
		return Vector3.ZERO
	if not on_navmesh(map, from + travel * dt):
		return Vector3.ZERO
	return travel


func _pb() -> AnimationNodeStateMachinePlayback:
	if tree == null:
		return null
	if _playback == null:
		_playback = tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	return _playback


func _ensure_started() -> void:
	var pb := _pb()
	if pb != null and not _started:
		pb.start(LOCO)
		_started = true


func _current_node() -> StringName:
	var pb := _pb()
	return pb.get_current_node() if pb != null else &""
