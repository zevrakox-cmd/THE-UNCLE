extends Node
## W4 headless menu test (P1-05 prompt bar and router, P1-06 Settings v2, P1-17 photosensitivity check).
## No window: the root viewport is resized, and the screens are built as nodes and measured. It runs as a scene, not
## with --script, so the project's autoloads (Game, A11y) are registered; the screens reference them by name.
##   godot --headless --path . res://debug_tools/tests/w4_menu_test.tscn > <out file>
## Run with APPDATA pointed at a scratch folder: the settings it saves go to user:// there. Exits 1 on any failure.

const SettingsMenu := preload("res://scripts/ui/settings_menu.gd")
const PromptBar := preload("res://scripts/ui/prompt_bar.gd")
const Router := preload("res://scripts/ui/screen_router.gd")
const PhotoSafety := preload("res://scripts/ui/photo_safety_screen.gd")
const UI := preload("res://scripts/ui/chilla_ui.gd")
const SCHEMA := "res://data/settings_schema.json"
const SIZES := [Vector2i(1640, 720), Vector2i(1280, 720)]

var _fail := 0
var _pass := 0


func _check(ok: bool, what: String) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		print("FAIL: ", what)


func _ready() -> void:
	await _run()
	print("W4 menu test: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _run() -> void:
	await get_tree().process_frame
	await _test_schema()
	await _test_accessibility_depth()
	await _test_font()
	await _test_prompt_bar()
	await _test_router()
	await _test_router_fades()
	await _test_router_edges()
	await _test_photo_check()
	await _test_title_and_pause()
	for size in SIZES:
		await _test_settings_layout(size)


## Waits past the longest router fade (0.18 s in, 0.16 s out) in real time.
func _settle() -> void:
	await get_tree().create_timer(0.3).timeout


# ---- P1-06: Inter has every glyph the menus draw (the arrows that were missing are now ‹ and ›) -----------------------
func _test_font() -> void:
	var f := load(UI.FONT_UI) as Font
	_check(f != null, "Inter font loads")
	if f == null:
		return
	for ch in [SettingsMenu.ARROW_L, SettingsMenu.ARROW_R, SettingsMenu.DOT_ON, SettingsMenu.DOT_OFF, "←", "→", "↑", "↓"]:
		_check(f.has_char(String(ch).unicode_at(0)), "Inter has the glyph %s" % String(ch))


# ---- P1-06: every row has a description and a default --------------------------------------------------------------
func _test_schema() -> void:
	var f := FileAccess.open(SCHEMA, FileAccess.READ)
	_check(f != null, "settings_schema.json opens")
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	_check(parsed is Dictionary and (parsed as Dictionary).get("rows", {}) is Dictionary, "settings_schema.json parses to rows")
	if not (parsed is Dictionary):
		return
	var rows: Dictionary = (parsed as Dictionary).get("rows", {})
	_check(rows.size() >= 40, "schema lists the settings rows (%d)" % rows.size())
	for id in rows:
		var entry: Dictionary = rows[id]
		_check(String(entry.get("desc", "")) != "", "schema row %s has a description" % id)
	# the Graphics rows carry the cost dots
	for id in ["shadows", "aa", "scale", "fps_cap", "preset"]:
		var cost: Dictionary = (rows.get(id, {}) as Dictionary).get("cost", {})
		_check(cost.has("gpu") and cost.has("battery"), "schema row %s has a cost meter" % id)


# ---- P1-05: the prompt bar shows keyboard keys without a pad, and one keycap per verb -----------------------------
func _test_prompt_bar() -> void:
	var bar := PromptBar.new()
	get_tree().root.add_child(bar)
	bar.set_verbs([
		{"action": "ui_accept", "key": "Enter", "text": "Choose"},
		{"action": "ui_cancel", "key": "Esc", "text": "Back"},
	])
	await get_tree().process_frame
	_check(bar.verb_count() == 2, "prompt bar holds two verbs")
	_check(bar.glyph_texts() == ["Enter", "Esc"], "prompt bar shows keyboard keys without a pad: %s" % str(bar.glyph_texts()))
	bar.queue_free()
	await get_tree().process_frame


# ---- P1-05: Back closes the top screen and returns focus to its opener -----------------------------------------------
func _test_router() -> void:
	var router := Router.new()
	var opener := Button.new()
	opener.text = "opener"
	opener.focus_mode = Control.FOCUS_ALL
	get_tree().root.add_child(opener)
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(overlay)
	var inner := Button.new()
	inner.text = "inner"
	inner.focus_mode = Control.FOCUS_ALL
	overlay.add_child(inner)
	overlay.visible = false
	router.push(overlay, opener)
	_check(router.depth() == 1 and router.top() == overlay, "push puts the overlay on top")
	_check(overlay.visible, "push shows the overlay")
	await get_tree().process_frame
	inner.grab_focus()
	_check(router.back(), "back closes the overlay")
	_check(router.depth() == 0, "back empties the stack")
	await _settle()   # the overlay fades out first, then hides
	_check(not overlay.visible, "back hides the overlay once the fade ends")
	_check(get_tree().root.gui_get_focus_owner() == opener, "back returns focus to the opener")
	_check(not router.back(), "back with nothing open does nothing")
	opener.queue_free()
	overlay.queue_free()
	await get_tree().process_frame


# ---- P1-05: push and pop fade (160-200 ms); with Reduce Motion on they are a cut -------------------------------------
func _test_router_fades() -> void:
	var a11y := get_tree().root.get_node_or_null("A11y")
	var was_motion: Variant = a11y.get("reduce_motion") if a11y != null else false
	var router := Router.new()
	var screen := Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(screen)
	await get_tree().process_frame
	if a11y != null:
		a11y.set("reduce_motion", false)
	router.push(screen)
	_check(screen.modulate.a < 0.5, "push fades in from transparent (alpha %.2f)" % screen.modulate.a)
	await _settle()
	_check(is_equal_approx(screen.modulate.a, 1.0), "push fade ends opaque")
	router.pop(screen)
	_check(screen.visible, "pop keeps the screen visible while it fades out")
	await _settle()
	_check(not screen.visible, "pop hides the screen once the fade ends")
	if a11y != null:
		a11y.set("reduce_motion", true)
	router.push(screen)
	_check(screen.visible and is_equal_approx(screen.modulate.a, 1.0), "Reduce Motion: push is a cut")
	router.back()
	_check(not screen.visible, "Reduce Motion: pop hides at once")
	if a11y != null:
		a11y.set("reduce_motion", was_motion)
	screen.queue_free()
	await get_tree().process_frame


# ---- P1-05 edges: Back during the 160 ms fade closes nothing twice; a push during the fade opens the screen clean ------
func _test_router_edges() -> void:
	var a11y := get_tree().root.get_node_or_null("A11y")
	var was_motion: Variant = a11y.get("reduce_motion") if a11y != null else false
	if a11y != null:
		a11y.set("reduce_motion", false)
	var hides := [0]
	var hide := func() -> void:
		hides[0] += 1
	var screen := Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(screen)
	await get_tree().process_frame
	var mouse_orig := screen.mouse_filter
	var router := Router.new()
	router.push(screen)
	await _settle()
	# Back during the fade out: consumed, closes nothing a second time, and the fade's hide runs once
	router.pop(screen)
	_check(router.back(), "Back during the fade out is consumed")
	_check(router.depth() == 0, "Back during the fade out closes nothing more")
	_check(router.back(), "a second Back during the fade out is also consumed")
	await _settle()
	_check(not screen.visible, "fade out ends hidden")
	_check(not router.back(), "Back after the fade with nothing open is not consumed")
	# push during the fade out: the screen opens clean, its old fade does not hide it, its mouse comes back
	var hide_router := Router.new()
	hide_router.push(screen, null, hide)
	await _settle()
	hide_router.pop(screen)
	_check(screen.mouse_filter == Control.MOUSE_FILTER_IGNORE, "pop blocks the mouse while it fades")
	hide_router.push(screen, null, hide)
	_check(screen.mouse_filter == mouse_orig, "a push during the fade gives the mouse back at once")
	_check(hides[0] == 1, "the cancelled fade ran its hide once (%d)" % hides[0])
	await _settle()
	_check(screen.visible and is_equal_approx(screen.modulate.a, 1.0), "a push during the fade ends open and opaque")
	_check(hide_router.depth() == 1 and hide_router.top() == screen, "a push during the fade leaves the screen on top")
	hide_router.back()
	await _settle()
	screen.queue_free()
	if a11y != null:
		a11y.set("reduce_motion", was_motion)
	await get_tree().process_frame


# ---- P1-17: the check closes once, marks itself seen and reports done -------------------------------------------------
func _test_photo_check() -> void:
	var a11y := get_tree().root.get_node_or_null("A11y")
	if a11y != null:
		a11y.set("photo_safety_seen", false)
	var screen := PhotoSafety.new()
	get_tree().root.add_child(screen)
	await get_tree().process_frame
	var fired := [false]
	screen.done.connect(func() -> void: fired[0] = true)
	screen.call("_finish")
	_check(fired[0], "photosensitivity check emits done on Continue")
	if a11y != null:
		_check(bool(a11y.get("photo_safety_seen")), "photosensitivity check marks itself seen")
	screen.queue_free()
	await get_tree().process_frame


# ---- P1-05 + P1-17: the title and the pause menu compile and build; the title shows the check once, then closes ----
func _test_title_and_pause() -> void:
	var ms: GDScript = load("res://scenes/ui/main_menu.gd")
	var pm: GDScript = load("res://scripts/ui/pause_menu.gd")
	_check(ms != null and ms.can_instantiate(), "main_menu.gd compiles")
	_check(pm != null and pm.can_instantiate(), "pause_menu.gd compiles")
	if ms == null or pm == null:
		return
	var a11y := get_tree().root.get_node_or_null("A11y")
	if a11y != null:
		a11y.set("photo_safety_seen", false)
	var title: Control = ms.new()
	get_tree().root.add_child(title)
	await get_tree().process_frame
	await get_tree().process_frame
	var router = title.get("_router")
	var photo := title.find_child("PhotoSafety", false, false) as Control
	_check(photo != null and router.depth() == 1, "title shows the photosensitivity check once on the first visit")
	var context := title.get("_context") as Label
	_check(context != null and context.text != "", "title context line explains the focused item")
	if photo != null:
		photo.call("_finish")
		await get_tree().process_frame
		await _settle()
		_check(router.depth() == 0, "the check closes through the router")
		_check(not is_instance_valid(photo) or photo.is_queued_for_deletion(), "the check is freed after Continue")
	# an overlay opened through the router closes on Back
	title.call("_on_credits")
	await get_tree().process_frame
	_check(router.depth() == 1, "credits opens through the router")
	_check(router.back(), "Back closes credits through the router")
	_check(router.depth() == 0, "the router is empty after Back")
	title.queue_free()
	await get_tree().process_frame
	var pause: Control = pm.new()
	get_tree().root.add_child(pause)
	await get_tree().process_frame
	await get_tree().process_frame
	var pause_context := pause.get("_context") as Label
	pause.call("_show_context", "RESUME")
	_check(pause_context != null and pause_context.text != "", "pause context line explains the focused item")
	# P1-05: the pause menu's Back closes its router's top screen, and returns false when nothing is open (then Esc resumes)
	var pause_router = pause.get("_router")
	_check(pause.call("back") == false, "pause Back with nothing open returns false")
	var dummy := Control.new()
	get_tree().root.add_child(dummy)
	pause_router.push(dummy, null)
	_check(pause.call("back") == true and pause_router.depth() == 0, "pause Back closes its router screen")
	await _settle()
	_check(not dummy.visible, "the screen the pause Back closed is hidden after the fade")
	dummy.queue_free()
	pause.queue_free()
	await get_tree().process_frame


# ---- P1-06 + P1-05: layout asserts at a given viewport size, then the focus walk over every tab --------------------
func _test_settings_layout(size: Vector2i) -> void:
	get_tree().root.size = size
	await get_tree().process_frame
	await get_tree().process_frame
	var s := SettingsMenu.new()
	s.name = "SettingsUnderTest"
	get_tree().root.add_child(s)
	await get_tree().process_frame
	s.call("show_menu")
	await get_tree().process_frame
	await get_tree().process_frame
	var tag := "%dx%d" % [size.x, size.y]
	var vp := s.get_viewport_rect().size
	_check(absf(vp.y - 720.0) < 1.0, "%s viewport is 720 high (got %s)" % [tag, str(vp)])

	# the wide layout: the list takes 7/12 of the width, the note pane 5/12, and the pane shows
	var body := s.get("_body") as HBoxContainer
	_check(body != null and body.get_child_count() == 2, "%s body is list + note pane" % tag)
	if body != null and body.get_child_count() == 2:
		var list := body.get_child(0) as Control
		var pane := body.get_child(1) as Control
		_check(pane.visible, "%s note pane is shown on a wide screen" % tag)
		var share := list.size.x / maxf(1.0, list.size.x + pane.size.x)
		_check(absf(share - 7.0 / 12.0) < 0.03, "%s list is 7/12 of the body (got %.3f)" % [tag, share])

	# nothing visible and outside a scroll list may leave the screen
	var bad := _offscreen(s, vp)
	_check(bad.is_empty(), "%s no control leaves the screen: %s" % [tag, str(bad)])

	# the focus walk: on every tab, Tab (focus_next) reaches every row once and comes back to the start
	var tabs: Array = s.get("_tab_buttons")
	_check(tabs.size() == 6, "%s six categories" % tag)
	for i in tabs.size():
		s.call("_select_tab", i)
		await get_tree().process_frame
		var start := tabs[i] as Control
		start.grab_focus()
		var content := s.get("_content") as VBoxContainer
		var rows: Array = []
		for c in content.get_children():
			if c.has_meta("row_id") and (c as Control).focus_mode == Control.FOCUS_ALL:
				rows.append(c)
		var seen := {}
		var cur := start
		for k in 400:
			var nxt := cur.find_next_valid_focus()
			if nxt == null or nxt == start:
				break
			seen[nxt] = true
			cur = nxt
		var missed := []
		for r in rows:
			if not seen.has(r):
				missed.append(String((r as Control).name))
		_check(missed.is_empty(), "%s tab %d focus walk reaches every row (missed %s)" % [tag, i, str(missed)])
		for r in rows:
			_check(String((r as Control).get_meta("desc", "")) != "", "%s %s has a description" % [tag, String((r as Control).name)])
			_check(String((r as Control).get_meta("default_text", "")) != "", "%s %s has a default" % [tag, String((r as Control).name)])

	# the note pane follows focus: the Language tab's subtitles row
	s.call("_select_tab", 5)
	await get_tree().process_frame
	var sub_row := s.get("_content").find_child("Row_subtitles", false, false) as Control
	if sub_row != null:
		sub_row.grab_focus()
		await get_tree().process_frame
		var note_default := s.get("_note_default") as Label
		_check(note_default.text.begins_with("Default"), "%s note shows Default for the focused row: %s" % [tag, note_default.text])
		# a stepper steps both ways (the subtitles row changes the saved subtitle language)
		var a: Node = s.call("_a11y")
		if a != null:
			var before := String(a.get("subtitle_language"))
			(sub_row.get_meta("step") as Callable).call(1)
			var after_up := String(a.get("subtitle_language"))
			(sub_row.get_meta("step") as Callable).call(-1)
			var after_down := String(a.get("subtitle_language"))
			_check(after_up != before and after_down == before, "%s stepper steps both ways (%s -> %s -> %s)" % [tag, before, after_up, after_down])

	# the Graphics tab: the cost meter on a row, and the recommendation line by the preset row
	s.call("_select_tab", 1)
	await get_tree().process_frame
	var shadow_row := s.get("_content").find_child("Row_shadows", false, false) as Control
	if shadow_row != null:
		shadow_row.grab_focus()
		await get_tree().process_frame
		var cost := s.get("_note_cost") as Label
		_check(cost.visible and cost.text.contains("GPU") and cost.text.contains("●"), "%s Graphics note shows the cost dots: %s" % [tag, cost.text])
	var recommend := false
	for n in (s.get("_content") as VBoxContainer).get_children():
		if n is Label and (n as Label).text.begins_with("Recommended"):
			recommend = true
	_check(recommend, "%s Graphics shows the recommendation by the preset row" % tag)
	_check(s.get("_content").find_child("Row_fps_cap", false, false) != null, "%s frame-rate cap row exists" % tag)
	var headers := 0
	for n in (s.get("_content") as VBoxContainer).get_children():
		if n is Label and n.has_meta("section"):
			headers += 1
	_check(headers >= 3, "%s Graphics has section headers inside the long tab (%d)" % [tag, headers])

	# P1-06: the window/resolution Keep confirm counts down from 10 s; each second is one tick, and at zero it reverts.
	# (Only at the first size: the test then calls the revert path, which applies the saved window mode again.)
	if size == SIZES[0]:
		s.call("_select_tab", 0)
		await get_tree().process_frame
		s.call("_ask_keep", "window_mode", 0)
		var keep_box: Control = s.get("_confirm") as Control
		_check(keep_box != null and keep_box.has_meta("keep_key"), "the Keep confirm opens after a window change")
		var keep_title: Label = null
		var timers: Array = []
		if keep_box != null:
			keep_title = keep_box.find_child("KeepTitle", true, false) as Label
			timers = keep_box.find_children("*", "Timer", true, false)
		var shown_title := keep_title.text if keep_title != null else "-"
		_check(shown_title == "Keep these settings? 10 s", "the Keep confirm says 10 s: %s" % shown_title)
		if not timers.is_empty() and keep_title != null:
			var timer: Timer = timers[0] as Timer
			timer.timeout.emit()
			_check(keep_title.text == "Keep these settings? 9 s", "the Keep confirm counts down one second per tick")
			for i in 9:
				timer.timeout.emit()   # nine more ticks: zero, so it reverts
			_check(s.get("_confirm") == null, "the Keep confirm reverts and closes at zero")
		# Keep closes the confirm without touching the value
		s.call("_ask_keep", "resolution", 0)
		s.call("_finish_keep", true)
		_check(s.get("_confirm") == null, "Keep closes the confirm")

	# P1-06: a comfort preset lists its changes and opens with nothing focused
	if size == SIZES[0]:
		var a: Node = s.call("_a11y")
		if a != null:
			a.set("reduce_motion", false)
			a.set("screen_shake_enabled", true)
		s.call("_select_tab", 4)
		await get_tree().process_frame
		await get_tree().process_frame
		s.call("_ask_preset", "calm")
		var pconf := s.get("_confirm") as Control
		_check(pconf != null, "the comfort preset opens a confirm")
		if pconf != null:
			var pl := pconf.find_children("*", "Label", true, false)
			var listed := false
			for l in pl:
				if (l as Label).text.contains("Reduce motion: OFF -> ON"):
					listed = true
			_check(listed, "the comfort confirm lists each change: Reduce motion OFF -> ON")
		_check(get_viewport().gui_get_focus_owner() == null, "no button is focused when the comfort confirm opens")
		s.call("_close_confirm")
		await get_tree().process_frame

	s.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


# ---- P2-08: accessibility depth (subtitle box, text scale, Urdu sizes, sound captions, pad remap, save) -------------
func _test_accessibility_depth() -> void:
	var a = get_node_or_null("/root/A11y")
	_check(a != null, "the A11y autoload is registered")
	if a == null:
		return
	var keep := {"ui_text_scale": a.ui_text_scale, "urdu_ui_multiplier": a.urdu_ui_multiplier,
			"urdu_subtitle_multiplier": a.urdu_subtitle_multiplier, "sound_captions": a.sound_captions}
	var rows := SettingsMenu.schema_rows()
	for id: String in ["subtitle_bg", "ui_text_scale", "sound_captions", "urdu_ui", "urdu_sub", "padmap"]:
		_check(rows.has(id) and String(rows[id].get("desc", "")) != "", "schema has a description for %s" % id)
	# clamps
	a.ui_text_scale = 2.0
	_check(is_equal_approx(a.ui_text_scale, 1.4), "text scale clamps to 1.4 (got %s)" % str(a.ui_text_scale))
	a.ui_text_scale = 0.1
	_check(is_equal_approx(a.ui_text_scale, 0.85), "text scale clamps to 0.85 (got %s)" % str(a.ui_text_scale))
	a.ui_text_scale = 1.2
	_check(ThemeDB.fallback_font_size == roundi(16.0 * 1.2), "text scale sets the default theme font size (got %d)" % ThemeDB.fallback_font_size)
	a.subtitle_bg_alpha = 3.0
	_check(is_equal_approx(a.subtitle_bg_color().a, 1.0), "subtitle background clamps to opacity 1")
	a.urdu_ui_multiplier = 0.5
	_check(is_equal_approx(a.urdu_ui_multiplier, 1.0), "Urdu menu multiplier clamps to 1.0")
	a.urdu_subtitle_multiplier = 9.0
	_check(is_equal_approx(a.urdu_subtitle_multiplier, 1.6), "Urdu subtitle multiplier clamps to 1.6")
	a.urdu_ui_multiplier = 1.2
	a.urdu_subtitle_multiplier = 1.35
	a.ui_text_scale = 1.0
	_check(a.font_size_for(20, "subtitle", true) == roundi(20.0 * 1.35), "Urdu subtitles take their multiplier")
	_check(a.font_size_for(20, "ui", false) == 20, "English text keeps its base size at scale 1")
	_check(a.urdu_min_button_height(44.0) >= 52.8 - 0.01, "Urdu buttons get a taller minimum height")
	_check(a.font_size_for(18, "ui", true) == roundi(18.0 * 1.2), "Urdu menu text grows by the Urdu menu multiplier")
	# Sound caption box renders with the subtitle opacity (a real node, not just the colour helper).
	var kept_caps: bool = a.sound_captions
	var kept_alpha: float = a.subtitle_bg_alpha
	a.sound_captions = true
	a.subtitle_bg_alpha = 0.3
	a.show_sound_caption("Noise")
	var cap_box := a.get("_caption_box") as PanelContainer
	var cap_sb = cap_box.get_theme_stylebox("panel") as StyleBoxFlat if cap_box != null else null
	_check(cap_sb != null and is_equal_approx(cap_sb.bg_color.a, 0.3), "sound caption box uses subtitle_bg_alpha")
	a.sound_captions = kept_caps
	a.subtitle_bg_alpha = kept_alpha
	# sound captions: the arrow points where the sound is, relative to the way the listener faces
	a.sound_captions = false
	_check(a.sound_caption_text("Door", Vector3(0, 0, -5), 0.0) == "", "no caption while sound captions are off")
	a.sound_captions = true
	_check(a.sound_caption_text("Door", Vector3(0, 0, -5), 0.0) == "↑ Door", "a sound ahead gets an up arrow")
	_check(a.sound_caption_text("Door", Vector3(0, 0, 5), 0.0) == "↓ Door", "a sound behind gets a down arrow")
	_check(a.sound_caption_text("Door", Vector3(5, 0, 0), 0.0) == "→ Door", "a sound on the right gets a right arrow")
	_check(a.sound_caption_text("Door", Vector3(-5, 0, 0), 0.0) == "← Door", "a sound on the left gets a left arrow")
	_check(a.sound_caption_text("Door", Vector3(-5, 0, 0), PI / 2.0) == "↑ Door", "the arrow turns with the listener")
	_check(a.sound_caption_text("Door", Vector3.ZERO, 0.0) == "Door", "a sound at the listener has no arrow")
	# joypad remap: a used button swaps with the other action, and the swap can be undone
	var b_int: int = a.pad_button_for("interact")
	var b_jump: int = a.pad_button_for("jump")
	_check(b_int >= 0 and b_jump >= 0 and b_int != b_jump, "interact and jump start on different pad buttons")
	_check(a.pad_button_name(0) == "A" and a.pad_button_name(-1) == "Unassigned", "pad button names")
	_check(a.remap_pad_action("hold_breath", 0) == "", "a trigger action is not remappable here")
	var swapped: String = a.remap_pad_action("jump", b_int)
	_check(swapped == "interact", "taking a used button swaps the other action (got '%s')" % swapped)
	_check(a.pad_button_for("jump") == b_int and a.pad_button_for("interact") == b_jump, "the swap moves both buttons")
	a.remap_pad_action("jump", b_jump)
	a.remap_pad_action("interact", b_int)
	_check(a.pad_button_for("jump") == b_jump and a.pad_button_for("interact") == b_int, "the swap can be undone")
	# save and load round trip (APPDATA is a scratch folder when the test runs)
	a.ui_text_scale = 1.25
	a.subtitle_bg_alpha = 0.3
	a.urdu_ui_multiplier = 1.4
	a.sound_captions = true
	a.remap_pad_action("crouch", JOY_BUTTON_Y)
	a.save_settings()
	a.ui_text_scale = 1.0
	a.subtitle_bg_alpha = 0.6
	a.urdu_ui_multiplier = 1.2
	a.sound_captions = false
	a.load_settings()
	a.apply_pad_remaps()
	_check(is_equal_approx(a.ui_text_scale, 1.25) and is_equal_approx(a.subtitle_bg_alpha, 0.3),
			"text scale and subtitle background survive a save and load")
	_check(is_equal_approx(a.urdu_ui_multiplier, 1.4) and a.sound_captions, "Urdu size and sound captions survive a save and load")
	_check(a.pad_button_for("crouch") == JOY_BUTTON_Y, "the pad remap survives a save and load")
	# restore
	a.remap_pad_action("crouch", a.pad_default_button("crouch"))
	a.ui_text_scale = keep["ui_text_scale"]
	a.urdu_ui_multiplier = keep["urdu_ui_multiplier"]
	a.urdu_subtitle_multiplier = keep["urdu_subtitle_multiplier"]
	a.sound_captions = keep["sound_captions"]
	a.apply_ui_text_scale()
	# the new rows sit on their tabs
	var s := SettingsMenu.new()
	s.name = "SettingsA11yRows"
	get_tree().root.add_child(s)
	await get_tree().process_frame
	s.call("show_menu")
	await get_tree().process_frame
	await get_tree().process_frame
	for pair in [[3, ["padmap_interact", "padmap_jump"]], [4, ["subtitle_bg", "ui_text_scale", "sound_captions"]], [5, ["urdu_ui", "urdu_sub"]]]:
		s.call("_select_tab", pair[0])
		await get_tree().process_frame
		await get_tree().process_frame
		for id: String in pair[1]:
			_check(s.find_child("Row_" + id, true, false) != null, "tab %d has the row %s" % [pair[0], id])
	s.queue_free()
	await get_tree().process_frame

## Visible controls outside any ScrollContainer that extend past the viewport.
func _offscreen(root_ctl: Control, vp: Vector2) -> Array:
	var bad: Array = []
	for n in root_ctl.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or _inside_scroll(c):
			continue
		var r := c.get_global_rect()
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue
		if r.end.x > vp.x + 1.0 or r.end.y > vp.y + 1.0 or r.position.x < -1.0 or r.position.y < -1.0:
			bad.append(String(c.name))
	return bad


func _inside_scroll(c: Control) -> bool:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false
