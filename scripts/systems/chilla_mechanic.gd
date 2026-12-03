extends Node
## [P2-05] Chilla mechanic. Snuffing a diya or cutting a knot (chilla_dressing.gd) is a noise the Guest hears through
## Game.emit_noise, and it dulls the Guest's sight and hearing in the room where it happened for DULL_SECONDS. Each use
## spends one of USES_PER_NIGHT. The Guest reads the dulling through one call, senses_mult(at), from guest_ai.gd; with no
## mechanic in the tree that is 1.0, so nothing changes until attach_to_house() runs.
## Phone path: the countdown runs in _process only while some room is dulled, and nothing is built per frame.
## Reduce Motion / Reduce Flashing: no shake and no flash. The lamp going dark, or the thread falling, is the cue.
##   ChillaMechanic.attach_to_house(house_root)   # once, after ChillaDressing.attach(house_root)

signal used(kind: StringName, room: StringName, uses_left: int)
signal dull_changed(room: StringName, active: bool)

const GROUP := "chilla_mechanic"
const NODE_NAME := "ChillaMechanic"
const SELF_PATH := "res://scripts/systems/chilla_mechanic.gd"
const TOUCH_PATH := "res://scripts/interactables/chilla_touch.gd"
const DRESSING_NAME := "ChillaDressing"
const DRESSING_READY_META := "setup_done"
const TOUCH_DONE_META := "chilla_touch_done"
const USES_PER_NIGHT := 3
const DULL_SECONDS := 90.0
const SENSE_MULT := 0.6
const SNUFF_LOUDNESS := 0.8
const CUT_LOUDNESS := 0.7
const ROOMS: Array[StringName] = [&"kitchen", &"hall", &"upstairs", &"bedroom", &"bathroom", &"cellar"]

var uses_left: int = USES_PER_NIGHT
var _dull: Dictionary = {}          # room id (String) -> seconds left
var _pending: Node = null           # the ChillaDressing node, until its lamps and knots exist


## Adds one mechanic under house_root, once. Touch points are added when the dressing reports setup_done.
static func attach_to_house(house_root: Node) -> Node:
	if house_root == null:
		return null
	var existing := house_root.get_node_or_null(NODE_NAME)
	if existing != null:
		return existing
	var m := (load(SELF_PATH) as GDScript).new() as Node
	m.name = NODE_NAME
	house_root.add_child(m)
	return m


## Room id for a house-space point. Same thresholds as ambience_beds.gd _current_room; x > 200 is the captive house,
## which has no dressing, so it returns "" and no dulling applies there.
static func room_of(p: Vector3) -> String:
	if p.x > 200.0:
		return ""
	if p.y < -1.0:
		return "cellar"
	if p.y >= 2.2:
		if p.x < 3.5 and p.z < -8.0:
			return "bathroom"
		if p.z >= -5.2:
			return "bedroom"
		if p.z > -8.5:
			return "hall"
		return "upstairs"
	if p.z < -8.5:
		return "kitchen"
	return "hall"


func _ready() -> void:
	add_to_group(GROUP)
	var parent := get_parent()
	if parent != null:
		_pending = parent.get_node_or_null(DRESSING_NAME)
	set_process(_pending != null)


func _process(delta: float) -> void:
	if _pending != null:
		if not is_instance_valid(_pending):
			_pending = null
		elif _pending.has_meta(DRESSING_READY_META):
			_attach_touches(_pending)
			_pending = null
	tick(delta)


## Counts every dulled room down. Public so a test (or a paused-safe caller) can step it.
func tick(dt: float) -> void:
	for room in _dull.keys():
		var left: float = float(_dull[room]) - dt
		if left <= 0.0:
			_dull.erase(room)
			dull_changed.emit(StringName(room), false)
		else:
			_dull[room] = left
	if _dull.is_empty() and _pending == null:
		set_process(false)


## Sight and hearing multiplier for a Guest standing at `at`: SENSE_MULT in a dulled room, else 1.0.
func senses_mult(at: Vector3) -> float:
	if _dull.is_empty():
		return 1.0
	var room := room_of(at)
	if room.is_empty():
		return 1.0
	return SENSE_MULT if _dull.has(room) else 1.0


func is_dulled(room: StringName) -> bool:
	return _dull.has(String(room))


func can_spend() -> bool:
	return uses_left > 0


## Runs `action` (Diya.snuff or Knot.cut, which return true once). A refused action spends nothing. On success:
## the Guest hears the noise first, then the room is dulled, so the snuff sound is not dulled by its own effect.
## Repeat uses in a dulled room refresh the timer; they do not stack.
func use(kind: StringName, room: StringName, pos: Vector3, action: Callable) -> bool:
	if not can_spend() or String(room).is_empty():
		return false
	if not bool(action.call()):
		return false
	uses_left -= 1
	var loud := SNUFF_LOUDNESS if kind == &"snuff" else CUT_LOUDNESS
	var game := get_node_or_null("/root/Game")
	if game != null and game.has_method("emit_noise"):
		game.call("emit_noise", pos, loud)
	var was_dull := is_dulled(room)
	_dull[String(room)] = DULL_SECONDS
	if not was_dull:
		dull_changed.emit(room, true)
	set_process(true)
	used.emit(kind, room, uses_left)
	return true


## Called when a new night starts (no night hook exists yet, so the house load does this).
func reset_uses() -> void:
	uses_left = USES_PER_NIGHT


func _attach_touches(dressing: Node) -> void:
	if dressing.has_meta(TOUCH_DONE_META):
		return
	var touch := load(TOUCH_PATH) as GDScript
	for r in ROOMS:
		for d in dressing.call("get_lamps", r):
			_add_touch(d as Node3D, &"snuff", r, touch)
		for k in dressing.call("get_knots", r):
			_add_touch(k as Node3D, &"cut", r, touch)
	dressing.set_meta(TOUCH_DONE_META, true)


func _add_touch(target: Node3D, kind: StringName, room: StringName, touch: GDScript) -> void:
	if target == null:
		return
	var t = touch.new()
	target.add_child(t)
	t.setup(target, self, kind, room)
