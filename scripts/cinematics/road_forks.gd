extends Node3D
## RoadForks (20 Nov, developer's request): the forest roads braid. On the drive to the petrol pump and on the drive
## from the pump to Gulgasht Colony the road splits three ways - left, straight on, right. Each side road curves ~34 m
## into the trees, runs through the forest and curves back into the main road before the destination, so whichever
## way the player steers they always arrive at the same place (the pump, the colony, Chachu's house). Every side road
## has its own scare; straight on keeps the main road's own beats (the phone message, Bilal's motorbike).
##
## Geometry: branches are path-local polylines at 1 m steps (the same space as the intro's routes); JungleRoad builds
## their asphalt and forest. Choosing: the intro director checks the car's lane offset DECIDE_AT metres after the fork
## (left of centre -> the left road, right -> the right road, centre / autopilot -> straight on) and splices the branch
## into its route there; the branch is only ~1.5 m off the main road at that point, so the swap is seamless.
##
##   var fk := RoadForks.plan(route, lo, hi)          # {a, b, L, R} or {} if no straight-enough stretch fits
##   route = RoadForks.splice(route, a, b, branch)
##   forks node: setup(director, path), add(id, fork, scare_left, scare_right), chosen(id, side), tick(car_pos)

const ChAppearance := preload("res://scripts/characters/character_appearance.gd")
const JumpFX := preload("res://scripts/fx/jumpscare_fx.gd")
const I18N := preload("res://scripts/systems/i18n.gd")

const RAMP := 70.0          # metres over which a side road peels off (and rejoins)
const OFFSET := 34.0        # how far into the forest a side road runs
const SPAN := 210           # main-road metres between the fork and the merge
const DECIDE_AT := 9        # metres after the fork the choice is read (the side road is ~1.5 m off there)
const MONSTER_SKIN := "res://assets/characters/Uncle_Nadeem_monster_v2.png"
const BAKED_SKIN := "res://assets/characters/Uncle_Nadeem_baked.png"
const HANDPRINT := "res://assets/textures/decals/handprint.png"

var _dir: Node = null          # the intro director (subtitles, the car, its speed)
var _path: Node3D = null
var _forks := {}               # id -> {a, b, L, R, scare_l, scare_r, side, built}
var _scare: Dictionary = {}    # the running scare: {kind, pts, stage, ...}
var _uncle: Node3D = null
var _uncle_prev := {}


# ---------------------------------------------------------------------------------------------------------------------
# geometry (static: the director plans the routes before JungleRoad is built)

static func _ss(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## How far the side road is from the main road `u` metres after the fork (span L).
static func offset_at(u: float, l: float) -> float:
	return OFFSET * _ss(u / RAMP) * _ss((l - u) / RAMP)


## The fork start a in [lo, hi - SPAN] where the main road turns least over the span (offsets stay clean there).
static func straightest(main: PackedVector3Array, lo: int, hi: int) -> int:
	hi = mini(hi, main.size() - 1)
	if hi - lo < SPAN:
		return -1
	var best := -1
	var best_v := INF
	for a in range(lo, hi - SPAN + 1, 5):
		var turn := 0.0
		for i in range(a, a + SPAN - 10, 10):
			var d0 := Vector2(main[i + 5].x - main[i].x, main[i + 5].z - main[i].z)
			var d1 := Vector2(main[i + 10].x - main[i + 5].x, main[i + 10].z - main[i + 5].z)
			if d0.length() > 0.01 and d1.length() > 0.01:
				turn += absf(d0.angle_to(d1))
		if turn < best_v:
			best_v = turn
			best = a
	return best


## One side road: side +1 = left of the direction of travel, -1 = right. Starts on main[a], ends on main[b].
static func make_branch(main: PackedVector3Array, a: int, b: int, side: float) -> PackedVector3Array:
	var raw := PackedVector3Array()
	var l := float(b - a)
	for i in range(a, b + 1):
		var u := float(i - a)
		var k := _ss(u / RAMP) * _ss((l - u) / RAMP)
		var t0 := main[maxi(i - 12, 0)]
		var t1 := main[mini(i + 12, main.size() - 1)]
		var t := Vector3(t1.x - t0.x, 0.0, t1.z - t0.z).normalized()
		var left := Vector3.UP.cross(t).normalized()
		var wig := sin(u * 0.045 + side * 1.7) * 3.0 * k   # a forest road is never ruler-straight
		raw.append(main[i] + left * side * (OFFSET * k + wig))
	return resample(raw, 1.0)


static func plan(main: PackedVector3Array, lo: int, hi: int) -> Dictionary:
	var a := straightest(main, lo, hi)
	if a < 0:
		return {}
	var b := a + SPAN
	return {"a": a, "b": b, "L": make_branch(main, a, b, 1.0), "R": make_branch(main, a, b, -1.0), "side": 0, "done": false}


static func splice(main: PackedVector3Array, a: int, b: int, branch: PackedVector3Array) -> PackedVector3Array:
	var out := main.slice(0, a)
	out.append_array(branch)
	out.append_array(main.slice(b + 1))
	return out


static func resample(poly: PackedVector3Array, step: float) -> PackedVector3Array:
	var res := PackedVector3Array()
	if poly.size() < 2:
		return poly
	res.append(poly[0])
	var carry := 0.0
	for i in range(1, poly.size()):
		var a := poly[i - 1]
		var b := poly[i]
		var seg := a.distance_to(b)
		if seg < 0.0001:
			continue
		var d := step - carry
		while d <= seg:
			res.append(a.lerp(b, d / seg))
			d += step
		carry = seg - (d - step)
	if res[res.size() - 1].distance_to(poly[poly.size() - 1]) > 0.05:
		res.append(poly[poly.size() - 1])
	return res


# ---------------------------------------------------------------------------------------------------------------------
# the scares

func setup(director: Node, path: Node3D) -> void:
	_dir = director
	_path = path
	name = "RoadForks"


func add(id: String, fork: Dictionary, scare_left: String, scare_right: String) -> void:
	var f := fork.duplicate()
	f["scare_l"] = scare_left
	f["scare_r"] = scare_right
	_forks[id] = f


## The director took a road: 0 straight on (nothing here), +1 left, -1 right.
func chosen(id: String, side: int) -> void:
	if not _forks.has(id) or side == 0:
		return
	var f: Dictionary = _forks[id]
	var pts: PackedVector3Array = f["L"] if side > 0 else f["R"]
	var kind := String(f["scare_l"] if side > 0 else f["scare_r"])
	_end_scare()
	_scare = {"kind": kind, "pts": pts, "stage": 0, "t": 0.0}
	match kind:
		"figure_in_road":
			_scare["at"] = _pt(pts, 0.52)
		"handprint":
			_scare["at"] = _pt(pts, 0.5)
		"same_man":
			_scare["spots"] = [_side_pt(pts, 0.28, 9.0, 1.0), _side_pt(pts, 0.46, 6.0, -1.0), _side_pt(pts, 0.64, 2.6, 1.0)]
			_scare["at"] = _pt(pts, 0.64)
		"thud":
			_scare["at"] = _pt(pts, 0.5)


func _pt(pts: PackedVector3Array, f: float) -> Vector3:
	return pts[clampi(int(f * float(pts.size() - 1)), 0, pts.size() - 1)]


## A point beside the side road (lateral m, side +1 left) at fraction f, and which way the road runs there.
func _side_pt(pts: PackedVector3Array, f: float, lateral: float, side: float) -> Vector3:
	var i := clampi(int(f * float(pts.size() - 1)), 2, pts.size() - 3)
	var t := Vector3(pts[i + 2].x - pts[i - 2].x, 0.0, pts[i + 2].z - pts[i - 2].z).normalized()
	return pts[i] + Vector3.UP.cross(t).normalized() * lateral * side


func tick(car: Vector3, delta: float) -> void:
	if _scare.is_empty():
		return
	_scare["t"] = float(_scare["t"]) + delta
	match String(_scare["kind"]):
		"figure_in_road":
			_tick_figure(car)
		"handprint":
			_tick_handprint(car)
		"same_man":
			_tick_same_man(car)
		"thud":
			_tick_thud(car)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## 1) the arrival's left road: a man stands in the middle of the road in the headlights, facing the car. The beams cut
## out for a blink just before you reach him - when they come back he is gone.
func _tick_figure(car: Vector3) -> void:
	var at: Vector3 = _scare["at"]
	var d := _flat(car, at)
	match int(_scare["stage"]):
		0:
			if d < 75.0:
				_place_uncle(at, car)
				_scare["stage"] = 1
		1:
			_face(car)
			if d < 12.0:
				_scare["stage"] = 2
				_lights(false)
				_release_uncle()
				JumpFX.sting(_dir, 1.0)
				_jolt(0.05)
				get_tree().create_timer(0.32).timeout.connect(func() -> void: _lights(true))
				_say("Noor", "There was someone... standing in the road. Right there.", 3.4, 0.9)
				_say("Noor", "Don't stop. Don't stop the car.", 2.6, 4.6)
				_scare = {}


## 2) the arrival's right road: a slam on the windscreen out of nowhere and a bloody handprint on the glass in front
## of you. There is nobody on the road.
func _tick_handprint(car: Vector3) -> void:
	if int(_scare["stage"]) != 0 or _flat(car, _scare["at"]) > 4.0:
		return
	_scare["stage"] = 1
	_slam(0.5, 4.0)
	JumpFX.sting(_dir, 1.0)
	_jolt(0.06)
	var cam := _dir.get("car_camera") as Camera3D
	if cam != null and ResourceLoader.exists(HANDPRINT):
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.17, 0.21)
		q.mesh = qm
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(HANDPRINT)
		m.albedo_color = Color(0.42, 0.03, 0.02, 0.92)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = true
		m.render_priority = 2
		q.material_override = m
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cam.add_child(q)
		q.position = Vector3(0.07, 0.03, -0.62)   # on the glass, just right of the line of sight
		q.rotation = Vector3(0.0, 0.0, deg_to_rad(-14.0))
		var tw := q.create_tween()
		tw.tween_interval(4.0)
		tw.tween_property(m, "albedo_color:a", 0.0, 3.5)   # the rain washes it down
		tw.tween_callback(q.queue_free)
	_say("Noor", "Something hit the glass!", 2.2, 0.5)
	_say("Noor", "...a hand. That's a hand. There's nobody out there.", 3.6, 3.0)
	_scare = {}


## 3) the drive out, left road: the same man stands among the trees ahead, three times - each time closer to the
## road. The third time he is right beside the car.
func _tick_same_man(car: Vector3) -> void:
	var spots: Array = _scare["spots"]
	var k := int(_scare["stage"])
	if k >= spots.size():
		return
	var spot: Vector3 = spots[k]
	var d := _flat(car, spot)
	if not bool(_scare.get("shown", false)):
		if d < 70.0:
			_place_uncle(spot, car)
			_scare["shown"] = true
		return
	_face(car)
	var passing := d < (7.0 if k == spots.size() - 1 else 14.0)
	if not passing:
		return
	_release_uncle()
	_scare["shown"] = false
	_scare["stage"] = k + 1
	match k:
		0:
			_say("Noor", "Who stands in a forest at night...?", 2.8, 0.6)
		1:
			_say("Noor", "That's... the same man.", 2.4, 0.3)
		_:
			JumpFX.sting(_dir, 1.0)
			_jolt(0.06)
			_say("Noor", "The same man. Every time. The SAME man.", 3.2, 0.7)
			_scare = {}


## 4) the drive out, right road: a heavy thud under the car as if you hit someone, the car lurches. Nothing on the
## road. Then a slap on the back window - and he is standing in the road behind you.
func _tick_thud(car: Vector3) -> void:
	match int(_scare["stage"]):
		0:
			if _flat(car, _scare["at"]) > 3.5:
				return
			_scare["stage"] = 1
			_scare["t"] = 0.0
			_slam(0.32, 6.0)
			_jolt(0.09)
			JumpFX.sting(_dir, 0.6)
			_dir.set("_speed", float(_dir.get("_speed")) * 0.35)   # the lurch: off the gas, nearly a stop
			_say("Noor", "What did I hit?! What was that?", 2.6, 0.4)
		1:
			if float(_scare["t"]) < 2.4:
				return
			_scare["stage"] = 2
			_slam(0.75, 2.0)
			JumpFX.sting(_dir, 1.0)
			_jolt(0.05)
			var pts: PackedVector3Array = _scare["pts"]
			# behind the car, in the road, facing it: only seen by looking back (or in the mirror)
			var ic := 0
			var best := INF
			for i in pts.size():
				var dd := _flat(pts[i], car)
				if dd < best:
					best = dd
					ic = i
			_place_uncle(pts[maxi(ic - 14, 0)], car)
			_say("Noor", "Nothing there. There's nothing th-", 2.0, 0.2)
			_say("Noor", "Drive. Just drive.", 2.4, 2.6)
		2:
			if float(_scare["t"]) > 7.0:
				_release_uncle()
				_scare = {}
			else:
				_face(car)


# ---------------------------------------------------------------------------------------------------------------------
# helpers

func _end_scare() -> void:
	_release_uncle()
	_scare = {}


## Chachu's actor, borrowed from the house (he waits hidden at the gable window during the drive), in his other face.
func _place_uncle(local_at: Vector3, car_local: Vector3) -> void:
	var sqd: Node = null
	if _dir.get_parent() != null:
		sqd = _dir.get_parent().get_node_or_null("StoryQuestDirector")
	var u: Node3D = null
	if sqd != null:
		u = sqd.get("uncle_actor") as Node3D
	if u == null or not is_instance_valid(u):
		return
	if _uncle == null:
		_uncle = u
		_uncle_prev = {"xf": u.global_transform, "vis": u.visible}
		ChAppearance.apply(u, MONSTER_SKIN)
	u.global_position = _path.to_global(local_at)
	u.visible = true
	_scare["car"] = car_local
	_face(car_local)


func _face(car_local: Vector3) -> void:
	if _uncle == null or not is_instance_valid(_uncle):
		return
	var to := _path.to_global(car_local) - _uncle.global_position
	# the rig faces +X at yaw 0 (story_quest_director): yaw = atan2(-dz, dx) turns +X onto the car
	_uncle.rotation.y = atan2(-to.z, to.x)


func _release_uncle() -> void:
	if _uncle == null or not is_instance_valid(_uncle):
		_uncle = null
		return
	_uncle.global_transform = _uncle_prev.get("xf", _uncle.global_transform)
	_uncle.visible = bool(_uncle_prev.get("vis", false))
	ChAppearance.apply(_uncle, BAKED_SKIN)
	_uncle = null


func _lights(on: bool) -> void:
	var hl := _dir.get("car_headlights") as Node3D
	if hl != null:
		hl.visible = on


## A hit on the car's body: the intro's door-shut sample, pitched down and loud.
func _slam(pitch: float, db: float) -> void:
	var s: AudioStream = _dir.get("_door_click")
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.pitch_scale = pitch
	p.volume_db = db
	p.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


## The cabin camera lurches (its offsets: the director sets its transform every frame, not these).
func _jolt(strength: float) -> void:
	var cam := _dir.get("car_camera") as Camera3D
	if cam == null:
		return
	var a11y := get_tree().root.get_node_or_null("A11y")
	if a11y != null and a11y.get("screen_shake_enabled") != null and not bool(a11y.get("screen_shake_enabled")):
		return
	var tw := cam.create_tween()
	tw.tween_property(cam, "v_offset", -strength * 2.0, 0.05)
	tw.parallel().tween_property(cam, "h_offset", strength * (1.0 if randf() < 0.5 else -1.0), 0.05)
	tw.tween_property(cam, "v_offset", strength, 0.08)
	tw.parallel().tween_property(cam, "h_offset", 0.0, 0.08)
	tw.tween_property(cam, "v_offset", 0.0, 0.25)


func _say(who: String, en: String, secs: float, after: float) -> void:
	get_tree().create_timer(after).timeout.connect(func() -> void:
		if is_instance_valid(_dir):
			_dir.call("_set_subtitle", I18N.speaker(who) + ": \"" + I18N.t(en) + "\"", secs))
