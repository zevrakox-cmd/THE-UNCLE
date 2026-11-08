extends Node3D
class_name ProceduralPainting

## ProceduralPainting — a framed wall painting built from primitive meshes plus
## a procedurally-generated canvas texture (vertical gradient + soft horizon
## band + accent stripe + faux "brushstroke" speckles). The painting is a
## single flat QuadMesh whose `albedo_texture` is an ImageTexture built in
## code so no asset import is needed.
##
## Structure (children, added in _ready):
##   Canvas    — flat image-facing quad with the generated texture
##   Frame    — 4 thin BoxMesh bars forming a wooden frame around the canvas
##
## The painting sits in the local XY plane and faces +Z by default. Position
## it just in front of a wall (or set `face_wall` to true and use the helper
## `place_on_wall()`).

@export var canvas_width: float = 0.9
@export var canvas_height: float = 0.7
@export var frame_thickness: float = 0.04
@export var frame_depth: float = 0.06
## Top color of the gradient (sky / upper region).
@export var gradient_top: Color = Color(0.78, 0.55, 0.35)
## Bottom color of the gradient (foreground / lower region).
@export var gradient_bottom: Color = Color(0.20, 0.15, 0.25)
## Accent stripe color (the horizon band).
@export var gradient_accent: Color = Color(0.85, 0.72, 0.45)
## Frame wood color.
@export var frame_color: Color = Color(0.32, 0.20, 0.12)
## Texture resolution (square side length in pixels).
@export var texture_size: int = 256

var _canvas: MeshInstance3D
var _canvas_mat: StandardMaterial3D
var _frame_mat: StandardMaterial3D

func _ready() -> void:
	_frame_mat = StandardMaterial3D.new()
	_frame_mat.albedo_color = frame_color
	_frame_mat.roughness = 0.85
	_frame_mat.metallic = 0.05
	_canvas_mat = StandardMaterial3D.new()
	_canvas_mat.albedo_texture = _build_canvas_texture()
	_canvas_mat.roughness = 0.85
	_canvas_mat.metallic = 0.0
	_build_canvas()
	_build_frame()

## Generates the gradient + accent stripe + speckle image.
func _build_canvas_texture() -> ImageTexture:
	var sz: int = clampi(texture_size, 64, 1024)
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	# Horizon band sits ~55% from the top.
	var horizon_y: int = int(float(sz) * 0.55)
	var accent_height: int = maxi(2, int(float(sz) * 0.06))
	for y in sz:
		var t: float = float(y) / float(sz - 1)
		var row: Color = gradient_top.lerp(gradient_bottom, t)
		# Mix in the accent band if we're inside it.
		var dy: int = y - horizon_y
		if dy >= 0 and dy < accent_height:
			var band_t: float = float(dy) / float(accent_height)
			row = row.lerp(gradient_accent, 0.55 * (1.0 - abs(band_t - 0.5) * 2.0))
		for x in sz:
			# Tiny per-pixel speckle to suggest brushstrokes; deterministic
			# so we don't depend on rng state at scene-load time.
			var n: float = float(((x * 73856093) ^ (y * 19349663)) & 0xFFFF) / 65535.0
			var speckle: Color = Color(n * 0.06, n * 0.05, n * 0.04, 0.0)
			img.set_pixel(x, y, (row + speckle).clamp())
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _build_canvas() -> void:
	_canvas = MeshInstance3D.new()
	_canvas.name = "Canvas"
	var qm := QuadMesh.new()
	qm.size = Vector2(canvas_width, canvas_height)
	qm.center_offset = Vector3.ZERO
	_canvas.mesh = qm
	_canvas.material_override = _canvas_mat
	add_child(_canvas)

func _build_frame() -> void:
	# Four thin BoxMesh bars arranged around the canvas. The frame is in the
	# XY plane (same plane as the canvas) but with a slight +Z offset so it
	# reads as a frame around the canvas.
	var t: float = frame_thickness
	var d: float = frame_depth * 0.5  # half-depth offset along Z
	var w: float = canvas_width
	var h: float = canvas_height
	# Top bar
	var top := MeshInstance3D.new()
	top.name = "FrameTop"
	var tm := BoxMesh.new()
	tm.size = Vector3(w + t * 2.0, t, frame_depth)
	top.mesh = tm
	top.position = Vector3(0, h * 0.5 + t * 0.5, d)
	top.material_override = _frame_mat
	add_child(top)
	# Bottom bar
	var bot := MeshInstance3D.new()
	bot.name = "FrameBottom"
	bot.mesh = tm
	bot.position = Vector3(0, -h * 0.5 - t * 0.5, d)
	bot.material_override = _frame_mat
	add_child(bot)
	# Left bar
	var left := MeshInstance3D.new()
	left.name = "FrameLeft"
	var lbm := BoxMesh.new()
	lbm.size = Vector3(t, h, frame_depth)
	left.mesh = lbm
	left.position = Vector3(-w * 0.5 - t * 0.5, 0, d)
	left.material_override = _frame_mat
	add_child(left)
	# Right bar
	var right := MeshInstance3D.new()
	right.name = "FrameRight"
	right.mesh = lbm
	right.position = Vector3(w * 0.5 + t * 0.5, 0, d)
	right.material_override = _frame_mat
	add_child(right)

## Convenience helper: place the painting so it sits flush against a wall at
## the given world position with `forward` facing into the room. The painting
## faces +Z by default; call this with the room's inward normal as forward.
func place_on_wall(world_pos: Vector3, forward: Vector3 = Vector3.FORWARD) -> void:
	var parent := get_parent()
	if parent == null:
		global_position = world_pos
		return
	var basis := Basis.looking_at(forward.normalized(), Vector3.UP)
	global_transform = Transform3D(basis, world_pos)