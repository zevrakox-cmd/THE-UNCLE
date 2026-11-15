extends CanvasLayer

## PSXEffects — full-screen Chilla's Art / PSX horror shader stack.
## Layers (top to bottom in shader): barrel CRT warp -> interlaced scanlines
## -> phosphor bloom -> depth-aware fog/dither -> 3-layer breathing grain
## -> per-Act color grade -> vignette + jitter wobble -> static / sync-loss
## burst on UI-open and jumpscare. Godot 4 / GL Compatibility / mobile.

## Opt-in only: the default path creates no screen shader or back-buffer copy.
@export var enabled: bool = false:
	set(value):
		enabled = value
		if is_node_ready():
			_apply_enabled()
@export var dither_strength: float = 0.10
@export var scanline_strength: float = 0.0
@export var vignette_strength: float = 0.38
@export var color_temperature: float = 0.02
@export var wobble_enabled: bool = true
@export var wobble_strength: float = 0.0005
## 0.0 = flat, ~0.10 = noticeable CRT bulge
@export var crt_curve: float = 0.0
## 0..1 — how much film grain is added on top
@export var grain_strength: float = 0.04
## 0..1 — VHS-style horizontal bleed
@export var phosphor_strength: float = 0.03
## 0..1 — distance fog noise density
@export var depth_fog: float = 0.5
## 0..1 — 2x2 ordered dither strength on top of the existing Bayer
@export var pixel_grid_strength: float = 0.08
## 0..1 — red channel bleed around bright pixels (halation)
@export var halation_strength: float = 0.0   # was 0.20: the red bleed drew red outlines around every bright edge in the dark
## 0..1 — RGB channel radial offset at the screen edges
@export var chromatic_aberration: float = 0.0
var quantize_mix: float = 1.0
## 0..1 — per-frame grain opacity breathing (amplitude)
@export var grain_breathing: float = 0.35
## 0..1 — top + bottom black letterbox bar intensity
@export var letterbox_strength: float = 0.0
## 0..1 — random white pixel burst density
@export var glitch_pixel_strength: float = 0.004
## 0..1 — horizontal tape tracking tearing intensity
@export var tape_tear_strength: float = 0.0
## 0..1 — maximum time-based fog density (grows with night elapsed)
@export var time_fog_max: float = 0.0

var _shader: ShaderMaterial
var _color_rect: ColorRect
var _time: float = 0.0
var dread_level: float = 0.0
var _dread_target: float = 0.0

# Static-burst / sync-loss state (driven by UI-open and jumpscare)
var _static_timer: float = 0.0          # full-screen static burst remaining (s)
var _static_intensity: float = 0.0      # current static amount (smoothed)
var _sync_loss_timer: float = 0.0       # horizontal hold break remaining (s)
var _sync_loss_strength: float = 0.0    # current sync break amount (smoothed)
# UI-open latch so we fire one burst per opening, not every frame
var _was_ui_open: bool = false
# Snapshot of Night.phase as int (0..4) for the color grade
var _last_phase: int = -1

## Set the current dread level (0..1). The grain + scanlines grow with dread.
func set_dread_level(level: float) -> void:
	_dread_target = clampf(level, 0.0, 1.0)

## Manual trigger for a jumpscare-style static burst (also fires from Game.is_ui_open()).
func trigger_jumpscare_burst() -> void:
	_static_timer = 0.32
	_sync_loss_timer = 0.55

func _ready() -> void:
	layer = 101
	visible = false
	# The Settings toggle only writes A11y.psx_effects_enabled; follow it here.
	var a11y := _try_get_autoload("A11y")
	if a11y != null and "psx_effects_enabled" in a11y:
		a11y.connect("settings_changed", _sync_with_settings)
		enabled = bool(a11y.get("psx_effects_enabled"))
	_apply_enabled()
	(load("res://scripts/systems/graphics_settings.gd") as GDScript).call("apply_display_look", get_tree())
	(load("res://scripts/ui/mobile/extra_prefs.gd") as GDScript).call("apply_grain", get_tree())   # Film grain setting at startup

func _sync_with_settings() -> void:
	var a11y := _try_get_autoload("A11y")
	if a11y == null:
		return
	var want := bool(a11y.get("psx_effects_enabled"))
	if want != enabled:
		enabled = want
	# Scanlines / vignette sliders and the Brightness option are applied for real, not just stored
	(load("res://scripts/systems/graphics_settings.gd") as GDScript).call("apply_display_look", get_tree())

func _apply_enabled() -> void:
	# Hide first: never display an uninitialized material or leave a frozen
	# overlay on screen when the setting changes at runtime.
	visible = false
	set_process(enabled)
	_static_timer = 0.0
	_sync_loss_timer = 0.0
	_static_intensity = 0.0
	_sync_loss_strength = 0.0
	_was_ui_open = false
	# C.5: Chilla's-Art-style PSX look: render the 3D world at low resolution (UI stays sharp) when the effect is on.
	(load("res://scripts/systems/graphics_settings.gd") as GDScript).call("apply_scale", get_tree())   # PSX low-res factor x the Render scale option
	_apply_world_materials(enabled)
	if not enabled:
		return
	if _shader == null:
		_shader = ShaderMaterial.new()
		_shader.shader = _make_shader()
		_color_rect = ColorRect.new()
		_color_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_color_rect.material = _shader
		add_child(_color_rect)
	# CanvasItem hint_screen_texture supplies its own automatic screen copy.
	# Populate every uniform before the first visible frame.
	_process(0.0)
	visible = true

## PS1 world materials (vertex wobble + affine warp) on every mesh, now and as new ones enter the tree.
const PsxMaterials := preload("res://scripts/fx/psx_materials.gd")

func _apply_world_materials(on: bool) -> void:
	var tree := get_tree()
	if tree == null:
		return
	if on:
		PsxMaterials.apply_tree.call_deferred(tree.root)
		if not tree.node_added.is_connected(_on_node_added):
			tree.node_added.connect(_on_node_added)
	else:
		if tree.node_added.is_connected(_on_node_added):
			tree.node_added.disconnect(_on_node_added)
		PsxMaterials.revert_tree(tree.root)


func _on_node_added(n: Node) -> void:
	if is_instance_valid(n) and n is GeometryInstance3D:
		PsxMaterials.apply_node.call_deferred(n)

func _exit_tree() -> void:
	var tree := get_tree()
	if tree != null and tree.node_added.is_connected(_on_node_added):
		tree.node_added.disconnect(_on_node_added)
	var a11y := _try_get_autoload("A11y")
	if a11y != null and a11y.is_connected("settings_changed", _sync_with_settings):
		a11y.disconnect("settings_changed", _sync_with_settings)


func _process(delta: float) -> void:
	if not enabled:
		return
	_time += delta
	if _shader == null:
		return
	# Smooth dread toward target (~0.7s to converge)
	dread_level = lerpf(dread_level, _dread_target, clampf(delta * 1.5, 0.0, 1.0))

	# Detect UI-open transitions -> fire a static burst
	# Game is an autoload Node; check safely without hard dependency.
	var ui_open: bool = false
	var g := _try_get_autoload("Game")
	if g and g.has_method("is_ui_open"):
		ui_open = bool(g.is_ui_open())
	if ui_open and not _was_ui_open:
		_static_timer = 0.30
		_sync_loss_timer = 0.50
	_was_ui_open = ui_open

	# Count down burst timers
	_static_timer = maxf(0.0, _static_timer - delta)
	_sync_loss_timer = maxf(0.0, _sync_loss_timer - delta)
	# Smooth the burst envelopes so they don't pop on/off
	var target_static: float = 1.0 if _static_timer > 0.0 else 0.0
	var target_sync: float = 1.0 if _sync_loss_timer > 0.0 else 0.0
	_static_intensity = lerpf(_static_intensity, target_static, clampf(delta * 8.0, 0.0, 1.0))
	_sync_loss_strength = lerpf(_sync_loss_strength, target_sync, clampf(delta * 10.0, 0.0, 1.0))

	# Pull current Act from the Night autoload
	var phase: int = _read_night_phase()
	_last_phase = phase

	# Flashlight state — coarser grain when the light is off
	var flashlight_on: bool = true
	var cam: Camera3D = _find_active_camera()
	var cam_forward: Vector3 = Vector3(0.0, 0.0, -1.0)
	if cam:
		cam_forward = -cam.global_transform.basis.z
		var p: Node = cam.get_parent()
		while p and not p.has_method("is_flashlight_on"):
			p = p.get_parent()
		if p and p.has_method("is_flashlight_on"):
			flashlight_on = bool(p.is_flashlight_on())

	# Push to shader
	_push_shader("time", _time)
	_push_shader("dither_strength", dither_strength)
	_push_shader("scanline_strength", scanline_strength * (1.0 + dread_level * 0.45))
	_push_shader("vignette_strength", vignette_strength * (1.0 + dread_level * 0.20))
	# Reduced-color accessibility: zero the per-Act color grading offsets so
	# colorblind players see a stable palette. Temperature tint still applies
	# because that's a brightness cue, not a hue cue.
	var a11y := _try_get_autoload("A11y")
	var reduced_color: bool = (a11y != null and "reduced_color" in a11y and bool(a11y.reduced_color))
	var ct_eff: float = color_temperature if not reduced_color else 0.0
	_push_shader("color_temperature", ct_eff)
	_push_shader("wobble_strength", wobble_strength if wobble_enabled else 0.0)
	_push_shader("crt_curve", crt_curve)
	_push_shader("grain_strength", grain_strength * (1.0 + dread_level * 0.6))
	_push_shader("phosphor_strength", phosphor_strength)
	_push_shader("depth_fog", depth_fog)
	_push_shader("pixel_grid_strength", pixel_grid_strength)
	_push_shader("halation_strength", halation_strength)
	_push_shader("chromatic_aberration", chromatic_aberration)
	_push_shader("quantize_mix", quantize_mix)
	_push_shader("grain_breathing", grain_breathing)
	_push_shader("letterbox_strength", letterbox_strength)
	_push_shader("glitch_pixel_strength", glitch_pixel_strength)
	_push_shader("tape_tear_strength", tape_tear_strength)
	_push_shader("time_fog_max", time_fog_max)
	_push_shader("night_t", _read_night_t())
	_push_shader("dread_level", dread_level)
	_push_shader("flashlight_on", 1.0 if flashlight_on else 0.0)
	# Reduced-color: pass phase_int = 0 (ACT 1 = neutral) so the per-Act grade
	# block in the shader keeps its blue channel neutral.
	var phase_for_shader: int = 0 if reduced_color else phase
	_push_shader("phase_int", float(phase_for_shader))
	_push_shader("static_amount", _static_intensity)
	_push_shader("sync_loss", _sync_loss_strength)
	_push_shader("cam_forward", Vector3(cam_forward.x, cam_forward.y, cam_forward.z))

func _read_night_phase() -> int:
	# Night autoload exposes `phase` as an enum. Read it through reflection
	# to avoid hard-coding the path in case the script is renamed.
	var n := _try_get_autoload("Night")
	if n and "phase" in n:
		return int(n.phase)
	return 0

func _read_night_t() -> float:
	# Normalized 0..1 night progress for the time-based fog layer.
	var n := _try_get_autoload("Night")
	if n and "elapsed" in n and "night_length_real" in n:
		var length_v: float = float(n.night_length_real)
		if length_v > 0.0:
			return clampf(float(n.elapsed) / length_v, 0.0, 1.0)
	return 0.0

func _try_get_autoload(name: String) -> Node:
	# Engine.get_main_loop().root can be null in headless, guard.
	var root: Node = Engine.get_main_loop().root if Engine.get_main_loop() else null
	if root == null:
		return null
	if _autoload_cache.has(name) and is_instance_valid(_autoload_cache[name]):
		return _autoload_cache[name] as Node
	var found: Node = root.get_node_or_null("/root/" + name)
	_autoload_cache[name] = found
	return found

func _find_active_camera() -> Camera3D:
	var vp: Viewport = get_viewport()
	if vp:
		return vp.get_camera_3d()
	return null

func _make_shader() -> Shader:
	# Lean PS1 pass (assets/shaders/psx/psx_post.gdshader). SHADER_CODE below is the retired 25-layer CRT/VHS stack,
	# kept only as a fallback if the file is missing.
	if ResourceLoader.exists("res://assets/shaders/psx/psx_post.gdshader"):
		return load("res://assets/shaders/psx/psx_post.gdshader") as Shader
	var shader := Shader.new()
	shader.code = SHADER_CODE
	return shader

const SHADER_CODE := "\
shader_type canvas_item;\n\
\n\
// All uniforms carry hint_range so the editor / driver pre-validates\n\
// values once and the shader compiler can constant-fold where used.\n\
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;\n\
\n\
uniform float time : hint_range(0.0, 600.0);\n\
uniform float dither_strength : hint_range(0.0, 0.5);\n\
uniform float scanline_strength : hint_range(0.0, 0.6);\n\
uniform float vignette_strength : hint_range(0.0, 1.0);\n\
uniform float color_temperature : hint_range(-0.1, 0.1);\n\
uniform float wobble_strength : hint_range(0.0, 0.005);\n\
uniform float crt_curve : hint_range(0.0, 0.2);\n\
uniform float grain_strength : hint_range(0.0, 0.5);\n\
uniform float phosphor_strength : hint_range(0.0, 0.2);\n\
uniform float depth_fog : hint_range(0.0, 1.0);\n\
uniform float pixel_grid_strength : hint_range(0.0, 0.5);\n\
uniform float halation_strength : hint_range(0.0, 0.5);\n\
uniform float chromatic_aberration : hint_range(0.0, 0.02);\n\
uniform float grain_breathing : hint_range(0.0, 1.0);\n\
uniform float letterbox_strength : hint_range(0.0, 1.0);\n\
uniform float glitch_pixel_strength : hint_range(0.0, 0.5);\n\
uniform float tape_tear_strength : hint_range(0.0, 1.0);\n\
uniform float time_fog_max : hint_range(0.0, 1.0);\n\
uniform float night_t : hint_range(0.0, 1.0);\n\
uniform float dread_level : hint_range(0.0, 1.0);\n\
uniform float flashlight_on : hint_range(0.0, 1.0);\n\
uniform float phase_int : hint_range(0.0, 4.0);\n\
uniform float static_amount : hint_range(0.0, 1.0);\n\
uniform float sync_loss : hint_range(0.0, 1.0);\n\
uniform vec3 cam_forward = vec3(0.0, 0.0, -1.0);\n\
\n\
// Cheap deterministic 2D hash\n\
float hash21(vec2 p) {\n\
	p = fract(p * vec2(123.34, 456.21));\n\
	p += dot(p, p + 45.32);\n\
	return fract(p.x * p.y);\n\
}\n\
\n\
float hash11(float x) {\n\
	return fract(sin(x * 12.9898) * 43758.5453);\n\
}\n\
\n\
// Depth proxy: estimate \"deep hall\" pixels as dark + radial far.\n\
// Branch-free; uses squared distance to skip the sqrt.\n\
float depth_proxy(vec3 c, vec2 uv) {\n\
	float lum = dot(c, vec3(0.299, 0.587, 0.114));\n\
	float dark_far = 1.0 - clamp(lum, 0.0, 1.0);\n\
	vec2 dv = uv - vec2(0.5);\n\
	float radial = clamp(sqrt(dot(dv, dv)) * 1.6, 0.0, 1.0);\n\
	return clamp(dark_far * 0.7 + radial * 0.3, 0.0, 1.0);\n\
}\n\
\n\
// Vertex pass: precompute the expensive per-pixel sin()s once per\n\
// triangle so the fragment pass reads interpolated varyings instead.\n\
// (Adreno 640 / Mali-G57 gain noticeably when sin() exits per-pixel\n\
// hot loops. The sin() math itself is unchanged; only the cost site\n\
// moves from fragment to vertex.)\n\
varying vec2 v_uv;\n\
varying vec2 v_wobble;\n\
varying float v_scanline;\n\
varying float v_interlace;\n\
\n\
void vertex() {\n\
	v_uv = UV;\n\
	v_wobble = vec2(\n\
		sin(time * 10.0 + UV.y * 50.0),\n\
		sin(time * 13.0 + UV.x * 40.0)\n\
	) * 0.0003;\n\
	float line_idx = floor(UV.y * 540.0);\n\
	v_interlace = mod(line_idx, 2.0);\n\
	v_scanline = sin(UV.y * 540.0 + time * 0.5);\n\
}\n\
\n\
const float BAYER4[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);\n\
void fragment() {\n\
	// --- CRT barrel warp on UV (also handles sync-loss horizontal jitter) ---\n\
	vec2 uv = SCREEN_UV;\n\
	float sync_jitter = (hash11(floor(time * 24.0)) - 0.5) * sync_loss * 0.02;\n\
	uv.x += sync_jitter;\n\
	vec2 cc = uv - vec2(0.5);\n\
	float r2 = dot(cc, cc);\n\
	vec2 warped = uv + cc * (crt_curve * r2);\n\
	// Sample the warped coordinate so the bulge is geometric, not chromatic.\n\
	vec4 base = texture(screen_tex, warped);\n\
\n\
	// --- Chromatic aberration: RGB channel radial offset at edges --------\n\
	// Sample R/G/B from slightly offset UVs that grow with radial distance.\n\
	// Strength rises toward the corners, falls to ~0 in the dead center.\n\
	float chrom_r = sqrt(dot(cc, cc));\n\
	float ca_strength = chromatic_aberration * chrom_r * 2.0;\n\
	float cr = texture(screen_tex, warped + vec2(ca_strength, 0.0)).r;\n\
	float cg = texture(screen_tex, warped).g;\n\
	float cb = texture(screen_tex, warped - vec2(ca_strength, 0.0)).b;\n\
	base.rgb = vec3(cr, cg, cb);\n\
\n\
	// --- Depth-proxy dither + fog noise -------------------------------\n\
	float depth_weight = depth_proxy(base.rgb, warped);\n\
\n\
	// Bayer 4x4 dither (PS1-style ordered)\n\
	float bx = mod(floor(warped.x * 320.0), 4.0);\n\
	float by = mod(floor(warped.y * 240.0), 4.0);\n\
	float bayer_val = BAYER4[int(bx) + int(by) * 4] / 16.0;   // true 4x4 Bayer (matrix from psx_visuals_gd4, MIT)\n\
	// Strengthen the dither in dark / far areas so the deep halls feel gritty.\n\
	float dither_local = dither_strength * (1.0 + depth_weight * 1.4 + dread_level * 0.6);\n\
	vec3 dither = vec3(bayer_val - 0.5) * dither_local;\n\
\n\
	// Subtle fog noise that grows with depth (cheaper than real volumetric).\n\
	float fog_n = hash21(floor(warped * 180.0) + floor(time * 1.5));\n\
	float fog_amt = depth_weight * depth_fog * 0.14 * fog_n;\n\
\n\
	vec3 color = base.rgb + dither - vec3(fog_amt);\n\
\n\
	// --- 2x2 pixel grid dither (subtle ordered block pattern) ------------\n\
	// 2x2 dithering on top of the Bayer gives a chunkier pixelated feel.\n\
	float gx2 = mod(floor(warped.x * 160.0), 2.0);\n\
	float gy2 = mod(floor(warped.y * 120.0), 2.0);\n\
	float grid_val = mod(gx2 + gy2 * 2.0, 4.0) / 4.0;\n\
	color += vec3(grid_val - 0.5) * pixel_grid_strength;\n\
\n\
\n\
	// --- Halation: red channel bleed around bright pixels ---------------\n\
	// Sample 4 cardinal neighbors (offsets already computed below as `px`)\n\
	// and bleed bright red content into surrounding darker pixels — mimics\n\
	// the way film stock reflects bright lights back onto nearby emulsion.\n\
	// Implemented early so it can bleed into the grain/scanline layers.\n\
	float hal_r = 0.0;\n\
	hal_r = max(hal_r, texture(screen_tex, warped + vec2(1.0 / vec2(textureSize(screen_tex, 0)).x, 0.0)).r - 0.55);\n\
	hal_r = max(hal_r, texture(screen_tex, warped - vec2(1.0 / vec2(textureSize(screen_tex, 0)).x, 0.0)).r - 0.55);\n\
	hal_r = max(hal_r, texture(screen_tex, warped + vec2(0.0, 1.0 / vec2(textureSize(screen_tex, 0)).y)).r - 0.55);\n\
	hal_r = max(hal_r, texture(screen_tex, warped - vec2(0.0, 1.0 / vec2(textureSize(screen_tex, 0)).y)).r - 0.55);\n\
	hal_r = max(hal_r, 0.0);\n\
	color.r += hal_r * halation_strength;\n\
\n\
\n\
	// --- Phosphor bloom (cheap: sample 4 cardinal neighbors, add tiny max) -\n\
	vec2 px = vec2(1.0) / vec2(textureSize(screen_tex, 0));\n\
	vec3 nb = vec3(0.0);\n\
	nb += max(texture(screen_tex, warped + vec2(px.x, 0.0)).rgb - 0.4, 0.0);\n\
	nb += max(texture(screen_tex, warped - vec2(px.x, 0.0)).rgb - 0.4, 0.0);\n\
	nb += max(texture(screen_tex, warped + vec2(0.0, px.y)).rgb - 0.4, 0.0);\n\
	nb += max(texture(screen_tex, warped - vec2(0.0, px.y)).rgb - 0.4, 0.0);\n\
	color += nb * phosphor_strength;\n\
\n\
	// --- 3-layer breathing film grain -----------------------------------\n\
	// Coarseness jumps up by 30% when flashlight is OFF.\n\
	float coarse = mix(1.0, 1.3, 1.0 - flashlight_on);\n\
	vec2 g_uv = warped * vec2(640.0, 360.0);\n\
	float t_fine = floor(time * 8.0);\n\
	float t_mid  = floor(time * 4.0);\n\
	float t_coarse = floor(time * 1.0);\n\
	float g_fine = (hash21(floor(g_uv) + t_fine) - 0.5);\n\
	float g_mid  = (hash21(floor(g_uv / 4.0) + t_mid) - 0.5);\n\
	float g_coarse = (hash21(floor(g_uv / (16.0 * coarse)) + t_coarse) - 0.5);\n\
	float grain = g_fine * 0.6 + g_mid * 0.3 + g_coarse * 0.1;\n\
	color += vec3(grain) * grain_strength;\n\
\n\
	// --- Film grain breathing: per-frame grain opacity modulation --------\n\
	// Multiplies grain_strength by a slowly-oscillating factor so the\n\
	// grain visibly \"breathes\" — every couple of frames the density\n\
	// pulses up and down, like real film stock heating/cooling.\n\
	float breath = 1.0 + sin(time * 3.2) * grain_breathing;\n\
	color += vec3(grain) * grain_strength * (breath - 1.0);\n\
\n\
	// --- Interlaced scanlines + per-line offset (variants from vertex) ----\n\
	float interlace = v_interlace;\n\
	float scan_dark = (0.5 - interlace * 0.5) * scanline_strength;\n\
	// 0.5px horizontal offset on odd lines = classic NTSC combing.\n\
	vec3 color_offset = texture(screen_tex, warped + vec2(interlace * 0.0015, 0.0)).rgb;\n\
	color = mix(color, color_offset, 0.25 * scanline_strength * 4.0);\n\
	color -= vec3(v_scanline * scan_dark * 2.0);\n\
\n\
	// --- Vertex wobble (UV jitter) on top of the warp -------------------\n\
	// v_wobble is precomputed in vertex() — no per-pixel sin().\n\
	vec3 wob_color = texture(screen_tex, warped + v_wobble).rgb;\n\
	color = mix(color, wob_color, 0.4);\n\
\n\
	color = clamp(color, vec3(0.0), vec3(1.0));\n\
\n\
	// --- Color grading (per-Act) ---------------------------------------\n\
	// phase_int: 0=ACT1 cold blue, 1=ACT2 sick green, 2=ACT3 red dread,\n\
	// 3=ACT4 red-only, 4=MORNING neutral. All if/else replaced with\n\
	// step() masks so the fragment shader stays branch-free.\n\
	float p = phase_int;\n\
	float a1 = step(0.5, p) - step(1.5, p);    // ACT 2\n\
	float a2 = step(1.5, p) - step(2.5, p);    // ACT 3\n\
	float a3 = step(2.5, p) - step(3.5, p);    // ACT 4\n\
	float a0 = 1.0 - step(0.5, p);            // ACT 1 (p < 0.5); the old sum of two steps was 2.0 at p = 0 (double blue)\n\
	float a4 = step(3.5, p);                   // MORNING\n\
\n\
	// Pre-ACT4 monochrome path (a3 selects): dot with grayscale weights,\n\
	// then re-add a red bias. Mixed in last so other Acts ignore it.\n\
	float mono_lum = dot(color, vec3(0.33, 0.34, 0.33));\n\
	vec3 mono_color = vec3(mono_lum * 0.3) + vec3(mono_lum * 0.7, 0.0, 0.0) * 0.6;\n\
	color = mix(color, mono_color, a3);\n\
\n\
	float r_off = a0 * -0.03 + a2 * 0.06 + a4 * 0.02;\n\
	float g_off = a1 * 0.04 + a4 * 0.01;\n\
	float b_off = a0 * 0.05;\n\
	float desat = a2 * 0.15;\n\
\n\
	color.r = clamp(color.r + r_off, 0.0, 1.0);\n\
	color.g = clamp(color.g + g_off, 0.0, 1.0);\n\
	color.b = clamp(color.b + b_off, 0.0, 1.0);\n\
	// Subtle desaturation ramp (skip ACT4 where mono already dominates).\n\
	float lum = dot(color, vec3(0.299, 0.587, 0.114));\n\
	color = mix(color, vec3(lum), desat * (1.0 - a3));\n\
	// Base color-temperature toggle on top of per-Act grade.\n\
	float ct_pos = max(color_temperature, 0.0);\n\
	float ct_neg = max(-color_temperature, 0.0);\n\
	color.r *= (1.0 - ct_neg);\n\
	color.b *= (1.0 + ct_pos);\n\
	color = pow(color, vec3(1.08));\n\
\n\
	// --- Vignette that follows the camera forward (depth-aware) --------\n\
	// Squared distance skips sqrt; both vignette passes use the same\n\
	// smoothstep, so we factor it.\n\
	vec2 dv = warped - vec2(0.5);\n\
	float d_sq = dot(dv, dv);\n\
	float dist = sqrt(d_sq) * 1.35;\n\
	float vig = smoothstep(0.42, 1.05, dist) * vignette_strength;\n\
	float tilt = clamp(-cam_forward.y * 0.3, -0.3, 0.3);\n\
	vec2 shift = vec2(-cam_forward.x, tilt) * 0.08;\n\
	vec2 dv2 = warped - (vec2(0.5) + shift);\n\
	float vig2 = smoothstep(0.42, 1.05, sqrt(dot(dv2, dv2)) * 1.35) * vignette_strength;\n\
	vig = mix(vig, vig2, 0.65);\n\
	vig = clamp(vig + depth_weight * 0.15, 0.0, 1.0);\n\
	color *= (1.0 - vig);\n\
\n\
	// --- Static / sync-loss burst ---------------------------------------\n\
	// Both bursts become step()-gated mixes so there is no fragment\n\
	// branch on uniform-gated uniforms.\n\
	float burst = hash21(warped * 800.0 + floor(time * 30.0));\n\
	color = mix(color, vec3(burst), static_amount * 0.7);\n\
	float line_break = step(0.5, fract(warped.y * 80.0 + time * 6.0));\n\
	color = mix(color, vec3(0.0), line_break * sync_loss * 0.15);\n\
\n\
	// --- Glitchy pixels: random white pixel bursts ----------------------\n\
	// Sparse, rare single-pixel sparkles driven by a high-frequency hash.\n\
	// Threshold tuned so only ~0.4% of pixels light up at default strength.\n\
	float gp = hash21(floor(warped * 1200.0) + floor(time * 22.0));\n\
	float gp_thresh = 1.0 - glitch_pixel_strength;\n\
	float gp_mask = step(gp_thresh, gp);\n\
	color = mix(color, vec3(1.0), gp_mask);\n\
\n\
	// --- Tape tracking error: horizontal line tearing --------------------\n\
	// A few thin horizontal bands where the texture coordinate is yanked\n\
	// sideways and the row is darkened, mimicking a mis-tracking VHS head.\n\
	float tape_row = floor(warped.y * 200.0);\n\
	float tape_trigger = hash11(tape_row + floor(time * 3.5));\n\
	float tape_band = step(0.88, tape_trigger);\n\
	float tape_dx = (hash11(tape_row * 1.7 + floor(time * 5.0)) - 0.5) * 0.12;\n\
	vec3 tape_sample = texture(screen_tex, warped + vec2(tape_dx, 0.0)).rgb;\n\
	color = mix(color, tape_sample, tape_band * tape_tear_strength);\n\
	color = mix(color, vec3(0.0), tape_band * tape_tear_strength * 0.3);\n\
\n\
	// --- Static frame edges: black letterbox bars top/bottom -----------------------\n\
	float top_bar = smoothstep(0.0, 0.06, 1.0 - warped.y);\n\
	float bot_bar = smoothstep(0.0, 0.06, warped.y);\n\
	float lb_mask = min(top_bar, bot_bar);\n\
	color *= mix(vec3(0.0), vec3(1.0), lb_mask + (1.0 - letterbox_strength));\n\
\n\
\n\
	// --- Time-based fog: density grows with night elapsed ----------------\n\
	// night_t is normalized 0..1 from the Night autoload. We ramp a\n\
	// desaturated fog tint that quietly swallows the deep halls as the\n\
	// night drags on, peaking at time_fog_max.\n\
	vec3 fog_tint = vec3(0.18, 0.22, 0.26);\n\
	float tf_amt = night_t * time_fog_max;\n\
	color = mix(color, fog_tint, tf_amt);\n\
\n\
	// PS1 colour depth: 15-bit (5 bits per channel), ordered-dithered on the 320x240 grid.\n\
	color = floor(clamp(color, 0.0, 1.0) * 31.0 + bayer_val) / 31.0;\n\
	COLOR = vec4(clamp(color, 0.0, 1.0), base.a);\n\
}\n"


var _shader_values: Dictionary = {}
var _value_material: ShaderMaterial = null
var _autoload_cache: Dictionary = {}

func _push_shader(parameter: StringName, value: Variant) -> void:
	if _shader == null:
		return
	if _value_material != _shader:
		_value_material = _shader
		_shader_values.clear()
	if _shader_values.has(parameter) and _shader_values[parameter] == value:
		return
	_shader_values[parameter] = value
	_shader.set_shader_parameter(parameter, value)
