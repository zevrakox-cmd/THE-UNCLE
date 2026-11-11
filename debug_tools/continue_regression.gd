extends Node
## Save fixture -> real main-menu Continue -> reconstructed story.
## Run only through run_godot_check.py, which backs up/restores actual slots.
const Saves := preload("res://scripts/systems/save_manager.gd")
var failures := 0

func _ready() -> void:
	Game.selected_difficulty = "practice"
	Game.play_intro = false
	var house := (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(house)
	await get_tree().create_timer(3.0).timeout
	get_tree().current_scene = house
	var director := house.get_node("StoryQuestDirector")
	director.set("current_stage", 7)
	director.call("_trigger_kitchen_hunger")
	director.call("_on_fridge_open")
	await get_tree().create_timer(8.0).timeout
	var data := Saves.build_save_dict()
	Saves.ensure_save_dir()
	check(Saves.write_atomic_json(Saves.slot_path(0), data), "fixture written atomically")
	get_tree().current_scene = null
	house.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	await get_tree().create_timer(1.5).timeout
	var button := menu.find_child("Btn_continue",true,false) as Button
	check(button != null and not button.disabled, "actual Continue button is enabled")
	if button == null or button.disabled:
		get_tree().quit(1)
		return
	button.pressed.emit()
	var restored := false
	for attempt in 120:
		await get_tree().create_timer(.25).timeout
		var scene := get_tree().current_scene
		if scene != null and scene.scene_file_path.ends_with("house.tscn"):
			director = scene.get_node_or_null("StoryQuestDirector")
			if director != null and director.has_meta("restore_finished"):
				restored = true
				break
	check(restored, "Continue loads and restores a fresh house")
	if restored:
		check(int(director.get("current_stage")) == 8, "saved kitchen objective restored")
		check((director.get("food_pickup_interactable") as Node).get_meta("enabled"), "next real interaction restored")
		check(get_tree().current_scene.get_node_or_null("IntroSequence") == null, "Continue does not replay arrival")
		check(Game.pending_load_slot == -1, "pending load consumed exactly once")
		check(Game.selected_difficulty == "practice", "saved difficulty restored")
		get_tree().current_scene.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("[CONTINUE] FINISHED failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)

func check(ok: bool, message: String) -> void:
	print("[CONTINUE] ", "PASS " if ok else "FAIL ", message)
	if not ok: failures += 1
