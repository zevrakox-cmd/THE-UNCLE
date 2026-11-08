extends Node3D
class_name ProceduralCurtain

## ProceduralCurtain — a hanging cloth panel built from a tall BoxMesh with a
## procedurally-generated fabric texture (vertical weave stripes) plus a
## running _process wave so the player can see it breathe.
##
## Structure (children, added in _ready):
##   Panel    — the BoxMesh cloth panel (subdivided so the wave bends)
##   Rod      — thin cylinder at the top (the curtain rod)
##   Caps     — small spheres at the rod ends
##
## Wave implementation: each frame we rebuild the panel's vertex buffer with a
## sin-driven X offset whose amplitude grows from 0 at the top to full at the
## bottom — the classic "draft through an unseen window" effect.
##
## The curtain's local +Y is "down" (it hangs from the rod which sits at y=0).

@export var width: float = 1.6
@export var height: float = 2.0
@export var thickness: float = 0.04
@export var wave_amplitude: float = 0.08
@export var wave_frequency: float = 1.6
@export var wave_speed: float = 1.2
@export var wave_phase_offset: float = 0.0
@export var fabric_color: Color = Color(0.55, 0.22, 0.20)
@export var fabric_dark: Color = Color(0.30, 0.10, 0.10)
@export var texture_size: int = 256
@export var enabled: bool = true

const ROWS: int = 16
const COLS: int = 8

var _panel: MeshInstance3D
var _panel_material: StandardMaterial3D
var _base_positions: PackedVector3Array = PackedVector3Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _uvs: PackedVector2Array = PackedVector2Array()
var _indices: PackedInt32Array = PackedInt32Array()
var _t: float = 0.0

func _ready() -> void:
	_panel_material = StandardMaterial3D.new()
	_panel_material.albedo_texture = _build_fabric_texture()
	_panel_material.roughness = 0.95
	_panel_material.metallic = 0.0
	_build_panel()
	_build_rod()
	_capture_base_arrays()
	set_process(true)

func _build_fabric_texture() -> ImageTexture:
	var sz: int = clampi(texture_size, 64, 1024)
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var weave: int = 4  # pixels per "thread"
	for y in sz:
		for x in sz:
			var col_idx: int = (x / weave) % 2
			var base: Color = fabric_color if col_idx == 0 else fabric_dark
			var edge_t: float = float(x % weave) / float(weave)
			var highlight: float = (1.0 - abs(edge_t - 0.5) * 2.0) * 0.05
			var px: Color = base + Color(highlight, highlight * 0.8, highlight * 0.6, 0.0)
			var k: float = float(((x * 9277) ^ (y * 48611)) & 0xFF) / 255.0
			px = (px + Color(k * 0.03, k * 0.02, k * 0.02, 0.0)).clamp()
			img.set_pixel(x, y, px)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _build_panel() -> void:
	_panel = MeshInstance3D.new()
	_panel.name = "Panel"
	var am := ArrayMesh.new()
	_panel.mesh = am
	_panel.material_override = _panel_material
	_panel.position = Vector3(0, -height * 0.5, 0)
	add_child(_panel)
	_refresh_panel_surface(true)

func _refresh_panel_surface(capture_base: bool) -> void:
	if _panel == null:
		return
	var half_w: float = width * 0.5
	var half_h: float = height * 0.5
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for face in range(2):
		var z: float = thickness * 0.5 * (1.0 if face == 0 else -1.0)
		var nrm := Vector3(0, 0, 1.0 if face == 0 else -1.0)
		for r in ROWS + 1:
			var y: float = -half_h + float(r) * height / float(ROWS)
			for c in COLS + 1:
				var x: float = -half_w + float(c) * width / float(COLS)
				verts.push_back(Vector3(x, y, z))
				norms.push_back(nrm)
				var u: float = float(c) / float(COLS)
				var v: float = float(r) / float(ROWS)
				uvs.push_back(Vector2(u, v))
	for face in range(2):
		var base: int = face * (ROWS + 1) * (COLS + 1)
		for r in ROWS:
			for c in COLS:
				var i0: int = base + r * (COLS + 1) + c
				var i1: int = i0 + 1
				var i2: int = i0 + (COLS + 1)
				var i3: int = i2 + 1
				if face == 0:
					indices.push_back(i0)
					indices.push_back(i2)
					indices.push_back(i1)
					indices.push_back(i1)
					indices.push_back(i2)
					indices.push_back(i3)
				else:
					indices.push_back(i0)
					indices.push_back(i1)
					indices.push_back(i2)
					indices.push_back(i1)
					indices.push_back(i3)
					indices.push_back(i2)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = indices
	var am := _panel.mesh as ArrayMesh
	if am.get_surface_count() > 0:
		am.surface_remove(0)
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if capture_base:
		_base_positions = verts.duplicate()
		_normals = norms.duplicate()
		_uvs = uvs.duplicate()
		_indices = indices.duplicate()

func _build_rod() -> void:
	var rod := MeshInstance3D.new()
	rod.name = "Rod"
	var rm := CylinderMesh.new()
	rm.top_radius = 0.02
	rm.bottom_radius = 0.02
	rm.height = width + 0.20
	rod.mesh = rm
	rod.rotation.z = deg_to_rad(90.0)
	rod.position = Vector3(0, 0, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.15, 0.10)
	mat.metallic = 0.5
	mat.roughness = 0.5
	rod.material_override = mat
	add_child(rod)
	for sgn in [-1, 1]:
		var cap := MeshInstance3D.new()
		cap.name = "Cap"
		var cm := SphereMesh.new()
		cm.radius = 0.035
		cm.height = 0.07
		cap.mesh = cm
		cap.position = Vector3(sgn * (width * 0.5 + 0.10), 0, 0)
		cap.material_override = mat
		add_child(cap)

func _capture_base_arrays() -> void:
	if _base_positions.is_empty():
		_refresh_panel_surface(true)

func _process(delta: float) -> void:
	if not enabled:
		return
	if _panel == null:
		return
	if _base_positions.is_empty():
		_capture_base_arrays()
		return
	_t += delta * wave_speed
	var src: PackedVector3Array = _base_positions
	var half_h: float = height * 0.5
	var out := PackedVector3Array()
	out.resize(src.size())
	for i in src.size():
		var p := src[i]
		var amp_t: float = clampf(1.0 - (p.y + half_h) / height, 0.0, 1.0)
		var wave: float = sin(p.x * wave_frequency + _t + wave_phase_offset) * wave_amplitude * amp_t
		var z_bow: float = cos(p.x * wave_frequency * 0.5 + _t * 0.8 + wave_phase_offset) * 0.01 * amp_t
		out[i] = Vector3(p.x, p.y, p.z + z_bow + wave)
	var am := _panel.mesh as ArrayMesh
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = out
	arr[Mesh.ARRAY_NORMAL] = _normals
	arr[Mesh.ARRAY_TEX_UV] = _uvs
	arr[Mesh.ARRAY_INDEX] = _indices
	if am.get_surface_count() > 0:
		am.surface_remove(0)
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

## Toggle wave animation at runtime (e.g. when a window opens / closes).
func set_wave_enabled(v: bool) -> void:
	enabled = v
	set_process(enabled)