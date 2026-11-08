extends Node

## AmbientParticles — 5 procedural particle systems that make the house feel
## alive. Cheap (all GPU-side / static mesh / one-shot bursts), atmospheric
## (subtle alpha + slow drift), and context-aware (sparks only fire when the
## connected light is in its dropout state, etc.).
##
## Systems:
##   1. Floating dust in every room  (GPUParticles3D, low alpha, slow drift)
##   2. Cobwebs in corners           (StaticBody3D + procedural mesh)
##   3. Steam from pipes (basement)  (GPUParticles3D)
##   4. Mist through windows         (GPUParticles3D drifting inward)
##   5. Sparks from outlets          (one-shot GPUParticles3D, on flicker)
##
## Designed to add < 0.5ms/frame total. All emitters are spawned once at
## _ready() and tick entirely on the GPU; we only poll flicker state for
## the kitchen/dining sparks at a slow rate.

const ROOM := 4.0

# Poll interval for flicker-driven sparks — keeps the sparks system reactive
# without per-frame dictionary lookups.
const SPARK_POLL_INTERVAL := 0.12  # seconds

# Slow self-check for the window mist enable state (Night gating).
const MIST_POLL_INTERVAL := 0.5

# Dust emitter parameters — chosen so the total dust load is < 200 particles.
const DUST_PER_ROOM := 14
const DUST_LIFETIME := 6.0

# Steam emitter parameters (basement pipes).
const STEAM_AMOUNT := 18
const STEAM_LIFETIME := 2.5

# Window mist parameters (front-of-window curtain).
const MIST_AMOUNT := 26
const MIST_LIFETIME := 4.0

# Spark burst parameters.
const SPARK_AMOUNT := 10
const SPARK_LIFETIME := 0.55

# Group name for cobwebs so other systems can find/clear them.
const COBWEB_GROUP := "ambient_cobwebs"

# Spark emitter group so we can wire flicker lights to drive them.
const SPARK_EMITTER_GROUP := "ambient_sparks"

# ------------------------------------------------------------------------------
# Public API
# ------------------------------------------------------------------------------

## Build all 5 ambient systems under the given house root (typically the
## HouseBuilder / RoomBuilder node). Idempotent: safe to call once from
## house_builder.gd after lights and furniture are in place.
func build_all_systems(_house_root: Node) -> void:
	# All particles disabled per user instruction for clear, clean visual rendering.
	return

# ------------------------------------------------------------------------------
# 1. Floating dust in every room
# ------------------------------------------------------------------------------
# One GPUParticles3D per main room. Particles drift slowly upward; very low
# alpha so the player only sees them when their flashlight crosses a beam.
# We position the emitters at the room centers, slightly above the floor.
func _build_room_dust(house_root: Node) -> void:
	var rooms := [
		# (label, center_x, center_z, y_floor)
		{"label": "entry",     "x": ROOM * 2.0, "z": ROOM * 0.5, "y": 1.4},
		{"label": "dining",    "x": ROOM * 4.0, "z": ROOM * 0.5, "y": 1.6},
		{"label": "kitchen",   "x": ROOM * 4.0, "z": ROOM * 1.5, "y": 1.4},
		{"label": "living",    "x": ROOM * 2.0, "z": ROOM * 1.5, "y": 1.4},
		{"label": "bathroom",  "x": ROOM * 0.5, "z": ROOM * 1.0, "y": 1.6},
		{"label": "bedroom",   "x": ROOM * 2.0, "z": ROOM * 0.5, "y": 3.2 + 1.6},
		{"label": "grandma",   "x": ROOM * 4.0, "z": ROOM * 0.5, "y": 3.2 + 1.6},
	]
	for r in rooms:
		var pos := Vector3(float(r["x"]), float(r["y"]), float(r["z"]))
		var emitter := _make_dust_emitter(pos)
		emitter.name = "AmbientDust_%s" % str(r["label"])
		house_root.add_child(emitter)

func _make_dust_emitter(pos: Vector3) -> GPUParticles3D:
	var emitter := GPUParticles3D.new()
	emitter.position = pos
	emitter.amount = DUST_PER_ROOM
	emitter.lifetime = DUST_LIFETIME
	emitter.preprocess = 2.0
	emitter.explosiveness = 0.0
	emitter.randomness = 0.85
	emitter.fixed_fps = 20
	emitter.local_coords = true
	emitter.emitting = true
	emitter.one_shot = false
	emitter.visibility_aabb = AABB(Vector3(-2.0, -1.5, -2.0), Vector3(4.0, 3.0, 4.0))
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(1.5, 0.05, 1.5)
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 12.0
	mat.initial_velocity_min = 0.015
	mat.initial_velocity_max = 0.045
	mat.gravity = Vector3(0, 0.01, 0)
	mat.scale_min = 0.006
	mat.scale_max = 0.014
	mat.color = Color(1.0, 0.92, 0.78, 1.0)
	mat.color_ramp = _build_dust_alpha_ramp()
	emitter.process_material = mat
	var sphere := SphereMesh.new()
	sphere.radius = 0.01
	sphere.height = 0.02
	sphere.radial_segments = 4
	sphere.rings = 1
	var draw_mat := StandardMaterial3D.new()
	draw_mat.albedo_color = Color(1.0, 0.9, 0.7, 0.35)
	draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	draw_mat.no_depth_test = false
	emitter.draw_pass_1 = sphere
	emitter.material_override = draw_mat
	return emitter

func _build_dust_alpha_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.add_point(0.0, Color(1.0, 0.9, 0.7, 0.0))
	g.add_point(0.25, Color(1.0, 0.9, 0.7, 0.45))
	g.add_point(0.75, Color(1.0, 0.9, 0.7, 0.30))
	g.add_point(1.0, Color(1.0, 0.9, 0.7, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt

# ------------------------------------------------------------------------------
# 2. Cobwebs in corners
# ------------------------------------------------------------------------------
# Each cobwebs is a StaticBody3D with a procedural flat mesh — a few stretched
# triangles fanning out from the upper corner. Cheap and only ~20 triangles
# per cobwebs. Static: no per-frame cost.
func _build_cobwebs(house_root: Node) -> void:
	# (label, corner world position, outward axis (where web faces), rotation Y)
	var corners := [
		# Entry hall: NE upper corner (near front door, x=ROOM*3, y=3.0, z=0)
		{"label": "entry_ne",    "pos": Vector3(ROOM * 3.0 - 0.15, 2.85, 0.15), "face_y": 0.0},
		# Dining room: NW upper corner
		{"label": "dining_nw",   "pos": Vector3(ROOM * 3.0 + 0.15, 2.85, 0.15), "face_y": deg_to_rad(180.0)},
		# Kitchen: SE upper corner (above the door to outside)
		{"label": "kitchen_se",  "pos": Vector3(ROOM * 5.85, 2.85, ROOM * 1.85), "face_y": deg_to_rad(90.0)},
		# Living: SW upper corner (near the TV corner, dim)
		{"label": "living_sw",   "pos": Vector3(ROOM * 1.15, 2.85, ROOM * 1.85), "face_y": deg_to_rad(-90.0)},
		# Bathroom: above the mirror
		{"label": "bath_nw",     "pos": Vector3(ROOM * 0.15, 2.85, ROOM * 0.15), "face_y": deg_to_rad(90.0)},
		# Basement: a big one over the pipe junction
		{"label": "basement_pipe", "pos": Vector3(ROOM * 2.5, -3.2 + 2.85, ROOM * 0.15), "face_y": 0.0},
		# Grandma's room: above the dresser, classic horror-web
		{"label": "grandma_ne",  "pos": Vector3(ROOM * 4.85, 3.2 + 2.85, 0.15), "face_y": deg_to_rad(180.0)},
	]
	for c in corners:
		var web := _make_cobwebs(str(c["label"]), c["pos"], float(c["face_y"]))
		house_root.add_child(web)

func _make_cobwebs(label: String, anchor_pos: Vector3, face_y: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Cobweb_%s" % label
	body.position = anchor_pos
	body.collision_layer = 0  # purely visual; colliders could trap the player
	body.collision_mask = 0
	body.add_to_group(COBWEB_GROUP)
	# Build a fan of stretched triangles from the anchor corner outwards
	# (the web "anchors" at the corner and spreads across the ceiling/wall).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mesh_size := 1.2  # half-extent the web reaches across the wall/ceiling
	# A "fan" of triangles, each anchored at the corner (0,0) and extending
	# outward in a slightly different direction. The strands fan across the
	# surface in a fan pattern, then radial cross-strands stitch them together.
	var strand_count := 9
	var radial_count := 4
	for i in strand_count:
		var t := float(i) / float(strand_count - 1)
		var angle: float = lerp(-PI * 0.45, PI * 0.45, t)
		var tip := Vector3(cos(angle) * mesh_size, 0.0, sin(angle) * mesh_size)
		for j in radial_count:
			var k := float(j) / float(radial_count)
			var inner := tip * (k * 0.55)
			var outer := tip * (0.55 + k * 0.45)
			# Each strand is a thin quad of two triangles.
			var perp := Vector3(-tip.z, 0.0, tip.x).normalized() * 0.012
			var a := inner - perp
			var b := inner + perp
			var c2 := outer - perp
			var d := outer + perp
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(c2)
			st.add_vertex(b); st.add_vertex(d); st.add_vertex(c2)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.rotation.y = face_y
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.78, 0.76, 0.72, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	mi.material_override = mat
	body.add_child(mi)
	return body

# ------------------------------------------------------------------------------
# 3. Steam from pipes (basement)
# ------------------------------------------------------------------------------
# The basement has 4 pipes along the ceiling (placed by house_builder). We
# drop a single GPUParticles3D emitter at the seam between pipe 2 and pipe 3
# (the coldest junction) and let wisps drift up toward the basement ceiling.
func _build_basement_steam(house_root: Node) -> void:
	var pipe_y := -3.2 + 2.85
	var seam_pos := Vector3(ROOM * 2.4, pipe_y - 0.05, ROOM * 0.4)
	var emitter := GPUParticles3D.new()
	emitter.name = "AmbientSteam_Basement"
	emitter.position = seam_pos
	emitter.amount = STEAM_AMOUNT
	emitter.lifetime = STEAM_LIFETIME
	emitter.preprocess = 1.0
	emitter.explosiveness = 0.05
	emitter.randomness = 0.7
	emitter.fixed_fps = 24
	emitter.local_coords = true
	emitter.emitting = true
	emitter.one_shot = false
	emitter.visibility_aabb = AABB(Vector3(-1.0, -0.5, -0.5), Vector3(2.0, 1.0, 1.0))
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(0.6, 0.02, 0.05)
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 12.0
	mat.initial_velocity_min = 0.10
	mat.initial_velocity_max = 0.22
	mat.gravity = Vector3(0, 0.02, 0)
	mat.scale_min = 0.05
	mat.scale_max = 0.10
	mat.color = Color(0.85, 0.85, 0.88, 1.0)
	mat.color_ramp = _build_steam_alpha_ramp()
	emitter.process_material = mat
	var sphere := SphereMesh.new()
	sphere.radius = 0.06
	sphere.height = 0.12
	sphere.radial_segments = 5
	sphere.rings = 2
	var draw_mat := StandardMaterial3D.new()
	draw_mat.albedo_color = Color(0.85, 0.85, 0.88, 0.40)
	draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	emitter.draw_pass_1 = sphere
	emitter.material_override = draw_mat
	house_root.add_child(emitter)

func _build_steam_alpha_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.add_point(0.0, Color(0.85, 0.85, 0.88, 0.0))
	g.add_point(0.20, Color(0.85, 0.85, 0.88, 0.45))
	g.add_point(0.80, Color(0.85, 0.85, 0.88, 0.30))
	g.add_point(1.0, Color(0.85, 0.85, 0.88, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt

# ------------------------------------------------------------------------------
# 4. Mist through windows
# ------------------------------------------------------------------------------
# A thin GPUParticles3D curtain just inside each window opening. Particles
# drift INWARD (toward the room interior) at low velocity with low alpha —
# reads as cold air pushing in. We add one emitter per window so each room
# has its own mist plume, but only the windows on the leeward side actually
# show dense particles (we gate the `emitting` flag on Night wind state).
func _build_window_mist(house_root: Node) -> void:
	var windows := [
		# (label, pos, inward direction)
		{"label": "north_entry",   "pos": Vector3(ROOM * 1.5, 1.6, 0.4),   "dir": Vector3(0, 0, 1)},
		{"label": "north_dining",  "pos": Vector3(ROOM * 4.5, 1.6, 0.4),   "dir": Vector3(0, 0, 1)},
		{"label": "south_living",  "pos": Vector3(ROOM * 1.5, 1.6, ROOM * 2 - 0.4), "dir": Vector3(0, 0, -1)},
		{"label": "south_kitchen", "pos": Vector3(ROOM * 4.5, 1.6, ROOM * 2 - 0.4), "dir": Vector3(0, 0, -1)},
		{"label": "north_bedroom", "pos": Vector3(ROOM * 1.5, 3.2 + 1.6, 0.4),   "dir": Vector3(0, 0, 1)},
		{"label": "north_grandma", "pos": Vector3(ROOM * 4.5, 3.2 + 1.6, 0.4),   "dir": Vector3(0, 0, 1)},
		{"label": "west_bathroom", "pos": Vector3(0.4, 1.6, ROOM * 0.8),    "dir": Vector3(1, 0, 0)},
	]
	_mist_emitters.clear()
	for w in windows:
		var pos: Vector3 = w["pos"]
		var inward: Vector3 = w["dir"]
		var emitter := _make_mist_emitter(pos, inward)
		emitter.name = "AmbientMist_%s" % str(w["label"])
		# Always-on but very subtle; we'll ramp emitting up during Act 3+
		# (when the wind picks up). Cheap to keep emitting = false at boot.
		emitter.emitting = false
		house_root.add_child(emitter)
		_mist_emitters.append(emitter)

var _mist_emitters: Array[GPUParticles3D] = []

func _make_mist_emitter(pos: Vector3, inward: Vector3) -> GPUParticles3D:
	var emitter := GPUParticles3D.new()
	emitter.position = pos
	emitter.amount = MIST_AMOUNT
	emitter.lifetime = MIST_LIFETIME
	emitter.preprocess = 1.5
	emitter.explosiveness = 0.0
	emitter.randomness = 0.7
	emitter.fixed_fps = 20
	emitter.local_coords = true
	emitter.emitting = true
	emitter.one_shot = false
	emitter.visibility_aabb = AABB(Vector3(-0.6, -0.6, -0.6), Vector3(1.2, 1.2, 1.2))
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(0.55, 0.55, 0.05)
	# Drift INWARD: emit along the inward vector with mild upward bias (cold
	# air sinks slightly, then curls up near the warm room interior).
	mat.direction = inward * 0.7 + Vector3(0, 0.1, 0)
	mat.spread = 18.0
	mat.initial_velocity_min = 0.05
	mat.initial_velocity_max = 0.15
	mat.gravity = Vector3(0, -0.01, 0)
	mat.scale_min = 0.04
	mat.scale_max = 0.10
	mat.color = Color(0.78, 0.82, 0.90, 1.0)
	mat.color_ramp = _build_mist_alpha_ramp()
	emitter.process_material = mat
	var sphere := SphereMesh.new()
	sphere.radius = 0.05
	sphere.height = 0.10
	sphere.radial_segments = 5
	sphere.rings = 2
	var draw_mat := StandardMaterial3D.new()
	draw_mat.albedo_color = Color(0.78, 0.82, 0.90, 0.30)
	draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	emitter.draw_pass_1 = sphere
	emitter.material_override = draw_mat
	return emitter

func _build_mist_alpha_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.add_point(0.0, Color(0.78, 0.82, 0.90, 0.0))
	g.add_point(0.25, Color(0.78, 0.82, 0.90, 0.40))
	g.add_point(0.80, Color(0.78, 0.82, 0.90, 0.20))
	g.add_point(1.0, Color(0.78, 0.82, 0.90, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt

# Per-Night-tick: enable mist emitters in Act 3+ (the wind picks up). We poll
# every MIST_POLL_INTERVAL seconds — cheap, just two branch tests per emitter.
func _tick_mist() -> void:
	var want := false
	if Night != null:
		# Night.phase >= 3 means Act 3 ("wind / late night") — that's when the
		# mist feels earned. Phase enum is defined in the Night autoload.
		want = Night.phase >= 3
	for em in _mist_emitters:
		if em == null or not is_instance_valid(em):
			continue
		if em.emitting != want:
			em.emitting = want

var _mist_poll_acc: float = 0.0

# ------------------------------------------------------------------------------
# 5. Sparks from outlets (kitchen + dining)
# ------------------------------------------------------------------------------
# Two one-shot GPUParticles3D emitters positioned near the wall outlets in
# the kitchen and dining rooms. They sit at "low energy" by default — visible
# only during a brief burst when the connected light flickers. We poll the
# connected flicker light every SPARK_POLL_INTERVAL; if light_energy is below
# 30% of its base, we trigger a burst.
#
# Each emitter is configured for one_shot with explosiveness = 1.0 so a burst
# looks like a quick shower of sparks rather than a constant stream.
func _build_outlet_sparks(house_root: Node) -> void:
	# Kitchen outlet at the south wall, below the counter. The kitchen light
	# flickers — when it drops out, we fire a spark burst.
	_spark_emitters.clear()
	_spark_emitters.append(_make_spark_emitter("Kitchen", Vector3(ROOM * 3.5, 1.1, ROOM * 1.95)))
	# Dining outlet (subtle — only fires during the rare dining-room dim).
	_spark_emitters.append(_make_spark_emitter("Dining", Vector3(ROOM * 3.2, 1.1, 0.15)))
	for em in _spark_emitters:
		house_root.add_child(em)

var _spark_emitters: Array[GPUParticles3D] = []

func _make_spark_emitter(label: String, pos: Vector3) -> GPUParticles3D:
	var emitter := GPUParticles3D.new()
	emitter.name = "AmbientSparks_%s" % label
	emitter.position = pos
	emitter.amount = SPARK_AMOUNT
	emitter.lifetime = SPARK_LIFETIME
	emitter.preprocess = 0.0
	emitter.explosiveness = 1.0
	emitter.randomness = 0.95
	emitter.fixed_fps = 30
	emitter.local_coords = true
	emitter.emitting = false  # one_shot drives bursts
	emitter.one_shot = true
	emitter.visibility_aabb = AABB(Vector3(-0.4, -0.4, -0.4), Vector3(0.8, 0.8, 0.8))
	# Stop emitting after the burst lifetime so the GPU doesn't redraw an
	# already-finished emitter every frame.
	emitter.finished.connect(func() -> void:
		if is_instance_valid(emitter):
			emitter.emitting = false)
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	mat.direction = Vector3(0, 0.4, 0)
	mat.spread = 35.0
	mat.initial_velocity_min = 0.6
	mat.initial_velocity_max = 1.2
	mat.gravity = Vector3(0, -2.5, 0)
	mat.scale_min = 0.012
	mat.scale_max = 0.028
	mat.color = Color(1.0, 0.85, 0.45, 1.0)
	mat.color_ramp = _build_spark_alpha_ramp()
	emitter.process_material = mat
	# A tiny line-segment quad for a "spark trail" look (longer than wide).
	var quad := QuadMesh.new()
	quad.size = Vector2(0.006, 0.030)
	var draw_mat := StandardMaterial3D.new()
	draw_mat.albedo_color = Color(1.0, 0.85, 0.45, 0.95)
	draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	draw_mat.emission_enabled = true
	draw_mat.emission = Color(1.0, 0.65, 0.20)
	draw_mat.emission_energy_multiplier = 1.5
	emitter.draw_pass_1 = quad
	emitter.material_override = draw_mat
	emitter.add_to_group(SPARK_EMITTER_GROUP)
	return emitter

func _build_spark_alpha_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.add_point(0.0, Color(1.0, 0.85, 0.45, 1.0))
	g.add_point(0.30, Color(1.0, 0.65, 0.20, 0.85))
	g.add_point(1.0, Color(0.6, 0.20, 0.05, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt

# Spark gating — drives the burst emitters when the connected lights are
# at low energy. We cache the previous energy so we only fire on the leading
# edge of a dropout event (avoiding continuous re-fires while dim).
var _spark_poll_acc: float = 0.0
var _spark_prev_dim: Array[bool] = []

func _tick_sparks(delta: float) -> void:
	_spark_poll_acc += delta
	if _spark_poll_acc < SPARK_POLL_INTERVAL:
		return
	_spark_poll_acc = 0.0
	if _spark_prev_dim.size() != _spark_emitters.size():
		_spark_prev_dim.resize(_spark_emitters.size())
		for i in _spark_prev_dim.size():
			_spark_prev_dim[i] = false
	# Find the kitchen + dining lights via the existing flicker_light scripts.
	# house_builder stores them in _room_lights; we duck-type via groups.
	var kitchen_light := _find_room_light("kitchen")
	var dining_light := _find_room_light("dining")
	var sources: Array = [kitchen_light, dining_light]
	for i in _spark_emitters.size():
		var em: GPUParticles3D = _spark_emitters[i]
		if em == null or not is_instance_valid(em):
			continue
		var light: Light3D = sources[i] if i < sources.size() else null
		var dim := false
		if light != null and is_instance_valid(light):
			# Threshold: light_energy below 25% of typical base (~0.3) reads
			# as a dropout. We use 0.08 absolute as the threshold (matches
			# the dropout "near-zero" floor in flicker_light.gd).
			dim = light.light_energy < 0.08
		var was_dim: bool = _spark_prev_dim[i] if i < _spark_prev_dim.size() else false
		if dim and not was_dim:
			# Restart the one-shot burst.
			em.restart()
		_spark_prev_dim[i] = dim

func _find_room_light(room_name: String) -> Light3D:
	# Cheap: walk the scene tree once per poll and pick the first OmniLight3D
	# whose name starts with the room label (room_builder names them as
	# just "Light" — we fall back to LightArtist's room_lights dict if it's
	# present on the LightArtist singleton).
	if house_builder == null:
		return null
	if house_builder.has_node(house_builder.get_path_to(house_builder)) == false:
		pass
	var la: Node = null
	# LightArtist is stored as a static var on house_builder.gd; we look it
	# up by name from the scene root for portability across refactors.
	var scene := house_builder.get_tree().current_scene
	if scene != null:
		var n := scene.find_child("LightArtist", true, false)
		if n != null:
			la = n
	if la == null:
		return null
	if not "_room_lights" in la:
		return null
	var list: Array = la.get("_room_lights").get(room_name, [])
	for l in list:
		if l is Light3D:
			return l
	return null

# Reference to the builder node passed in via build_all_systems. Used by the
# spark polling to locate the LightArtist without depending on autoloads.
var house_builder: Node = null

# Public: re-bind the builder node post-construction (used by
# house_builder.gd after add_child to ensure _process can find lights).
func set_house_builder(builder: Node) -> void:
	house_builder = builder

# ------------------------------------------------------------------------------
# Tick loop — only the gated systems (mist, sparks) actually run per frame.
# All other emitters are static and tick on the GPU.
# ------------------------------------------------------------------------------
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	_mist_poll_acc += delta
	if _mist_poll_acc >= MIST_POLL_INTERVAL:
		_mist_poll_acc = 0.0
		_tick_mist()
	_tick_sparks(delta)