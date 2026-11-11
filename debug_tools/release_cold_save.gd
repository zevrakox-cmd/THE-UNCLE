extends Node
## Two separate executable runs; fixture JSON persists outside the user slots.
const Saves := preload("res://scripts/systems/save_manager.gd")
const OUT := "G:/Games For Playstore/the-uncle/evidence/codex_2026_11_11/release_qa/"
var failures := 0

func _ready() -> void:
	if get_meta("mode") == "cold-create":
		await create_fixture()
	else:
		await cold_continue()
	print("[RELEASE-COLD-SAVE] FINISHED failures=",failures)
	get_tree().quit(0 if failures == 0 else 1)

func create_fixture() -> void:
	Game.selected_difficulty = "practice"
	Game.play_intro = false
	var house := (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(house)
	await get_tree().create_timer(4).timeout
	get_tree().current_scene = house
	var director := house.get_node("StoryQuestDirector")
	var player := house.get_node("Player") as Node3D
	player.position = Vector3(7.3,.65,-9.4) # controlled fixture only
	director.set("current_stage",7)
	director.call("_trigger_kitchen_hunger")
	director.call("_on_fridge_open")
	await get_tree().create_timer(8).timeout
	var data := Saves.build_save_dict()
	check(int((data.get("story",{}) as Dictionary).get("stage",-1)) == 8,"first process captures actual kitchen stage")
	check(Saves.write_atomic_json(OUT+"cold_save.json",data),"first process writes durable fixture JSON")
	get_tree().current_scene = null
	house.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

func cold_continue() -> void:
	check(get_tree().current_scene.get_node_or_null("StoryQuestDirector") == null,"second process starts without prior house/director")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUT+"cold_save.json"))
	Saves.ensure_save_dir()
	check(Saves.write_atomic_json(Saves.slot_path(0),data),"second process installs fixture into backed-up test slot")
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	await get_tree().create_timer(1.2).timeout
	var menu := get_tree().current_scene
	var button := menu.find_child("Btn_continue",true,false) as Button
	check(button != null and not button.disabled,"fresh executable Continue button recognizes save")
	if button == null or button.disabled: return
	button.pressed.emit()
	var restored := false
	for attempt in 160:
		await get_tree().create_timer(.25).timeout
		var scene := get_tree().current_scene
		if scene != null and scene.scene_file_path.ends_with("house.tscn"):
			var director := scene.get_node_or_null("StoryQuestDirector")
			if director != null and director.has_meta("restore_finished"):
				restored = true
				break
	check(restored,"second executable reconstructs house and story checkpoint")
	if not restored: return
	var house := get_tree().current_scene
	var director := house.get_node("StoryQuestDirector")
	check(int(director.get("current_stage")) == 8,"cold Continue restores objective stage")
	var food := director.get("food_pickup_interactable") as Node
	check(bool(food.get_meta("enabled")),"next interaction is enabled after reconstruction")
	check(house.get_node_or_null("IntroSequence") == null,"cold Continue skips arrival")
	check(Game.pending_load_slot == -1 and Game.selected_difficulty == "practice","pending restore consumed and saved difficulty applied")
	food.call("interact")
	await get_tree().create_timer(.3).timeout
	var oven := director.get("oven_interactable") as Node
	check(bool(director.get("_has_food_container")) and bool(oven.get_meta("enabled")),"restored food callback enables the actual oven")
	oven.call("interact")
	check(int(director.get("current_stage")) == 9,"restored production interaction advances next objective")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT+"release_cold_continue.png")
	get_tree().current_scene = null
	house.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

func check(ok: bool,label: String) -> void:
	print("[RELEASE-COLD-SAVE] ","PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
