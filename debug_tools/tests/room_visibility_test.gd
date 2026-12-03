extends SceneTree
## Room visibility test (P2-01). Headless, no scene: the logic on synthetic graphs, the built-in self_test, and the
## real layout data once it is measured.
##   godot --headless --path . --script res://debug_tools/tests/room_visibility_test.gd
## Exits 1 on any failure. While LAYOUT_MEASURED is false it prints a NOTE (not a failure) and checks that the layout is
## empty, so the node stays inert and every room stays drawn.

const RV := preload("res://scripts/systems/room_visibility.gd")
## The room name the measured layout must use for the living room (the start point of the all-doors-open check).
const LIVING_ROOM := "living_room"

var _fail := 0
var _pass := 0


func _check(ok: bool, what: String) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		print("FAIL: ", what)


func _initialize() -> void:
	# --- 1. the built-in logic self-test (reachability, hysteresis, fail-open, wrong-house guard, enable table)
	var fails: PackedStringArray = RV.self_test()
	_check(fails.is_empty(), "self_test: %s" % [fails])

	# --- 2. synthetic graph: A-B by door d1, B-C permanent archway, C-D by door d2, A-E by door d3
	var edges: Array = [
		{"a": "A", "b": "B", "door": "d1"},
		{"a": "B", "b": "C", "door": ""},
		{"a": "C", "b": "D", "door": "d2"},
		{"a": "A", "b": "E", "door": "d3"},
	]
	var rooms: Array = ["A", "B", "C", "D", "E"]
	var door_names: Array = ["d1", "d2", "d3"]

	# Every combination of door states, and every player/Guest pair: both rooms are always visible.
	for mask in 8:
		var state: Dictionary = {}
		for i in door_names.size():
			state[door_names[i]] = bool(mask & (1 << i))
		for p in rooms:
			for g in rooms:
				var seen: Dictionary = RV.reachable([p, g], edges, state)
				_check(seen.has(p) and seen.has(g), "player %s and Guest %s must stay visible (doors %s)" % [p, g, state])

	# An open door connects its two rooms (through the archway beyond it if there is one).
	var open_d1: Dictionary = {"d1": true, "d2": false, "d3": false}
	var seen_open: Dictionary = RV.reachable(["A"], edges, open_d1)
	_check(seen_open.has("B") and seen_open.has("C"), "open d1 must connect A to B and the archway C")
	_check(not seen_open.has("D"), "closed d2 must keep D hidden even with d1 open")

	# A closed door hides the far room.
	var closed_d1: Dictionary = {"d1": false, "d2": false, "d3": false}
	var seen_closed: Dictionary = RV.reachable(["A"], edges, closed_d1)
	_check(not seen_closed.has("B") and not seen_closed.has("C"), "closed d1 must hide B and the archway C from A")
	_check(seen_closed.has("A") and not seen_closed.has("E"), "closed d3 must hide E from A")

	# --- 3. the real layout, once measured
	var measured: bool = RV.LAYOUT_MEASURED
	var boxes: Dictionary = RV.layout_boxes()
	var real_edges: Array = RV.layout_edges()
	if not measured:
		print("NOTE: layout not measured (LAYOUT_MEASURED=false). The node is inert; real-layout checks skipped.")
		_check(boxes.is_empty() and real_edges.is_empty(), "unmeasured layout must be empty so the node stays inert")
	else:
		_check(not boxes.is_empty(), "measured layout has room boxes")
		_check(not real_edges.is_empty(), "measured layout has door edges")
		var all_doors_open: Dictionary = {}
		var all_doors_closed: Dictionary = {}
		for e in real_edges:
			var a := String(e.get("a", ""))
			var b := String(e.get("b", ""))
			_check(boxes.has(a) and boxes.has(b), "edge %s-%s names rooms that have boxes" % [a, b])
			var door := String(e.get("door", ""))
			if door != "":
				all_doors_open[door] = true
				all_doors_closed[door] = false
				if e.has("at"):
					var at: Vector3 = e["at"]
					var ba: AABB = (boxes.get(a, AABB())) as AABB
					var bb: AABB = (boxes.get(b, AABB())) as AABB
					_check(ba.grow(0.75).has_point(at) and bb.grow(0.75).has_point(at),
						"door %s must sit between rooms %s and %s" % [door, a, b])
		for room in boxes.keys():
			var box: AABB = boxes[room]
			_check(box.size.x > 0.0 and box.size.y > 0.0 and box.size.z > 0.0, "room %s box must not be empty" % [room])
		# With every door open nothing is hidden from the living room: the whole house is one piece from there.
		if not boxes.is_empty():
			_check(boxes.has(LIVING_ROOM), "measured layout must name its living room %s" % [LIVING_ROOM])
			var all_reached: Dictionary = RV.reachable([LIVING_ROOM], real_edges, all_doors_open)
			_check(all_reached.size() == boxes.size(), "with all doors open nothing may be hidden from %s" % [LIVING_ROOM])
			# With every door closed, any player/Guest pair is still visible (the player's room is never hidden).
			for p in boxes.keys():
				for g in boxes.keys():
					var seen_real: Dictionary = RV.reachable([p, g], real_edges, all_doors_closed)
					_check(seen_real.has(p) and seen_real.has(g), "real layout: %s and %s visible with doors closed" % [p, g])
			# A closed door hides the far room, unless another open route from the near room still reaches it.
			for cd_edge in real_edges:
				var cd_door := String(cd_edge.get("door", ""))
				if cd_door == "":
					continue
				var cd_near := String(cd_edge["a"])
				var cd_far := String(cd_edge["b"])
				var cd_others: Array = []
				for cd_o in real_edges:
					if cd_o != cd_edge:
						cd_others.append(cd_o)
				var cd_alt: Dictionary = RV.reachable([cd_near], cd_others, all_doors_open)
				var cd_state: Dictionary = all_doors_open.duplicate()
				cd_state[cd_door] = false
				var cd_seen: Dictionary = RV.reachable([cd_near], real_edges, cd_state)
				if not cd_alt.has(cd_far):
					_check(not cd_seen.has(cd_far), "closed door %s must hide %s from %s" % [cd_door, cd_far, cd_near])

	print("room_visibility_test: pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
