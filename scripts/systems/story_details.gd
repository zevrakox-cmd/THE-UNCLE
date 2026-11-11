extends Node3D

## StoryDetails — purely cosmetic dread layer from story.md §5/§6.
##
## Builds:
##   - Wall clocks at 2:13 in EVERY room (entry, kitchen, living, grandma's
##     mantel, Aarav's bedroom alarm clock, basement furnace timer).
##     After ACT_2, ONE randomly-picked clock ticks backwards slowly.
##   - A kitchen-wall calendar frozen on "OCTOBER 2021" (the month Aarav left).
##   - A dining-room east wall where a new framed photo appears each Act
##     (ACT_2/3/4). Each photo is an Interactable StaticBody3D — interact
##     opens the fullscreen PhotoViewer with a procedurally-generated image
##     + caption. The last photo is captioned "you. last night."
##   - Steam particles rising from the two dinner plates (never stops).
##
## Listens to Night.phase_changed for photo-spawn timing.

const ROOM := 4.0

# Wall-clock positions (x, y, z, normal-direction rotation_y in degrees).
# Each entry becomes a small BoxMesh + Label3D reading "2:13".
# Story spec: "every clock reads 2:13" — we now seed one clock per room.
const CLOCK_DEFS: Array = [
	# Entry hall, north wall (z ~= 0.1, facing south => rotation Y = 0)
	{"pos": Vector3(ROOM * 2.0, 2.0, 0.1), "rot_y": 0.0},
	# Kitchen, east wall (x ~= 19.9, facing west => rotation Y = -90)
	{"pos": Vector3(ROOM * 5.0 - 0.1, 2.0, ROOM * 1.5), "rot_y": -PI / 2.0},
	# Grandma's room, north wall (upstairs y = 3.2 + 2.0 = 5.2)
	{"pos": Vector3(ROOM * 3.75, 5.2, 0.1), "rot_y": 0.0},
	# NEW: Bedroom alarm clock on the nightstand (small, faces player)
	{"pos": Vector3(ROOM * 1.6, 3.8, ROOM * 0.8), "rot_y": -PI / 2.0, "scale": 0.7},
	# NEW: Kitchen microwave clock — on the counter, east face
	{"pos": Vector3(ROOM * 4.4, 1.05, ROOM * 1.5), "rot_y": -PI / 2.0, "scale": 0.6},
	# NEW: Living room wall clock (south wall, near TV)
	{"pos": Vector3(ROOM * 2.0, 2.2, ROOM * 2.0 - 0.1), "rot_y": PI},
	# NEW: Basement furnace timer (east wall, behind boxes)
	{"pos": Vector3(ROOM * 5.0 - 0.1, -2.4, ROOM * 0.5), "rot_y": -PI / 2.0, "scale": 0.55},
]

# Dining-room east wall, x ~= 19.85, y = 1.5, z varies 1..3.
# One photo appears per Act: ACT_2, ACT_3, ACT_4 (index 0..2).
const PHOTO_POSITIONS: Array[Vector3] = [
	Vector3(ROOM * 5.0 - 0.15, 1.5, 1.5),
	Vector3(ROOM * 5.0 - 0.15, 1.5, 2.0),
	Vector3(ROOM * 5.0 - 0.15, 1.5, 2.5),
]

const PHOTO_LABELS: Array[String] = [
	"before",
	"after",
	"you. last night.",
]

const PHOTO_TITLES: Array[String] = [
	"PHOTO 1 — BEFORE",
	"PHOTO 2 — AFTER",
	"PHOTO 3 — YOU. LAST NIGHT.",
]

# Each photo's fullscreen caption. The last one names the moment.
const PHOTO_CAPTIONS: Array[String] = [
	"aarav, age 8. the birthday. nothing is wrong yet.",
	"aarav, age 21. at the funeral. walking away.",
	"aarav, last night. in the car, headlights off, watching the house.",
]

# Per-photo procedural tint (sepia -> cold -> stark black-and-white).
const PHOTO_TINTS: Array[Color] = [
	Color(0.95, 0.78, 0.55),   # warm sepia — before
	Color(0.55, 0.62, 0.72),   # cold blue-grey — after
	Color(0.18, 0.18, 0.22),   # near-monochrome black — you. last night.
]

# Calendar is on the kitchen south wall (z = ROOM*2 - 0.1), facing north.
# Aarav left in October 2021. (Per story.md: "the calendar on the kitchen
# wall is frozen on the month you left.")
const CALENDAR_POS: Vector3 = Vector3(ROOM * 3.5, 1.6, ROOM * 2.0 - 0.1)
const CALENDAR_ROT_Y: float = PI  # face north (-Z)
const CALENDAR_TEXT: String = "OCTOBER 2021"
const CALENDAR_DAY_MARKED: int = 23  # the day he left

var _clocks: Array[Array] = []  # each: [Node3D root, Label3D label, int tick_state, bool designated]
var _photos_parent: Node3D
var _photos_spawned: int = 0
var _last_phase_seen: int = -1
var _process_acc: float = 0.0
var _tick_acc: float = 0.0
var _initialized: bool = false

var _calendar_root: Node3D
var _steam_parent: Node3D
var _steam_emitters: Array[GPUParticles3D] = []
var _steam_mat_refs: Array[ParticleProcessMaterial] = []
var _steam_base_amount: Array[int] = []
# Per-photo bookkeeping for the slow-aging color shift (item 4).
var _photo_bodies: Array[StaticBody3D] = []
var _photo_base_colors: Array[Color] = []
# Per-clock bookkeeping for occasional random tick sound (item 8).
var _clock_next_audio: Array[float] = []
# Steam pulsing: slow breath + occasional hard puff (item 9).
var _steam_pulse_acc: float = 0.0
var _steam_next_puff: float = 0.0
# Steam color drift: slow white -> cool blue-grey over the night.
var _steam_color_acc: float = 0.0
var _steam_color_base: Color = Color(0.85, 0.85, 0.85, 0.55)
# Cheap click WAV path used for clock-tick ambient (item 8).
const CLICK_WAV_PATH := "res://assets/audio/click.tres"

func _ready() -> void:
	# HouseBuilder may not have run yet (depending on scene tree order).
	# Defer one frame so the builder nodes exist.
	call_deferred("_initialize")

func _initialize() -> void:
	if _initialized:
		return
	# Disabled procedural BoxMesh/Label3D clocks, calendar, and steam particles per visual overhaul.
	# This legacy layer must also stop ticking: marking it initialized without
	# building PhotoWall made ACT_2 enter an infinite failing photo-spawn loop.
	set_process(false)
	return

func _safe_phase() -> int:
	if not is_instance_valid(Night):
		return 0
	return int(Night.phase)

# ------------------------------------------------------------------------------
# CLOCKS — one per room. All frozen at 2:13. After Act 2, one ticks backwards.
# ------------------------------------------------------------------------------
func _build_clocks() -> void:
	for d in CLOCK_DEFS:
		var s: float = float(d.get("scale", 1.0))
		var root := Node3D.new()
		root.position = d["pos"]
		root.rotation.y = d["rot_y"]
		root.add_to_group("story_clocks")
		add_child(root)
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.3 * s, 0.3 * s, 0.05 * s)
		mesh.mesh = box
		mesh.position = Vector3(0, 0, -0.03)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.85, 0.82, 0.74)
		mat.roughness = 0.9
		mesh.material_override = mat
		root.add_child(mesh)
		var label := Label3D.new()
		label.text = "2:13"
		label.font_size = int(48 * s)
		label.modulate = Color(0.6, 0.7, 0.55)
		label.outline_modulate = Color(0, 0, 0, 1)
		label.outline_size = 4
		label.pixel_size = 0.002
		label.position = Vector3(0, 0, -0.07)
		label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		label.double_sided = true
		root.add_child(label)
		# A faint warm halo behind the clock so it reads as "lit" by the room
		# bulb even when the room itself is dark. SpotLight3D, baked static so
		# it never costs per-frame.
		var halo := SpotLight3D.new()
		halo.position = Vector3(0, 0, 0.15)
		halo.light_color = Color(1.0, 0.85, 0.55)
		halo.light_energy = 0.15
		halo.spot_range = 1.6
		halo.spot_angle = 30.0
		halo.shadow_enabled = false
		halo.light_bake_mode = Light3D.BAKE_STATIC
		root.add_child(halo)
		# [Node3D root, Label3D, tick_state, designated]
		_clocks.append([root, label, 0, false])
		_clock_next_audio.append(randf_range(60.0, 300.0))

# ------------------------------------------------------------------------------
# CALENDAR — kitchen wall. Frozen on "OCTOBER 2021". The player can read
# the year; it never changes.
# ------------------------------------------------------------------------------
func _build_calendar() -> void:
	_calendar_root = Node3D.new()
	_calendar_root.position = CALENDAR_POS
	_calendar_root.rotation.y = CALENDAR_ROT_Y
	_calendar_root.add_to_group("story_calendar")
	add_child(_calendar_root)
	# The white paper backing.
	var paper := MeshInstance3D.new()
	var pbox := BoxMesh.new()
	pbox.size = Vector3(0.5, 0.65, 0.02)
	paper.mesh = pbox
	paper.position = Vector3(0, 0, -0.01)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.95, 0.93, 0.85)
	pmat.roughness = 0.95
	paper.material_override = pmat
	_calendar_root.add_child(paper)
	# Top header label: "OCTOBER 2021"
	var header := Label3D.new()
	header.text = CALENDAR_TEXT
	header.font_size = 36
	header.modulate = Color(0.25, 0.18, 0.15)
	header.outline_modulate = Color(0, 0, 0, 0.7)
	header.outline_size = 3
	header.pixel_size = 0.0015
	header.position = Vector3(0, 0.27, -0.03)
	header.double_sided = true
	_calendar_root.add_child(header)
	# A tiny day-grid sketch: 7 columns x 5 rows of small numbers (1..31).
	# We don't need real days-of-week; we just stamp numbers in a grid and
	# circle day 23 with a faint red square (so the player can see the
	# last "alive" date).
	for row in 5:
		for col in 7:
			var n: int = row * 7 + col + 1
			if n > 31:
				continue
			var lbl := Label3D.new()
			lbl.text = str(n)
			lbl.font_size = 14
			lbl.modulate = Color(0.35, 0.30, 0.25)
			lbl.outline_modulate = Color(0, 0, 0, 0.5)
			lbl.outline_size = 1
			lbl.pixel_size = 0.001
			lbl.double_sided = true
			# Position the grid centered: columns -3..+3, rows 0..-4.
			lbl.position = Vector3(-0.18 + col * 0.06, 0.12 - row * 0.07, -0.03)
			_calendar_root.add_child(lbl)
	# A faint red square on the 23rd (visible "this is the day he left").
	# Day 23 = row 3 (zero-indexed), col 2 (since 23 = 3*7 + 2).
	var mark := MeshInstance3D.new()
	var mbox := QuadMesh.new()
	mbox.size = Vector2(0.05, 0.055)
	mark.mesh = mbox
	mark.position = Vector3(-0.18 + 2 * 0.06, 0.12 - 3 * 0.07, -0.025)
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.7, 0.18, 0.15, 0.35)
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mark.material_override = mmat
	_calendar_root.add_child(mark)
	# Title above the calendar — a small caption: "OCT 2021"
	var tag := Label3D.new()
	tag.text = "october"
	tag.font_size = 18
	tag.modulate = Color(0.4, 0.32, 0.25)
	tag.pixel_size = 0.001
	tag.position = Vector3(0, -0.28, -0.03)
	tag.double_sided = true
	_calendar_root.add_child(tag)

# ------------------------------------------------------------------------------
# PHOTOS — Interactable StaticBody3D on the dining east wall. Interact opens
# the PhotoViewer overlay with a procedurally-generated image + caption.
# ------------------------------------------------------------------------------
func _build_photos_wall() -> void:
	_photos_parent = Node3D.new()
	_photos_parent.name = "PhotoWall"
	_photos_parent.add_to_group("story_photo_wall")
	add_child(_photos_parent)

func _spawn_photo(idx: int) -> void:
	if not is_instance_valid(_photos_parent) or idx < 0 or idx >= PHOTO_POSITIONS.size():
		return
	var pos: Vector3 = PHOTO_POSITIONS[idx]
	# Frame body (Interactable StaticBody3D, layer 8).
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = -PI / 2.0  # face into the room
	body.collision_layer = 8  # Interactables
	body.collision_mask = 0
	body.add_to_group("story_photos")
	body.set_script(preload("res://scripts/props/wall_photo.gd"))
	body.set("photo_index", idx)
	_photos_parent.add_child(body)
	# The visible frame mesh (child of the body so it inherits pose).
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.25, 0.35, 0.02)
	mesh.mesh = box
	mesh.position = Vector3(0, 0, -0.01)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.88, 0.78)
	mat.roughness = 0.85
	mesh.material_override = mat
	body.add_child(mesh)
	# A small collision shape so the player can target the photo.
	var col := CollisionShape3D.new()
	var cshape := BoxShape3D.new()
	cshape.size = Vector3(0.3, 0.4, 0.1)
	col.shape = cshape
	body.add_child(col)
	# Tiny Label3D caption on the wall next to the photo (always visible).
	var label := Label3D.new()
	label.text = PHOTO_LABELS[idx]
	label.font_size = 24
	label.modulate = Color(0.55, 0.55, 0.6)
	label.outline_modulate = Color(0, 0, 0, 1)
	label.outline_size = 2
	label.pixel_size = 0.0015
	label.position = Vector3(0, -0.22, -0.02)
	label.double_sided = true
	body.add_child(label)
	# Remember the body and base frame color so _process can slowly drift it
	# toward a warm-red/sepia tone over the course of the night (item 4).
	_photo_bodies.append(body)
	_photo_base_colors.append(mat.albedo_color)
	_photos_spawned = idx + 1

func _expected_photo_count(phase: int) -> int:
	# ACT_1 -> 0, ACT_2 -> 1, ACT_3 -> 2, ACT_4+ -> 3
	return clampi(phase, 0, PHOTO_POSITIONS.size())

func _process(delta: float) -> void:
	if not _initialized:
		return
	if Night and Night.survived:
		return
	_process_acc += delta
	_tick_acc += delta
	# Phase poll: cheap, once a second.
	if _process_acc >= 1.0:
		_process_acc = 0.0
		var ph := _safe_phase()
		if ph != _last_phase_seen:
			_last_phase_seen = ph
			if is_instance_valid(_photos_parent):
				for idx in range(_photos_spawned, _expected_photo_count(ph)):
					_spawn_photo(idx)
	# Photo color drift: lerp each spawned photo's frame toward a warm sepia
	# tint at ~2% per minute. Cheap: one Color update per second per photo.
	_drift_photo_colors(_process_acc)
	# Steam pulsing: modulate amount by a slow sine + occasional hard puff.
	_update_steam_pulse(delta)
	# Steam color drift: slow shift from neutral white to a cool blue-grey as
	# the night progresses, so the plates feel "colder" by morning.
	_drift_steam_color(delta)
	# Random faint clock-tick sounds (1..5 minute interval per clock).
	_tick_clock_audio(delta)
	# Clock tick: every 7 seconds, ONE random clock (picked once) advances.
	if _tick_acc >= 7.0:
		_tick_acc = 0.0
		_tick_random_clock()

func _drift_photo_colors(_unused: float) -> void:
	# Only run when we ticked the 1s accumulator (see _process above).
	if _photo_bodies.is_empty():
		return
	# Per-second shift toward a warm red/brown tone. 0.0003/sec ~= 0.018/min,
	# so over a 45min night the shift is ~0.81 (substantial but not jarring
	# because we clamp at 0.85 max). Subtle enough that the player just feels
	# the room "warm up."
	for i in _photo_bodies.size():
		var body := _photo_bodies[i]
		if not is_instance_valid(body):
			continue
		var mi: MeshInstance3D = body.get_child(0) as MeshInstance3D
		if mi == null or mi.material_override == null:
			continue
		var mat := mi.material_override as StandardMaterial3D
		if mat == null:
			continue
		var base: Color = _photo_base_colors[i]
		var target := Color(base.r * 0.85, base.g * 0.65, base.b * 0.55)
		mat.albedo_color = mat.albedo_color.lerp(target, 0.0003)

func _update_steam_pulse(delta: float) -> void:
	if _steam_emitters.is_empty():
		return
	_steam_pulse_acc += delta
	# Slow breath wave: 10s period, amount oscillates between 0.5..1.0 of base.
	var breath: float = 0.75 + 0.25 * sin(_steam_pulse_acc * (TAU / 10.0))
	# Schedule an occasional hard puff (1.5x burst) every 30..60s.
	if _steam_pulse_acc >= _steam_next_puff:
		_steam_next_puff = _steam_pulse_acc + randf_range(30.0, 60.0)
		# Trigger one-shot puff: briefly double the emission, then settle back.
		_emit_steam_puff()
	# Modulate the per-emitter amount. We use a single shared wave so both
	# plates rise and fall together — gives the feeling of a single inhale.
	var target_mul: float = breath
	for i in _steam_emitters.size():
		_steam_emitters[i].amount = int(round(float(_steam_base_amount[i]) * target_mul))

func _emit_steam_puff() -> void:
	# Transient burst: bump amount to 1.5x for 0.8s, then it relaxes back via
	# the breath wave. Cheap and very visible to the player.
	for i in _steam_emitters.size():
		_steam_emitters[i].amount = int(round(float(_steam_base_amount[i]) * 1.5))
	var t := get_tree().create_timer(0.8)
	t.timeout.connect(func() -> void:
		if _steam_emitters.is_empty():
			return
		for i in _steam_emitters.size():
			_steam_emitters[i].amount = _steam_base_amount[i])

func _drift_steam_color(_delta: float) -> void:
	if _steam_mat_refs.is_empty():
		return
	_steam_color_acc += _delta
	# Map 0..3600s (the whole night) to a white -> cool blue-grey lerp. 0.55
	# alpha stays constant so we only mutate the rgb.
	var k: float = clampf(_steam_color_acc / 3600.0, 0.0, 1.0)
	var cold := Color(0.55, 0.62, 0.75, 0.55)
	var drift := _steam_color_base.lerp(cold, k * 0.7)
	for mat in _steam_mat_refs:
		if mat == null:
			continue
		mat.color = drift

func _tick_clock_audio(delta: float) -> void:
	if _clocks.is_empty() or Audio == null:
		return
	for i in _clocks.size():
		_clock_next_audio[i] -= delta
		if _clock_next_audio[i] <= 0.0:
			_clock_next_audio[i] = randf_range(60.0, 300.0)
			_play_clock_tick((_clocks[i][0] as Node3D).global_position)

func _play_clock_tick(pos: Vector3) -> void:
	# Make sure the click WAV exists, then play it once via Audio.play_sfx.
	_ensure_click_wav()
	if not ResourceLoader.exists(CLICK_WAV_PATH):
		return
	if not Audio.has_method("play_sfx"):
		return
	var stream: AudioStream = load(CLICK_WAV_PATH)
	# play_sfx is a 2D player; clock is far enough away that 2D-vs-3D matters
	# little, and using the 2D player avoids contending with the 3D pool.
	Audio.play_sfx(stream, -10.0)

func _ensure_click_wav() -> void:
	if ResourceLoader.exists(CLICK_WAV_PATH):
		return
	var dir_path := CLICK_WAV_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var sr := 22050
	var dur := 0.05
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		# Short high-frequency click: 2kHz sine with very fast envelope.
		var env: float = exp(-t * 80.0)
		var s: float = sin(t * 2000.0 * TAU) * 0.35 * env
		var v: int = int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, CLICK_WAV_PATH)

func _tick_random_clock() -> void:
	if _clocks.is_empty():
		return
	# Only start ticking once we're in ACT_2 (per story spec).
	if _safe_phase() < int(Night.Phase.ACT_2):
		return
	# Pick the first clock that hasn't been "designated" yet, then stick with it.
	var designated: Array = []
	for c in _clocks:
		if c.size() >= 4 and c[3] == true:
			designated = c
			break
	if designated.is_empty():
		var idx := randi() % _clocks.size()
		designated = _clocks[idx]
		while designated.size() < 4:
			designated.append(false)
		designated[3] = true
	# Advance tick state: 0 -> 1 -> 2 -> 3 (and back to 0 = "2:13" again).
	designated[2] = int(designated[2]) + 1
	if designated[2] > 3:
		designated[2] = 0
	var label: Label3D = designated[1]
	match int(designated[2]):
		0: label.text = "2:13"
		1: label.text = "2:12"
		2: label.text = "2:11"
		3: label.text = "2:13"

# ------------------------------------------------------------------------------
# STEAM — two GPUParticles3D emitters above the dinner plates, lifetime 3s,
# scale 0.02 -> 0.05, alpha fade, "amount = 3" per spec. The steam never
# stops — even at 6 AM. The plates stay warm.
# ------------------------------------------------------------------------------
func _build_steam() -> void:
	_steam_parent = Node3D.new()
	_steam_parent.name = "Steam"
	_steam_parent.add_to_group("story_steam")
	add_child(_steam_parent)
	# Two plates on the dining table at (15.2, table_top, 1.9) and (16.8, ...).
	# Dining table is at (16, 0, 2) with a top at y = 0.75.
	var table_top_y := 0.75
	var plate_positions: Array[Vector3] = [
		Vector3(15.2, table_top_y, 1.9),
		Vector3(16.8, table_top_y, 1.9),
	]
	for p in plate_positions:
		var emitter := GPUParticles3D.new()
		emitter.position = p
		emitter.amount = 3
		emitter.lifetime = 3.0
		emitter.preprocess = 1.5
		emitter.explosiveness = 0.0
		emitter.randomness = 0.6
		emitter.fixed_fps = 30
		emitter.local_coords = true
		emitter.emitting = true
		emitter.one_shot = false
		# Build the particle process material.
		var mat := ParticleProcessMaterial.new()
		mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
		mat.direction = Vector3(0, 1, 0)
		mat.spread = 8.0
		mat.initial_velocity_min = 0.10
		mat.initial_velocity_max = 0.18
		mat.gravity = Vector3(0, 0.05, 0)  # slight upward drift
		mat.scale_min = 0.02
		mat.scale_max = 0.05
		var scale_curve_tex := CurveTexture.new()
		scale_curve_tex.curve = _build_steam_scale_curve()
		mat.scale_curve = scale_curve_tex
		mat.color = Color(0.85, 0.85, 0.85, 0.6)
		mat.color_ramp = _build_steam_alpha_ramp()
		emitter.process_material = mat
		# The draw-pass mesh: a tiny soft sphere.
		var sphere := SphereMesh.new()
		sphere.radius = 0.04
		sphere.height = 0.08
		sphere.radial_segments = 6
		sphere.rings = 4
		var draw_mat := StandardMaterial3D.new()
		draw_mat.albedo_color = Color(0.95, 0.95, 0.95, 0.7)
		draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		draw_mat.no_depth_test = false
		draw_mat.vertex_color_use_as_albedo = false
		emitter.draw_pass_1 = sphere
		emitter.material_override = null
		_steam_parent.add_child(emitter)
		_steam_emitters.append(emitter)
		_steam_mat_refs.append(mat)
		_steam_base_amount.append(emitter.amount)

func _build_steam_scale_curve() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.02))
	c.add_point(Vector2(1.0, 0.05))
	return c

func _build_steam_alpha_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.add_point(0.0, Color(0.85, 0.85, 0.85, 0.0))
	g.add_point(0.2, Color(0.85, 0.85, 0.85, 0.55))
	g.add_point(0.7, Color(0.85, 0.85, 0.85, 0.45))
	g.add_point(1.0, Color(0.85, 0.85, 0.85, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt
