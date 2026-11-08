extends Node3D
class_name ProceduralBookshelf

## ProceduralBookshelf — a wooden bookshelf with 5 horizontal shelves packed
## with procedurally-placed books. Built from BoxMesh primitives: 2 vertical
## sides, 5 horizontal planks, a back panel, a top, and ~50 books of varying
## heights/widths/colors.
##
## Structure (children, added in _ready):
##   SideL / SideR   — vertical planks forming the left/right frame
##   Shelf[5]        — five horizontal planks dividing the interior
##   Back            — thin back panel
##   Top             — solid top plank
##   Books[]         — many colored BoxMeshes filling each shelf
##
## Origin sits at the bottom-center of the shelf; +Y is up; the books' spines
## face outward (+Z is "the front" the player sees).

@export var width: float = 1.4
@export var height: float = 1.8
@export var depth: float = 0.35
@export var wood_color: Color = Color(0.32, 0.18, 0.10)
@export var book_seed: int = 0xBEEF
@export var book_count_per_shelf: int = 10

var _wood: StandardMaterial3D

func _ready() -> void:
	_wood = StandardMaterial3D.new()
	_wood.albedo_color = wood_color
	_wood.roughness = 0.85
	_wood.metallic = 0.05
	_build_frame()
	_build_back()
	_build_shelves()
	_build_books()

func _build_frame() -> void:
	var side_t: float = 0.04  # side plank thickness
	var top_t: float = 0.04   # top plank thickness
	var side := BoxMesh.new()
	side.size = Vector3(side_t, height, depth)
	var sl := MeshInstance3D.new()
	sl.name = "SideL"
	sl.mesh = side
	sl.position = Vector3(-width * 0.5 + side_t * 0.5, height * 0.5, 0.0)
	sl.material_override = _wood
	add_child(sl)
	var sr := MeshInstance3D.new()
	sr.name = "SideR"
	sr.mesh = side
	sr.position = Vector3(width * 0.5 - side_t * 0.5, height * 0.5, 0.0)
	sr.material_override = _wood
	add_child(sr)
	var top := MeshInstance3D.new()
	top.name = "Top"
	var tm := BoxMesh.new()
	tm.size = Vector3(width, top_t, depth)
	top.mesh = tm
	top.position = Vector3(0, height - top_t * 0.5, 0.0)
	top.material_override = _wood
	add_child(top)

func _build_back() -> void:
	var back := MeshInstance3D.new()
	back.name = "Back"
	var bm := BoxMesh.new()
	bm.size = Vector3(width, height, 0.015)
	back.mesh = bm
	back.position = Vector3(0, height * 0.5, -depth * 0.5 + 0.0075)
	back.material_override = _wood
	add_child(back)

func _build_shelves() -> void:
	var shelf_t: float = 0.025
	var shelves := 5
	var spacing: float = height / float(shelves + 1)
	for i in shelves:
		var sh := MeshInstance3D.new()
		sh.name = "Shelf%d" % (i + 1)
		var sm := BoxMesh.new()
		sm.size = Vector3(width - 0.08, shelf_t, depth - 0.04)
		sh.mesh = sm
		sh.position = Vector3(0, spacing * float(i + 1), 0.0)
		sh.material_override = _wood
		add_child(sh)

func _build_books() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = book_seed
	var shelves := 5
	var spacing: float = height / float(shelves + 1)
	var palette := [
		Color(0.55, 0.18, 0.18),
		Color(0.16, 0.30, 0.55),
		Color(0.20, 0.45, 0.22),
		Color(0.70, 0.55, 0.18),
		Color(0.42, 0.20, 0.55),
		Color(0.18, 0.18, 0.20),
		Color(0.85, 0.78, 0.60),
		Color(0.30, 0.55, 0.55),
	]
	for i in shelves:
		var base_y: float = spacing * float(i + 1) + 0.015
		var inner_w: float = width - 0.10
		var inner_h: float = spacing - 0.04
		var x: float = -inner_w * 0.5
		var n: int = 0
		while x < inner_w * 0.5 and n < book_count_per_shelf:
			var bw: float = rng.randf_range(0.025, 0.055)
			var bh: float = rng.randf_range(inner_h * 0.55, inner_h * 0.95)
			if x + bw > inner_w * 0.5:
				bw = inner_w * 0.5 - x
			if bw <= 0.005:
				break
			var bd: float = depth - 0.10
			var bk := MeshInstance3D.new()
			bk.name = "Book_s%d_n%d" % [i + 1, n]
			var bm := BoxMesh.new()
			bm.size = Vector3(bw, bh, bd)
			bk.mesh = bm
			var col: Color = palette[rng.randi() % palette.size()]
			var mat := StandardMaterial3D.new()
			mat.albedo_color = col
			mat.roughness = 0.9
			bk.material_override = mat
			# Measured from the case centre: bd*0.5+0.02 put the spines 0.095m
			# in front of the case face (depth 0.35 -> face at 0.175, spines at
			# 0.270). Sit them just behind the face instead.
			bk.position = Vector3(x + bw * 0.5, base_y + bh * 0.5, depth * 0.5 - bd * 0.5 - 0.02)
			add_child(bk)
			x += bw + 0.002
			n += 1