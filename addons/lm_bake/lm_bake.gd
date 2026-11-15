@tool
extends EditorPlugin
## Dev-only: open the scene given after --lm-bake, select its LightmapGI, press the editor's own "Bake Lightmaps" button,
## wait, save, quit. Godot exposes no script API for baking; this drives the real editor tool.

func _enter_tree() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--lm-bake")
	if i < 0 or i + 1 >= args.size():
		return
	_run.call_deferred(args[i + 1])


func _run(path: String) -> void:
	await get_tree().create_timer(3.0).timeout
	EditorInterface.open_scene_from_path(path)
	await get_tree().create_timer(2.0).timeout
	var root := EditorInterface.get_edited_scene_root()
	var lm := root.find_children("*", "LightmapGI", true, false)
	if lm.is_empty():
		print("[LMBake] no LightmapGI in ", path)
		get_tree().quit(2)
		return
	var sel := EditorInterface.get_selection()
	sel.clear()
	sel.add_node(lm[0])
	await get_tree().create_timer(1.0).timeout
	var btn: Button = null
	for b in EditorInterface.get_base_control().find_children("*", "Button", true, false):
		if String((b as Button).text).to_lower().contains("bake lightmaps") and (b as Button).is_visible_in_tree():
			btn = b
			break
	if btn == null:
		print("[LMBake] bake button not found")
		get_tree().quit(3)
		return
	print("[LMBake] baking ", path)
	var t0 := Time.get_ticks_msec()
	btn.pressed.emit()
	for k in 1200:
		await get_tree().create_timer(1.0).timeout
		if (lm[0] as LightmapGI).light_data != null:
			break
	print("[LMBake] done in %d ms, data=%s" % [Time.get_ticks_msec() - t0, str((lm[0] as LightmapGI).light_data)])
	EditorInterface.save_scene()
	await get_tree().create_timer(2.0).timeout
	get_tree().quit(0 if (lm[0] as LightmapGI).light_data != null else 4)
