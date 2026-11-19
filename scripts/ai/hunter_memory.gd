extends Node
## HunterMemory: Chacha learns between nights (the captive house, Granny-style).
## While you play it quietly counts where you spend your time: near which way out (the gate, the side door, the car)
## and in which hiding place. Every time he catches you (a new night) he uses it:
##   - his patrol is redrawn (a different route every night) with extra stops at the exit you kept going for and at
##     the hiding place you like
##   - that hiding place is "remembered": he checks it first when he searches and almost always finds you there
##   - the night card tells you, in his way, what he noticed ("He has started watching the gate.")
## Saved with the captive chapter (capture / restore).

const SEEN_EXIT_S := 8.0       # seconds near an exit before it counts as "your" exit
const SEEN_HIDE_S := 4.0
const USED_HIDE_S := 2.0       # 100x plan, item 4: from the second night every place you hid in this long is suspected
const EXIT_RADIUS := 7.0

var cap: Node = null
var sqd: Node = null
var cells: Array[Vector3] = []
var exits: Dictionary = {}          # name -> Vector3 (world)
var exit_time: Dictionary = {}      # name -> seconds spent near it (all nights)
var hide_time: Dictionary = {}      # hiding spot node name -> seconds hidden in it
var last_hint := ""
var last_taunt: String = ""
var _acc := 0.0
var _hide_spots: Array[Node] = []
var _hide_spots_at: int = -5000


func setup(captive: Node, director: Node, walk_cells: Array[Vector3], exit_points: Dictionary) -> void:
	cap = captive
	sqd = director
	cells = walk_cells
	exits = exit_points
	name = "HunterMemory"


func _process(delta: float) -> void:
	_acc += delta
	if _acc < 1.0 or sqd == null:
		return
	var dt := _acc
	_acc = 0.0
	var p := sqd.get("player") as Node3D
	if p == null or not is_instance_valid(p):
		return
	var pp := p.global_position
	for k in exits:
		var e: Vector3 = exits[k]
		if Vector2(pp.x - e.x, pp.z - e.z).length() < EXIT_RADIUS and absf(pp.y - e.y) < 2.5:
			exit_time[k] = float(exit_time.get(k, 0.0)) + dt
	if bool(sqd.get("is_hiding")):
		var best: Node3D = null
		var bd := 3.0
		var now_ms := Time.get_ticks_msec()
		if _hide_spots.is_empty() or now_ms - _hide_spots_at >= 2000:
			_hide_spots_at = now_ms
			_hide_spots = get_tree().get_nodes_in_group("hiding_spot")
		for n in _hide_spots:
			if not is_instance_valid(n):
				continue
			var s := n as Node3D
			if s == null:
				continue
			var d := s.global_position.distance_to(pp)
			if d < bd:
				bd = d
				best = s
		if best != null:
			hide_time[String(best.name)] = float(hide_time.get(String(best.name), 0.0)) + dt


## A new night (he caught you): redraw the patrol, remember the favourite hiding place, prepare the night-card hint.
func on_night(night: int) -> void:
	var g := sqd.get("guest_stalker") as Node3D
	var house: Node = cap.get("house")
	if g == null or house == null:
		return
	var fav_exit := _top(exit_time, SEEN_EXIT_S)
	var fav_hide := _top(hide_time, SEEN_HIDE_S)
	last_taunt = "cc_memory_" + fav_exit if fav_exit != "" else ("cc_memory_hide" if fav_hide != "" else "")
	var none: Array[Vector3] = []
	var wps: Array[Vector3] = house.call("pick_spread", cells, 12, 6.0, none, 5150 + night * 7919)
	if fav_exit != "" and exits.has(fav_exit):
		wps.append_array(_cells_near(exits[fav_exit], 2.5, 7.0, 3, night))
	# the places you hid, most used first: each is suspected tonight (checked first, 80 % found, spent when empty) and
	# he walks past the three you used most
	var used: Array = hide_time.keys().filter(func(k) -> bool: return float(hide_time[k]) >= USED_HIDE_S and String(k) != fav_hide)
	used.sort_custom(func(a, b) -> bool: return float(hide_time[a]) > float(hide_time[b]))
	var used_n := 0
	for n in get_tree().get_nodes_in_group("hiding_spot"):
		var s := n as Node3D
		if s == null:
			continue
		s.remove_meta("hunter_suspects")   # tonight's suspicions start over (the learned ones are set below)
		var rank := used.find(String(s.name))
		if rank >= 0:
			s.set_meta("hunter_suspects", true)
			used_n += 1
			if rank < 3:
				wps.append_array(_cells_near(s.global_position, 1.0, 4.0, 1, night + rank + 1))
		s.remove_meta("hunter_checked_at")
		if "uses_tonight" in s:
			s.set("uses_tonight", 0)
		var remembered := fav_hide != "" and String(s.name) == fav_hide
		if remembered:
			s.set_meta("hunter_remembers", true)
			wps.append_array(_cells_near(s.global_position, 1.0, 4.0, 1, night))
		elif s.has_meta("hunter_remembers"):
			s.remove_meta("hunter_remembers")
	g.set("patrol_override", wps)
	var hints: Array[String] = []
	match fav_exit:
		"gate":
			hints.append("He has started watching the gate.")
		"door":
			hints.append("He knows about the side door now.")
		"car":
			hints.append("He has been looking at your car.")
	if fav_hide != "":
		hints.append("He knows where you hide.")
	elif used_n > 0:
		hints.append("He checks the places you hid.")
	if hints.is_empty():
		hints.append("He walks a different way tonight.")
	last_hint = " ".join(hints)
	print("[HunterMemory] night %d: exit=%s hide=%s suspected=%d waypoints=%d" % [night, fav_exit, fav_hide, used_n, wps.size()])


func _top(d: Dictionary, min_s: float) -> String:
	var best := ""
	var bv := min_s
	for k in d:
		if float(d[k]) >= bv:
			bv = float(d[k])
			best = String(k)
	return best


func _cells_near(at: Vector3, rmin: float, rmax: float, count: int, salt: int) -> Array[Vector3]:
	var pool: Array[Vector3] = []
	for c in cells:
		var dd := Vector2(c.x - at.x, c.z - at.z).length()
		if dd >= rmin and dd <= rmax and absf(c.y - at.y) < 2.0:
			pool.append(c)
	var out: Array[Vector3] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 911 + salt * 31
	for i in count:
		if pool.is_empty():
			break
		out.append(pool[rng.randi() % pool.size()])
	return out


func capture() -> Dictionary:
	return {"exit": exit_time.duplicate(), "hide": hide_time.duplicate(), "hint": last_hint, "taunt": last_taunt}


func restore(d: Dictionary) -> void:
	last_hint = String(d.get("hint", ""))
	last_taunt = String(d.get("taunt", ""))
	exit_time = (d.get("exit", {}) as Dictionary).duplicate()
	hide_time = (d.get("hide", {}) as Dictionary).duplicate()
