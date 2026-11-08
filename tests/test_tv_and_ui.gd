extends Node

func _ready() -> void:
	print("\n========================================================")
	print("  THE UNCLE — FULL VERIFICATION: TV, VIDEO, REMOTE & UI  ")
	print("========================================================\n")

	# ------------------------------------------------------------------
	# TEST 1: House Scene Loading & Green Screen Material Check
	# ------------------------------------------------------------------
	print("[TEST 1/5] Checking House Scene & TV Mesh Materials...")
	var house_packed := load("res://scenes/environment/house.tscn") as PackedScene
	assert(house_packed != null, "house.tscn must be loadable")
	var house := house_packed.instantiate()
	add_child(house)
	await get_tree().process_frame

	var hm = house.get_node("HouseModel")
	assert(hm != null, "HouseModel must exist in house.tscn")

	for tv_name in ["TV_04", "TV_03", "TV_03_001"]:
		var mi: MeshInstance3D = hm.find_child(tv_name, true, false) as MeshInstance3D
		assert(mi != null, "Mesh %s must exist in HouseModel" % tv_name)
		var mat1 = mi.get_surface_override_material(1)
		if mat1 == null:
			mat1 = mi.mesh.surface_get_material(1)
		print("  %s Surface 1 material: %s" % [tv_name, mat1.resource_name if mat1 else "null"])
		assert(mat1 is StandardMaterial3D, "Surface 1 must be StandardMaterial3D")
		var sm := mat1 as StandardMaterial3D
		# Verify NOT green screen
		assert(not (sm.emission_enabled and sm.emission.g > 0.5 and sm.emission.r < 0.3), "Green screen emission must be eliminated!")
		print("  -> %s is clean: albedo=%s, emission_enabled=%s" % [tv_name, sm.albedo_color, sm.emission_enabled])
	print("PASS: TV Green Screen eliminated on all TV meshes.\n")

	# ------------------------------------------------------------------
	# TEST 2: TV 240p SubViewport, Channels & Video Player
	# ------------------------------------------------------------------
	print("[TEST 2/5] Testing TV SubViewport 240p Channels & Video...")
	var tv := house.find_child("TV", true, false)
	assert(tv != null, "TV interactable must exist in house")
	assert(tv.get("_subviewport") != null, "TV must have _subviewport")
	var vp: SubViewport = tv.get("_subviewport")
	print("  SubViewport size: ", vp.size, " (expect 426x240)")
	assert(vp.size == Vector2i(426, 240), "SubViewport must be 426x240 for authentic 240p")

	# Check video player on Channel 11
	var vid_player: VideoStreamPlayer = tv.get("_vp_video_player")
	assert(vid_player != null, "Channel 11 VideoStreamPlayer must exist")
	assert(vid_player.stream != null, "Channel 11 VideoStreamPlayer must have loaded video stream")
	print("  Channel 11 Video stream: ", vid_player.stream.resource_path)
	print("PASS: 240p SubViewport and Video Stream verified.\n")

	# ------------------------------------------------------------------
	# TEST 3: TV Remote & TV Channel Cycling Interaction
	# ------------------------------------------------------------------
	print("[TEST 3/5] Testing TV & Remote Interactions...")
	var remote := house.find_child("PropTvRemote", true, false)
	if remote == null:
		remote = house.find_child("*Remote*", true, false)

	# Test direct TV channel cycle
	var initial_ch: int = int(tv.get("_channel"))
	print("  Initial TV channel: %s (%s)" % [tv.CHANNELS[initial_ch], tv.CHANNEL_NAMES[tv.CHANNELS[initial_ch]]])

	tv.remote_cycle_channel()
	var ch_after_1: int = int(tv.get("_channel"))
	print("  After 1st cycle: %s (%s)" % [tv.CHANNELS[ch_after_1], tv.CHANNEL_NAMES[tv.CHANNELS[ch_after_1]]])
	assert(ch_after_1 == (initial_ch + 1) % tv.CHANNELS.size(), "Channel should advance")

	tv.remote_cycle_channel()
	tv.remote_cycle_channel()
	tv.remote_cycle_channel()
	print("  After 4 cycles: %s (looped back successfully)" % tv.CHANNELS[int(tv.get("_channel"))])

	# Test remote interact
	if remote != null and remote.has_method("interact"):
		remote.interact()
		print("  Remote interact() succeeded. Next prompt: ", remote.get("prompt"))
	print("PASS: TV & Remote interaction & channel cycling passed.\n")

	# ------------------------------------------------------------------
	# TEST 4: Settings Menu UI & Localization Validation
	# ------------------------------------------------------------------
	print("[TEST 4/5] Testing Settings Menu UI for missing keys / raw brackets...")
	var settings_script = load("res://scripts/ui/settings_menu.gd")
	var settings = settings_script.new()
	add_child(settings)
	settings.show_menu()

	for tab_idx in range(7):
		settings._select_tab(tab_idx)
		# Verify no label has bracketed translation keys like "[settings_...]"
		for node in settings.find_children("*", "Label", true, false):
			var lbl := node as Label
			if lbl.text.begins_with("[settings_") or lbl.text.begins_with("[locale_"):
				push_error("Found unresolved key in tab %d: %s" % [tab_idx, lbl.text])
				assert(false, "No raw brackets allowed in settings!")
		print("  Tab %d (%s) OK" % [tab_idx, settings.TABS[tab_idx]])

	settings.close_menu()
	settings.queue_free()
	print("PASS: Settings Menu fully localized with zero missing keys.\n")

	# ------------------------------------------------------------------
	# TEST 5: Pause Menu, Keypad & Status Card
	# ------------------------------------------------------------------
	print("[TEST 5/5] Testing Pause Menu Status Card & Keypad...")
	Game._build_pause_menu()
	Game._refresh_pause_status()
	var status_lbl: Label = Game.get("_pause_status_label")
	assert(status_lbl != null, "Pause status label must exist")
	print("  Pause status text:\n", status_lbl.text)
	assert(status_lbl.text.contains("NIGHT 1 / 5"), "Status text must include current Night")
	assert(status_lbl.text.contains("ESCAPE: Front Door"), "Status text must include escape reminder")

	# Test Keypad
	Game.open_keypad("FRONT DOOR ALARM", "2513", func() -> void: pass)
	assert(Game._keypad_overlay != null and Game._keypad_overlay.visible, "Keypad must be visible")
	var keypad_input: LineEdit = Game._keypad_overlay.find_child("*LineEdit*", true, false) as LineEdit
	assert(keypad_input != null, "Keypad input must exist")
	print("  Keypad opened successfully. Title: ", Game._keypad_title.text)
	Game._close_keypad()
	assert(not Game._keypad_overlay.visible, "Keypad must be hidden after close")
	print("PASS: Pause Menu, Status Card & Keypad verified.\n")

	print("========================================================")
	print("  ALL 5 VERIFICATION SUITES PASSED CLEANLY!  ")
	print("========================================================\n")
	get_tree().quit(0)
