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
	await _test_prompt_bar()
	await _test_router()
	await _test_photo_check()
	await _test_title_and_pause()
	for size in SIZES:
		await _test_settings_layout(size)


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
	_check(router.depth() == 0 and not overlay.visible, "back hides the overlay and empties the stack")
	await get_tree().process_frame
	_check(get_tree().root.gui_get_focus_owner() == opener, "back returns focus to the opener")
	_check(not router.back(), "back with nothing open does nothing")
	opener.queue_free()
	overlay.queue_free()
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
		await get_tree().process_frame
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

	s.queue_free()
	await get_tree().process_frame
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
