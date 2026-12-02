extends Node3D
## RainSheets: the storm's rain, light and layered (16 Nov, rewritten) - no particles, no collision, no roof shields.
##
## Like PS1/PS2-era and mobile horror games (and RE Engine's far rain): rain is a few open cylinders centred on the camera,
## each painted with procedural falling streaks by one small unshaded shader (one draw call per layer, no texture).
## Each streak column re-seeds its hash every fall cycle, so no streak comes back at the same spot; the far layer is
## finer and slower, which gives parallax. Under a roof (a ray up every 0.25 s) the near and middle layers switch off,
## and the far ring widens to 24 m so the house walls hide it: rain shows only through windows and doorways.
## There are no splash particles; rain_clock (seconds of rain) drives the window-glass streaks (window_rain_glass.gdshader).
##
##   var r := RainSheets.new(); add_child(r); r.setup(anchor_node)     # same API as the old RainFX
##   r.density = 0.0 .. 1.0  (drizzle .. downpour)

var drops := 0        # old RainFX API (ignored)
var splashes := 0     # old RainFX API (ignored)
var density := 1.0
var flash := 0.0      # set by the storm during a lightning strike (0..1)

# radius (m), height (m), streak columns round the ring, pitch (m between streak cells), fall speed (m/s),
# alpha, streak width (fraction of a column), streak length (fraction of a pitch)
## Light rain (docs/RAIN_TOP10.md entries 1+2): few, thin, dim streaks. Bright dense rain reads as "milk drops"
## (RAIN_RESEARCH.md, Capcom's RE4 lesson). Fall speed ~7 m/s in world terms; the far layer falls slower (parallax).
const LAYERS := [
	[2.5, 7.0, 34.0, 2.3, 7.0, 0.16, 0.035, 0.28],     # near: few, fat, brightest
	[6.0, 12.0, 110.0, 3.4, 7.0, 0.12, 0.04, 0.26],    # middle
	[12.0, 20.0, 220.0, 5.0, 5.5, 0.09, 0.03, 0.22],   # far: more and finer columns, slower
]
const WIND_K := 0.16                # horizontal drift per metre of fall (about 9 degrees of slant)
const FAR_COVERED_RADIUS := 24.0    # under a roof the far ring sits outside the house walls

var _anchor: Node3D = null
var _layers: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []
var _check := 0.0
var _covered := false
var _clock := 0.0
var _time := 0.0
var _tier := 2
var _mid_index := -1       # -1 on Low (near + far only)
var _far_radius := 12.0
var _far_wide := false
var _pending := 0.0        # P2-13: frame time banked while no sheet is drawn
const IDLE_STEP := 0.1     # P2-13: 10 Hz sheet work when nothing is drawn (rain hidden, drizzle, or a roof)

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float columns = 120.0;
uniform float cyl_h = 12.0;
uniform float pitch = 3.0;       // metres between streak cells down the cylinder
uniform float fall = 7.0;        // fall speed, metres per second
uniform float streak_len = 0.25; // streak length, fraction of a pitch
uniform float alpha = 0.12;
uniform float width = 0.04;      // streak width, fraction of a column
uniform float tilt = 0.4;        // wind slant, columns per metre of height
uniform float gust = 1.0;        // slow swell of the slant (set per frame by the script)
uniform float density = 1.0;
uniform float seed = 0.0;
uniform vec3 tint : source_color = vec3(0.72, 0.78, 0.86);
uniform float flash = 0.0;       // lightning: the streaks light up with the sky

varying float vy;                // height on the cylinder, metres (fall is measured in world height)

float hash12(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 31.7) * 43758.5453); }

void vertex() {
	vy = VERTEX.y;
}

void fragment() {
	// the wind leans every column; the slant swells with the gust, so the sheets never look locked in place
	float u = UV.x * columns + vy * tilt * gust;
	float col = floor(u);
	float fx = fract(u);
	// per column (one hash): does it rain, its fall speed (+-25 %) and its phase
	float hc = hash12(vec2(col, 1.0));
	if (hc > density) { discard; }                // drizzle: fewer columns carry rain
	float speed = fall * (0.75 + 0.5 * fract(hc * 17.3));
	float s = vy / pitch + TIME * speed / pitch + hc * 7.0;
	// n changes every fall cycle, so each streak gets a new hash: new offset, length and brightness
	float n = floor(s);
	float f = fract(s);                           // 0 = head (lowest point of the streak), tail above it
	float hn = hash12(vec2(col, n + 0.5));
	float len = streak_len * (0.6 + 0.8 * fract(hn * 7.13));
	float cx = 0.15 + 0.7 * fract(hn * 3.71);
	float w = width * (0.7 + 0.6 * fract(hn * 11.9));
	float line = 1.0 - smoothstep(0.0, w, abs(fx - cx));
	float body = 1.0 - smoothstep(len * 0.8, len, f);   // soft tail, sharp head
	float shade = 0.5 + 0.5 * clamp(1.0 - f / len, 0.0, 1.0); // heads brighter than tails
	// no hard edge at the top and bottom of the cylinder
	float edge = clamp(min(vy / cyl_h + 0.5, 0.5 - vy / cyl_h) * 5.0, 0.0, 1.0);
	float a = line * body * shade * edge * alpha * (0.5 + 0.5 * fract(hn * 13.7));
	if (a < 0.004) { discard; }
	ALBEDO = tint * (1.0 + flash * 2.5);
	ALPHA = clamp(a * (1.0 + flash * 1.5), 0.0, 1.0);
}
"""


var _phone_lean := false


func setup(anchor: Node3D) -> void:
	_anchor = anchor
	var gs := load("res://scripts/systems/graphics_settings.gd")
	if gs != null:
		_tier = int(gs.call("current_tier"))
	var sh := Shader.new()
	sh.code = SHADER
	var phone := bool(gs.call("is_mobile")) if gs != null else false
	# Low: near + far only; a Low phone only the near sheet (each sheet is a full-screen blended pass: fill-rate on Mali)
	var count := (1 if phone else 2) if _tier <= 0 else (2 if phone else 3)
	_phone_lean = phone and _tier <= 1
	_mid_index = 1 if count == 3 else -1
	_far_radius = float(LAYERS[2][0])
	for i in count:
		var L: Array = LAYERS[i] if count == 3 else [LAYERS[0], LAYERS[2]][i]
		var R: float = float(L[0])
		var H: float = float(L[1])
		var cm := CylinderMesh.new()
		cm.top_radius = R
		cm.bottom_radius = R
		cm.height = H
		cm.radial_segments = 16 if _tier <= 1 else 24
		cm.rings = 1
		cm.cap_top = false
		cm.cap_bottom = false
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("columns", float(L[2]))
		m.set_shader_parameter("cyl_h", H)
		m.set_shader_parameter("pitch", float(L[3]))
		m.set_shader_parameter("fall", float(L[4]))
		m.set_shader_parameter("alpha", float(L[5]))
		m.set_shader_parameter("width", float(L[6]))
		m.set_shader_parameter("streak_len", float(L[7]))
		# WIND_K is a horizontal drift per metre; columns are a fraction of the ring, so convert to columns per metre
		m.set_shader_parameter("tilt", WIND_K * float(L[2]) / (TAU * R))
		m.set_shader_parameter("seed", float(i) * 3.17)
		var mi := MeshInstance3D.new()
		mi.name = "RainLayer%d" % i
		mi.mesh = cm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.set_meta("psx_disable", true)
		mi.extra_cull_margin = 4.0
		mi.top_level = true
		add_child(mi)
		_layers.append(mi)
		_mats.append(m)
	# the window-glass streak clock (window_rain_glass.gdshader): the glass runs only while it rains
	RenderingServer.global_shader_parameter_set("rain_clock", 0.0)


func _process(delta: float) -> void:
	if _anchor == null or not is_instance_valid(_anchor) or _layers.is_empty():
		return
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	var at: Vector3 = cam.global_position if cam != null else _anchor.global_position
	_check -= delta
	if _check <= 0.0:
		_check = 0.25
		_update_cover(at)
	# the window-glass clock stays per frame (the glass is on screen indoors); only the sheet work below is throttled
	_clock += delta * clampf(density, 0.0, 1.0)
	RenderingServer.global_shader_parameter_set("rain_clock", _clock)
	# P2-13: visibility is decided every frame (cheap), but when no sheet is drawn the transform, gust and shader
	# work runs at IDLE_HZ with the banked time, so the sheets resume with the right phase.
	var in_car := bool(Engine.get_meta("storm_in_car", false))
	var any_shown := false
	for i in _layers.size():
		var w := _layer_wanted(i, in_car)
		_layers[i].visible = w
		any_shown = any_shown or w
	_pending += delta
	if not any_shown and _pending < IDLE_STEP:
		return
	var dt := _pending
	_pending = 0.0
	for mi in _layers:
		mi.global_position = at
	_time += dt
	# gust: a slow swell of the slant (0.5..1.1), shared by every layer
	var gust: float = 0.7 + 0.3 * sin(_time * 0.4) + 0.1 * sin(_time * 1.1 + 2.0 * sin(_time * 0.23))
	# the far ring widens under a roof, so only the rain seen through windows and doors is left
	if _covered != _far_wide:
		_far_wide = _covered
		var k: float = FAR_COVERED_RADIUS / _far_radius if _covered else 1.0
		_layers[_layers.size() - 1].scale = Vector3(k, 1.0, k)
	for i in _layers.size():
		if not _layers[i].visible:
			continue
		_mats[i].set_shader_parameter("density", clampf(0.25 + density * 0.75, 0.0, 1.0))
		_mats[i].set_shader_parameter("flash", flash)
		_mats[i].set_shader_parameter("gust", gust)


## P2-13: whether layer i is drawn now (the cover, the car and the density rules; was inline in _process).
func _layer_wanted(i: int, in_car: bool) -> bool:
	var show := true
	if i == 0 and (_covered or in_car):
		show = false
	if i == _mid_index and _covered:
		show = false
	# [20 Nov] a Low / Medium phone under a roof: the far ring is a blended cylinder round the camera that the walls
	# mostly hide anyway (14% of the GPU frame in the living room); the rain on the glass and the sound carry it
	if _covered and _phone_lean and i == _layers.size() - 1:
		show = false
	return show and density > 0.02


## Under a roof (porch, canopy, house, car): the near and middle layers go and the far ring widens (see _process).
func _update_cover(at: Vector3) -> void:
	var w := get_world_3d()
	if w == null:
		return
	var ss := w.direct_space_state
	var ex: Array[RID] = []
	var p := get_tree().get_first_node_in_group("player")
	if p is CollisionObject3D:
		ex.append((p as CollisionObject3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3(0, 12.0, 0), 1)
	q.exclude = ex
	_covered = not ss.intersect_ray(q).is_empty()
