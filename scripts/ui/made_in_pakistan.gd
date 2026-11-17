extends RefCounted
class_name MadeInPakistan
## The game's Pakistani identity, in one place (developer, 16 Nov 2026: "so every player sees it was made in Pakistan,
## and feels proud"). Everything here uses the game's own type and palette (scripts/ui/chilla_ui.gd): IM Fell English SC
## for titles, Inter for UI, Noto Nastaliq for Urdu, bone / blood colours, film grain and scanlines.
##   badge(height)            the flag + "MADE IN PAKISTAN" for the main menu (quiet, small caps, tracked)
##   splash(parent)           the launch card: grain, the flag waving in, LASHARY STUDIO, "Made in Pakistan" (+ Urdu)
##   flag_rect(size)          a UI flag that moves like cloth with a slow light sweep (canvas shader)
##   waving_flag(w, h)        a 3D cloth flag with wind (the petrol-station pole, the car's dash)
##   grain() / vignette()     the full-screen film layers shared with the end credits
##   tracked(text, size, ...) a title label whose letter spacing can be animated (a "tracking in" title reveal)
const I18N := preload("res://scripts/systems/i18n.gd")
const UI := preload("res://scripts/ui/chilla_ui.gd")
const FLAG := "res://assets/ui/pakistan_flag.svg"
const GREEN_HI := Color(0.45, 0.78, 0.55)
static var _splash_done := false


static func flag_texture() -> Texture2D:
	return load(FLAG) as Texture2D if ResourceLoader.exists(FLAG) else null


## A flag that breathes like cloth: the UVs ripple from the hoist to the fly, the folds shade, and a soft band of light
## sweeps across every few seconds. `sweep` 0 turns the light off (the small menu badge).
static func flag_rect(size: Vector2, sweep: float = 1.0) -> TextureRect:
	var f := TextureRect.new()
	f.texture = flag_texture()
	f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f.stretch_mode = TextureRect.STRETCH_SCALE
	f.custom_minimum_size = size
	f.size = size
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float sweep = 1.0;
uniform float amp = 1.0;
void fragment() {
	vec2 uv = UV;
	float k = uv.x;                                   // 0 at the hoist (fixed), 1 at the fly (free)
	float w = sin(TIME * 2.4 - uv.x * 9.0) * 0.5 + sin(TIME * 1.3 - uv.x * 4.0 + uv.y * 3.0) * 0.5;
	uv.y += w * 0.018 * k * amp;
	uv.x += cos(TIME * 2.4 - uv.x * 9.0) * 0.006 * k * amp;
	vec4 c = texture(TEXTURE, uv);
	float shade = 0.86 + 0.14 * w * k;                 // the folds catch the light
	float band = smoothstep(0.18, 0.0, abs(fract(TIME * 0.11) * 2.6 - 0.8 - (uv.x + uv.y * 0.35)));
	c.rgb = c.rgb * shade + vec3(band * 0.22 * sweep);
	// soft edge: the cloth's border is never a hard pixel line
	float edge = smoothstep(0.0, 0.012, uv.x) * smoothstep(0.0, 0.02, uv.y) * smoothstep(1.0, 0.988, uv.x) * smoothstep(1.0, 0.98, uv.y);
	COLOR = vec4(c.rgb, c.a * edge * COLOR.a);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("sweep", sweep)
	m.set_shader_parameter("amp", 1.0 if sweep > 0.0 else 0.5)
	f.material = m
	return f


static func badge(height: float = 18.0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if flag_texture() != null:
		row.add_child(flag_rect(Vector2(height * 1.5, height), 0.0))
	var l := tracked(I18N.t("MADE IN PAKISTAN"), int(height * 0.66), Color(UI.BONE, 0.72), false, 3)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	return row


## A label whose letters are spaced by `spacing` px (FontVariation), so a title can "track in" by tweening it.
static func tracked(text: String, size: int, col: Color, title: bool = true, spacing: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base := UI.font(UI.FONT_TITLE if title else UI.FONT_UI)
	if base != null:
		var fv := FontVariation.new()
		fv.base_font = base
		fv.spacing_glyph = spacing
		l.add_theme_font_override("font", fv)
	return l


static func set_tracking(l: Label, px: float) -> void:
	var fv := l.get_theme_font("font") as FontVariation
	if fv != null:
		fv.spacing_glyph = int(round(px))


## An Urdu line in Noto Nastaliq at a size that matches a Latin line of `size`.
static func urdu(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	I18N.style_text(l, "ur", size, true)
	return l


## Moving film grain over everything (cheap: one hash per pixel).
static func grain(strength: float = 0.06) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float strength = 0.06;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float n = h(floor(FRAGCOORD.xy * 0.5) + floor(TIME * 24.0) * vec2(17.0, 31.0)) - 0.5;
	COLOR = vec4(vec3(n > 0.0 ? 1.0 : 0.0), abs(n) * strength * 2.0);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("strength", strength)
	r.material = m
	return r


static func vignette(strength: float = 0.75) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float strength = 0.75;
void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.25, 1.0);
	COLOR = vec4(0.0, 0.0, 0.0, smoothstep(0.32, 0.85, length(d)) * strength);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("strength", strength)
	r.material = m
	return r


## The launch card (once per launch, skippable with a click / tap / key):
##   grain on black -> the flag fades and waves in -> "LASHARY STUDIO" tracks in -> a thin blood rule draws out ->
##   "MADE IN PAKISTAN" and the Urdu line rise -> everything breathes out together -> the menu.
static func splash(parent: Control) -> void:
	if _splash_done or parent == null:
		return
	_splash_done = true
	var root := ColorRect.new()
	root.color = Color(0, 0, 0, 1)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.z_index = 900
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(root)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(box)
	var flag_holder := CenterContainer.new()
	box.add_child(flag_holder)
	var flag := flag_rect(Vector2(186, 124))
	flag_holder.add_child(flag)
	var studio := tracked("LASHARY STUDIO", 40, UI.BONE, true, 22)
	box.add_child(studio)
	var rule_holder := CenterContainer.new()
	box.add_child(rule_holder)
	var rule := ColorRect.new()
	rule.color = UI.BLOOD_HI
	rule.custom_minimum_size = Vector2(0, 2)
	rule_holder.add_child(rule)
	var made := tracked("MADE IN PAKISTAN", 17, GREEN_HI, false, 7)
	box.add_child(made)
	var ur := urdu("پاکستان میں تیار کردہ", 22, GREEN_HI)
	box.add_child(ur)
	root.add_child(vignette(0.8))
	root.add_child(grain(0.07))
	root.add_child(UI.scanlines(0.18))
	for c in [flag, studio, made, ur]:
		(c as CanvasItem).modulate.a = 0.0
	made.position.y += 8
	var tw := root.create_tween()
	tw.tween_property(flag, "modulate:a", 1.0, 1.0).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(studio, "modulate:a", 1.0, 1.1).set_delay(0.45)
	tw.parallel().tween_method(func(px: float) -> void: set_tracking(studio, px), 22.0, 7.0, 1.6).set_delay(0.45).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(rule, "custom_minimum_size:x", 240.0, 0.9).set_delay(1.0).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(made, "modulate:a", 1.0, 0.8).set_delay(1.35)
	tw.parallel().tween_property(ur, "modulate:a", 1.0, 0.8).set_delay(1.6)
	tw.tween_interval(1.5)
	tw.tween_property(box, "modulate:a", 0.0, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_property(root, "color:a", 0.0, 0.5)
	tw.tween_callback(root.queue_free)
	root.gui_input.connect(func(e: InputEvent) -> void:
		if (e is InputEventMouseButton or e is InputEventScreenTouch or e is InputEventKey) and e.is_pressed() and is_instance_valid(root):
			tw.kill()
			var out := root.create_tween()
			out.tween_property(root, "modulate:a", 0.0, 0.25)
			out.tween_callback(root.queue_free))


## A cloth flag, 2:3, waving in the wind (vertex shader: the free edge moves most, the hoist is fixed on the pole).
static func waving_flag(width: float = 1.5, height: float = 1.0) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2(width, height)
	pm.orientation = PlaneMesh.FACE_Z
	pm.subdivide_width = 16
	pm.subdivide_depth = 4
	var sh := Shader.new()
	# Cloth, not a card (developer, 17 Nov: "the flag is not good"): the wave is measured in metres of the flag (any size
	# waves the same way), the normal follows the folds so the light rolls across them, fold valleys darken, the fabric
	# has a weave and a soft sheen, and the back shows the design the right way round - a sewn, double-sided flag.
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D flag : source_color, filter_linear_mipmap;
uniform float wind = 1.0;
uniform float width_m = 1.5;
varying float fold;
float wave(float x, float y, float t) {
	return sin(t - x * 7.0) * 0.08 + sin(t * 0.6 - x * 3.0 + y * 2.0) * 0.05 + sin(t * 1.7 - x * 13.0 + y * 4.0) * 0.012;
}
void vertex() {
	float k = UV.x;   // 0 at the pole, 1 at the free edge
	float t = TIME * 3.2;
	float a = width_m / 1.5 * wind;
	float w = wave(UV.x, UV.y, t);
	VERTEX.z += w * k * a;
	VERTEX.y -= k * k * 0.05 * width_m / 1.5;
	// slope of the cloth along x → the normal leans with each fold
	float dw = (wave(UV.x + 0.01, UV.y, t) * (k + 0.01) - w * k) / 0.01;
	NORMAL = normalize(vec3(-dw * a / width_m, 0.0, 1.0));
	fold = clamp(0.5 + dw * 0.9, 0.0, 1.0);
}
void fragment() {
	vec2 uv = UV;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		if (uv.x > 0.25) uv.x = 1.25 - uv.x;   // the green field reads correctly from behind; the white stays at the pole
	}
	vec3 c = texture(flag, uv).rgb;
	c = mix(c, c * vec3(0.93, 0.92, 0.88), step(0.6, c.g * c.r));   // cloth white, not paper white
	float weave = 0.94 + 0.06 * sin(uv.x * 900.0) * sin(uv.y * 600.0);
	ALBEDO = c * weave * mix(0.72, 1.0, fold);
	ROUGHNESS = 0.78;
	SPECULAR = 0.25;
	RIM = 0.25;
	RIM_TINT = 0.6;
	BACKLIGHT = c * 0.18;   // thin fabric: light from behind glows through
	EMISSION = c * 0.025;   // just enough that the green never reads as black at night
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("flag", flag_texture())
	mat.set_shader_parameter("width_m", width)
	pm.subdivide_width = maxi(16, int(width * 24.0))
	pm.subdivide_depth = maxi(4, int(height * 10.0))
	var mi := MeshInstance3D.new()
	mi.name = "PakistanFlag"
	mi.mesh = pm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("psx_disable", true)
	mi.set_meta("static_batch_exclude", true)   # it moves (vertex shader): never merged into a static batch
	return mi
