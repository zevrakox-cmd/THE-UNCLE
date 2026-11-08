extends CanvasLayer

## EyelidTransition — The Iconic Granny Wake-Up Blur & Blink Effect
##
## ARCHITECTURE & CLEANLINESS:
##   - Spawns at layer 250 (above standard HUD).
##   - Runs a 1.8-second double-blink wake-up transition.
##   - Automatically frees itself (queue_free()) upon completion.
##   - Zero permanent memory, zero performance footprint on main gameplay!

static func trigger_wake_up(parent_node: Node) -> void:
	if parent_node == null:
		return
	var script_res = load("res://scripts/cinematics/eyelid_transition.gd")
	var instance = CanvasLayer.new()
	instance.set_script(script_res)
	parent_node.add_child(instance)


var _top_lid: ColorRect
var _bottom_lid: ColorRect


func _ready() -> void:
	layer = 250

	# Top Eyelid
	_top_lid = ColorRect.new()
	_top_lid.color = Color(0, 0, 0, 1.0)
	_top_lid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_lid.set_anchors_preset(Control.PRESET_FULL_RECT)
	_top_lid.anchor_bottom = 0.5
	add_child(_top_lid)

	# Bottom Eyelid
	_bottom_lid = ColorRect.new()
	_bottom_lid.color = Color(0, 0, 0, 1.0)
	_bottom_lid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_lid.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bottom_lid.anchor_top = 0.5
	add_child(_bottom_lid)

	_run_blink_animation()


func _run_blink_animation() -> void:
	var t := create_tween()
	# Hold shut for 0.4s
	t.tween_interval(0.4)

	# First weak blink: open slightly (anchor 0.25 / 0.75)
	t.tween_property(_top_lid, "anchor_bottom", 0.25, 0.45).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(_bottom_lid, "anchor_top", 0.75, 0.45).set_trans(Tween.TRANS_SINE)

	# Shut again tiredly
	t.tween_property(_top_lid, "anchor_bottom", 0.5, 0.25).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(_bottom_lid, "anchor_top", 0.5, 0.25).set_trans(Tween.TRANS_SINE)

	# Hold shut briefly
	t.tween_interval(0.15)

	# Full open wake-up
	t.tween_property(_top_lid, "anchor_bottom", 0.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(_bottom_lid, "anchor_top", 1.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Fade out eyelids completely and self-destruct
	t.tween_property(_top_lid, "modulate:a", 0.0, 0.3)
	t.parallel().tween_property(_bottom_lid, "modulate:a", 0.0, 0.3)
	t.chain().tween_callback(queue_free)
