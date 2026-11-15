extends Node
## HunterDirector: the "second brain" over Chacha in the captive house (the two-brain idea behind modern stealth
## horror). Chacha himself (guest_ai.gd) only knows what he sees and hears. This director always knows roughly where
## you are - but it never tells him exactly. It only chooses where he WANDERS next, from a menace level that rises
## while he is close to you and falls while he is far:
##   PRESS    quiet for too long -> his next stops are 5-10 m from you (7-12 m while you hide): you hear him coming
##   NEUTRAL  his normal patrol (the one HunterMemory redraws every night)
##   RETREAT  menace too high (a chase, a near miss) -> he wanders off to the far side of the house for a while,
##            so the player gets a breath before it builds up again
## Every night he caught you, he presses sooner and backs off later. He is never steered while he chases or searches.

const TICK := 1.0
const PRESS_RING := Vector2(5.0, 10.0)
const PRESS_RING_HIDDEN := Vector2(7.0, 12.0)
const FAR := 14.0
const SAME_FLOOR := 2.2

enum Mode { NEUTRAL, PRESS, RETREAT }

var cap: Node = null
var sqd: Node = null
var cells: Array[Vector3] = []
var menace := 0.0            # 0..100
var mode := Mode.NEUTRAL
var _quiet := 0.0            # seconds with menace low
var _mode_t := 0.0           # seconds in the current mode
var _refresh := 0.0
var _acc := 0.0
var _base: Array = []        # his own patrol (set by captive_chapter / HunterMemory)
var _ours: Array = []        # the list this director last gave him
var _rng := RandomNumberGenerator.new()


func setup(captive: Node, director: Node, walk_cells: Array[Vector3]) -> void:
	cap = captive
	sqd = director
	cells = walk_cells
	name = "HunterDirector"
	_rng.seed = 7307


func _night() -> int:
	return int(sqd.get("_captive_catches")) if sqd != null else 0


func _process(delta: float) -> void:
	_acc += delta
	if _acc < TICK or sqd == null or cells.is_empty():
		return
	var dt := _acc
	_acc = 0.0
	var g := sqd.get("guest_stalker") as Node3D
	var p := sqd.get("player") as Node3D
	if g == null or p == null or not is_instance_valid(g) or not is_instance_valid(p) or not g.is_physics_processing():
		return
	if bool(g.get_meta("story_cinematic_lock", false)):
		return
	# his own patrol changed (a new night): that is the new base
	var cur: Array = g.get("patrol_override")
	if cur != _ours:
		_base = cur.duplicate()
		_ours = cur
	var night := _night()
	var st := int(g.get("state"))   # DORMANT 0, PATROL 1, CHASE 2, SEARCH 3, ENCOUNTER 4
	var gp := g.global_position
	var pp := p.global_position
	var d := Vector2(gp.x - pp.x, gp.z - pp.z).length() + absf(gp.y - pp.y) * 2.0
	# ---- menace
	var gain := 0.0
	if st == 2:
		gain += 14.0
	elif st == 3:
		gain += 6.0
	if d < 5.0:
		gain += 10.0
	elif d < 9.0:
		gain += 5.0
	elif d < FAR:
		gain += 2.0
	if gain <= 0.0:
		gain = -8.0 if mode == Mode.RETREAT else -5.0
	menace = clampf(menace + gain * dt, 0.0, 100.0)
	_quiet = _quiet + dt if menace < 25.0 else 0.0
	_mode_t += dt
	# ---- the mode, scaled by the nights he has caught you
	var retreat_at := minf(70.0 + 6.0 * night, 95.0)
	var retreat_len := maxf(25.0 - 3.0 * night, 10.0)
	var press_after := maxf(30.0 - 4.0 * night, 12.0)
	if st == 2 or st == 3:
		if menace >= retreat_at and mode != Mode.RETREAT:
			_set_mode(Mode.RETREAT, g)   # takes effect once the chase / search is over
		return
	match mode:
		Mode.RETREAT:
			if _mode_t >= retreat_len and menace < 40.0:
				_set_mode(Mode.NEUTRAL, g)
		Mode.PRESS:
			if menace >= retreat_at:
				_set_mode(Mode.RETREAT, g)
			elif menace >= 45.0:
				_set_mode(Mode.NEUTRAL, g)   # he is close enough now; his own senses do the rest
		_:
			if menace >= retreat_at:
				_set_mode(Mode.RETREAT, g)
			elif _quiet >= press_after:
				_set_mode(Mode.PRESS, g)
	# keep his stops around you current while you move
	_refresh -= dt
	if _refresh <= 0.0 and mode != Mode.NEUTRAL:
		_refresh = 10.0
		_give(g, _targets(pp))


func _set_mode(m: Mode, g: Node3D) -> void:
	if m == mode:
		return
	mode = m
	_mode_t = 0.0
	_refresh = 0.0
	print("[HunterDirector] %s (menace %.0f, night %d)" % [["neutral", "press", "retreat"][m], menace, _night()])
	if m == Mode.NEUTRAL:
		_give(g, _base)
	else:
		_give(g, _targets((sqd.get("player") as Node3D).global_position))


func _targets(pp: Vector3) -> Array:
	var out: Array = []
	if mode == Mode.PRESS:
		var ring := PRESS_RING_HIDDEN if bool(sqd.get("is_hiding")) else PRESS_RING
		var pool: Array[Vector3] = []
		for c in cells:
			var dd := Vector2(c.x - pp.x, c.z - pp.z).length()
			if dd >= ring.x and dd <= ring.y and absf(c.y - pp.y) < SAME_FLOOR:
				pool.append(c)
		for i in mini(4, pool.size()):
			out.append(pool[_rng.randi() % pool.size()])
	elif mode == Mode.RETREAT:
		var pool2: Array[Vector3] = []
		for c in cells:
			if Vector2(c.x - pp.x, c.z - pp.z).length() + absf(c.y - pp.y) * 2.0 > FAR:
				pool2.append(c)
		for i in mini(5, pool2.size()):
			out.append(pool2[_rng.randi() % pool2.size()])
	return out if not out.is_empty() else _base


func _give(g: Node3D, wps: Array) -> void:
	if wps.is_empty():
		return
	var typed: Array[Vector3] = []
	for w in wps:
		typed.append(w)
	g.set("patrol_override", typed)
	_ours = g.get("patrol_override")
	var st := int(g.get("state"))
	if st == 0 and _mode_t > 12.0:   # standing still: cut the wait short (never in the first seconds of a mode)
		g.set("_state_timer", minf(float(g.get("_state_timer")), 2.5))
	elif st == 1 and g.has_method("_pick_new_wander"):   # walking: turn towards a new stop now
		g.call("_pick_new_wander")
		var nav = g.get("_nav")
		if nav != null and nav.has_method("navigate_to"):
			nav.call("navigate_to", g.get("_target_point"))


## A catch (a new night): calm again, and never cut his wake-up wait short.
func reset_after_catch() -> void:
	menace = 0.0
	_quiet = 0.0
	mode = Mode.NEUTRAL
	_mode_t = 0.0
	_refresh = 10.0
	_ours = []   # the night's new patrol becomes the base


func capture() -> Dictionary:
	return {"menace": menace}


func restore(d: Dictionary) -> void:
	menace = float(d.get("menace", 0.0))
