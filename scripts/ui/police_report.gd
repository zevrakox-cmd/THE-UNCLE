extends CanvasLayer
## The police case file shown after a survived ending (developer, 16 Nov: the doppelganger reveal). A typed report on
## paper with four exhibit photographs from things the player has seen: the boy's identity card and bus pass from the
## cellar box, Noor's photograph from the album, and young Nadeem from the hall. It says the real Nadeem was dead before
## Noor arrived, so the two men who held him were not Nadeem; past that, the players build their own theories.
##   await PoliceReport.present(parent)   # returns when the player presses a key (or after MAX_SECONDS)

const I18N := preload("res://scripts/systems/i18n.gd")
const SCROLL := preload("res://scripts/ui/scroll_screen.gd")
const MIN_SECONDS := 4.0
const MAX_SECONDS := 120.0

const TITLE := "PUNJAB POLICE - CASE FILE 114/26 - GULGASHT COLONY, MULTAN"
const BODY := [
	"Statement of the survivor, Noor, recorded at 06:10 after he reached the patrol car on the forest road.",
	"The remains of Nadeem, 54, owner of the house in Gulgasht Colony, were recovered from under the cold room in his own cellar. The medical officer places his death at least eleven days before Noor arrived: before the first missing-person report in the colony was filed.",
	"The man who opened the door to Noor, served him dinner and later held him at the outbuilding was therefore not Nadeem. Neighbours describe two men with Nadeem's face seen in the past week, at times at the same hour in two places.",
	"Both were cornered at the outbuilding at dawn and are recorded as dealt with. No bodies were logged.",
]
const EXHIBITS := [
	["res://assets/textures/props/cellar/id_card_boy.png", "A: identity card, cellar box"],
	["res://assets/textures/props/cellar/bus_pass.png", "B: bus pass, cellar box"],
	["res://assets/textures/props/cellar/photo_arham.png", "C: photograph, the survivor"],
	["res://assets/textures/props/house/family_chacha_young.png", "D: Nadeem, family photograph"],
]
const HINT := "Press any key to continue"

signal closed

var _shown_at := 0.0
var _done := false


static func present(parent: Node) -> void:
	var card := (load("res://scripts/ui/police_report.gd") as GDScript).new() as CanvasLayer
	parent.add_child(card)
	await card.closed
	card.queue_free()


func _ready() -> void:
	layer = 126
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.modulate.a = 0.0
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.025, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var vp := get_viewport().get_visible_rect().size
	var small := vp.x < 900.0
	var margin := 16.0 if small else maxf(40.0, vp.x * 0.12)
	var paper := PanelContainer.new()
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	paper.offset_left = margin
	paper.offset_right = -margin
	paper.offset_top = 16.0 if small else 28.0
	paper.offset_bottom = -(16.0 if small else 28.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.86, 0.83, 0.74)
	sb.set_content_margin_all(14.0 if small else 28.0)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 12
	paper.add_theme_stylebox_override("panel", sb)
	root.add_child(paper)
	# P2-07: the file scrolls by touch drag, wheel or the right stick (ScrollScreen; no auto-roll here)
	var scroll = SCROLL.new()
	paper.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 12)
	scroll.set_body(col)
	var ink := Color(0.1, 0.09, 0.08)
	var title := Label.new()
	title.text = I18N.t(TITLE)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 17 if small else 22)
	title.add_theme_color_override("font_color", Color(0.35, 0.05, 0.04))
	col.add_child(title)
	var rule := ColorRect.new()
	rule.color = Color(0.35, 0.05, 0.04, 0.7)
	rule.custom_minimum_size = Vector2(0, 2)
	col.add_child(rule)
	for para: String in BODY:
		var l := Label.new()
		l.text = I18N.t(para)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 15 if small else 18)
		l.add_theme_color_override("font_color", ink)
		col.add_child(l)
	var shots: Container = GridContainer.new() if small else HBoxContainer.new()
	if shots is GridContainer:
		(shots as GridContainer).columns = 2
	shots.add_theme_constant_override("separation", 14)
	col.add_child(shots)
	var photo_h := 110.0 if small else 150.0
	for ex: Array in EXHIBITS:
		if not ResourceLoader.exists(String(ex[0])):
			continue
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var frame := PanelContainer.new()
		var fs := StyleBoxFlat.new()
		fs.bg_color = Color(0.97, 0.96, 0.93)
		fs.set_content_margin_all(6.0)
		frame.add_theme_stylebox_override("panel", fs)
		var tr := TextureRect.new()
		tr.texture = load(String(ex[0])) as Texture2D
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(0, photo_h)
		frame.add_child(tr)
		cell.add_child(frame)
		var cap := Label.new()
		cap.text = I18N.t(String(ex[1]))
		cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.add_theme_font_size_override("font_size", 12 if small else 14)
		cap.add_theme_color_override("font_color", ink)
		cell.add_child(cap)
		shots.add_child(cell)
	var hint := Label.new()
	hint.text = I18N.t(HINT)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.3, 0.28, 0.25))
	col.add_child(hint)
	# on a touch screen a tap scrolls the file: a button closes it
	var go := Button.new()
	go.text = I18N.t("Continue")
	go.custom_minimum_size = Vector2(180, 48)
	go.size_flags_horizontal = Control.SIZE_SHRINK_END
	go.pressed.connect(func() -> void:
		if Time.get_ticks_msec() / 1000.0 - _shown_at >= MIN_SECONDS:
			_close())
	col.add_child(go)
	create_tween().tween_property(root, "modulate:a", 1.0, 1.4)
	_shown_at = Time.get_ticks_msec() / 1000.0
	# the test harness (any user command-line argument) does not wait for a reader
	var wait := 6.0 if not OS.get_cmdline_user_args().is_empty() else MAX_SECONDS
	get_tree().create_timer(wait, true, false, true).timeout.connect(_close)


func _input(event: InputEvent) -> void:
	if Time.get_ticks_msec() / 1000.0 - _shown_at < MIN_SECONDS:
		return
	# P2-07: the scroll keys and the d-pad scroll the file, they do not close it. A touch tap arrives as an emulated
	# mouse click (device -1): it must not close the file during a drag. The Continue button is the touch close.
	for a: StringName in [&"ui_up", &"ui_down", &"ui_page_up", &"ui_page_down"]:
		if event.is_action(a):
			return
	var click := event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION
	var pressed := (event is InputEventKey and (event as InputEventKey).pressed and not event.is_echo()) \
			or click \
			or (event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed)
	if pressed:
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	if _done:
		return
	_done = true
	closed.emit()
