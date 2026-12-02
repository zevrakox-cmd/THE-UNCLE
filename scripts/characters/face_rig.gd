extends Node3D
## FaceRig: subtle motion of the EXISTING chin/lower-face vertices, driven by each recording.
## No mouth cards, replacement lips, teeth, cavity, or face shader are drawn.
## A runtime SpeechJaw morph preserves the supplied skin, UVs, skeleton and material.
## (Eyelid overlay removed: only the jaw/chin geometry animates for speech.)
## It follows the Head bone every frame. Calibrated on the Mixamo-based rigs of TheUncle_Assets (rig faces +X, up +Y).
##   var f := FaceRig.new(); actor.add_child(f); f.setup(actor, skeleton, "res://.../Character_17_Police.png"); f.speaking = true
##   f.expression = "stern" | "neutral" | "soft" | "worry" | "rest"

var actor: Node3D
var sk: Skeleton3D
var speaking: bool = false
var eyes_closed: bool = false
var expression: String = "neutral"
var debug_open: float = -1.0               # >= 0 forces the mouth opening (tests)

# actor-space offsets from the Head bone origin (metres): x forward, y up, z right
var mouth_offset := Vector3(0.113, 0.035, 0.0)
var eye_offset_x := 0.1
var eye_offset_y := 0.118
var eye_offset_z := 0.034

const EXPRESSIONS := {"neutral": -0.04, "rest": 0.03, "soft": 0.38, "stern": -0.28, "worry": -0.5}

var _head_i: int = -1
var _frames: int = 0
var _ready_pose: bool = false
var _local_off: Vector3
var _local_basis: Basis
var _to_head: Basis = Basis.IDENTITY
var _jaw_meshes: Array[MeshInstance3D] = []
var jaw_vertex_count := 0
var _lids: Array[MeshInstance3D] = []
var _open: float = 0.0
var _curve: float = 0.0
var _blink_t: float = 2.0
var _blink_left: float = 0.0
var _t: float = 0.0
var _skin: Color = Color(0.75, 0.55, 0.45)
var _voice_bus: int = -1
var _speech_player: AudioStreamPlayer
var _speech_envelope: Array = []
var _speech_hz := 50.0
static var _envelopes: Dictionary = {}
const ENVELOPES_PATH := "res://data/voice_envelopes.json"
static var _env_task := -1   # WorkerThreadPool task parsing the envelopes (-1 none, -2 finished)
const Slice := preload("res://scripts/systems/load_slice.gd")
var _jaw_pose: Array = []    # [P2-09] bone global poses taken when the jaw setup starts (the setup spans frames)


## [P0-01 loading] the 1.17 MB envelope file used to be parsed on the first spoken line, a ~75 ms hitch in play.
## Parse it on a worker thread as soon as a face is set up (under the loading screen) instead.
static func preload_envelopes() -> void:
	if not _envelopes.is_empty() or _env_task != -1 or not FileAccess.file_exists(ENVELOPES_PATH):
		return
	_env_task = WorkerThreadPool.add_task(_parse_envelopes, false, "face envelopes")


static func _parse_envelopes() -> void:
	var decoded = JSON.parse_string(FileAccess.get_file_as_string(ENVELOPES_PATH))
	if decoded is Dictionary:
		_envelopes = decoded   # read on the main thread only after wait_for_task_completion

var _bs_idx := {}
func _skin_bone(skin: Skin, bind: int) -> int:
	var named := skin.get_bind_name(bind)
	return sk.find_bone(named) if named != &"" else skin.get_bind_bone(bind)

## [P2-09] The jaw setup used to be one ~60 ms frame under the loading cover. It now runs per mesh and per surface on the
## shared start-up budget (load_slice.gd), and stays in group "load_pending" until it is done. It works from the bone
## poses snapshotted here, so every vertex sees the same pose as the one-frame version and the morph data is unchanged.
func _prepare_jaw() -> void:
	add_to_group("load_pending")
	var tree := get_tree()
	_jaw_pose.clear()
	for b in sk.get_bone_count():
		_jaw_pose.append(sk.get_bone_global_pose(b))
	var xf := sk.global_transform
	var head_world: Transform3D = xf * (_jaw_pose[_head_i] as Transform3D)
	var actor_basis := actor.global_transform.basis.orthonormalized()
	for node in actor.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.skin == null or mi.mesh.get_blend_shape_count() > 0:
			continue
		var skin := mi.skin
		var head_bind := -1
		for bind in skin.get_bind_count():
			if _skin_bone(skin, bind) == _head_i:
				head_bind = bind
		if head_bind < 0:
			continue
		var source := mi.mesh
		var mesh := ArrayMesh.new()
		mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		mesh.add_blend_shape("SpeechJaw")
		mesh.add_blend_shape("FaceReaction")
		var count := 0
		for surface in source.get_surface_count():
			await Slice.step(tree)
			if not is_instance_valid(actor) or not is_instance_valid(sk):
				_jaw_end()
				return
			var arrays := source.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var morphed := vertices.duplicate()
			var reaction := vertices.duplicate()
			var influences := bones.size() / vertices.size()
			for v in vertices.size():
				var world := Vector3.ZERO
				var head_weight := 0.0
				for k in influences:
					var weight := weights[v * influences + k]
					if weight <= 0.0001:
						continue
					var bind := bones[v * influences + k]
					var bone := _skin_bone(skin, bind)
					if bone < 0:
						continue
					world += (xf * (_jaw_pose[bone] as Transform3D) * skin.get_bind_pose(bind) * vertices[v]) * weight
					if bone == _head_i:
						head_weight += weight
				if head_weight < 0.2:
					continue
				var p := actor_basis.inverse() * (world - head_world.origin)
				# A small downward movement at the original lip corners relaxes the
				# baked smile in serious scenes; no new features are painted on.
				var corners := smoothstep(0.018, 0.04, absf(p.z)) * (1.0 - smoothstep(0.055, 0.085, absf(p.z)))
				corners *= (1.0 - smoothstep(0.015, 0.055, absf(p.y - 0.035))) * smoothstep(0.04, 0.09, p.x) * head_weight
				var reaction_delta := actor_basis * Vector3(0, -0.008 * corners, 0)
				reaction[v] += skin.get_bind_pose(head_bind).basis.inverse() * (head_world.basis.inverse() * reaction_delta)
				# Feather across the lower face; forehead, nose bridge, ears and neck stay still.
				var jaw := (1.0 - smoothstep(0.015, 0.072, p.y)) * smoothstep(-0.10, -0.045, p.y)
				jaw *= smoothstep(0.025, 0.08, p.x) * (1.0 - smoothstep(0.055, 0.105, absf(p.z))) * head_weight
				if jaw < 0.001:
					continue
				var delta_world := actor_basis * Vector3(-0.002 * jaw, -0.014 * jaw, 0.0)
				var delta_head := head_world.basis.inverse() * delta_world
				morphed[v] += skin.get_bind_pose(head_bind).basis.inverse() * delta_head
				count += 1
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			shape[Mesh.ARRAY_VERTEX] = morphed
			shape[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
			shape[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
			var expression_shape := shape.duplicate()
			expression_shape[Mesh.ARRAY_VERTEX] = reaction
			var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if influences == 8 else 0
			mesh.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays, [shape, expression_shape], {}, flags)
			mesh.surface_set_material(surface, source.surface_get_material(surface))
		if count > 0 and is_instance_valid(mi):
			mi.mesh = mesh
			_jaw_meshes.append(mi)
			jaw_vertex_count += count
		await Slice.step(tree)
		if not is_instance_valid(actor) or not is_instance_valid(sk):
			_jaw_end()
			return
	print("[FaceRig] actual chin morph vertices=", jaw_vertex_count, " actor=", actor.name)
	preload_envelopes()
	_jaw_end()


func _jaw_end() -> void:
	_jaw_pose.clear()
	if is_in_group("load_pending"):
		remove_from_group("load_pending")


func begin_speech(player: AudioStreamPlayer, path: String) -> void:
	_speech_player = player
	if _env_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_env_task)   # normally long finished by the first line
		_env_task = -2
	if _envelopes.is_empty() and FileAccess.file_exists(ENVELOPES_PATH):
		var decoded = JSON.parse_string(FileAccess.get_file_as_string(ENVELOPES_PATH))   # fallback: no preload ran
		if decoded is Dictionary:
			_envelopes = decoded
	_speech_hz = float(_envelopes.get("hz", 50))
	_speech_envelope = _envelopes.get("clips", {}).get(path, [])
	speaking = true

## [21 Nov load time] the skin tones, sampled once on PC from the source images with the algorithm below. Reading a
## character texture back from the GPU (and decompressing it) at every load stalled the phone's first frame.
const SKIN_TONES := {
	"res://assets/characters/Uncle_Nadeem_baked.png": Color(0.4612, 0.3615, 0.3099),
	"res://assets/characters/Uncle_Nadeem_monster_v2.png": Color(0.4263, 0.3555, 0.2985),
	"res://assets/characters/aarav/Character_12_aarav_baked.png": Color(0.5894, 0.4149, 0.3099),
	"res://assets/characters/attendant/Character_29.png": Color(0.6660, 0.4620, 0.3815),
	"res://assets/characters/police/Character_17_Police.png": Color(0.7828, 0.6297, 0.5608),
	"res://assets/characters/Uncle_Nadeem_monster_baked.png": Color(0.4467, 0.3723, 0.3271),
	"res://assets/characters/aarav/Character_12_aarav_sleep.png": Color(0.5486, 0.3744, 0.2813),
	"res://assets/characters/police/Character_17_farhan_baked.png": Color(0.6924, 0.5102, 0.4243),
}

static func sample_skin(tex_path: String) -> Color:
	if SKIN_TONES.has(tex_path):
		return SKIN_TONES[tex_path]
	if not ResourceLoader.exists(tex_path) or OS.has_feature("mobile"):
		return Color(0.75, 0.55, 0.45)   # phones never read a texture back from the GPU here
	var tex := load(tex_path) as Texture2D
	var img := tex.get_image() if tex != null else null
	if img == null:
		return Color(0.75, 0.55, 0.45)
	if img.is_compressed():
		img.decompress()
	var sum := Vector3.ZERO
	var n := 0
	var w := img.get_width()
	var h := img.get_height()
	for yy in range(0, h, maxi(1, h / 48)):
		for xx in range(0, w, maxi(1, w / 48)):
			var c := img.get_pixel(xx, yy)
			if c.h > 0.0 and c.h < 0.12 and c.s > 0.2 and c.s < 0.7 and c.v > 0.38 and c.v < 0.95:
				sum += Vector3(c.r, c.g, c.b)
				n += 1
	if n < 8:
		return Color(0.75, 0.55, 0.45)
	sum /= float(n)
	return Color(sum.x, sum.y, sum.z)


func setup(a: Node3D, skeleton: Skeleton3D, texture_path: String = "") -> void:
	actor = a
	sk = skeleton
	name = "FaceRig"
	top_level = true
	_head_i = sk.find_bone("mixamorig_Head")
	_skin = sample_skin(texture_path) if texture_path != "" else _skin
	_voice_bus = AudioServer.get_bus_index("Voice")
	# (no eyelid overlay: the flat lid cards looked cheap when they closed; the eyes stay as painted on the texture)


## Shallow bulged grid (normal +Z): centre pushed along +Z by `bulge`, edges flat. UV 0..1.
func _curved_quad(size: Vector2, bulge: float) -> ArrayMesh:
	var nx := 10
	var ny := 6
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in ny + 1:
		for i in nx + 1:
			var u := float(i) / nx
			var v := float(j) / ny
			var ux := u * 2.0 - 1.0
			var vy := v * 2.0 - 1.0
			var z := bulge * (1.0 - ux * ux) * (1.0 - 0.45 * vy * vy)
			verts.append(Vector3((u - 0.5) * size.x, (0.5 - v) * size.y, z))
			uvs.append(Vector2(u, v))
			norms.append(Vector3(0, 0, 1))
	for j in ny:
		for i in nx:
			var a := j * (nx + 1) + i
			idx.append_array([a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _lid_texture() -> Texture2D:
	var img := Image.create(32, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 32:
			var dx := (x - 15.5) / 15.5
			var dy := (y - 7.5) / 7.5
			var d := sqrt(dx * dx + dy * dy * 1.1)
			var a := clampf((1.0 - d) * 4.0, 0.0, 1.0)
			var c := Color(_skin.r * 0.96, _skin.g * 0.94, _skin.b * 0.92, a)
			# lash line low in the lid
			var line := absf(dy - (0.35 + 0.18 * dx * dx))
			if line < 0.11 and absf(dx) < 0.8:
				c = Color(0.1, 0.05, 0.05, a)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	if sk == null or actor == null or _head_i < 0:
		return
	_frames += 1
	if not _ready_pose:
		if _frames < 4:
			return
		# capture the head bone frame once the idle clip has posed the skeleton: offsets are stored in head-bone space
		var hg: Transform3D = sk.global_transform * sk.get_bone_global_pose(_head_i)
		var ab := actor.global_transform.basis.orthonormalized()
		var hb0 := hg.basis.orthonormalized()
		_to_head = hb0.inverse() * ab                                     # actor-space vector -> head-bone space
		_local_basis = hb0.inverse() * (ab * Basis(Vector3.UP, PI * 0.5))   # quad normal (+Z) -> actor forward (+X)
		_local_off = _to_head * mouth_offset
		_ready_pose = true
		_prepare_jaw()   # [P2-09] a coroutine: its first slice runs now, the rest over the following frames
	_t += delta
	visible = actor.is_visible_in_tree()
	var hg2: Transform3D = sk.global_transform * sk.get_bone_global_pose(_head_i)
	var hb := hg2.basis.orthonormalized()
	var origin := hg2.origin
	# lids: same orientation, placed at the eyes
	for lid in _lids:
		var side: float = lid.get_meta("side")
		var loc: Vector3 = _to_head * Vector3(eye_offset_x, eye_offset_y, eye_offset_z * side)
		lid.global_transform = Transform3D(hb * _local_basis, origin + hb * loc)
	# expression curve
	var want_curve: float = float(EXPRESSIONS.get(expression, -0.04))
	_curve = lerpf(_curve, want_curve, 1.0 - exp(-5.0 * delta))
	# mouth opening follows the Voice bus loudness while speaking
	var target := 0.0
	if is_instance_valid(_speech_player) and not _speech_envelope.is_empty():
		if _speech_player.playing and speaking:
			var pos := maxf(0.0, _speech_player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency())
			var frame := int(pos * _speech_hz)
			if frame < _speech_envelope.size():
				target = float(_speech_envelope[frame]) * 0.85
	elif speaking and _voice_bus >= 0:
		var db := AudioServer.get_bus_peak_volume_left_db(_voice_bus, 0)
		var lvl := clampf((db + 42.0) / 24.0, 0.0, 1.0)
		if lvl > 0.02:
			var flutter := 0.72 + 0.28 * absf(sin(_t * 11.0 + sin(_t * 3.1) * 2.0))   # vowel-to-vowel variation
			target = clampf(lvl * flutter * 1.15, 0.0, 1.0)
	if debug_open >= 0.0:
		target = debug_open
	var rate := 20.0 if target > _open else 11.0
	_open = lerpf(_open, target, 1.0 - exp(-rate * delta))
	for mesh in _jaw_meshes:
		# [20 Nov perf] the blend-shape indices are looked up once per mesh, not by name twice a frame
		if not _bs_idx.has(mesh):
			_bs_idx[mesh] = [mesh.find_blend_shape_by_name("SpeechJaw"), mesh.find_blend_shape_by_name("FaceReaction")]
		var ix: Array = _bs_idx[mesh]
		mesh.set_blend_shape_value(int(ix[0]), _open)
		mesh.set_blend_shape_value(int(ix[1]), clampf(0.45 - _curve, 0.0, 1.0))
	# blinking
	_blink_t -= delta
	if _blink_t <= 0.0 and _blink_left <= 0.0:
		_blink_left = 0.13
		_blink_t = randf_range(2.4, 5.2)
	if _blink_left > 0.0:
		_blink_left -= delta
	var closed := eyes_closed or _blink_left > 0.0
	for lid in _lids:
		lid.visible = closed


