extends Node
## External QA entrypoint; excluded from the actual distributed PCK.
const OUT := "G:/Games For Playstore/the-uncle/evidence/codex_2026_11_11/release_qa/"
var failures := 0
var root: Window:
	get: return get_tree().root
var current_scene: Node:
	get: return get_tree().current_scene

func create_timer(seconds: float) -> SceneTreeTimer:
	return get_tree().create_timer(seconds)
func change_scene_to_file(path: String) -> Error:
	return get_tree().change_scene_to_file(path)
func quit(code: int = 0) -> void:
	get_tree().quit(code)

class FrameSampler extends Node:
	var stages: Dictionary = {}
	var last_usec := 0
	func _ready() -> void:
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),true)
	func _process(_delta: float) -> void:
		var now := Time.get_ticks_usec()
		if last_usec > 0:
			var scene := get_tree().current_scene
			var label: String = String(scene.name) if scene != null else "startup"
			if scene != null:
				var director := scene.get_node_or_null("StoryQuestDirector")
				if director != null: label += ":"+str(director.get("current_stage"))
			if not stages.has(label): stages[label] = []
			stages[label].append(float(now-last_usec)/1000.0)
		last_usec = now
	func _exit_tree() -> void:
		var rows: Array = []
		for label: String in stages:
			var values: Array = stages[label]
			values.sort()
			var total := 0.0
			for value: float in values: total += value
			rows.append({"stage":label,"frames":values.size(),"mean_wall_ms":total/values.size(),"p50_wall_ms":values[int(values.size()*.5)],"p95_wall_ms":values[mini(values.size()-1,int(values.size()*.95))],"max_wall_ms":values[-1]})
		FileAccess.open(OUT+"release_frame_times.json",FileAccess.WRITE).store_string(JSON.stringify({"viewport":str(get_viewport().size),"vsync_disabled_for_qa":true,"rows":rows},"  "))

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	check(not OS.is_debug_build(),"actual release-template executable")
	check(OS.has_feature("review"),"Windows Review feature comes from exported project")
	check(FileAccess.file_exists("res://project.binary"),"binary project settings loaded from PCK")
	check(not FileAccess.file_exists("res://debug_tools/c1_harness.gd"),"route harness excluded from distributed pack")
	check(not FileAccess.file_exists("res://.mcp.json"),"local server configuration excluded")
	check(not ProjectSettings.has_setting("autoload/_mcp_game_helper"),"Godot AI export plugin strips helper autoload")
	check(root.get_node_or_null("Mod_template") == null,"example mod excluded")
	var perf := root.get_node_or_null("Perf")
	check(perf != null and not perf.is_processing(),"release telemetry is disabled by default")
	for file: String in ["data/i18n_ur.json","data/voice_envelopes.json","data/voice_processing_manifest.json"]:
		check(JSON.parse_string(FileAccess.get_file_as_string("res://"+file)) != null,"packaged JSON "+file)
	for file: String in ["assets/ui/fonts/IMFellEnglishSC-OFL.txt","assets/ui/fonts/Inter-OFL.txt","assets/ui/fonts/NotoNastaliqUrdu-OFL.txt","assets/ui/fonts/NotoNaskhArabic-OFL.txt","assets/licenses/GODOT_LICENSE.txt","assets/licenses/THIRD_PARTY_NOTICES.txt","assets/animations/psx_library/LICENSE.txt"]:
		check(FileAccess.file_exists("res://"+file),"packaged notice "+file.get_file())
	var manifest: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/voice_processing_manifest.json"))
	var voices := 0
	for item: Dictionary in manifest:
		var stream := load("res://"+String(item.processed).replace("\\","/")) as AudioStream
		if stream != null and stream.get_length() > .2: voices += 1
	check(voices == 76,"all 76 processed English/Urdu streams load from release pack")
	var sedan := (load("res://assets/models/vehicles/arrival_sedan/arrival_sedan.glb") as PackedScene).instantiate()
	check(sedan.has_node("Interior") and sedan.has_node("LDoor"),"final sedan cabin and hinge load in release")
	sedan.free()
	var id := ResourceUID.text_to_id("uid://bhfkshffh5qdv")
	check(ResourceUID.has_id(id) and ResourceUID.get_id_path(id) == "res://default_bus_layout.tres","preserved default-bus UID resolves inside pack")
	if failures > 0:
		quit(1)
		return
	if "ending" in OS.get_cmdline_user_args():
		var fixture := load("G:/Games For Playstore/the-uncle/debug_tools/ending_regression.gd") as GDScript
		root.add_child(fixture.new())
		return
	for mode: String in ["cold-create","cold-continue"]:
		if mode in OS.get_cmdline_user_args():
			var fixture := load("G:/Games For Playstore/the-uncle/debug_tools/release_cold_save.gd") as GDScript
			var node := fixture.new() as Node
			node.set_meta("mode",mode)
			root.add_child(node)
			return
	if "full" in OS.get_cmdline_user_args():
		root.add_child(FrameSampler.new())
		var script := load(OUT+"full_route.gd") as GDScript
		var driver := script.new() as Node
		root.add_child(driver)
		return
	# Exercise the real startup scene and every first-run page, then menu.
	var a11y := root.get_node("A11y")
	a11y.set("first_run_done",false)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	var setup: Node
	for attempt in 160:
		await create_timer(.1).timeout
		if current_scene != null and current_scene.scene_file_path.ends_with("first_run.tscn"):
			setup = current_scene
			break
	check(setup != null,"real studio splash transitions to first-run wizard")
	if setup != null:
		for page in 5:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OUT+"release_onboarding_%s_%d.png" % ["ur" if "ur" in OS.get_cmdline_user_args() else "en",page])
			var chosen: Button
			for node in setup.find_children("*","Button",true,false):
				var button := node as Button
				if button.is_visible_in_tree() and not button.is_queued_for_deletion():
					chosen = button
					break
			if page < 3 and "ur" in OS.get_cmdline_user_args():
				for node in setup.find_children("*","Button",true,false):
					var button := node as Button
					if button.is_visible_in_tree() and not button.is_queued_for_deletion() and button.text == "اردو": chosen = button
			check(chosen != null,"real first-run page %d has reachable action" % page)
			if chosen != null: chosen.pressed.emit()
			await create_timer(.3).timeout
	await create_timer(1.0).timeout
	check(current_scene != null and current_scene.scene_file_path.ends_with("main_menu.tscn"),"onboarding completes into actual main menu")
	if current_scene != null:
		check(current_scene.find_child("Btn_new_game",true,false) != null,"release menu exposes New Game")
		current_scene.call("_on_credits")
		await create_timer(.3).timeout
		var attribution := false
		for node in current_scene.find_children("*","Label",true,false):
			if String(node.get("text")).contains("Doctor_sci3nce"): attribution = true
		check(attribution,"release credits contain identified weapon artist")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+"release_boot_credits_%s.png" % ["ur" if "ur" in OS.get_cmdline_user_args() else "en"])
	FileAccess.open(OUT+"package_checks.json",FileAccess.WRITE).store_string(JSON.stringify({"failures":failures,"executable":OS.get_executable_path(),"version":Engine.get_version_info()},"  "))
	print("[RELEASE-QA] FINISHED failures=",failures)
	quit(0 if failures == 0 else 1)

func check(ok: bool,label: String) -> void:
	print("[RELEASE-QA] ","PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
