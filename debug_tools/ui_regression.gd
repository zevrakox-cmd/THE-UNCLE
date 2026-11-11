extends Node
const GFX := preload("res://scripts/systems/graphics_settings.gd")
const Saves := preload("res://scripts/systems/save_manager.gd")
const OUT := "res://evidence/codex_2026_11_11/"
var failures := 0

func _ready() -> void:
	A11y.ui_language = "en"
	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as Control
	get_tree().root.add_child.call_deferred(menu)
	await get_tree().create_timer(1.5).timeout
	var valid_save := Saves.read_slot(0) is Dictionary
	check((menu.find_child("Btn_continue",true,false) as Button).disabled == not valid_save, "Continue availability matches readable save")
	var settings_button := menu.find_child("Btn_settings", true, false) as Button
	settings_button.grab_focus()
	settings_button.pressed.emit()
	await settle()
	var settings := menu.get("_settings") as Control
	check(settings.visible, "settings opens from real menu button")
	for i in 18:
		var focus := get_viewport().gui_get_focus_owner()
		check(focus != null and settings.is_ancestor_of(focus), "keyboard focus remains inside settings %d" % i)
		if focus != null:
			var next := focus.find_next_valid_focus()
			if next: next.grab_focus()
	for resolution: Vector2i in [Vector2i(1280,720), Vector2i(800,600)]:
		get_tree().root.size = resolution
		get_tree().root.content_scale_size = resolution
		await settle()
		for lang: String in ["en", "ur"]:
			settings.call("_put", A11y, "ui_language", lang)
			await settle()
			for tab in 6:
				settings.call("_select_tab", tab)
				await settle()
				var panel := settings.get("_panel") as Control
				var rect := panel.get_global_rect()
				var screen := get_viewport().get_visible_rect()
				check(screen.encloses(rect), "%s %s tab %d panel fits viewport" % [lang,str(resolution),tab])
				await shot("ui_%s_%dx%d_tab%d" % [lang,resolution.x,resolution.y,tab])
		settings.call("close_menu")
		await settle()
		check(menu.get("_menu_language") == "ur", "menu refreshes immediately after Urdu settings")
		check(menu.find_children("Btn_new_game", "Button", true, false).size() == 1, "language refresh leaves one menu column")
		for control: Control in (menu.get("_column") as Control).get_children():
			check(get_viewport().get_visible_rect().encloses(control.get_global_rect()), "menu action fits " + control.name)
		await shot("menu_ur_%dx%d" % [resolution.x,resolution.y])
		(menu.find_child("Btn_settings",true,false) as Button).pressed.emit()
		await settle()
	GFX.d["shadows"] = 0
	settings.call("_on_reset")
	check(int(GFX.d.shadows) == int(GFX._defaults().shadows), "reset includes graphics settings")
	check(A11y.ui_language == "en", "reset restores English UI")
	A11y.remap_action("throw", KEY_T)
	A11y.remap_action("drop", KEY_H)
	check(A11y.remapped_keys.throw == KEY_T and A11y.remapped_keys.drop == KEY_H, "throw and drop can be rebound")
	A11y.reset_remappings()
	check(A11y.remapped_keys.throw == KEY_Q and A11y.remapped_keys.drop == KEY_G, "reset restores Q throw and G drop")
	settings.call("close_menu")
	menu.queue_free()
	await settle()
	print("[UI-TEST] FINISHED failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)

func settle() -> void:
	for frame in 6: await get_tree().process_frame

func shot(stem: String) -> void:
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OUT + stem + ".png")

func check(ok: bool, message: String) -> void:
	print("[UI-TEST] ", "PASS " if ok else "FAIL ", message)
	if not ok: failures += 1
