extends Node3D
## Storm: the monsoon night the whole game plays in - from the forest road to Chachu's house to the house in the trees.
##   rain streaks that stop on roofs (rain_fx.gd), ripples / splashes where they land, wet reflective roads and puddles,
##   storm clouds, lightning that really lights the world (through the windows indoors - shadowed, never through a roof),
##   and thunder that is near or far (flash first, sound after - the delay is the distance), muffled inside, dull in the cellar.
## Audio: CC0 field recordings from Freesound (assets/audio/storm, credits in docs/ASSET_LICENSES.md).
##   Flags (Engine meta, readable from any script): "storm_active", "storm_intensity" 0..1 (drizzle .. downpour),
##   "storm_in_car" while Noor drives. Storm.strike(tree, close) for a story beat.

const RainFx := preload("res://scripts/fx/rain_sheets.gd")   # 16 Nov: shader rain sheets replace the GPU particle rain
const S := "res://assets/audio/storm/"
const BEDS := {
	"out": "rain_ext_heavy", "out2": "rain_ext_night", "forest": "rain_forest_heavy",
	"in": "rain_window_a", "roof": "rain_inside", "car": "rain_car", "gutter": "gutter_soft",
}
## where you are -> bed volumes (dB at full intensity)
const MIX := {
	"outside": {"out": -7.0, "out2": -12.0, "forest": -14.0, "gutter": -15.0},
	"inside": {"in": -9.0, "roof": -13.0, "out": -26.0},
	"car": {"car": -6.0, "out": -22.0},
	"cellar": {"roof": -30.0, "out": -38.0},
}
const CLOSE := ["thunder_close_a", "thunder_close_b", "thunder_clap_c", "thunder_crack_d"]
const FAR := ["thunder_far_a", "thunder_far_b", "thunder_roll_c"]


var tier := 2
var _rain: Node3D = null
var _follow: Node3D = null
var _beds: Dictionary = {}
var _tweens: Dictionary = {}
var _area := ""
var _check := 0.0
var _next_strike := 9.0
var _flash: DirectionalLight3D = null
var _flash_tw: Tween = null
## [P1-16] phones (GL Compatibility, no shadows): indoors the strike comes in through the windows nearest the camera, as
## unshadowed spots outside them (a window-frame cookie), never through the roof with the sky key.
const WIN_RANGE := 10.0
const WIN_MAX := 2
var _phone := false
var _win_flash: Array[SpotLight3D] = []
var _keys: Array[Light3D] = []   # the lights the current strike drives: the sky key outside, window spots inside
var _win_cookie: Texture2D = null
var _thunder: Array[AudioStreamPlayer] = []
var _thunder_cache: Dictionary = {}   # path -> AudioStream, loaded in _ready (no decode stall on a strike)
var _sky_look := 0.0
var _last_close := -1
var raining := true   # false: a dry thunderstorm (the captive house chapter, developer 16 Nov) - lightning and thunder, no rain, no rain sound


## Stop / restart the rain (and its sound and lightning). The ground stays damp.
func set_raining(on: bool) -> void:
	raining = on
	Engine.set_meta("storm_active", on)
	if _rain != null and is_instance_valid(_rain):
		_rain.set("density", 0.0 if not on else _density())
		_rain.visible = on
		_rain.set_process(on)
	# a dry thunderstorm when the rain stops (developer, 16 Nov): clouds, lightning and thunder carry on, only the rain
	# and its sound go
	_next_strike = minf(_next_strike, randf_range(8.0, 20.0))
	refresh_mix()
var _last_far := -1
var _puddles: Array[Decal] = []
var _puddle_at := Vector3.INF
var _wet_done: Dictionary = {}
var _sky_mat: ShaderMaterial = null
var _gutter_scan_at := Vector3.INF
var _gutter_wait := 3.0
## [P0-01] the kerb scan (~29,000 rays) runs on the shared start-up budget (load_slice.gd) over several frames; the storm
## stays in group "load_pending" until the first one is in, so the loading screen covers it (never more than PENDING_MAX_S)
const Slice := preload("res://scripts/systems/load_slice.gd")
const PENDING_MAX_S := 12.0
var _scanning := false
var _pending_t := 0.0
var _rain_tick := 0.0                 # P2-13
const RAIN_TICK := 0.1                # P2-13: 10 Hz for the rain anchor and density


static func strike(tree: SceneTree, close: bool = true) -> void:
	for n in tree.root.find_children("Storm", "Node3D", true, false):
		n.call("_strike", close)
		return


func _ready() -> void:
	name = "Storm"
	Engine.set_meta("storm_active", true)
	if not Engine.has_meta("storm_intensity"):
		Engine.set_meta("storm_intensity", 0.75)
	var gs := load("res://scripts/systems/graphics_settings.gd")
	if gs != null:
		tier = int(gs.call("current_tier"))
	# rain around the camera (follows the drive, the walk, the cutscenes)
	_follow = Node3D.new()
	_follow.name = "RainAnchor"
	_follow.top_level = true
	add_child(_follow)
	_rain = RainFx.new()
	_rain.name = "StormRain"
	add_child(_rain)
	_rain.call("setup", _follow)
	# lightning: a cold key light from a random part of the sky; shadowed, so it only enters through windows and doors
	_flash = DirectionalLight3D.new()
	_flash.name = "LightningKey"
	_flash.light_color = Color(0.78, 0.86, 1.0)
	_flash.light_energy = 0.0
	_flash.shadow_enabled = tier >= 2 and RenderingServer.get_current_rendering_method() == "forward_plus"
	_flash.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_flash.directional_shadow_max_distance = 45.0
	_flash.light_specular = 0.6
	_flash.visible = false
	add_child(_flash)
	_phone = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	if _phone:
		_win_cookie = ImageTexture.create_from_image(_window_cookie_image())
		for i in WIN_MAX:
			var ws := SpotLight3D.new()
			ws.name = "LightningWindow%d" % i   # "lightning" is a keep word in light_budget.gd: never budgeted
			ws.light_color = Color(0.78, 0.86, 1.0)
			ws.light_energy = 0.0
			ws.spot_range = WIN_RANGE
			ws.spot_angle = 36.0
			ws.spot_attenuation = 1.0
			ws.shadow_enabled = false
			ws.light_projector = _win_cookie
			ws.visible = false
			add_child(ws)
			_win_flash.append(ws)
	for i in 3:
		var t := AudioStreamPlayer.new()
		t.bus = "Ambient" if AudioServer.get_bus_index("Ambient") >= 0 else "Master"
		add_child(t)
		_thunder.append(t)
	for nm in CLOSE + FAR:
		var tp: String = S + String(nm) + ".ogg"
		if ResourceLoader.exists(tp):
			_thunder_cache[tp] = load(tp)
	get_tree().node_added.connect(_on_node_added)
	add_to_group("load_pending")
	set_meta("pending_cover_only", true)   # the story director's late passes don't wait for the scan (story_quest_director.gd)
	# [P0-01] the wet pass gets the next frame (it was the end of this one); still well before the static batch groups
	# the materials it changes (house_model_setup.gd starts that after the next staged add and two physics frames)
	var tree := get_tree()
	await tree.process_frame
	if is_inside_tree():
		_wet_pass(tree.root)
	# [P0-01] the rain beds (seven looping streams started at a random point, ~15 ms) a frame later on the shared start-up
	# budget, under the loading screen; the mix is applied as soon as they are in
	await tree.process_frame
	await Slice.step(tree)
	if is_inside_tree():
		_add_beds()


func _add_beds() -> void:
	for id in BEDS:
		var path: String = S + String(BEDS[id]) + ".ogg"
		if not ResourceLoader.exists(path):
			continue
		var st := load(path) as AudioStream
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		var ap := AudioStreamPlayer.new()
		ap.name = "Bed_" + String(id)
		ap.bus = "Ambient" if AudioServer.get_bus_index("Ambient") >= 0 else "Master"
		ap.stream = st
		ap.volume_db = -80.0
		add_child(ap)
		ap.play(randf() * 8.0)
		_beds[id] = ap
	refresh_mix()
	_check = 0.0


func _exit_tree() -> void:
	Engine.set_meta("storm_active", false)
	if get_tree() != null and get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


func _cam() -> Camera3D:
	return get_viewport().get_camera_3d() if get_viewport() != null else null


func _process(delta: float) -> void:
	if is_in_group("load_pending"):
		_pending_t += delta
		if _pending_t > PENDING_MAX_S:
			remove_from_group("load_pending")   # no camera or no scan: never hold the loading screen for it
	var cam := _cam()
	if cam == null:
		return
	# P2-13: the rain anchor and the density push run at 10 Hz (the sheets place themselves per frame; intensity moves slowly)
	_rain_tick -= delta
	if _rain_tick <= 0.0:
		_rain_tick = RAIN_TICK
		_follow.global_position = cam.global_position
		if raining:
			_rain.set("density", _density())
	_gutter_wait -= delta
	var start_ok := _gutter_wait <= 0.0 or _start_ready()
	if not _scanning and start_ok and (_gutter_scan_at == Vector3.INF or _gutter_scan_at.distance_to(cam.global_position) > 90.0):
		_gutter_scan_at = cam.global_position
		_scan_gutters(cam.global_position)
	_check -= delta
	if _check <= 0.0:
		_check = 0.35
		_update_area(cam)
		_update_puddles(cam)
	_next_strike -= delta
	if _next_strike <= 0.0:
		_next_strike = randf_range(26.0, 60.0) / maxf(_intensity(), 0.35)   # [21 Nov] "lightning too heavy": rarer (was 16-42 s)
		_strike(randf() < 0.3)
	_sky_look -= delta
	if (_sky_mat == null or not is_instance_valid(_sky_mat)) and _sky_look <= 0.0:
		_sky_look = 2.0   # a whole-tree search: never every frame
		var we := get_tree().root.find_child("WorldEnvironment", true, false) as WorldEnvironment
		if we != null and we.environment != null and we.environment.sky != null:
			_sky_mat = we.environment.sky.sky_material as ShaderMaterial


# ---- where the listener is -----------------------------------------------------------------------------------------
func _area_of(cam: Camera3D) -> String:
	if bool(Engine.get_meta("storm_in_car", false)):
		return "car"
	if cam.global_position.y < -1.0:
		return "cellar"
	var p := get_tree().get_first_node_in_group("player")
	var ex: Array[RID] = []
	if p is CollisionObject3D:
		ex.append((p as CollisionObject3D).get_rid())
	return "inside" if is_enclosed(get_world_3d(), cam.global_position, ex) else "outside"


## Indoors = a roof overhead AND walls round (3 of 4 directions within 7 m). A petrol-station canopy, a porch or a carport
## has a roof but no walls: that is still outside (the rain keeps falling past its edge, the moon keeps its shadows).
static func is_enclosed(world: World3D, pos: Vector3, exclude: Array[RID] = []) -> bool:
	if world == null:
		return false
	var ss := world.direct_space_state
	var from := pos + Vector3(0, 0.3, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 10.0, 0), 1)
	q.exclude = exclude
	if ss.intersect_ray(q).is_empty():
		return false
	var walls := 0
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var hq := PhysicsRayQueryParameters3D.create(from, from + d * 7.0, 1)
		hq.exclude = exclude
		if not ss.intersect_ray(hq).is_empty():
			walls += 1
	return walls >= 3


func _update_area(cam: Camera3D) -> void:
	var a := _area_of(cam)
	var lvl := linear_to_db(clampf(0.25 + _intensity() * 0.75, 0.05, 1.0))
	if a == _area and not _beds.is_empty() and _area != "":
		return
	_area = a
	Engine.set_meta("storm_area", a)
	var mix: Dictionary = MIX[a] if raining else {}
	for id in _beds:
		var target: float = float(mix.get(id, -80.0))
		if target > -79.0:
			target += lvl
		var ap: AudioStreamPlayer = _beds[id]
		if _tweens.has(id) and (_tweens[id] as Tween).is_valid():
			(_tweens[id] as Tween).kill()
		# silent beds are paused (a -80 dB loop still costs a Vorbis decoder: matters on phones)
		if target > -79.0:
			ap.stream_paused = false
		var tw := create_tween()
		tw.tween_property(ap, "volume_db", target, 0.9 if a != "car" else 0.3)
		if target <= -79.0:
			tw.tween_callback(func() -> void: ap.stream_paused = true)
		_tweens[id] = tw


## Call after changing intensity so the beds follow at once.
func refresh_mix() -> void:
	_area = ""


# ---- lightning + thunder --------------------------------------------------------------------------------------------
var _last_strike_s := -100.0

func _strike(close: bool) -> void:
	var calm_flash := bool(A11y.get("reduce_flashing"))
	if calm_flash:
		var now_s := Time.get_ticks_msec() / 1000.0
		if now_s - _last_strike_s < 1.0:
			return   # never two strikes within a second
		_last_strike_s = now_s
	var cam := _cam()
	var where := _area if _area != "" else "outside"
	# the bolt: somewhere in the sky; close ones nearly overhead
	var az := randf() * TAU
	var el := deg_to_rad(randf_range(55.0, 75.0) if close else randf_range(25.0, 45.0))
	var dir := Vector3(cos(az) * cos(el), -sin(el), sin(az) * cos(el))
	var peak := (2.2 if close else 0.8) * (0.55 if where == "inside" else (0.0 if where == "cellar" else 1.0))   # [21 Nov] softer (was 3.2 / 1.1)
	var indoor_phone := _phone and where == "inside"
	_keys.clear()
	if indoor_phone:
		# [P1-16] phones: the flash comes through the windows near the camera; no window in reach = no flash indoors
		var win_n := _place_window_flashes(cam) if cam != null else 0
		peak = (1.4 if close else 0.8) if win_n > 0 else 0.0
		for i in win_n:
			_keys.append(_win_flash[i])
	else:
		_flash.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.FORWARD), Vector3.ZERO)
		_keys.append(_flash)
	if _flash_tw != null and _flash_tw.is_valid():
		_flash_tw.kill()
	for k in _keys:
		k.visible = peak > 0.0
	_flash.visible = false if indoor_phone else peak > 0.0
	_flash_tw = create_tween()
	# a real strike flickers: return strokes 40-120 ms apart
	var pattern: Array = [[1.0, 0.05], [0.15, 0.06], [0.8, 0.07], [0.05, 0.09], [0.55, 0.06], [0.0, 0.35]] if close \
		else [[0.6, 0.12], [0.2, 0.1], [0.45, 0.14], [0.0, 0.5]]
	# Photosensitivity (polish plan K4; WCAG / game-accessibility guidance: no more than 3 flashes a second).
	# "Reduce flashing": one soft swell and decay instead of the flickering return strokes, at 45 % of the brightness,
	# and never two strikes closer than 1 s.
	if calm_flash:
		peak *= 0.45
		pattern = [[0.7, 0.35], [0.0, 0.9]]
	for step in pattern:
		var e: float = float(step[0]) * peak
		_tween_keys(e, float(step[1]) * 0.5)
		_flash_tw.tween_interval(float(step[1]) * 0.5)
		_flash_tw.tween_callback(_set_sky_flash.bind(e / maxf(peak, 0.01) * (1.0 if close else 0.5)))
	_flash_tw.tween_callback(func() -> void:
		_flash.visible = false
		for k in _keys:
			k.visible = false
			k.light_energy = 0.0
		_set_sky_flash(0.0))
	# then the sound: 340 m/s - close ones crack at once, far ones roll in seconds later
	var delay := randf_range(0.05, 0.45) if close else randf_range(1.6, 4.5)
	get_tree().create_timer(delay).timeout.connect(_thunder_sound.bind(close))
	if cam != null and close and where == "outside":
		_shake(cam)
	# the bolt itself, for strikes in front of the sky (not seen from the cellar; through a window it still shows)
	if cam != null and where != "cellar" and (close or randf() < 0.45):
		_bolt(cam, az, close)


## Drives every key light of the current strike to energy e over dur, in parallel.
func _tween_keys(e: float, dur: float) -> void:
	if _keys.is_empty():
		_flash_tw.tween_interval(dur)
		return
	var first := true
	for k in _keys:
		if first:
			_flash_tw.tween_property(k, "light_energy", e, dur)
			first = false
		else:
			_flash_tw.parallel().tween_property(k, "light_energy", e, dur)


## [P1-16] The windows nearest the camera (group "window", within WIN_RANGE) each get one unshadowed spot just outside
## them, aimed in. The camera is inside, so "outside" is the way from the camera to the window. Returns how many were placed.
func _place_window_flashes(cam: Camera3D) -> int:
	var cpos := cam.global_position
	var near: Array = []
	for n in get_tree().get_nodes_in_group("window"):
		var w := n as Node3D
		if w == null or not w.is_inside_tree():
			continue
		var d := w.global_position.distance_to(cpos)
		if d < WIN_RANGE:
			near.append([d, w])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var count := mini(near.size(), _win_flash.size())
	for i in count:
		var wp: Vector3 = (near[i][1] as Node3D).global_position
		var out := Vector3(wp.x - cpos.x, 0.0, wp.z - cpos.z)
		out = Vector3.FORWARD if out.length() < 0.2 else out.normalized()
		var at := wp + out * 1.4 + Vector3.UP * 1.6
		var aim := (wp - at).normalized()
		_win_flash[i].global_transform = Transform3D(Basis.looking_at(aim, Vector3.UP if absf(aim.y) < 0.98 else Vector3.FORWARD), at)
	return count


## A window frame with its mullions, as a projector: white glass, black frame and bars. Made once, for the phone spots.
static func _window_cookie_image() -> Image:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_L8)
	var mid := n / 2
	for y in n:
		for x in n:
			var frame: bool = x < 4 or x >= n - 4 or y < 4 or y >= n - 4
			var bar: bool = absi(x - mid) < 2 or absi(y - mid) < 2
			var v := 0.0 if (frame or bar) else 1.0
			img.set_pixel(x, y, Color(v, v, v))
	return img


## Rain density for the mix: the storm's intensity, capped by the governor (dynamic_resolution.gd, heat level 4+).
func _density() -> float:
	var cap := float(Engine.get_meta("perf_rain_cap", 1.0))
	return minf(clampf(0.35 + _intensity() * 0.65, 0.0, 1.0), cap)


func _set_sky_flash(v: float) -> void:
	Engine.set_meta("storm_flash", v)
	if _rain != null and is_instance_valid(_rain):
		_rain.set("flash", clampf(v, 0.0, 1.0))
	if _sky_mat != null and is_instance_valid(_sky_mat):
		_sky_mat.set_shader_parameter("lightning", v)


func _thunder_sound(close: bool) -> void:
	var pool: Array = CLOSE if close else FAR
	var i := randi() % pool.size()
	if close:
		if i == _last_close:
			i = (i + 1) % pool.size()
		_last_close = i
	else:
		if i == _last_far:
			i = (i + 1) % pool.size()
		_last_far = i
	var path: String = S + String(pool[i]) + ".ogg"
	var st: AudioStream = _thunder_cache.get(path)
	if st == null:
		return
	var pl: AudioStreamPlayer = _thunder[0]
	for t in _thunder:
		if not t.playing:
			pl = t
			break
	pl.stream = st
	var db := 0.0 if close else -5.0
	match _area:
		"inside":
			db -= 6.0
			pl.pitch_scale = 0.92   # walls take the top off it
		"car":
			db -= 4.0
			pl.pitch_scale = 0.95
		"cellar":
			db -= 18.0
			pl.pitch_scale = 0.8
		_:
			pl.pitch_scale = randf_range(0.96, 1.04)
	pl.volume_db = db
	pl.play()
	# the windows answer a close one
	if close and _area == "inside":
		ItemSfxShim.rattle(get_tree())


## A close strike: a short rattle on the shared trauma shake (scripts/fx/camera_shake.gd).
func _shake(cam: Camera3D) -> void:
	CameraShake.add(cam, 0.32)


# ---- wet world -----------------------------------------------------------------------------------------------------
const WET_KEYS := ["asphalt", "road", "street", "carretera", "paving", "pavement", "sidewalk", "acera", "curb", "concrete",
	"driveway", "ground", "dirt", "gravel", "soil", "mud", "terrain", "path", "yard", "patio", "tarmac"]


func _on_node_added(n: Node) -> void:
	if n is MeshInstance3D:
		_wet_node.call_deferred(n)


func _wet_pass(root: Node) -> void:
	var kerbs: Array[MeshInstance3D] = []
	for m in root.find_children("*", "MeshInstance3D", true, false):
		_wet_node(m)
		var nm := String(m.name).to_lower()
		for k in GUTTER_KEYS:
			if nm.contains(k):
				kerbs.append(m)
				break
	_build_gutters(kerbs)
	_gutter_scan_at = Vector3.INF   # the geometric kerb scan runs from _process once the camera is placed


func _wet_node(n) -> void:
	if n == null or not is_instance_valid(n) or not (n is MeshInstance3D):
		return
	var mi := n as MeshInstance3D
	if mi.mesh == null:
		return
	for s in mi.mesh.get_surface_count():
		var mat := mi.get_active_material(s) as StandardMaterial3D
		if mat == null or _wet_done.has(mat.get_instance_id()):
			continue
		var tag := (mat.resource_name + " " + mi.name + " " + (mat.albedo_texture.resource_path.get_file() if mat.albedo_texture != null else "")).to_lower()
		var hit := false
		for k in WET_KEYS:
			if tag.contains(k):
				hit = true
				break
		_wet_done[mat.get_instance_id()] = true
		if not hit or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		# soaked: darker, glossy - the street lamps and the lightning streak across it
		mat.albedo_color = mat.albedo_color.darkened(0.28)
		mat.roughness = clampf(mat.roughness * 0.35, 0.06, 0.4)
		mat.metallic_specular = 0.65


## Puddles (PC / Forward+ and Mobile renderers; Compatibility has no decals): dark mirror-flat pools on the outdoor
## ground around the player, re-laid as he moves on.
func _update_puddles(cam: Camera3D) -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility" or tier < 1:
		return
	if _area == "cellar":
		return
	# [Enter House stutter] the house collision is time-sliced over the first frames: lay the pools on it, not before it
	var cb := get_parent().get_node_or_null("CollisionBuilder") if get_parent() != null else null
	if cb != null and cb.is_in_group("load_pending"):
		return
	var c := cam.global_position
	if _puddle_at != Vector3.INF and Vector2(c.x - _puddle_at.x, c.z - _puddle_at.z).length() < 18.0:
		return
	_puddle_at = c
	var count: int = [0, 10, 16, 24][clampi(tier, 0, 3)]
	if _puddles.is_empty():
		var tex := _puddle_tex()
		for i in count:
			var d := Decal.new()
			d.name = "Puddle%d" % i
			d.texture_albedo = tex
			d.texture_orm = tex
			d.modulate = Color(0.04, 0.05, 0.06, 0.85)
			d.albedo_mix = 0.75
			d.normal_fade = 0.5
			d.upper_fade = 0.15
			d.lower_fade = 0.15
			d.cull_mask = 1
			d.top_level = true
			add_child(d)
			_puddles.append(d)
	var space := get_world_3d().direct_space_state
	for d in _puddles:
		var placed := false
		for attempt in 6:
			var a := randf() * TAU
			var r := randf_range(2.0, 22.0)
			var x := c.x + cos(a) * r
			var z := c.z + sin(a) * r
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, c.y + 12.0, z), Vector3(x, c.y - 12.0, z), 1))
			if h.is_empty() or (h["normal"] as Vector3).y < 0.96:
				continue
			# only where the rain reaches (open sky above the hit)
			var up := space.intersect_ray(PhysicsRayQueryParameters3D.create((h["position"] as Vector3) + Vector3(0, 0.3, 0), (h["position"] as Vector3) + Vector3(0, 14.0, 0), 1))
			if not up.is_empty():
				continue
			var sz := randf_range(0.8, 2.6)
			d.size = Vector3(sz, 0.3, sz * randf_range(0.6, 1.2))
			d.global_position = h["position"]
			d.rotation.y = randf() * TAU
			d.visible = true
			placed = true
			break
		if not placed:
			d.visible = false


func _puddle_tex() -> Texture2D:
	var n := FastNoiseLite.new()
	n.seed = 31
	n.frequency = 0.012
	n.fractal_octaves = 3
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var u := (x - 64.0) / 64.0
			var v := (y - 64.0) / 64.0
			var edge := clampf(1.0 - sqrt(u * u + v * v), 0.0, 1.0)
			var m := clampf((n.get_noise_2d(x * 4.0, y * 4.0) * 0.5 + 0.5) * 1.6 * edge - 0.25, 0.0, 1.0)
			m = smoothstep(0.05, 0.35, m)
			# RGB = water (ORM: occlusion 1, roughness ~0.03, metal 0), A = the puddle shape
			img.set_pixel(x, y, Color(1.0, 0.03, 0.0, m))
	return ImageTexture.create_from_image(img)


# small helper so a close strike rattles the panes indoors without a hard dependency
class ItemSfxShim:
	static func rattle(tree: SceneTree) -> void:
		var path := "res://assets/audio/real/doors/handle_rattle.ogg"
		if not ResourceLoader.exists(path):
			return
		var p := AudioStreamPlayer.new()
		p.stream = load(path)
		p.volume_db = -20.0
		p.pitch_scale = 1.6
		p.bus = "Ambient" if AudioServer.get_bus_index("Ambient") >= 0 else "Master"
		tree.root.add_child(p)
		p.finished.connect(p.queue_free)
		p.play()


func _intensity() -> float:
	return float(Engine.get_meta("storm_intensity", 0.75))



# ---- the visible bolt ------------------------------------------------------------------------------------------------
## A jagged, branching channel from the cloud base to the ground, built once per strike (midpoint displacement) as
## camera-facing ribbons; it flickers with the return strokes and is gone in ~0.4 s. Drawn past the fog (no fog on it).
func _bolt(cam: Camera3D, az: float, close: bool) -> void:
	var dist := randf_range(70.0, 110.0) if close else randf_range(130.0, 190.0)
	var dir := Vector3(cos(az), 0.0, sin(az))
	# keep it in front of the viewer half of the time (a bolt behind you is only light)
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() > 0.1 and randf() < 0.6:
		dir = (fwd.normalized() + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))).normalized()
	var base := cam.global_position + dir * dist
	var top := Vector3(base.x, cam.global_position.y + (95.0 if close else 130.0), base.z)
	var ground := Vector3(base.x + randf_range(-12, 12), cam.global_position.y - 4.0, base.z + randf_range(-12, 12))
	var main := _jag(top, ground, 7, (top - ground).length() * 0.09)
	var paths: Array = [[main, 1.0]]
	for k in randi_range(2, 4):   # branches off the upper two thirds
		var at := randi_range(4, int(main.size() * 0.65))
		var a: Vector3 = main[at]
		var b := a + Vector3(randf_range(-30, 30), -randf_range(18, 45), randf_range(-30, 30))
		paths.append([_jag(a, b, 5, 6.0), 0.45])
	var mesh := ImmediateMesh.new()
	var to_cam := (cam.global_position - base).normalized()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for pth in paths:
		var pts: Array = pth[0]
		var w: float = (1.6 if close else 2.4) * float(pth[1])
		for i in pts.size() - 1:
			var p0: Vector3 = pts[i]
			var p1: Vector3 = pts[i + 1]
			var side := (p1 - p0).cross(to_cam).normalized() * w * 0.5
			mesh.surface_add_vertex(p0 - side); mesh.surface_add_vertex(p0 + side); mesh.surface_add_vertex(p1 + side)
			mesh.surface_add_vertex(p0 - side); mesh.surface_add_vertex(p1 + side); mesh.surface_add_vertex(p1 - side)
	mesh.surface_end()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.86, 0.9, 1.0)
	mat.disable_fog = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi := MeshInstance3D.new()
	mi.name = "Bolt"
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("psx_disable", true)
	mi.top_level = true
	add_child(mi)
	mi.global_transform = Transform3D.IDENTITY
	mi.extra_cull_margin = 400.0
	var tw := create_tween()
	for a2 in [1.0, 0.15, 0.9, 0.05, 0.7, 0.0]:
		tw.tween_property(mat, "albedo_color:a", a2, 0.05)
	tw.tween_callback(mi.queue_free)


func _jag(a: Vector3, b: Vector3, depth: int, amp: float) -> Array:
	var pts: Array = [a, b]
	for d in depth:
		var nxt: Array = [pts[0]]
		for i in pts.size() - 1:
			var p0: Vector3 = pts[i]
			var p1: Vector3 = pts[i + 1]
			var mid := (p0 + p1) * 0.5 + Vector3(randf_range(-amp, amp), randf_range(-amp, amp) * 0.4, randf_range(-amp, amp))
			nxt.append(mid)
			nxt.append(p1)
		pts = nxt
		amp *= 0.55
	return pts



# ---- running water along the kerbs ------------------------------------------------------------------------------------
const GUTTER_KEYS := ["curb", "kerb", "sidewalk", "acera", "banqueta", "bordillo", "footpath"]
const GUTTER_W := 0.32


## For every long kerb / sidewalk piece: find which long edge meets the lower road (raycasts just outside each edge) and
## lay a thin strip of flowing water there (assets/shaders/gutter_water.gdshader), slightly above the asphalt.
func _build_gutters(kerbs: Array[MeshInstance3D]) -> void:
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	if space == null:
		return
	var shader := load("res://assets/shaders/gutter_water.gdshader") as Shader
	var made := 0
	for mi in kerbs:
		if not is_instance_valid(mi) or not mi.is_visible_in_tree():
			continue
		var ab := mi.global_transform * mi.get_aabb()
		var along_x := ab.size.x >= ab.size.z
		var length := ab.size.x if along_x else ab.size.z
		var width := ab.size.z if along_x else ab.size.x
		if length < 4.0 or width > 4.0 or ab.size.y > 1.0:
			continue
		var c := ab.get_center()
		var across := Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)
		var best_y := INF
		var best_side := 0.0
		for side in [-1.0, 1.0]:
			var probe: Vector3 = c + across * (width * 0.5 + 0.25) * float(side)
			var q := PhysicsRayQueryParameters3D.create(Vector3(probe.x, ab.end.y + 1.0, probe.z), Vector3(probe.x, ab.position.y - 2.0, probe.z), 1)
			var h := space.intersect_ray(q)
			if not h.is_empty() and float(h["position"].y) < ab.end.y - 0.04 and float(h["position"].y) < best_y:
				best_y = float(h["position"].y)
				best_side = side
		if best_side == 0.0:
			continue   # no lower road beside it: not a kerb on a street
		var pos := c + across * (width * 0.5 + GUTTER_W * 0.5) * best_side
		pos.y = best_y + 0.012
		var plane := PlaneMesh.new()
		plane.size = Vector2(length, GUTTER_W) if along_x else Vector2(GUTTER_W, length)
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("length_m", length)
		mat.set_shader_parameter("flow_speed", randf_range(0.4, 0.75) * (1.0 if randf() < 0.5 else -1.0))
		plane.material = mat
		var g := MeshInstance3D.new()
		g.name = "GutterWater"
		g.mesh = plane
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.set_meta("psx_disable", true)
		g.set_meta("static_batch_exclude", true)
		add_child(g)
		g.global_position = pos
		if not along_x:
			# PlaneMesh UV.x runs along its X size: turn it so the flow runs along the kerb
			plane.size = Vector2(length, GUTTER_W)
			g.rotation.y = PI * 0.5
		made += 1
	if made > 0:
		print("[Storm] gutters: %d water strips" % made)



## [P0-01] the first kerb scan may start before the 3 s wait once the start-up has placed everything it looks at: the
## house collision is in and the story has set up (and restored the player). Then it runs under the loading screen.
func _start_ready() -> bool:
	var root := get_parent()
	if root == null:
		return false
	var cb := root.get_node_or_null("CollisionBuilder")
	var sqd := root.get_node_or_null("StoryQuestDirector")
	if cb == null and sqd == null:
		return false   # not the house start-up: the 3 s wait as before
	return (cb == null or cb.has_meta("collision_ready")) and (sqd == null or sqd.has_meta("setup_done"))


## Kerbs found by shape: a grid of down-rays (1 m) around the camera; wherever the ground steps down 8-30 cm between two
## neighbours, that is a kerb with the road on the low side. Consecutive kerb cells become one water strip.
## [P0-01] sliced on the shared start-up budget (one row of the grid, one edge line or one strip at a time); the same rays
## in the same order, so the same strips.
func _scan_gutters(center: Vector3) -> void:
	_scanning = true
	await _scan_gutters_sliced(center)
	_scanning = false
	if is_inside_tree() and is_in_group("load_pending"):
		remove_from_group("load_pending")


func _scan_gutters_sliced(center: Vector3) -> void:
	var tree := get_tree()
	var space := get_world_3d().direct_space_state if get_world_3d() != null else null
	if space == null:
		return
	const R := 60
	var h := {}
	var pl := get_tree().get_first_node_in_group("player")
	var ex: Array[RID] = []
	if pl is CollisionObject3D:
		ex.append((pl as CollisionObject3D).get_rid())
	for i in range(-R, R + 1):
		await Slice.step(tree)
		if not is_inside_tree():
			return
		for j in range(-R, R + 1):
			var x := floorf(center.x) + float(i)
			var z := floorf(center.z) + float(j)
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, center.y + 6.0, z), Vector3(x, center.y - 6.0, z), 1)
			q.exclude = ex
			var r := space.intersect_ray(q)
			if not r.is_empty():
				# only open sky above (a kerb under a carport is dry)
				var up := PhysicsRayQueryParameters3D.create(Vector3(x, float(r["position"].y) + 0.3, z), Vector3(x, center.y + 30.0, z), 1)
				up.exclude = ex
				if space.intersect_ray(up).is_empty():
					h[Vector2i(i, j)] = float(r["position"].y)
	# edges between x-neighbours run along z, edges between z-neighbours run along x
	var runs := []
	for axis in [0, 1]:
		for a in range(-R, R):
			await Slice.step(tree)
			if not is_inside_tree():
				return
			var cur := []
			for b in range(-R, R + 1):
				var k0 := Vector2i(a, b) if axis == 0 else Vector2i(b, a)
				var k1 := k0 + (Vector2i(1, 0) if axis == 0 else Vector2i(0, 1))
				var side := 0
				if h.has(k0) and h.has(k1):
					var dy: float = h[k1] - h[k0]
					if absf(dy) > 0.08 and absf(dy) < 0.30:
						side = 1 if dy < 0.0 else -1    # +1: the road is on the k1 side
				if side != 0 and (cur.is_empty() or cur[0] == side):
					if cur.is_empty():
						cur = [side, b, b, minf(h[k0], h[k1])]
					else:
						cur[2] = b
						cur[3] = minf(cur[3], minf(h[k0], h[k1]))
				else:
					if not cur.is_empty() and cur[2] - cur[1] >= 3:
						runs.append([axis, a] + cur)
					cur = []
					if side != 0:
						cur = [side, b, b, minf(h[k0], h[k1])]
			if not cur.is_empty() and cur[2] - cur[1] >= 3:
				runs.append([axis, a] + cur)
	var shader := load("res://assets/shaders/gutter_water.gdshader") as Shader
	var made := 0
	for rn in runs:
		await Slice.step(tree)
		if not is_inside_tree():
			return
		var axis: int = rn[0]
		var a: int = rn[1]
		var side: int = rn[2]
		var b0: int = rn[3]
		var b1: int = rn[4]
		var y: float = rn[5]
		var length := float(b1 - b0 + 1)
		var mid_b := (float(b0) + float(b1)) * 0.5
		# the kerb face sits halfway between the two neighbour cells; the water lies against it on the road side
		var edge := float(a) + 0.5 + float(side) * (GUTTER_W * 0.5 + 0.02)
		var pos := Vector3(floorf(center.x) + (edge if axis == 0 else mid_b), y + 0.012, floorf(center.z) + (mid_b if axis == 0 else edge))
		var plane := PlaneMesh.new()
		plane.size = Vector2(length, GUTTER_W)
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("length_m", length)
		mat.set_shader_parameter("flow_speed", randf_range(0.4, 0.75) * (1.0 if randf() < 0.5 else -1.0))
		plane.material = mat
		var g := MeshInstance3D.new()
		g.name = "GutterWater"
		g.mesh = plane
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.set_meta("psx_disable", true)
		g.set_meta("static_batch_exclude", true)
		add_child(g)
		g.global_position = pos
		if axis == 0:
			g.rotation.y = PI * 0.5   # an edge between x-neighbours runs along z
		made += 1
	print("[Storm] kerb scan: %d gutter strips" % made)
