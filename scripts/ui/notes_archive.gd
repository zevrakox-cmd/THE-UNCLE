extends Control
## P2-06 Notes archive: pause menu > NOTES. Lists every authored note (data/notes.json). A note the player has read
## shows its title; an unfound one shows "???" and "Not found yet" in the reader. A found note re-opens in the reader
## on the right, paged to its measured height with a "1 / N" counter, so a long note never overflows. Built in code
## so the headless test can build it. The pause menu pushes it through screen_router (Back pops it) and the prompt bar
## shows its verbs. Phones (narrower than NARROW_WIDTH) stack the list above the reader.

const I18N := preload("res://scripts/systems/i18n.gd")
const UI := preload("res://scripts/ui/chilla_ui.gd")
const PromptBar := preload("res://scripts/ui/prompt_bar.gd")

const DATA := "res://data/notes.json"
const UNKNOWN := "???"
const NOT_FOUND := "Not found yet"
const PICK := "Pick a note to read it again."
const NARROW_WIDTH := 900.0
const MARGIN_SIDE := 56.0
const GAP := 36.0

## data/notes.json ids the player has read. Saved as game["notes_read"] by SaveManager.build_save_dict and restored
## by SaveManager.apply_save through set_found (the save_manager.gd diff is in the P2-06 review-fix report).
const SAVE_KEY := "notes_read"
static var _found: Array[String] = []

signal back_requested
signal closed

var _entries: Array = []
var _rows: Array[Button] = []
var _list: VBoxContainer
var _main: BoxContainer
var _count: Label
var _title: Label
var _body: Label
var _pager: HBoxContainer
var _counter: Label
var _prev: Button
var _next: Button
var _prompt: PromptBar
var _pages: Array[String] = []
var _page := 0
var _selected := -1


## The notes in data/notes.json order. Malformed data gives an empty archive instead of an error.
static func entries() -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return data if data is Array else []


static func is_found(id: String) -> bool:
	return id in _found


## Marks a note as read. Returns true only when it was not found before (so the caller can log it once).
static func mark_found(id: String) -> bool:
	if id == "" or id in _found:
		return false
	_found.append(id)
	return true


static func found_ids() -> Array:
	return _found.duplicate()


## Clears the found set. Called when a new run starts, when the game quits to title, and before a save is applied,
## so one run's notes never show as found in another run's archive.
static func reset_found() -> void:
	_found.clear()


## Replaces the found set (save load). Anything that is not a non-empty string is dropped; bad data clears it.
static func set_found(ids: Variant) -> void:
	_found.clear()
	if not (ids is Array):
		return
	for id in ids:
		var s := String(id) if typeof(id) == TYPE_STRING else ""
		if s != "" and not (s in _found):
			_found.append(s)


## The data id of the note whose reader title is `title` (English or translated), or "" for any other title.
static func id_for_title(title: String) -> String:
	for e in entries():
		if not (e is Dictionary):
			continue
		var en := String(e.get("title_en", ""))
		if en != "" and (title == en or title == I18N.t(en)):
			return String(e.get("id", ""))
	return ""


## Splits `text` into pages no taller than `height` px at `width` px. Breaks fall between words, so no word is cut and
## no text is dropped. Greedy: a page takes words until the next one would overflow. Callers pass a height a few
## percent under the real label height, so wrapping differences never clip.
static func paginate(text: String, font: Font, font_size: int, width: float, height: float) -> Array[String]:
	var pages: Array[String] = []
	if font == null or width <= 0.0 or height <= 0.0:
		pages.append(text)
		return pages
	var cur := ""
	for word in text.split(" ", false):
		var cand: String = word if cur == "" else cur + " " + word
		if cur != "" and font.get_multiline_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y > height:
			pages.append(cur)
			cur = word
		else:
			cur = cand
	pages.append(cur)
	return pages


func _ready() -> void:
	name = "NotesArchive"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	_entries = entries()

	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.0, 0.0, 0.0, 0.86)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", int(MARGIN_SIDE))
	margin.add_theme_constant_override("margin_right", int(MARGIN_SIDE))
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_bottom", 32)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(head)
	var heading := UI.label(I18N.t("NOTES"), 40, UI.BONE, true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(heading)
	_count = UI.label("", 18, UI.DIM)
	head.add_child(_count)

	_main = BoxContainer.new()
	_main.vertical = get_viewport_rect().size.x < NARROW_WIDTH
	_main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main.add_theme_constant_override("separation", int(GAP))
	_main.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_main)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 5.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_main.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	for i in _entries.size():
		var row := UI.button("", 22)
		row.focus_mode = Control.FOCUS_ALL
		row.pressed.connect(select_note.bind(i))
		_list.add_child(row)
		_rows.append(row)

	var reader := VBoxContainer.new()
	reader.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reader.size_flags_stretch_ratio = 7.0
	reader.add_theme_constant_override("separation", 12)
	reader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main.add_child(reader)
	_title = UI.label("", 26, UI.BONE, true)
	reader.add_child(_title)
	var rule := ColorRect.new()
	rule.color = Color(UI.BONE, 0.35)
	rule.custom_minimum_size = Vector2(240, 1)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reader.add_child(rule)
	_body = UI.label("", 22, UI.BONE)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.clip_text = true   # safety net only: pagination keeps every page inside the height
	reader.add_child(_body)

	_pager = HBoxContainer.new()
	_pager.add_theme_constant_override("separation", 18)
	reader.add_child(_pager)
	_prev = UI.button("‹  " + I18N.t("Previous page"), 20)
	_prev.pressed.connect(turn_page.bind(-1))
	_pager.add_child(_prev)
	_counter = UI.label("", 20, UI.DIM)
	_pager.add_child(_counter)
	_next = UI.button(I18N.t("Next page") + "  ›", 20)
	_next.pressed.connect(turn_page.bind(1))
	_pager.add_child(_next)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 24)
	column.add_child(foot)
	var back := UI.button(I18N.t("Back"), 22)
	back.pressed.connect(func() -> void: back_requested.emit())
	foot.add_child(back)
	_prompt = PromptBar.new()
	_prompt.set_verbs([
		{"action": "ui_accept", "key": "Enter", "text": "Read"},
		{"action": "ui_cancel", "key": "Esc", "text": "Back"},
	])
	_prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_prompt)

	get_viewport().size_changed.connect(_on_resized)
	visibility_changed.connect(_on_shown)
	_show_placeholder()
	# Hidden until the pause menu pushes it: the router's push sets visible, which runs _on_shown.
	visible = false


## Rows, counter and language, refreshed every time the archive opens.
func _on_shown() -> void:
	if not visible:
		return
	layout_direction = Control.LAYOUT_DIRECTION_RTL if I18N.ui_lang() == "ur" else Control.LAYOUT_DIRECTION_LTR
	_refresh_rows()
	if _selected >= 0:
		select_note(_selected)
	else:
		_show_placeholder()
	focus_list()


func _on_resized() -> void:
	_main.vertical = get_viewport_rect().size.x < NARROW_WIDTH
	if _selected >= 0:
		select_note(_selected)
	else:
		_show_placeholder()


func _refresh_rows() -> void:
	var lang := I18N.ui_lang()
	var found := 0
	for i in _entries.size():
		var e: Dictionary = _entries[i]
		var known := is_found(String(e.get("id", "")))
		if known:
			found += 1
		_rows[i].text = I18N.t(String(e.get("title_en", ""))) if known else UNKNOWN
		I18N.style_text(_rows[i], lang, 22)
	_count.text = "%d / %d" % [found, _entries.size()]
	I18N.style_text(_count, lang, 18)
	I18N.style_text(_title, lang, 26)
	I18N.style_text(_body, lang, 22)
	I18N.style_text(_counter, lang, 20)
	I18N.style_text(_prev, lang, 20)
	I18N.style_text(_next, lang, 20)


## Opens note `i` in the reader. An unfound note shows "???" and "Not found yet", never its text.
func select_note(i: int) -> void:
	if i < 0 or i >= _entries.size():
		return
	_selected = i
	var e: Dictionary = _entries[i]
	var lang := I18N.ui_lang()
	var vp := get_viewport_rect().size
	if is_found(String(e.get("id", ""))):
		_title.text = I18N.t(String(e.get("title_en", "")))
		I18N.style_text(_title, lang, 26)
		_apply_reader_size(vp)
		_pages = paginate(I18N.t(String(e.get("text_en", ""))), _body.get_theme_font("font"),
				_body.get_theme_font_size("font_size"), reader_width(vp), page_height(vp) * 0.94)
	else:
		_title.text = UNKNOWN
		_apply_reader_size(vp)
		_pages.clear()
		_pages.append(I18N.t(NOT_FOUND))
	_page = 0
	_show_page()


func _show_placeholder() -> void:
	_selected = -1
	_title.text = I18N.t("NOTES")
	_apply_reader_size(get_viewport_rect().size)
	_pages.clear()
	_pages.append(I18N.t(PICK))
	_page = 0
	_show_page()


## Text width of the reader column, from the same stretch ratios the containers use (7 of 12 on landscape).
func reader_width(vp: Vector2) -> float:
	var usable := vp.x - MARGIN_SIDE * 2.0
	return usable if _main.vertical else (usable - GAP) * 7.0 / 12.0


## Height the reader body gets: the screen minus the heading, prompt, pager and margins (less on phones, where the
## list sits above it).
func page_height(vp: Vector2) -> float:
	return clampf(vp.y - (520.0 if _main.vertical else 400.0), 120.0, 600.0)


func _apply_reader_size(vp: Vector2) -> void:
	_body.custom_minimum_size = Vector2(reader_width(vp) if _main.vertical else 0.0, page_height(vp))


func _show_page() -> void:
	_body.text = _pages[_page] if not _pages.is_empty() else ""
	var many := _pages.size() > 1
	_pager.visible = many
	_counter.text = "%d / %d" % [_page + 1, _pages.size()]


## Moves the reader by `delta` pages, clamped to the note.
func turn_page(delta: int) -> void:
	if _pages.is_empty():
		return
	var p := clampi(_page + delta, 0, _pages.size() - 1)
	if p == _page:
		return
	_page = p
	_show_page()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_right"):
		turn_page(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_left"):
		turn_page(-1)
		get_viewport().set_input_as_handled()


## Focus goes to the last note read, or the first row, so a gamepad can move straight away.
func focus_list() -> void:
	if _rows.is_empty():
		return
	var target: Button = _rows[maxi(_selected, 0)]
	target.call_deferred("grab_focus")


## The screen_router hide callable: runs when Back pops this screen. `closed` lets the pause menu bring its list back.
func close_menu() -> void:
	visible = false
	closed.emit()


## Test and debug helpers: the reader's current title, body and page position.
func reader_title() -> String:
	return _title.text


func reader_body() -> String:
	return _body.text


func page_count() -> int:
	return _pages.size()


func current_page() -> int:
	return _page


func row_count() -> int:
	return _rows.size()


func row_text(i: int) -> String:
	return _rows[i].text if i >= 0 and i < _rows.size() else ""
