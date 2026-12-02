extends Node
## P2-06 headless test: note pagination (no text lost, every page fits), the found-notes set and its save round trip,
## the Notes archive (rows, "???", the reader, paging, controls inside the screen at two sizes), the pause menu's NOTES
## entry through screen_router, and the Urdu strings. No window: the root is resized and the screens are built as nodes.
##   APPDATA=<scratch folder> godot --headless --path . res://debug_tools/tests/p2_06_notes_test.tscn > <out file> 2>&1
## Exits 1 on any failure.

const Archive := preload("res://scripts/ui/notes_archive.gd")
const PauseMenu := preload("res://scripts/ui/pause_menu.gd")
const URDU := "res://data/i18n_ur.json"
const FONT_SIZE := 22
const SIZES := [Vector2i(1280, 720), Vector2i(1640, 720), Vector2i(360, 640)]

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
	print("P2-06 notes test: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _run() -> void:
	await get_tree().process_frame
	_test_compiles()
	_test_pagination()
	_test_found_state()
	await _test_archive()
	for size in SIZES:
		await _test_archive_layout(size)
	await _test_pause_entry()
	_test_urdu()
	get_tree().root.size = Vector2i(1152, 648)


func _words(s: String) -> String:
	return " ".join(PackedStringArray(s.split(" ", false)))


func _longest_index(entries: Array) -> int:
	var best := 0
	for i in entries.size():
		if String(entries[i].text_en).length() > String(entries[best].text_en).length():
			best = i
	return best


# ---- every script P2-06 touched compiles (the authored notes and the reader are not otherwise loaded here) -----------
func _test_compiles() -> void:
	for path in ["res://scripts/ui/notes_archive.gd", "res://scripts/lore/authored_notes.gd",
			"res://scripts/ui/pause_menu.gd", "res://scripts/systems/game_manager.gd"]:
		var s := load(path) as GDScript
		_check(s != null and s.can_instantiate(), "%s compiles" % path)


# ---- pagination: every note, two reader widths; nothing lost, no page taller than its height -----------------------
func _test_pagination() -> void:
	var font := ThemeDB.fallback_font
	var entries: Array = Archive.entries()
	_check(entries.size() == 15, "notes.json holds the 15 authored notes (got %d)" % entries.size())
	for dims: Vector2 in [Vector2(640.0, 300.0), Vector2(312.0, 180.0)]:
		for e in entries:
			var text := String(e.text_en)
			var pages: Array[String] = Archive.paginate(text, font, FONT_SIZE, dims.x, dims.y)
			_check(pages.size() >= 1, "%s pages at %d px" % [e.id, int(dims.x)])
			_check(_words(" ".join(PackedStringArray(pages))) == _words(text),
					"no text lost paging %s at %d px" % [e.id, int(dims.x)])
			for p in pages:
				var h := font.get_multiline_string_size(p, HORIZONTAL_ALIGNMENT_LEFT, dims.x, FONT_SIZE).y
				_check(h <= dims.y + 0.5 or p.split(" ", false).size() <= 1,
						"page of %s fits %d x %d (measured %.1f)" % [e.id, int(dims.x), int(dims.y), h])
	var longest: Dictionary = entries[_longest_index(entries)]
	var phone_pages: Array[String] = Archive.paginate(String(longest.text_en), font, FONT_SIZE, 312.0, 180.0)
	_check(phone_pages.size() > 1, "the longest note pages on a phone (%s, %d pages)" % [longest.id, phone_pages.size()])


# ---- the found set: marking, title lookup, and the save restore rules ----------------------------------------------
func _test_found_state() -> void:
	Archive.set_found([])
	_check(Archive.found_ids().is_empty(), "the found set starts empty")
	_check(Archive.mark_found("fridge-reminder"), "the first read of a note reports it new")
	_check(not Archive.mark_found("fridge-reminder"), "a second read reports nothing new")
	_check(Archive.is_found("fridge-reminder") and not Archive.is_found("box-note"), "is_found tracks ids")
	_check(Archive.id_for_title("For later") == "fridge-reminder", "a reader title maps back to its note id")
	_check(Archive.id_for_title("Not a note") == "", "a title that is no authored note maps to no id")
	Archive.set_found(["box-note", 3, "box-note", ""])
	_check(Archive.found_ids() == ["box-note"], "a save restore keeps unique non-empty strings only")
	Archive.set_found("garbage")
	_check(Archive.found_ids().is_empty(), "bad save data clears the found set")
	Archive.set_found([])


# ---- the archive: "???" rows, the reader for found and unfound notes, paging, Back --------------------------------
func _test_archive() -> void:
	Archive.set_found([])
	var entries: Array = Archive.entries()
	var a = Archive.new()
	get_tree().root.add_child(a)
	await get_tree().process_frame
	a.visible = true   # the screen_router push does this; it runs the archive's refresh
	await get_tree().process_frame
	_check(a.row_count() == entries.size(), "the archive lists every authored note")
	_check(a.row_text(0) == "???", "an unfound note's row shows ???")
	a.select_note(0)
	_check(a.reader_title() == "???", "an unfound note's reader title is ???")
	_check(a.reader_body() == "Not found yet", "an unfound note's reader says Not found yet, not its text")

	var first: Dictionary = entries[0]
	Archive.mark_found(String(first.id))
	a.visible = false
	a.visible = true
	await get_tree().process_frame
	_check(a.row_text(0) == String(first.title_en), "a found note's row shows its title")
	a.select_note(0)
	_check(a.reader_title() == String(first.title_en), "a found note re-opens with its title")
	_check(a.reader_body() != "" and a.reader_body() != "Not found yet", "a found note re-opens with its text")

	var li := _longest_index(entries)
	var longest: Dictionary = entries[li]
	Archive.mark_found(String(longest.id))
	a.select_note(li)
	var pages := a.page_count()
	_check(pages >= 1, "the longest note has at least one page")
	var second_text := ""
	a.turn_page(1)
	if pages > 1:
		_check(a.current_page() == 1, "the reader turns to page 2")
		second_text = a.reader_body()
	a.turn_page(-99)
	_check(a.current_page() == 0, "paging back clamps at the first page")
	if pages > 1:
		_check(a.reader_body() != second_text, "page 1 differs from page 2")
	a.turn_page(99)
	_check(a.current_page() == maxi(0, pages - 1), "paging forward clamps at the last page")

	var closed := [false]
	a.closed.connect(func() -> void: closed[0] = true)
	a.close_menu()
	_check(not a.visible and closed[0], "close_menu hides the archive and emits closed")
	a.queue_free()
	Archive.set_found([])


# ---- the archive fits the screen at each size: every visible control (outside a scroll) stays inside the viewport ---
func _test_archive_layout(size: Vector2i) -> void:
	get_tree().root.size = size
	await get_tree().process_frame
	await get_tree().process_frame
	var entries: Array = Archive.entries()
	for e in entries:
		Archive.mark_found(String(e.id))
	var a = Archive.new()
	get_tree().root.add_child(a)
	await get_tree().process_frame
	a.visible = true
	await get_tree().process_frame
	a.select_note(_longest_index(entries))
	await get_tree().process_frame
	await get_tree().process_frame
	var vp := a.get_viewport_rect().size
	var bad := 0
	for c in a.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not ctl.is_visible_in_tree() or _in_scroll(ctl, a):
			continue
		var r := ctl.get_global_rect()
		if r.position.x < -1.0 or r.position.y < -1.0 or r.end.x > vp.x + 1.0 or r.end.y > vp.y + 1.0:
			bad += 1
			print("off screen at ", a.get_path_to(ctl), ": ", r)
	_check(bad == 0, "archive controls stay inside the viewport at %s" % size)
	a.queue_free()
	Archive.set_found([])


func _in_scroll(node: Node, stop: Node) -> bool:
	var p := node.get_parent()
	while p != null and p != stop:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


# ---- the pause menu: a NOTES entry that pushes the archive through its router, and Back pops it ---------------------
func _test_pause_entry() -> void:
	get_tree().root.size = Vector2i(1152, 648)
	await get_tree().process_frame
	var pm: Control = PauseMenu.new()
	get_tree().root.add_child(pm)
	await get_tree().process_frame
	var keys: Array = pm.get("_item_keys")
	_check(keys.has("NOTES"), "the pause menu has a NOTES entry")
	var router = pm.get("_router")
	pm.call("_open_notes")
	await get_tree().process_frame
	_check(router.depth() == 1, "NOTES pushes the archive onto the pause router")
	_check(pm.call("back") == true and router.depth() == 0, "pause Back pops the notes archive")
	await get_tree().create_timer(0.3).timeout   # the router hides the screen after its 0.16 s fade
	var column := pm.get("_column") as Control
	_check(column != null and column.visible, "the pause list comes back when the archive closes")
	pm.queue_free()


# ---- the Urdu strings the new screens use -------------------------------------------------------------------------
func _test_urdu() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(URDU))
	_check(data is Dictionary, "i18n_ur.json parses")
	if not (data is Dictionary):
		return
	var strings: Dictionary = (data as Dictionary).get("strings", {})
	for k in ["NOTES", "Previous page", "Next page", "Pick a note to read it again.",
			"Notes you have found, to read again.", "Not found yet", "Back"]:
		_check(strings.has(k) and String(strings[k]).strip_edges() != "", "Urdu string for %s" % k)
