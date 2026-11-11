extends Node
## Real-clock regression for the freeze that stopped the authored story in Act 2.
var failures: Array[String] = []

func _ready() -> void:
	var effect: Node = (load("res://scripts/systems/scary_choreographer.gd") as GDScript).new()
	add_child(effect)
	await get_tree().process_frame
	await get_tree().process_frame
	effect.call("trigger_act1_to_act2")
	await get_tree().create_timer(2.5, true, false, true).timeout
	print("[ACT-REGRESSION] state t=", effect.get("_act12_t"), " owned=", effect.get("_freeze_owned"), " scale=", Engine.time_scale, " paused=", get_tree().paused)
	check(is_equal_approx(Engine.time_scale, 1.0), "Act 2 releases zero time scale using wall time")
	check(not effect.call("is_transitioning"), "Act 2 freeze and resume both complete")
	effect.call("trigger_act1_to_act2")
	await get_tree().process_frame
	effect.call("_cancel_transitions")
	check(is_equal_approx(Engine.time_scale, 1.0), "Cancelled freeze restores time scale")
	var story := Node.new()
	add_child(story)
	story.add_to_group("story_director")
	Night.elapsed = Night.night_length_real * 0.15 - 0.001
	Night.running = true
	var before: float = Night.elapsed
	Night.call("_process", 10.0)
	check(is_equal_approx(Night.elapsed, before), "Legacy survival timer cannot advance the authored story")
	Game.call("_on_phase_changed", int(Night.Phase.ACT_2), "ACT 2")
	await get_tree().create_timer(0.15, true, false, true).timeout
	check(is_equal_approx(Engine.time_scale, 1.0), "Legacy phase signal cannot freeze authored story")
	print("[ACT-REGRESSION] FINISHED failures=", failures.size())
	get_tree().quit(0 if failures.is_empty() else 1)

func check(ok: bool, message: String) -> void:
	print("[ACT-REGRESSION] ", "PASS " if ok else "FAIL ", message)
	if not ok:
		failures.append(message)
