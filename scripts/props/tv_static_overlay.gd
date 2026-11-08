extends Node3D

## TV Static Overlay — adds a quad mesh in front of the TV screen that, when
## no tape is playing, shows animated noisy static with a dark "head" silhouette
## that slowly turns its head across the room.
##
## Attach as a child of the TV mesh node so it sits just in front of the screen.
## Toggling visibility is the simplest cross-agent contract (tv.gd can flip it
## without us touching its source). Default: visible. When the TV starts playing
## a tape, set "visible = false"; when the tape ends, set "visible = true".

@export var screen_color: Color = Color(0.78, 0.74, 0.66)
@export var noise_speed: float = 18.0
@export var silhouette_turn_period: float = 12.0  # seconds for full head sweep

var _mat: StandardMaterial3D
var _silhouette: MeshInstance3D
var _rng: RandomNumberGenerator
var _t: float = 0.0
var _noise_imgs: Array[ImageTexture] = []
var _noise_idx: int = 0

func _ready() -> void:
	_rng = RandomNumberGenerator.new()
	_rng.seed = 0xC0FFEE

	# The main "screen" quad
	var quad := QuadMesh.new()
	quad.size = Vector2(0.7, 0.55)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.position = Vector3(0, 0, 0.02)  # just in front of the TV glass
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.18, 0.18, 0.18)
	_mat.roughness = 1.0
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Procedural noise albedo (we swap between a few frames)
	_prebake_noise_frames(4)
	_mat.albedo_texture = _noise_imgs[0]
	mi.material_override = _mat
	add_child(mi)

	# The silhouette — a dark head shape that turns.
	# We use a flat dark ellipse + small neck oval to read as a head.
	_silhouette = MeshInstance3D.new()
	var head_mesh := QuadMesh.new()
	head_mesh.size = Vector2(0.18, 0.26)
	_silhouette.mesh = head_mesh
	_silhouette.position = Vector3(0.0, -0.02, 0.025)
	var sil_mat := StandardMaterial3D.new()
	sil_mat.albedo_color = Color(0.0, 0.0, 0.0, 0.92)
	sil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_silhouette.material_override = sil_mat
	add_child(_silhouette)

func _prebake_noise_frames(count: int) -> void:
	for i in count:
		var w: int = 96
		var h: int = 64
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in h:
			for x in w:
				var v: float = _rng.randf_range(0.5, 1.0)
				img.set_pixel(x, y, Color(v, v, v, 1.0))
		_noise_imgs.append(ImageTexture.create_from_image(img))

func _process(delta: float) -> void:
	if visible == false:
		return
	_t += delta
	# Cycle noise frames for the static effect (per-frame noise swap so the
	# overlay visibly churns like an off-channel TV).
	if int(_t * noise_speed) != _noise_idx:
		_noise_idx = int(_t * noise_speed) % _noise_imgs.size()
		_mat.albedo_texture = _noise_imgs[_noise_idx]
		# NOTE: we deliberately do NOT re-roll the noise image every frame.
		# That was 96x64 = 6144 set_pixel() calls per frame in GDScript (a
		# measurable per-frame CPU cost) for an effect nobody can see under
		# the moving static anyway. The 4 pre-baked frames already churn.
	# Subtle brightness flicker: 0.95 .. 1.0 multiplier on the screen albedo.
	# Adds the "old CRT catching interference" feel without being distracting.
	var flick: float = 0.95 + 0.05 * _rng.randf()
	_mat.albedo_color = Color(flick, flick * 0.99, flick * 0.97)
	# Slowly sweep the silhouette head from one side to the other and back.
	# Map to an X range across the screen, plus a slight head tilt on Y.
	var u: float = 0.5 + 0.5 * sin(_t * TAU / max(0.5, silhouette_turn_period))
	# u in [0, 1]. Position from -0.25 .. 0.25 across screen width.
	var x_pos: float = -0.25 + u * 0.5
	_silhouette.position.x = x_pos
	# Head looks "toward" the screen edge it's nearer: rotation.y small tilt.
	_silhouette.rotation.y = lerpf(-0.35, 0.35, u)

func _roll_noise_frame(idx: int) -> void:
	if idx < 0 or idx >= _noise_imgs.size():
		return
	var tex: ImageTexture = _noise_imgs[idx]
	var img := tex.get_image()
	if img == null:
		return
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y in h:
		for x in w:
			var v: float = _rng.randf_range(0.45, 1.0)
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	tex.update(img)