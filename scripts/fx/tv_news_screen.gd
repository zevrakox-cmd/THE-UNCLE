extends Node
class_name TvNewsScreen
## The picture shown on the house TVs: a live-rendered fictional local news bulletin ("GULSHAN 24 NEWS": headline band, location map card,
## clock, scrolling ticker) or loud static. It is a 2D SubViewport used as the TV screen surface's texture, so nothing is added to the 3D scene
## and the screen keeps working with the model's own screen UVs. Rendering is only enabled while a TV is actually showing it.

const I18N := preload("res://scripts/systems/i18n.gd")
const SIZE := Vector2i(640, 360)
## The TV model's screen quad uses the middle band of the texture (v 0.2137 .. 0.7863); remap so the whole picture fills the glass.
const SCREEN_V0 := 0.213694
const SCREEN_V1 := 0.786306

const HEADLINES := [
	["MISSING PERSONS", "Two residents of Gulgasht Colony unaccounted for since Tuesday"],
	["THIRD REPORT FILED", "Police take a new missing-person report this evening"],
	["POLICE ADVISORY", "Residents asked to lock all doors after dark"],
]
const TICKER := "   GULGASHT COLONY: TWO RESIDENTS MISSING SINCE TUESDAY   •   THIRD REPORT FILED THIS EVENING   •   CITY POLICE ADVISE RESIDENTS TO LOCK ALL DOORS AFTER DARK   •   ANYONE WITH INFORMATION IS ASKED TO COME FORWARD   •   WEATHER: HEAVY RAIN EXPECTED OVERNIGHT   "

var _vp: SubViewport
var _news: Control
var _static_rect: ColorRect
var _ticker: Label
var _ticker_w: float = 1.0
var _head_a: Label
var _head_b: Label
var _clock: Label
var _live_dot: ColorRect
var _t: float = 0.0
var _headline_i: int = 0
var _headline_t: float = 0.0
var _mode: String = "off"
var _anchor_frame: AtlasTexture = null
var _speech_left: float = 0.0
var _speech_time: float = 0.0
const MOUTH_FRAMES: Array[int] = [0, 1, 2, 1, 0, 2, 0, 1]

func speak_for(seconds: float) -> void:
	_speech_left = maxf(seconds, 0.0)
	_speech_time = 0.0


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.transparent_bg = false
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_build_news()
	_build_static()
	set_mode("off")


func _build_news() -> void:
	_news = Control.new()
	_news.size = Vector2(SIZE)
	_vp.add_child(_news)
	# studio backdrop: deep blue gradient
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.03, 0.07, 0.17), Color(0.07, 0.17, 0.34)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 1)
	gt.width = 64
	gt.height = 64
	var bg := TextureRect.new()
	bg.texture = gt
	bg.size = Vector2(SIZE)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_news.add_child(bg)
	# location card (map of the "enclave": road grid + red pin)
	var card := ColorRect.new()
	card.color = Color(0.9, 0.92, 0.95, 0.96)
	card.position = Vector2(372, 40)
	card.size = Vector2(240, 170)
	_news.add_child(card)
	for i in 5:
		var h := ColorRect.new()
		h.color = Color(0.62, 0.66, 0.72)
		h.position = Vector2(8, 14 + i * 32)
		h.size = Vector2(224, 5 if i != 2 else 9)
		card.add_child(h)
	for i in 6:
		var v := ColorRect.new()
		v.color = Color(0.62, 0.66, 0.72)
		v.position = Vector2(14 + i * 40, 8)
		v.size = Vector2(5 if i != 3 else 9, 154)
		card.add_child(v)
	var park := ColorRect.new()
	park.color = Color(0.58, 0.74, 0.58)
	park.position = Vector2(54, 50)
	park.size = Vector2(54, 40)
	card.add_child(park)
	var pin := Polygon2D.new()
	pin.polygon = PackedVector2Array([Vector2(0, 0), Vector2(-12, -26), Vector2(-5, -36), Vector2(5, -36), Vector2(12, -26)])
	pin.color = Color(0.82, 0.08, 0.1)
	pin.position = Vector2(150, 100)
	card.add_child(pin)
	var pin_dot := ColorRect.new()
	pin_dot.color = Color(1, 1, 1)
	pin_dot.position = Vector2(145, 68)
	pin_dot.size = Vector2(10, 10)
	card.add_child(pin_dot)
	var map_label := _label("GULGASHT COLONY", 15, Color(0.1, 0.12, 0.2))
	map_label.position = Vector2(10, 146)
	map_label.size = Vector2(220, 24)
	map_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(map_label)
	# Four aligned stock frames: neutral, two mouth shapes, blink. This is
	# a pre-rendered fictional actor, so mobile pays no extra 3D viewport cost.
	_anchor_frame = AtlasTexture.new()
	_anchor_frame.atlas = load("res://assets/story_art/tv_anchor_atlas.png") as Texture2D
	_anchor_frame.region = Rect2(0, 0, 384, 256)
	var anchor_picture: TextureRect = TextureRect.new()
	anchor_picture.texture = _anchor_frame
	anchor_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	anchor_picture.position = Vector2(8, 30)
	anchor_picture.size = Vector2(348, 232)
	anchor_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	anchor_picture.stretch_mode = TextureRect.STRETCH_SCALE
	anchor_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_news.add_child(anchor_picture)
	# top bar: LIVE tag, channel, clock
	var bar := ColorRect.new()
	bar.color = Color(0.0, 0.0, 0.0, 0.55)
	bar.size = Vector2(SIZE.x, 30)
	_news.add_child(bar)
	_live_dot = ColorRect.new()
	_live_dot.color = Color(0.9, 0.1, 0.1)
	_live_dot.position = Vector2(14, 8)
	_live_dot.size = Vector2(14, 14)
	_news.add_child(_live_dot)
	var live := _label("LIVE", 18, Color(1, 1, 1))
	live.position = Vector2(34, 3)
	live.size = Vector2(170, 26)
	_news.add_child(live)
	var chan := _label("GULGASHT 24 NEWS", 18, Color(0.85, 0.9, 1.0))
	chan.position = Vector2(250, 3)
	chan.size = Vector2(285, 26)
	_news.add_child(chan)
	_clock = _label("21:47", 18, Color(1, 1, 1))
	_clock.position = Vector2(572, 3)
	_clock.size = Vector2(65, 26)
	_clock.text_direction = Control.TEXT_DIRECTION_LTR
	_news.add_child(_clock)
	# lower third: red headline band, white subline, ticker
	var band := ColorRect.new()
	band.color = Color(0.72, 0.06, 0.08)
	band.position = Vector2(0, 262)
	band.size = Vector2(SIZE.x, 38)
	_news.add_child(band)
	var sub := ColorRect.new()
	sub.color = Color(0.95, 0.96, 0.98)
	sub.position = Vector2(0, 300)
	sub.size = Vector2(SIZE.x, 28)
	_news.add_child(sub)
	_head_a = _label("", 26, Color(1, 1, 1))
	_head_a.position = Vector2(16, 262)
	_head_a.size = Vector2(608, 38)
	_head_a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if I18N.is_ur_ui() else HORIZONTAL_ALIGNMENT_LEFT
	_news.add_child(_head_a)
	_head_b = _label("", 17, Color(0.08, 0.1, 0.18))
	_head_b.position = Vector2(16, 304)
	_head_b.size = Vector2(608, 28)
	_head_b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if I18N.is_ur_ui() else HORIZONTAL_ALIGNMENT_LEFT
	_news.add_child(_head_b)
	var tick_bg := ColorRect.new()
	tick_bg.color = Color(0.04, 0.05, 0.09)
	tick_bg.position = Vector2(0, 328)
	tick_bg.size = Vector2(SIZE.x, 32)
	tick_bg.clip_contents = true
	_news.add_child(tick_bg)
	_ticker = _label(TICKER, 18, Color(1.0, 0.9, 0.4))
	_ticker.position = Vector2(0, 3)
	tick_bg.add_child(_ticker)
	_ticker_w = maxf(1.0, _ticker.get_minimum_size().x)
	if I18N.is_ur_ui():
		_ticker.position.x = float(SIZE.x) - _ticker_w
	# faint scanlines over the whole picture
	var scan := ColorRect.new()
	scan.size = Vector2(SIZE)
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nvoid fragment(){ float l = 0.5 + 0.5 * sin(FRAGCOORD.y * 3.14159); COLOR = vec4(0.0, 0.0, 0.0, mix(0.0, 0.16, l)); }"
	sm.shader = sh
	scan.material = sm
	scan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_news.add_child(scan)
	_set_headline(0)


func _build_static() -> void:
	_static_rect = ColorRect.new()
	_static_rect.size = Vector2(SIZE)
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nuniform float t = 0.0;\nfloat h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233)) + t) * 43758.5453); }\nvoid fragment(){ vec2 q = floor(FRAGCOORD.xy / 2.0); float n = h(q); float band = step(0.985, h(vec2(floor(FRAGCOORD.y / 6.0), t))) * 0.35; float v = clamp(n * 0.85 + band, 0.0, 1.0); COLOR = vec4(vec3(v), 1.0); }"
	sm.shader = sh
	_static_rect.material = sm
	_static_rect.visible = false
	_vp.add_child(_static_rect)


func _label(text: String, font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = I18N.t(text)
	I18N.style_text(l, I18N.ui_lang(), font_size)
	# This feed has fixed studio coordinates. Shape Urdu right-to-left without
	# mirroring those coordinates beyond the 640px viewport's right edge.
	l.layout_direction = Control.LAYOUT_DIRECTION_LTR
	l.grow_horizontal = Control.GROW_DIRECTION_END
	l.add_theme_color_override("font_color", col)
	return l


func _set_headline(i: int) -> void:
	_headline_i = i % HEADLINES.size()
	_head_a.text = I18N.t(String(HEADLINES[_headline_i][0]))
	_head_b.text = I18N.t(String(HEADLINES[_headline_i][1]))


## "news" | "static" | "off". While "off" the viewport does not render at all.
func set_mode(mode: String) -> void:
	_mode = mode
	if mode != "news":
		_speech_left = 0.0
	if _vp == null:
		return
	_news.visible = mode == "news"
	_static_rect.visible = mode == "static"
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if mode == "off" else SubViewport.UPDATE_ALWAYS


func _process(delta: float) -> void:
	if _mode == "off":
		return
	_t += delta
	if _mode == "static":
		(_static_rect.material as ShaderMaterial).set_shader_parameter("t", fmod(_t * 37.0, 100.0))
		return
	_speech_left = maxf(0.0, _speech_left - delta)
	_speech_time += delta
	if _anchor_frame != null:
		var frame_index: int = 0
		if _speech_left > 0.0:
			frame_index = MOUTH_FRAMES[int(_speech_time * 7.0) % MOUTH_FRAMES.size()]
		if fmod(_t, 5.3) < 0.12:
			frame_index = 3
		_anchor_frame.region = Rect2((frame_index % 2) * 384, floori(float(frame_index) / 2.0) * 256, 384, 256)
	if I18N.is_ur_ui():
		_ticker.position.x += delta * 70.0
		if _ticker.position.x > float(SIZE.x):
			_ticker.position.x = -_ticker_w
	else:
		_ticker.position.x -= delta * 70.0
		if _ticker.position.x < -_ticker_w:
			_ticker.position.x += _ticker_w
	_headline_t += delta
	if _headline_t > 6.0:
		_headline_t = 0.0
		_set_headline(_headline_i + 1)
	_live_dot.modulate.a = 0.55 + 0.45 * sin(_t * 4.0)


## Material for a TV screen surface. The resource name stays "TVScreenOn" so later steps can still find the screen surface.
func screen_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = "TVScreenOn"
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _vp.get_texture()
	m.albedo_color = Color(0.92, 0.95, 1.0)
	m.uv1_scale = Vector3(1.0, 1.0 / (SCREEN_V1 - SCREEN_V0), 1.0)
	m.uv1_offset = Vector3(0.0, -SCREEN_V0 / (SCREEN_V1 - SCREEN_V0), 0.0)
	m.texture_repeat = false
	return m
