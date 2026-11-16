extends Node3D
## RainSheets: the storm's rain, rebuilt (16 Nov) - no particles, no collision, no roof shields.
##
## Like PS1/PS2-era and mobile horror games (and RE Engine's far rain): rain is a few open cylinders centred on the camera,
## each painted with procedural falling streaks by one tiny unshaded shader (one draw call per layer). Near layers give
## the fat close streaks, far layers the curtain. The depth test does the rest: walls and roofs hide the far layers, so
## rain is seen through windows and doorways and never inside a room. Under a roof (a ray up every 0.25 s) the near and
## middle layers switch off, so nothing can fall indoors, under a porch or inside the car.
## Splashes are not particles either: puddle ripples are drawn by the ground shader (psx_world.gdshaderinc, rain_clock).
##
##   var r := RainSheets.new(); add_child(r); r.setup(anchor_node)     # same API as the old RainFX
##   r.density = 0.0 .. 1.0  (drizzle .. downpour)

var drops := 0        # old RainFX API (ignored)
var splashes := 0     # old RainFX API (ignored)
var density := 1.0
var flash := 0.0      # set by the storm during a lightning strike (0..1)

# radius (m), height (m), streak columns around the ring, streak length (0..1 of a cell), fall speed (cells/s),
# alpha, width (0..1 of a column)
## (docs/RAIN_RESEARCH.md: near ~2.5 m / mid ~6 m / far ~12 m; thin, sparse and dim - bright dense rain reads as
## "milk drops", Capcom's own lesson from RE4's remake)
const LAYERS := [
	[2.5, 7.0, 46.0, 0.22, 2.6, 0.22, 0.06],    # near: few, long
	[6.0, 12.0, 170.0, 0.16, 2.0, 0.17, 0.05],  # middle
	[12.0, 20.0, 340.0, 0.12, 1.4, 0.14, 0.045],# far curtain
]
const WIND_TILT := 0.12   # streak slant (radians-ish, in UV)

var _anchor: Node3D = null
var _layers: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []
var _check := 0.0
var _covered := false
var _enclosed := false
var _clock := 0.0
var _tier := 2

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float columns = 120.0;
uniform float streak_len = 0.16;
uniform float speed = 2.0;
uniform float alpha = 0.2;
uniform float width = 0.06;
uniform float tilt = 0.12;
uniform float density = 1.0;
uniform float seed = 0.0;
uniform vec3 tint : source_color = vec3(0.72, 0.78, 0.86);
uniform float flash = 0.0;   // lightning: the streaks light up with the sky

float h1(float x) { return fract(sin(x * 127.1 + seed * 31.7) * 43758.5453); }

void fragment() {
	// UV.x runs round the ring, UV.y down its height. The streaks slant with the wind and fall with TIME.
	float u = UV.x * columns + UV.y * tilt * columns * 0.08;
	float col = floor(u);
	float fx = fract(u);
	float r = h1(col);
	if (r > density) { discard; }                       // drizzle: fewer columns carry rain
	float v = UV.y * (3.0 + r * 2.0) - TIME * speed * (0.8 + r * 0.5) + r * 17.0;
	float seg = fract(v);
	float line = 1.0 - smoothstep(0.0, width, abs(fx - 0.5 - (r - 0.5) * 0.5));
	float streak = smoothstep(0.0, 0.03, seg) * (1.0 - smoothstep(streak_len * 0.6, streak_len, seg));
	float a = line * streak * alpha;
	// fade at the top and bottom of the cylinder (no hard edge) and very close to the eye
	a *= smoothstep(0.0, 0.18, UV.y) * (1.0 - smoothstep(0.82, 1.0, UV.y));
	if (a < 0.01) { discard; }
	ALBEDO = tint * (1.0 + flash * 2.5);
	ALPHA = clamp(a * (1.0 + flash * 1.5), 0.0, 1.0);
}
"""


func setup(anchor: Node3D) -> void:
	_anchor = anchor
	var gs := load("res://scripts/systems/graphics_settings.gd")
	if gs != null:
		_tier = int(gs.call("current_tier"))
	var sh := Shader.new()
	sh.code = SHADER
	var count := 2 if _tier <= 0 else 3   # Low: near + middle only
	for i in count:
		var L: Array = LAYERS[i] if count == 3 else [LAYERS[0], LAYERS[2]][i]
		var cm := CylinderMesh.new()
		cm.top_radius = float(L[0])
		cm.bottom_radius = float(L[0])
		cm.height = float(L[1])
		cm.radial_segments = 16 if _tier <= 1 else 24
		cm.rings = 1
		cm.cap_top = false
		cm.cap_bottom = false
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("columns", float(L[2]))
		m.set_shader_parameter("streak_len", float(L[3]))
		m.set_shader_parameter("speed", float(L[4]))
		m.set_shader_parameter("alpha", float(L[5]))
		m.set_shader_parameter("width", float(L[6]))
		m.set_shader_parameter("tilt", WIND_TILT)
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
	# the ground shader's ripple clock (psx_world.gdshaderinc): puddles ripple only while it rains
	RenderingServer.global_shader_parameter_set("rain_clock", 0.0)


func _process(delta: float) -> void:
	if _anchor == null or not is_instance_valid(_anchor) or _layers.is_empty():
		return
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	var at: Vector3 = cam.global_position if cam != null else _anchor.global_position
	for mi in _layers:
		mi.global_position = at
	_check -= delta
	if _check <= 0.0:
		_check = 0.25
		_update_cover(at)
	var in_car := bool(Engine.get_meta("storm_in_car", false))
	for i in _layers.size():
		var near := i == 0
		var mid := i == 1 and _layers.size() == 3
		var show := true
		if near and (_covered or in_car):
			show = false
		if mid and _enclosed:
			show = false
		_layers[i].visible = show and density > 0.02
		_mats[i].set_shader_parameter("density", clampf(0.25 + density * 0.75, 0.0, 1.0))
		_mats[i].set_shader_parameter("flash", flash)
	_clock += delta * clampf(density, 0.0, 1.0)
	RenderingServer.global_shader_parameter_set("rain_clock", _clock)


## Under a roof (porch, canopy, house, car): the near layer goes. Enclosed (a room): the middle layer goes too.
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
	_enclosed = _covered and (load("res://scripts/world/storm.gd") as GDScript).call("is_enclosed", w, at, ex)
