class_name ChillaTouch
extends Interactable

## [P2-05] Touch point on one diya (snuff) or one knotted thread (cut). chilla_mechanic.gd adds one under each Diya or
## Knot, so it moves with the prop. Layer 8 only (the base class), not solid, so it never blocks a body or a sight ray.
## interact() goes through the mechanic, which spends a use and makes the noise. Once the target is used the touch point
## stops answering, and the lamp going dark or the thread falling is the only cue (no flash, no shake).

var target: Node3D = null
var mechanic: Node = null
var kind: StringName = &"snuff"
var room: StringName = &""


func _ready() -> void:
	solid = false
	super._ready()
	add_to_group("chilla_touch")


## Called by chilla_mechanic.gd right after add_child. Sets the prompt and a small collider at the target's origin.
func setup(target_node: Node3D, mech: Node, touch_kind: StringName, room_id: StringName) -> void:
	target = target_node
	mechanic = mech
	kind = touch_kind
	room = room_id
	# English source string; localisation keys are a follow-up (see the report).
	prompt = "Snuff the diya" if kind == &"snuff" else "Cut the thread"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.06, 0.06, 0.06)
	shape.shape = box
	add_child(shape)


func can_interact() -> bool:
	if not enabled or target == null or not is_instance_valid(target) or mechanic == null:
		return false
	if not bool(mechanic.call("can_spend")):
		return false
	return _still_intact()


func interact() -> void:
	if not can_interact():
		return
	var method := "snuff" if kind == &"snuff" else "cut"
	mechanic.call("use", kind, room, global_position, Callable(target, method))


func _still_intact() -> bool:
	if kind == &"snuff":
		return bool(target.get("lit"))
	return not bool(target.get("is_cut"))
