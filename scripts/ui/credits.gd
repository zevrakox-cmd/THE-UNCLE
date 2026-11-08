extends Control

## CreditsScreen — Police Incident Dossier / Evidence Tape
## Styled in the aesthetic of "Shift at Midnight" / Chilla's Art.
## Press Esc / E / Tap / Click to eject tape and return.

const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const SCROLL_SPEED_PX := 32.0

const CREDITS_LINES := [
	"",
	"==========================================================",
	"    COUNTY SHERIFF'S DEPARTMENT — CRIMINAL ARCHIVES",
	"         INVESTIGATION DOSSIER: CASE #1998-1107",
	"==========================================================",
	"",
	"",
	"[ INCIDENT LOCATION ]",
	"1404 Elm Ridge Road, Suburban Sector",
	"Reported: 02:13 AM — Midnight Hours",
	"",
	"",
	"[ SUSPECT RECORD ]",
	"Subject Name: Uncle Nadeem ('The Uncle')",
	"Classification: Highly Unpredictable / Silent Stalker",
	"Status: UNRESOLVED — STILL AT LARGE",
	"",
	"",
	"[ LEAD INVESTIGATOR ]",
	"Anonymous / Field Detective",
	"",
	"",
	"[ PROCEDURAL AUDIO SURVEILLANCE ]",
	"Godot AudioServer Dynamic Synthesis Engine",
	"Sub-bass Drones • Floorboard Creaks • Radio Hum",
	"",
	"",
	"[ ENVIRONMENTAL EVIDENCE ARCHIVE ]",
	"Low-Poly Human-Made PSX Geometry",
	"Authentic 3D Models & Nearest-Neighbor Filtering",
	"",
	"",
	"[ FORENSIC COMPUTING PLATFORM ]",
	"Godot Engine v4.7.2 (Direct Core Build)",
	"",
	"",
	"[ SURVEILLANCE LOG TESTIMONIAL ]",
	"'He set two plates on the table tonight.",
	" The second plate was never touched.",
	" Do not open the porch door after 2:00 AM.'",
	"",
	"",
	"==========================================================",
	"              — THE NIGHT IS ALWAYS 2:13 AM —",
	"==========================================================",
	"",
	"",
	"Special thanks to every officer and player who survived the night.",
	"",
]

var _clip_box: Control
var _text: Label
var _scroll: float = 0.0
var _vhs_timer: float = 0.0
var _vhs_dot: Label = null
var _timestamp_lbl: Label = null
var _sec: int = 14

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = get_viewport_rect().size
	mouse_filter = Control.MOUSE_FILTER_STOP

	# Black retro monitor background
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.03, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# Faint CRT scanline stripes
	var scanlines := ColorRect.new()
	scanlines.color = Color(0.0, 0.0, 0.0, 0.18)
	scanlines.set_anchors_preset(Control.PRESET_FULL_RECT)
	scanlines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scanlines)

	# Scrolling Evidence Log Container with clipping
	_clip_box = Control.new()
	_clip_box.name = "DossierClipArea"
	_clip_box.clip_contents = true
	_clip_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_clip_box.offset_top = 70.0
	_clip_box.offset_bottom = -70.0
	_clip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clip_box)

	_text = Label.new()
	_text.text = "\n".join(CREDITS_LINES)
	_text.add_theme_font_size_override("font_size", 19)
	_text.add_theme_color_override("font_color", Color(0.86, 0.82, 0.72))
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(860.0, 0.0)
	_text.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_text.offset_left = -430.0
	_text.offset_right = 430.0
	_text.offset_top = 20.0
	_clip_box.add_child(_text)

	# Top Evidence Header Banner
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 36.0
	top_bar.offset_right = -36.0
	top_bar.offset_top = 22.0
	top_bar.offset_bottom = 58.0
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_bar)

	var title_lbl := Label.new()
	title_lbl.text = "■ CASE EVIDENCE #1998-1107 // INCIDENT DOSSIER"
	title_lbl.add_theme_font_size_override("font_size", 15)
	title_lbl.add_theme_color_override("font_color", Color(0.85, 0.45, 0.25))
	top_bar.add_child(title_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(spacer)

	_vhs_dot = Label.new()
	_vhs_dot.text = "● "
	_vhs_dot.add_theme_font_size_override("font_size", 16)
	_vhs_dot.add_theme_color_override("font_color", Color(0.9, 0.15, 0.15))
	top_bar.add_child(_vhs_dot)

	_timestamp_lbl = Label.new()
	_timestamp_lbl.text = "REC [SP]  02:13:14 AM"
	_timestamp_lbl.add_theme_font_size_override("font_size", 14)
	_timestamp_lbl.add_theme_color_override("font_color", Color(0.85, 0.85, 0.75))
	top_bar.add_child(_timestamp_lbl)

	# Bottom Eject Button / Prompt
	var bottom_btn := Button.new()
	bottom_btn.text = "[ 📼 EJECT TAPE // RETURN TO MAIN MENU ]"
	bottom_btn.flat = true
	bottom_btn.add_theme_font_size_override("font_size", 15)
	bottom_btn.add_theme_color_override("font_color", Color(0.72, 0.75, 0.82))
	bottom_btn.add_theme_color_override("font_hover_color", Color(0.95, 0.85, 0.45))
	bottom_btn.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_btn.offset_bottom = -20.0
	bottom_btn.offset_top = -60.0
	bottom_btn.pressed.connect(_close)
	add_child(bottom_btn)

func _process(delta: float) -> void:
	_scroll += delta * SCROLL_SPEED_PX
	_text.offset_top = 20.0 - _scroll

	_vhs_timer += delta
	if _vhs_timer >= 1.0:
		_vhs_timer -= 1.0
		_sec += 1
		if _sec >= 60:
			_sec = 0
		if _timestamp_lbl != null:
			_timestamp_lbl.text = "REC [SP]  02:13:%02d AM" % _sec
		if _vhs_dot != null:
			_vhs_dot.visible = not _vhs_dot.visible

	if _text.offset_top < -(_text.size.y + 60.0):
		_close()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_close()
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		_close()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		_close()

func _close() -> void:
	if get_parent() != null and get_parent() != get_tree().root:
		queue_free()
	else:
		get_tree().change_scene_to_file(MAIN_MENU_SCENE)
