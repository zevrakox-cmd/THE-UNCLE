extends Node3D
class_name ProceduralWardrobe

## ProceduralWardrobe — a tall wooden wardrobe (armoire) with two doors, an
## internal hanging rod, and a row of procedurally-placed hanging clothes.
## Built from BoxMesh primitives.
##
## Structure (children, added in _ready):
##   SideL / SideR   — vertical planks forming the left/right frame
##   Top / Bottom    — top and bottom panels
##   Back            — thin back panel
##   Shelf           — single horizontal plank dividing the interior
##   HangingRod      — thin cylinder spanning the interior under the top
##   DoorL / DoorR   — two front-facing doors (left/right) with handles
##   Hanger[6]       — wire coat hangers supporting folded-cloth "garments"
##
## Origin sits at the bottom-center of the wardrobe; +Y is up; doors face +Z.

@export var width: float = 1.6
@export var height: float = 2.2
@export var depth: float = 0.55
@export var wood_color: Color = Color(0.28, 0.16, 0.10)
@export var wood_dark: Color = Color(0.18, 0.10, 0.07)
@export var handle_color: Color = Color(0.65, 0.50, 0.22)
@export var hanger_seed: int = 0xC10C
@export var hanger_count: int = 6

var _wood: StandardMaterial3D
var _wood_dark: StandardMaterial3D
var _handle: StandardMaterial3D

func _ready() -> void:
	_wood = StandardMaterial3D.new()
	_wood.albedo_color = wood_color
	_wood.roughness = 0.85
	_wood.metallic = 0.05
	_wood_dark = StandardMaterial3D.new()
	_wood_dark.albedo_color = wood_dark
	_wood_dark.roughness = 0.9
	_wood_dark.metallic = 0.05
	_handle = StandardMaterial3D.new()
	_handle.albedo_color = handle_color
	_handle.metallic = 0.85
	_handle.roughness = 0.4
	_build_frame()
	_build_back()
	_build_shelf()
	_build_rod()
	_build_doors()
	_build_hangers()

func _build_frame() -> void:
	var side_t: float = 0.04
	var top_t: float = 0.04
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
	var bot := MeshInstance3D.new()
	bot.name = "Bottom"
	var bm := BoxMesh.new()
	bm.size = Vector3(width, top_t, depth)
	bot.mesh = bm
	bot.position = Vector3(0, top_t * 0.5, 0.0)
	bot.material_override = _wood
	add_child(bot)

func _build_back() -> void:
	var back := MeshInstance3D.new()
	back.name = "Back"
	var bm := BoxMesh.new()
	bm.size = Vector3(width - 0.02, height - 0.02, 0.015)
	back.mesh = bm
	back.position = Vector3(0, height * 0.5, -depth * 0.5 + 0.0075)
	back.material_override = _wood_dark
	add_child(back)

func _build_shelf() -> void:
	var sh := MeshInstance3D.new()
	sh.name = "Shelf"
	var sm := BoxMesh.new()
	sm.size = Vector3(width - 0.08, 0.025, depth - 0.04)
	sh.mesh = sm
	sh.position = Vector3(0, height * 0.45, 0.0)
	sh.material_override = _wood
	add_child(sh)

func _build_rod() -> void:
	var rod := MeshInstance3D.new()
	rod.name = "HangingRod"
	var rm := CylinderMesh.new()
	rm.top_radius = 0.012
	rm.bottom_radius = 0.012
	rm.height = width - 0.10
	rod.mesh = rm
	rod.rotation.z = deg_to_rad(90.0)
	rod.position = Vector3(0, height * 0.88, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.40, 0.35)
	mat.metallic = 0.7
	mat.roughness = 0.5
	rod.material_override = mat
	add_child(rod)

func _build_doors() -> void:
	var door_t: float = 0.025
	var door_w: float = (width - 0.04) * 0.5
	var door_h: float = height - 0.08
	var left := MeshInstance3D.new()
	left.name = "DoorL"
	var dm := BoxMesh.new()
	dm.size = Vector3(door_w, door_h, door_t)
	left.mesh = dm
	left.position = Vector3(-(door_w * 0.5 + 0.01), height * 0.5 + 0.005, depth * 0.5 - door_t * 0.5)
	left.material_override = _wood
	add_child(left)
	var right := MeshInstance3D.new()
	right.name = "DoorR"
	right.mesh = dm
	right.position = Vector3(door_w * 0.5 + 0.01, height * 0.5 + 0.005, depth * 0.5 - door_t * 0.5)
	right.material_override = _wood
	add_child(right)
	# Handles (small spheres on the inner edge of each door).
	for side in [-1, 1]:
		var knob := MeshInstance3D.new()
		knob.name = "HandleL" if side < 0 else "HandleR"
		var km := SphereMesh.new()
		km.radius = 0.015
		km.height = 0.03
		knob.mesh = km
		knob.position = Vector3(side * (door_w * 0.5 - 0.02), height * 0.5, depth * 0.5 + 0.005)
		knob.material_override = _handle
		add_child(knob)

func _build_hangers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hanger_seed
	var rod_y: float = height * 0.88
	var inner_w: float = width - 0.20
	var spacing: float = inner_w / float(hanger_count)
	var garment_palette := [
		Color(0.45, 0.30, 0.22),
		Color(0.20, 0.30, 0.55),
		Color(0.55, 0.20, 0.20),
		Color(0.30, 0.55, 0.30),
		Color(0.55, 0.40, 0.20),
		Color(0.25, 0.25, 0.30),
		Color(0.65, 0.55, 0.45),
	]
	var start_x: float = -inner_w * 0.5 + spacing * 0.5
	for i in hanger_count:
		var x: float = start_x + spacing * float(i)
		var hanger := MeshInstance3D.new()
		hanger.name = "Hanger%d" % (i + 1)
		var hm := BoxMesh.new()
		hm.size = Vector3(0.22, 0.02, 0.005)
		hanger.mesh = hm
		hanger.position = Vector3(x, rod_y - 0.06, 0.0)
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.80, 0.78, 0.72)
		wmat.metallic = 0.5
		wmat.roughness = 0.5
		hanger.material_override = wmat
		add_child(hanger)
		# Garment (cloth) — wider at bottom, slightly narrower at shoulders.
		var gar := MeshInstance3D.new()
		gar.name = "Garment%d" % (i + 1)
		var gm := BoxMesh.new()
		var gw: float = rng.randf_range(0.30, 0.42)
		var gh: float = rng.randf_range(0.55, 0.75)
		var gd: float = 0.05
		gm.size = Vector3(gw, gh, gd)
		gar.mesh = gm
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = garment_palette[rng.randi() % garment_palette.size()]
		cmat.roughness = 0.95
		gar.material_override = cmat
		gar.position = Vector3(x, rod_y - 0.06 - gh * 0.5 - 0.02, 0.0)
		add_child(gar)