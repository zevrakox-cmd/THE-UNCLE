extends Node
## Small smoke test (no gameplay): menus build, settings tabs fill, house scene loads, gun/gore/rain/stealth HUD instantiate.
func _ready() -> void:
	var ok := true
	var menu: Control = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	add_child(menu)
	for i in 10: await get_tree().process_frame
	print("SMOKE main menu buttons: ", menu.find_children("Btn_*", "Button", true, false).size(), " (expect 5)")
	var st: Control = (load("res://scripts/ui/settings_menu.gd") as GDScript).new()
	add_child(st)
	st.call("show_menu")
	for t in 5:
		st.call("_select_tab", t)
		await get_tree().process_frame
		print("SMOKE settings tab ", t, " rows: ", st.get("_content").get_child_count())
	menu.queue_free()
	st.queue_free()
	var house: Node = (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	add_child(house)
	for i in 30: await get_tree().process_frame
	var player = house.find_child("Player", true, false)
	var sqd = house.find_child("StoryQuestDirector", true, false)
	print("SMOKE house player=", player != null, " director=", sqd != null)
	var Gore := preload("res://scripts/fx/gore_fx.gd")
	Gore.floor_splat(house, Vector3(0, 0.5, 3), 1.0)
	Gore.burst(house, Vector3(0, 1, 3), Vector3.UP, 10)
	Gore.screen_splatter(house, 0.2)
	sqd._place_story_gore()
	sqd._start_rain()
	var gs = (load("res://scripts/player/gun_system.gd") as GDScript).new()
	player.add_child(gs)
	gs.call("setup", player)
	gs.call("_fire")
	print("SMOKE gun ammo after one shot: ", gs.get("ammo"), " (expect 1); world model: ", sqd.shotgun_world_mesh != null, " cellar lid: ", sqd.cellar_lid_body != null)
	for i in 20: await get_tree().process_frame
	print("SMOKE done")
	get_tree().quit()
