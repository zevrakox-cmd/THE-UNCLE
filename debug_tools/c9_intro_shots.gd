extends Node
## Intro cinematic screenshots every N seconds: `-- 5`
func _ready() -> void:
	var step := float(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 5.0
	await get_tree().process_frame
	get_node("/root/Game").set("play_intro", true)
	var house: Node = (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(house)
	get_tree().current_scene = house
	var t := 0.0
	for i in 24:
		await get_tree().create_timer(step).timeout
		t += step
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://evidence/codex_2026_11_11/intro_%03d.png" % int(t)))
		var intro := house.get_node_or_null("IntroSequence")
		print("INTRO t=", t, " state=", str(intro.get("_current_state")) if intro != null else "freed")
		if intro == null:
			break
	get_tree().quit()
