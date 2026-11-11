extends Node
func _shot(n: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://evidence/i18n_%s.png" % n))
func _ready() -> void:
	var a = get_node("/root/A11y")
	a.set("ui_language", "ur"); a.set("voice_language", "ur"); a.set("subtitle_language", "ur")
	var I18N = load("res://scripts/systems/i18n.gd")
	print("I18N t=", I18N.t("NEW GAME"), " speaker=", I18N.speaker("Uncle Nadeem"), " voice=", I18N.voice_path("res://assets/audio/voice/uncle_door_greeting.wav"))
	var menu: Control = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	add_child(menu)
	for i in 30: await get_tree().process_frame
	await _shot("menu_ur")
	menu.queue_free()
	var st: Control = (load("res://scripts/ui/settings_menu.gd") as GDScript).new()
	add_child(st); st.call("show_menu"); st.call("_select_tab", 5)
	for i in 5: await get_tree().process_frame
	await _shot("settings_lang_ur")
	st.queue_free()
	for pg in [0, 3, 4]:
		var fr: Control = (load("res://scenes/ui/first_run.tscn") as PackedScene).instantiate()
		add_child(fr)
		for i in 5: await get_tree().process_frame
		fr.call("_show_page", pg)
		for i in 5: await get_tree().process_frame
		await _shot("firstrun_%d" % pg)
		fr.queue_free()
	var house: Node = (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	add_child(house)
	for i in 40: await get_tree().process_frame
	var sqd = house.find_child("StoryQuestDirector", true, false)
	var Game = get_node("/root/Game")
	Game.show_message("Uncle Nadeem stops at the door... \"I can wait, Aarav.\"", 3.0)
	await get_tree().create_timer(0.5).timeout
	print("MESSAGE label size=", Game._message.size, " pos=", Game._message.global_position, " text=", Game._message.text)
	sqd.set_objective("Lock the front door deadbolt.")
	sqd.show_subtitle("Uncle Nadeem", "Coming... one moment, beta. Don't go away.", 4.0)
	sqd._play_voice_line("res://assets/audio/voice/uncle_door_greeting.wav", "Uncle Nadeem", "x", 5.0)
	await get_tree().create_timer(1.2).timeout
	await _shot("hud_ur")
	a.set("ui_language", "en"); a.set("voice_language", "en"); a.set("subtitle_language", "en")
	get_tree().quit()
