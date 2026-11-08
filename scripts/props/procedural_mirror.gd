extends Node3D
class_name ProceduralMirror

## ProceduralMirror — a tall standing floor mirror built from primitive meshes.
## A thin vertical mirror glass pane framed by a wooden border, mounted on a
## small base with two short legs so it can stand freely on the floor. The
## mirror face uses a StandardMaterial3D with high metalness so it reflects
## (via Godot's environment probe / SSR).
##
## Structure (children, added in _ready):
##   Base        — flat rectangular base sitting on the floor
##   PostL/PostR — short vertical legs supporting the frame
##   FrameTop/Bottom/Left/Right — 4 wooden frame bars
##   Mirror       — flat reflective pane (front-facing)
##
## Origin sits at the floor under the center of the base; +Y is up; the
## mirror faces +Z by default.

@export var width: float = 0.7
@export var height: float = 1.4
@export var base_width: float = 0.6
@export var base_depth: float = 0.25
@export var base_height: float = 0.06
@export var frame_thickness: float = 0.04
@export var frame_depth: float = 0.05
@export var wood_color: Color = Color(0.30, 0.18, 0.10)

var _wood: StandardMaterial3D
var _mirror: StandardMaterial3D

func _ready() -> void:
	_wood = StandardMaterial3D.new()
	_wood.albedo_color = wood_color
	_wood.roughness = 0.7
	_wood.metallic = 0.1
	_mirror = StandardMaterial3D.new()
	_mirror.albedo_color = Color(0.85, 0.88, 0.92)
	_mirror.metallic = 0.9
	_mirror.metallic_specular = 1.0
	_mirror.roughness = 0.05
	_build_base()
	_build_posts()
	_build_frame()
	_build_mirror()

func _build_base() -> void:
	var base := MeshInstance3D.new()
	base.name = "Base"
	var bm := BoxMesh.new()
	bm.size = Vector3(base_width, base_height, base_depth)
	base.mesh = bm
	base.position = Vector3(0, base_height * 0.5, 0.0)
	base.material_override = _wood
	add_child(base)

func _build_posts() -> void:
	var post_h: float = height * 0.20
	var post_t: float = 0.04
	var pm := BoxMesh.new()
	pm.size = Vector3(post_t, post_h, post_t)
	for sx in [-1, 1]:
		var post := MeshInstance3D.new()
		post.name = "Post%s" % ("R" if sx > 0 else "L")
		post.mesh = pm
		post.position = Vector3(
			sx * (base_width * 0.5 - post_t * 0.5),
			base_height + post_h * 0.5,
			base_depth * 0.5 - post_t * 0.5
		)
		post.material_override = _wood
		add_child(post)

func _build_frame() -> void:
	var t: float = frame_thickness
	var d: float = frame_depth * 0.5
	var w: float = width
	var h: float = height
	var frame_y: float = base_height + height * 0.20 + height * 0.80 * 0.5
	# Top bar.
	var top := MeshInstance3D.new()
	top.name = "FrameTop"
	var tm := BoxMesh.new()
	tm.size = Vector3(w + t * 2.0, t, frame_depth)
	top.mesh = tm
	top.position = Vector3(0, frame_y + h * 0.40, d)
	top.material_override = _wood
	add_child(top)
	# Bottom bar.
	var bot := MeshInstance3D.new()
	bot.name = "FrameBottom"
	var bm2 := BoxMesh.new()
	bm2.size = Vector3(w + t * 2.0, t, frame_depth)
	bot.mesh = bm2
	bot.position = Vector3(0, frame_y - h * 0.40, d)
	bot.material_override = _wood
	add_child(bot)
	# Left bar.
	var left := MeshInstance3D.new()
	left.name = "FrameLeft"
	var lm := BoxMesh.new()
	# The cross bars sit h*0.40 above and below frame_y, so the frame is only
	# h*0.80 + t tall between their outer edges. Using the full h overshot the
	# top bar by 0.12 and ran 0.12 past the bottom one into the posts.
	lm.size = Vector3(t, h * 0.80 + t, frame_depth)
	left.mesh = lm
	left.position = Vector3(-w * 0.5 - t * 0.5, frame_y, d)
	left.material_override = _wood
	add_child(left)
	# Right bar.
	var right := MeshInstance3D.new()
	right.name = "FrameRight"
	right.mesh = lm
	right.position = Vector3(w * 0.5 + t * 0.5, frame_y, d)
	right.material_override = _wood
	add_child(right)

func _build_mirror() -> void:
	var m := MeshInstance3D.new()
	m.name = "Mirror"
	var qm := QuadMesh.new()
	# The glass has to fit the frame's inner opening, not the full height:
	# height*0.80 - frame_thickness = 1.08. At 1.4 it floated past both bars.
	qm.size = Vector2(width, height * 0.80 - frame_thickness)
	m.mesh = qm
	var frame_y: float = base_height + height * 0.20 + height * 0.80 * 0.5
	m.position = Vector3(0, frame_y, 0.005)
	m.material_override = _mirror
	add_child(m)