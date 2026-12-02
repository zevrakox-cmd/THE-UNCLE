extends CanvasLayer
class_name EndCredits
## The end credits after every ending: a short title sequence, then the roll (developer, 16 Nov 2026: the creator's
## name and "Made in Pakistan", finished-product quality). In the game's own type and palette (chilla_ui.gd), under
## film grain and a vignette, over the ending's theme.
##   card 1  THE UNCLE - the title tracks in over a blood-red rule that draws out
##   card 2  A GAME BY / ABDUL MUEED LASHARY / LASHARY STUDIO
##   card 3  the flag, moving like cloth, with a light sweep; MADE IN PAKISTAN; the Urdu line
##   roll    two-column credits (role | name), section heads with a rule, the licensed assets set as small type,
##           special thanks, and a closing card (THANK YOU FOR PLAYING + Urdu + copyright)
## Any key / click / tap: the roll runs 5x faster and "press again to skip" appears; a second press fades out.
## `await EndCredits.present(owner)`.
const UI := preload("res://scripts/ui/chilla_ui.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
const MIP := preload("res://scripts/ui/made_in_pakistan.gd")
const SCROLL := preload("res://scripts/ui/scroll_screen.gd")   # P2-07: the shared scrolling page
const ROLL_SPEED := 42.0   # px / s at 1080p (scaled with the screen height)
const NAME := "ABDUL MUEED LASHARY"

var _root: Control
var _stage: Control
var _scroll   # ScrollScreen (scroll_screen.gd), untyped: it adds auto_speed and set_fast
var _roll: VBoxContainer
var _hint: Label
var _rolling := false
var _fast := false
var _leaving := false
var _t := 0.0
var _scale := 1.0
signal done


static func present(owner: Node) -> void:
	var c: CanvasLayer = (load("res://scripts/ui/end_credits.gd") as GDScript).new()
	c.layer = 120
	c.process_mode = Node.PROCESS_MODE_ALWAYS
	owner.add_child(c)
	await Signal(c, "done")
	c.queue_free()


func _ready() -> void:
	var vp := get_viewport().get_visible_rect().size
	_scale = clampf(vp.y / 1080.0, 0.6, 2.0)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stage)
	_root.add_child(MIP.vignette(0.85))
	_root.add_child(MIP.grain(0.065))
	_hint = UI.label("Press again to skip", int(13 * _scale), UI.DIM)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, int(28 * _scale))
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.modulate.a = 0.0
	_root.add_child(_hint)
	_run()


func _s(px: float) -> int:
	return int(round(px * _scale))


# ---- the title cards -----------------------------------------------------------------------------------------------
func _card() -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(center)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", _s(18))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(box)
	box.modulate.a = 0.0
	return box


func _rule(width: float, col: Color = UI.BLOOD_HI) -> Array:
	var holder := CenterContainer.new()
	var r := ColorRect.new()
	r.color = col
	r.custom_minimum_size = Vector2(0, maxf(1.0, 2.0 * _scale))
	holder.add_child(r)
	return [holder, r, width * _scale]


func _show_card(box: VBoxContainer, hold: float, tracked: Array = [], rules: Array = []) -> void:
	if _leaving:
		return
	var tw := create_tween()
	tw.tween_property(box, "modulate:a", 1.0, 1.2).set_trans(Tween.TRANS_SINE)
	for t in tracked:   # [label, from px, to px]
		tw.parallel().tween_method(func(px: float) -> void: MIP.set_tracking(t[0], px), float(t[1]) * _scale, float(t[2]) * _scale, 2.2).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	for r in rules:     # [holder, rect, width]
		tw.parallel().tween_property(r[1], "custom_minimum_size:x", float(r[2]), 1.4).set_delay(0.35).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(box, "modulate:a", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	await tw.finished
	(box.get_parent() as Node).queue_free()


func _run() -> void:
	await get_tree().create_timer(0.6).timeout
	# 1. the title
	var c1 := _card()
	var title := MIP.tracked("THE UNCLE", _s(92), UI.BONE, true, 40)
	c1.add_child(title)
	var r1 := _rule(300)
	c1.add_child(r1[0])
	await _show_card(c1, 2.4, [[title, 40, 12]], [r1])
	# 2. the creator
	var c2 := _card()
	c2.add_child(MIP.tracked(I18N.t("A GAME BY"), _s(16), UI.DIM, false, _s(9)))
	var who := MIP.tracked(NAME, _s(58), UI.BONE, true, 30)
	c2.add_child(who)
	var r2 := _rule(180)
	c2.add_child(r2[0])
	c2.add_child(MIP.tracked("LASHARY STUDIO", _s(15), UI.DIM, false, _s(10)))
	await _show_card(c2, 3.0, [[who, 30, 6]], [r2])
	# 3. made in Pakistan
	var c3 := _card()
	var fh := CenterContainer.new()
	fh.add_child(MIP.flag_rect(Vector2(_s(264), _s(176))))
	c3.add_child(fh)
	var made := MIP.tracked(I18N.t("MADE IN PAKISTAN"), _s(40), MIP.GREEN_HI, true, 26)
	c3.add_child(made)
	c3.add_child(MIP.urdu("پاکستان میں تیار کردہ", _s(34), MIP.GREEN_HI))
	await _show_card(c3, 3.4, [[made, 26, 8]])
	# 4. the roll
	if not _leaving:
		_build_roll()


# ---- the roll ------------------------------------------------------------------------------------------------------
func _build_roll() -> void:
	var vp := get_viewport().get_visible_rect().size
	var w := minf(vp.x - _s(120), _s(1100))
	_roll = VBoxContainer.new()
	_roll.add_theme_constant_override("separation", _s(14))
	_roll.custom_minimum_size = Vector2(w, 0)
	_roll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# P2-07: the roll is a ScrollScreen body. The top pad starts the text one screen below the bottom edge (as before), and
	# the bottom pad lets the auto-roll reach its end when the last line has left the top edge.
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lead := Control.new()
	lead.custom_minimum_size = Vector2(0, vp.y + _s(40))
	lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(lead)
	var wrap := CenterContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(_roll)
	column.add_child(wrap)
	var tail := Control.new()
	tail.custom_minimum_size = Vector2(0, vp.y)
	tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(tail)
	_scroll = SCROLL.new()
	_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll.auto_speed = ROLL_SPEED
	_scroll.input_pause = 0.0            # input speeds the roll up; it never pauses it
	_scroll.reached_end.connect(_finish)
	_stage.add_child(_scroll)
	# after add_child: ScrollScreen._ready() sets its own scroll mode, so this must come last to hold
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER   # the roll has no visible bar
	_scroll.set_body(column)
	_center(MIP.tracked("THE UNCLE", _s(44), UI.BONE, true, _s(10)))
	_gap(30)
	_section("CREATED BY")
	_row("Created, written and directed by", "Abdul Mueed Lashary")
	_row("Game design and programming", "Abdul Mueed Lashary")
	_row("Story", "Abdul Mueed Lashary")
	_row("Studio", "Lashary Studio  ·  Pakistan")
	_gap(30)
	_section("THE PEOPLE OF THE STORY")
	_row("Noor", "the nephew")
	_row("Chachu Nadeem", "the uncle")
	_row("Sub-Inspector Farhan Ali", "Gulgasht Colony police")
	_row("The attendant", "the last petrol pump before the forest")
	_gap(30)
	_section("SOUND AND MUSIC")
	_row("Original score and sound design", "Lashary Studio")
	_row("Voice performances directed by", "Abdul Mueed Lashary")
	_gap(30)
	_section("BUILT WITH")
	_row("Engine", "Godot Engine 4.7")
	_gap(30)
	_section("LICENSED ASSETS")
	# the file may have Windows line ends: "\r\n\r\n" never split, the whole text was one paragraph and was dropped
	var txt := FileAccess.get_file_as_string("res://assets/licenses/GAME_CREDITS.txt").replace("\r\n", "\n").strip_edges()
	var c := _clean_credits(txt)
	for p in c.lines:
		_small(String(p), w)
	if not (c.cc0_authors as Array).is_empty():
		_gap(14)
		_center(MIP.tracked(I18N.t("SOUNDS FROM FREESOUND.ORG (CC0) BY"), _s(13), UI.DIM, false, _s(2)))
		_small(", ".join(c.cc0_authors), w, UI.BONE)
	_gap(40)
	_section("SPECIAL THANKS")
	_center(UI.label("To everyone who played in the dark - in Pakistan and around the world.", _s(18), UI.BONE))
	_gap(int(vp.y * 0.35 / _scale))
	var fh := CenterContainer.new()
	fh.add_child(MIP.flag_rect(Vector2(_s(120), _s(80))))
	_roll.add_child(fh)
	_center(MIP.tracked(I18N.t("THANK YOU FOR PLAYING"), _s(40), UI.BONE, true, _s(6)))
	_center(MIP.urdu("کھیلنے کا شکریہ", _s(32), UI.BONE))
	_gap(16)
	_center(UI.label("© 2026 Lashary Studio  ·  Made in Pakistan", _s(13), UI.DIM))
	_gap(int(vp.y * 0.55 / _scale))
	_rolling = true


## GAME_CREDITS.txt is the legal record (every file, its author, its licence) and keeps growing with each audio pass.
## For the roll: asset-pack credits as written; every CC0 Freesound file folded into one list of its authors (CC0 needs
## no attribution, but they deserve the thanks); CC-BY lines kept (attribution is required) without the file paths;
## internal notes (review-build disclaimers, pass headers) left out. The full text stays in the menu's CREDITS page.
func _clean_credits(txt: String) -> Dictionary:
	var out_lines: Array[String] = []
	var authors := {}
	var re_user := RegEx.create_from_string("freesound\\.org/people/([^/\\s]+)/")
	var re_date := RegEx.create_from_string("\\d{1,2}\\s+(January|February|March|April|May|June|July|August|September|October|November|December)\\s*20\\d\\d")
	var re_path_only := RegEx.create_from_string("^(assets|res:/)/[^\\s]+$")
	var re_paren_path := RegEx.create_from_string("\\s*\\((assets|res:/)/[^)]*\\)")
	var re_docs := RegEx.create_from_string("[^.]*docs/[^\\s]+\\.(md|json)\\.?")
	for para in txt.split("\n\n", false):
		for raw in para.split("\n", false):
			var ln := raw.strip_edges()
			if ln == "" or ln.begins_with("Created, designed") or ln.begins_with("Built with") or ln.begins_with("#"):
				continue
			var low := ln.to_lower()
			if low.contains("review version") or low.contains("no commercial-release") or low.begins_with("part ") or low.ends_with(":"):
				continue
			if re_date.search(ln) != null and not low.contains(" by "):
				continue   # a work-pass header ("Opening visual repairs — 15 November 2026")
			if re_path_only.search(ln) != null:
				continue   # a bare file path
			ln = re_paren_path.sub(ln, "", true)                    # "(assets/ui/x.wav)" asides
			ln = re_docs.sub(ln, "", true).strip_edges()            # "Original prompts ...: docs/X.md." provenance notes
			var is_cc0 := low.contains("cc0") and not low.contains("cc by") and not low.contains("cc-by")
			if ln.begins_with("assets/") or ln.begins_with("res://") or (is_cc0 and low.contains("freesound.org/people/")):
				if is_cc0:
					for m in re_user.search_all(ln):
						authors[m.get_string(1)] = true
					continue
				# CC-BY: keep the credit, drop the file path in front of it
				var cut := ln.find(" — ")
				ln = ln.substr(cut + 3) if cut > 0 and ln.begins_with("assets/") else ln
			if not out_lines.has(ln):
				out_lines.append(ln)
	var names: Array = authors.keys()
	names.sort_custom(func(a, b) -> bool: return String(a).to_lower() < String(b).to_lower())
	return {"lines": out_lines, "cc0_authors": names}


func _small(text: String, w: float, col: Color = Color(0.52, 0.49, 0.45, 0.95)) -> void:
	var l := UI.label(text, _s(14), col)
	l.text = text   # licence text stays verbatim (no translation)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# a wrapping label in a CenterContainer had no height (the licences vanished): a margin narrows the column instead
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", int(w * 0.11))
	m.add_theme_constant_override("margin_right", int(w * 0.11))
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(l)
	_roll.add_child(m)


func _center(c: Control) -> void:
	var h := CenterContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(c)
	_roll.add_child(h)


func _gap(px: int) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(1, _s(px))
	_roll.add_child(c)


func _section(title: String) -> void:
	_gap(10)
	_center(MIP.tracked(I18N.t(title), _s(24), UI.BONE, true, _s(5)))
	var r := ColorRect.new()
	r.color = UI.BLOOD_HI
	r.custom_minimum_size = Vector2(_s(56), maxf(1.0, 2.0 * _scale))
	_center(r)
	_gap(4)


## role (right-aligned, small tracked caps, dim) | name (left, bone) - the classic film credit column.
func _row(role: String, who: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", _s(28))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var a := MIP.tracked(I18N.t(role).to_upper(), _s(13), UI.DIM, false, _s(2))
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.size_flags_stretch_ratio = 1.0
	a.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var b := UI.label(who, _s(20), UI.BONE)
	b.text = who
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = 1.0
	row.add_child(a)
	row.add_child(b)
	_roll.add_child(row)


func _process(delta: float) -> void:
	_t += delta   # the roll itself is the ScrollScreen's auto-roll; it calls _finish() at its end (reached_end)


func _finish() -> void:
	if _leaving and not _rolling:
		return
	_rolling = false
	_leaving = true
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.8)
	await tw.finished
	done.emit()


func _input(e: InputEvent) -> void:
	if _t < 1.5 or not e.is_pressed() or e.is_echo():
		return
	if not (e is InputEventKey or e is InputEventMouseButton or e is InputEventScreenTouch or e is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()
	if _fast or not _rolling:
		_rolling = true   # a press during the title cards: straight out
		_finish()
		return
	_fast = true
	if _scroll != null:
		_scroll.set_fast(true)
	create_tween().tween_property(_hint, "modulate:a", 0.8, 0.3)
