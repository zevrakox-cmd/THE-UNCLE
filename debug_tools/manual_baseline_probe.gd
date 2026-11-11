extends Node
const OUT := "res://evidence/manual_feedback_2026_11_11/"
var failures := 0

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	Game.selected_difficulty = "practice"
	Game.play_intro = false
	var house := (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(house)
	get_tree().current_scene = house
	await get_tree().create_timer(4).timeout
	var hm := house.get_node("HouseModel")
	var rows: Array = []
	for mi: MeshInstance3D in hm.find_children("*","MeshInstance3D",true,false):
		if mi.mesh == null: continue
		var materials: Array = []
		for index in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(index)
			var item := {"surface":index,"name":mat.resource_name if mat != null else "null"}
			if mat is BaseMaterial3D:
				var base := mat as BaseMaterial3D
				item.merge({"alpha":base.albedo_color.a,"cull":base.cull_mode,"transparency":base.transparency,"texture":base.albedo_texture.resource_path if base.albedo_texture != null else "","emission":base.emission_enabled})
			elif mat is ShaderMaterial:
				item["shader"] = (mat as ShaderMaterial).shader.resource_path
			materials.append(item)
		var box := mi.global_transform*mi.get_aabb()
		rows.append({"node":str(hm.get_path_to(mi)),"pos":str(mi.global_position),"center":str(box.get_center()),"bounds":str(box),"size":str(box.size),"layers":mi.layers,"visible":mi.is_visible_in_tree(),"determinant":mi.global_basis.determinant(),"surfaces":materials})
	var lights: Array = []
	for node: Light3D in house.find_children("*","Light3D",true,false):
		lights.append({"name":str(house.get_path_to(node)),"type":node.get_class(),"pos":str(node.global_position),"energy":node.light_energy,"visible":node.is_visible_in_tree(),"shadows":node.shadow_enabled})
	var envs: Array = []
	for node: WorldEnvironment in house.find_children("*","WorldEnvironment",true,false):
		var e := node.environment
		if e != null: envs.append({"path":str(node.get_path()),"ambient_energy":e.ambient_light_energy,"ambient_color":str(e.ambient_light_color),"ambient_source":e.ambient_light_source,"reflected_source":e.reflected_light_source,"exposure":e.tonemap_exposure})
	FileAccess.open(OUT+"house_inventory.json",FileAccess.WRITE).store_string(JSON.stringify({"meshes":rows,"lights":lights,"environments":envs},"  "))
	check(Game.is_authored_story_active(),"real house registers authored story ownership")
	Game.set("_distance_walked_total",1200.0)
	Game.set("_stillness_continuous_time",10000.0)
	Game.set("_flashlight_on_continuous_time",10000.0)
	for method: String in ["_tick_walk_distance","_tick_watcher_stillness","_tick_flashlight_on","_tick_specialized_endings"]:
		Game.call(method,1.0)
	for method: String in ["trigger_variation_walk","trigger_variation_wait","trigger_variation_light","trigger_variation_watcher","trigger_variation_list","_trigger_specialized_walk","_trigger_specialized_voice","_trigger_specialized_breath","_trigger_specialized_light","_trigger_specialized_stillness"]:
		Game.call(method)
		check(not bool(Game.get("_ending_queued")) and not bool(Game.get("_note_open")),"legacy dispatch blocked: "+method)
	Game.queue_special_ending("AA","unwanted","unwanted")
	Game.queue_ending("A","unwanted")
	Game.show_ending("unwanted","unwanted")
	check(not bool(Game.get("_ending_queued")) and not bool(Game.get("_ending_card_open")) and not bool(Game.get("_note_open")),"all public legacy ending entries reject authored run")
	check(not Game.replay_ending_cinematic("AA") and not Game.dispatch_specialized_endings_at_morning(),"legacy cinematics and morning dispatch reject authored run")
	Game.call("_process",600.0)
	check(not bool(Game.get("_ending_queued")) and not bool(Game.get("_variation_aa_fired")),"extended legacy elapsed/distance fixture cannot interrupt story")
	var d := house.get_node("StoryQuestDirector")
	d.call("_trigger_game_completion_ending")
	check(bool(d.get("game_ended")) and Game.is_ui_open(),"intended story completion still owns terminal UI")
	get_tree().current_scene = null
	house.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("[MANUAL-BASELINE] FINISHED failures=",failures," inventory_meshes=",rows.size())
	get_tree().quit(0 if failures == 0 else 1)

func check(ok: bool,label: String) -> void:
	print("[MANUAL-BASELINE] ","PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
