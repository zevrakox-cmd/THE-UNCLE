extends Node
## Isolated real terminal-panel fixture; no claim of full story progression.
const OUT := "G:/Games For Playstore/the-uncle/evidence/codex_2026_11_11/"
var failures := 0

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	for lang: String in ["en","ur"]:
		A11y.ui_language = lang
		Game.selected_difficulty = "practice"
		Game.play_intro = false
		if get_tree().current_scene != null and get_tree().current_scene != self:
			get_tree().current_scene.queue_free()
			get_tree().current_scene = null
			await get_tree().process_frame
		var house := (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
		get_tree().root.add_child(house)
		get_tree().current_scene = house
		await get_tree().create_timer(4).timeout
		var d := house.get_node("StoryQuestDirector")
		var player := house.get_node("Player")
		check(not bool(Game.get("_story_ending_active")) and bool((Game.get("_ui") as CanvasLayer).visible),"new player restores gameplay HUD ownership")
		d.call("_start_stealth_horror_survival")
		d.call("show_subtitle","Aarav","The gate is open.",10)
		d.call("_trigger_game_completion_ending")
		await get_tree().create_timer(1.8).timeout
		check(bool(d.get("game_ended")) and Game.is_ui_open(),"real ending is terminal input owner")
		check(not (Game.get("_ui") as CanvasLayer).visible,"global stamina and gameplay canvas hidden")
		check(not (d.get("_subtitle_container") as Control).is_visible_in_tree() and not (d.get("_obj_container") as Control).is_visible_in_tree(),"story caption and objective hidden")
		var layers_hidden := true
		for layer: CanvasLayer in player.find_children("*","CanvasLayer",true,false):
			layers_hidden = layers_hidden and not layer.visible
		check(layers_hidden,"player exposure/ammo/feedback canvas layers hidden")
		var esc := InputEventAction.new()
		esc.action = "ui_cancel"
		esc.pressed = true
		Game.call("_unhandled_input",esc)
		check(not get_tree().paused and not bool(Game.get("_is_paused")),"Escape cannot open an invisible pause over ending")
		var panel := d.get("_end_screen") as Control
		var labels := panel.find_children("*","Label",true,false)
		if lang == "ur":
			check(not String(labels[2].get("text")).contains("Aarav cut"),"Urdu epilogue resolves the full translation key")
		var button := panel.find_children("*","Button",true,false)[0] as Button
		check(button.has_focus(),"terminal action receives keyboard focus")
		for size: Vector2i in [Vector2i(1280,720),Vector2i(800,450)]:
			get_window().size = size
			get_window().content_scale_size = size
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var bounds := Rect2(Vector2.ZERO,get_viewport().get_visible_rect().size)
			var fits := bounds.encloses(button.get_global_rect())
			for label: Label in panel.find_children("*","Label",true,false):
				fits = fits and bounds.encloses(label.get_global_rect())
			check(fits,"ending text/action fit %s %s" % [lang,str(size)])
			get_viewport().get_texture().get_image().save_png(OUT+"ending_%s_%d.png" % [lang,size.x])
		button.pressed.emit()
		await get_tree().create_timer(1).timeout
		check(get_tree().current_scene.scene_file_path.ends_with("main_menu.tscn"),"actual ending action returns to menu")
		Game.reset_run()
	print("[ENDING-UI] FINISHED failures=",failures)
	get_tree().quit(0 if failures == 0 else 1)

func check(ok: bool,label: String) -> void:
	print("[ENDING-UI] ","PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
