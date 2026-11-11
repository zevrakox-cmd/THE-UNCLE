extends Node
## Fixture-based cold scene reload tests, separate from the natural playthrough.
const Saves := preload("res://scripts/systems/save_manager.gd")
const State := preload("res://scripts/systems/story_checkpoint.gd")
var failed := 0
var house: Node
var d: Node

func _ready() -> void:
	Game.set("selected_difficulty", "practice")
	house = (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(house)
	await get_tree().process_frame
	get_tree().current_scene = house
	await settle()
	d = house.get_node("StoryQuestDirector")
	d.set("current_stage", 7)
	d.call("_trigger_kitchen_hunger")
	d.call("_on_fridge_open")
	await get_tree().create_timer(7.0).timeout
	check(State.can_save(d), "kitchen stable state can be saved")
	var data := Saves.build_save_dict()
	await reload(data)
	check(int(d.get("current_stage")) == 8, "kitchen chapter restored")
	check((d.get("food_pickup_interactable") as Node).get_meta("enabled"), "food interaction restored")
	check(not (d.get("fridge_interactable") as Node).get_meta("enabled"), "completed fridge interaction stays completed")
	check((d.get("food_container_mesh") as Node3D).visible, "food prop rebuilt")
	# Build the actual captive world through its existing cellar entry path.
	d.call("_start_stealth_horror_survival")
	d.set("has_cellar_key", true)
	d.call("_on_interact_cellar_door")
	d.call("_on_pickup_bolt_cutters")
	await get_tree().create_timer(6.0).timeout
	var captive: Node = d.get("captive")
	captive.set("active", true) # same state established by the real _open_door interaction
	await captive.call("_start_captive")
	await get_tree().create_timer(7.0).timeout
	captive.call("_pickup", "key")
	captive.call("_use_gate")
	var before: Dictionary = captive.call("capture_state")
	data = Saves.build_save_dict()
	await reload(data)
	captive = d.get("captive")
	check(is_instance_valid(captive), "captive scene rebuilt on reload")
	if is_instance_valid(captive):
		var after: Dictionary = captive.call("capture_state")
		check(int(d.get("current_stage")) == 26, "captive chapter restored")
		check(bool(after.items.key.have) and bool(after.used.key), "carried/applied padlock key retained")
		check(not bool(after.items.cutters.have), "uncollected item stays available")
		check(before.items.key.position == after.items.key.position, "item layout survives reconstruction")
		check(State.unvector(before.gate_pos).distance_to(State.unvector(after.gate_pos)) < 0.01, "gate position survives reconstruction")
		for id: String in captive.get("items"):
			(captive.get("items") as Dictionary)[id].have = true
			(captive.get("used") as Dictionary)[id] = true
		captive.call("_open_gate")
		await get_tree().create_timer(5.0).timeout
		data = Saves.build_save_dict()
		await reload(data)
		captive = d.get("captive")
		check(bool(captive.get("gate_open")) and bool(captive.get("_gate_ready")), "opened gate stays traversable")
		var leaf := (captive.get("gate_prop") as Node).get_node("GateLeaf") as Node3D
		check(absf(leaf.rotation_degrees.y - 100.0) < 0.1, "gate leaf and collider restore open rotation")
	print("[STORY-SAVE-TEST] FINISHED failures=", failed)
	get_tree().quit(0 if failed == 0 else 1)

func reload(data: Dictionary) -> void:
	check(data.has("story"), "snapshot has authoritative story data")
	Game.call("_apply_quickload", data)
	await get_tree().process_frame
	await get_tree().process_frame
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 60000:
		await get_tree().process_frame
		house = get_tree().current_scene
		if house == null:
			continue
		d = house.get_node_or_null("StoryQuestDirector")
		if d != null and bool(d.get_meta("restore_finished", false)):
			return
	check(false, "restore completed within timeout")

func settle() -> void:
	for frame in 25:
		await get_tree().physics_frame

func check(ok: bool, message: String) -> void:
	print("[STORY-SAVE-TEST] ", "PASS " if ok else "FAIL ", message)
	if not ok:
		failed += 1
