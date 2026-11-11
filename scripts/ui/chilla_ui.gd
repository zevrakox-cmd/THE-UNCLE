extends RefCounted
## ChillaUI: shared look for every menu (main, settings, pause) and the HUD palette.
## Style: stark black, bone-white text, dried-blood red accents, hard edges, no gradients/rounding, uppercase,
## wide letter spacing. Reads like a 90s PSX horror front-end.

const BG := Color(0.010, 0.010, 0.014, 1.0)
const PANEL := Color(0.028, 0.026, 0.030, 0.97)
const LINE := Color(0.20, 0.17, 0.16, 1.0)
const BONE := Color(0.86, 0.83, 0.76, 1.0)
const DIM := Color(0.52, 0.49, 0.45, 1.0)
const BLOOD := Color(0.56, 0.04, 0.05, 1.0)
const BLOOD_HI := Color(0.86, 0.10, 0.09, 1.0)
const I18N := preload("res://scripts/systems/i18n.gd")
const FONT_TITLE := "res://assets/ui/fonts/IMFellEnglishSC-Regular.ttf"
const FONT_UI := "res://assets/ui/fonts/Inter-Variable.ttf"

static var _fonts: Dictionary = {}
static var _ui_streams: Dictionary = {}


## Procedural UI sounds: "hover" = soft low tick, "click" = dull wooden knock + faint high ping, "back" = lower knock.
static func _ui_stream(kind: String) -> AudioStreamWAV:
	if _ui_streams.has(kind):
		return _ui_streams[kind]
	var recording: String = "res://assets/audio/ui/" + String({"hover": "tick_001", "click": "click_001", "back": "back_001"}.get(kind, "click_001")) + ".wav"
	if ResourceLoader.exists(recording):
		var sample := load(recording) as AudioStreamWAV
		if sample != null:
			_ui_streams[kind] = sample
			return sample
	var rate := 22050
	var dur := 0.07 if kind == "hover" else 0.16
	var n := int(dur * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var f0 := 520.0 if kind == "hover" else (150.0 if kind == "click" else 105.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var lp := 0.0
	for i in n:
		var t := float(i) / float(rate)
		var body := sin(TAU * (f0 + 60.0 * exp(-t / 0.02)) * t) * exp(-t / (0.02 if kind == "hover" else 0.05))
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.25
		var tick := lp * exp(-t / 0.004) * 0.5
		var ping := sin(TAU * 1180.0 * t) * exp(-t / 0.05) * (0.12 if kind == "click" else 0.0)
		var v := clampf((body * 0.8 + tick + ping) * (0.35 if kind == "hover" else 0.6), -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	_ui_streams[kind] = w
	return w


static func play_ui(host: Node, kind: String) -> void:
	if host == null or not host.is_inside_tree():
		return
	var p := AudioStreamPlayer.new()
	p.stream = _ui_stream(kind)
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.finished.connect(p.queue_free)
	host.add_child(p)
	p.play()


static func font(path: String) -> Font:
	if _fonts.has(path):
		return _fonts[path]
	var f: Font = null
	if ResourceLoader.exists(path):
		f = load(path) as Font
	_fonts[path] = f
	return f


static func flat(bg: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 0, pad: Vector2 = Vector2(14, 8)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = pad.x
	sb.content_margin_right = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_bottom = pad.y
	return sb


static func label(text: String, size: int = 16, color: Color = BONE, title: bool = false) -> Label:
	var l := Label.new()
	l.text = I18N.t(text)   # UI language (Urdu when chosen; English keys are the source)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if I18N.is_ur_ui():
		I18N.style_text(l, "ur", int(size * (0.62 if title else 1.0)), title)   # Nastaliq for big titles (tall glyphs: smaller point size), Naskh for UI text
	else:
		var f := font(FONT_TITLE if title else FONT_UI)
		if f != null:
			l.add_theme_font_override("font", f)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Text button: bone text; on hover/focus a blood-red bar appears on the left and the text brightens.
static func button(text: String, size: int = 22, align_left: bool = true) -> Button:
	var b := Button.new()
	b.text = I18N.t(text)
	b.flat = false
	b.focus_mode = Control.FOCUS_ALL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT if align_left else HORIZONTAL_ALIGNMENT_CENTER
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", size)
	if I18N.is_ur_ui():
		I18N.style_text(b, "ur", int(size * 0.84))   # Urdu glyphs run taller: keep the menu column inside the screen
	else:
		var f := font(FONT_UI)
		if f != null:
			b.add_theme_font_override("font", f)
	b.add_theme_color_override("font_color", DIM)
	b.add_theme_color_override("font_hover_color", BONE)
	b.add_theme_color_override("font_focus_color", BONE)
	b.add_theme_color_override("font_pressed_color", BLOOD_HI)
	b.add_theme_color_override("font_disabled_color", Color(0.25, 0.24, 0.23))
	var normal := flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, Vector2(18, 9))
	var hot := flat(Color(0.09, 0.01, 0.015, 0.85), BLOOD, 0, Vector2(18, 9))
	hot.border_width_left = 4
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("focus", hot)
	b.add_theme_stylebox_override("pressed", hot)
	b.add_theme_stylebox_override("disabled", normal)
	b.mouse_entered.connect(func() -> void: if not b.disabled: play_ui(b, "hover"))
	b.focus_entered.connect(func() -> void: if not b.disabled: play_ui(b, "hover"))
	b.pressed.connect(func() -> void: play_ui(b, "back" if text.begins_with("BACK") or text == "STAY" else "click"))
	return b


static func divider(width: float = 2.0) -> ColorRect:
	var r := ColorRect.new()
	r.color = LINE
	r.custom_minimum_size = Vector2(0, width)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Scanline overlay: a tiled 1x4 texture, drawn over everything for the CRT/PSX feel.
static func scanlines(alpha: float = 0.22) -> TextureRect:
	var img := Image.create(1, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.set_pixel(0, 0, Color(0, 0, 0, alpha))
	img.set_pixel(0, 1, Color(0, 0, 0, alpha * 0.4))
	var t := TextureRect.new()
	t.texture = ImageTexture.create_from_image(img)
	t.stretch_mode = TextureRect.STRETCH_TILE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Persisted display options that A11y does not own (fullscreen / vsync). Applied at the start of the main menu.
const VIDEO_CFG := "user://video.cfg"

static func load_video() -> Dictionary:
	var cf := ConfigFile.new()
	var d := {"fullscreen": false, "vsync": true}
	if cf.load(VIDEO_CFG) == OK:
		d["fullscreen"] = bool(cf.get_value("video", "fullscreen", false))
		d["vsync"] = bool(cf.get_value("video", "vsync", true))
	return d


static func apply_video(_d: Dictionary = {}) -> void:
	(load("res://scripts/systems/graphics_settings.gd") as GDScript).call("apply_all", Engine.get_main_loop() as SceneTree)


static func save_video(d: Dictionary) -> void:
	var cf := ConfigFile.new()
	cf.set_value("video", "fullscreen", d["fullscreen"])
	cf.set_value("video", "vsync", d["vsync"])
	cf.save(VIDEO_CFG)
