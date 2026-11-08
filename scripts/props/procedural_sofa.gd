extends Node3D
class_name ProceduralSofa

## ProceduralSofa — a 3-seater upholstered sofa built from BoxMesh primitives.
## The base, three seat cushions, a continuous backrest, and two armrests.
##
## Structure (children, added in _ready):
##   Base         — solid rectangular base frame
##   Cushion[3]   — 3 seat cushions (left, middle, right)
##   Backrest     — continuous backrest panel spanning the full width
##   ArmL / ArmR  — left and right armrests
##   Skirt        — optional bottom skirt covering the base
##
## Origin sits at the floor under the center of the sofa; +Y is up; the sofa
## faces +Z (the player sits looking along +Z; the backrest is at -Z).

@export var width: float = 2.2
@export var depth: float = 0.9
@export var seat_height: float = 0.42
@export var back_height: float = 0.55
@export var arm_width: float = 0.15
@export var cushion_thickness: float = 0.12
@export var fabric_color: Color = Color(0.32, 0.45, 0.55)
@export var fabric_dark: Color = Color(0.20, 0.30, 0.38)

var _fabric: StandardMaterial3D
var _fabric_dark: StandardMaterial3D

func _ready() -> void:
	_fabric = StandardMaterial3D.new()
	_fabric.albedo_color = fabric_color
	_fabric.roughness = 0.95
	_fabric.metallic = 0.0
	_fabric_dark = StandardMaterial3D.new()
	_fabric_dark.albedo_color = fabric_dark
	_fabric_dark.roughness = 0.95
	_fabric_dark.metallic = 0.0
	_build_base()
	_build_cushions()
	_build_backrest()
	_build_arms()

func _build_base() -> void:
	var base := MeshInstance3D.new()
	base.name = "Base"
	var bm := BoxMesh.new()
	bm.size = Vector3(width, seat_height, depth)
	base.mesh = bm
	base.position = Vector3(0, seat_height * 0.5, 0.0)
	base.material_override = _fabric_dark
	add_child(base)
	# Skirt — slightly inset thin strip at the bottom edge.
	var skirt := MeshInstance3D.new()
	skirt.name = "Skirt"
	var sm := BoxMesh.new()
	sm.size = Vector3(width - 0.04, 0.08, depth - 0.04)
	skirt.mesh = sm
	skirt.position = Vector3(0, 0.04, 0.0)
	skirt.material_override = _fabric_dark
	add_child(skirt)

func _build_cushions() -> void:
	var inner_w: float = width - arm_width * 2.0
	var cu_w: float = (inner_w - 0.06) / 3.0
	var cu_start: float = -inner_w * 0.5 + cu_w * 0.5 + 0.01
	for i in 3:
		var cu := MeshInstance3D.new()
		cu.name = "Cushion%d" % (i + 1)
		var cm := BoxMesh.new()
		cm.size = Vector3(cu_w, cushion_thickness, depth - 0.10)
		cu.mesh = cm
		var x: float = cu_start + float(i) * (cu_w + 0.02)
		cu.position = Vector3(x, seat_height + cushion_thickness * 0.5, 0.0)
		cu.material_override = _fabric
		add_child(cu)

func _build_backrest() -> void:
	var back := MeshInstance3D.new()
	back.name = "Backrest"
	var bm := BoxMesh.new()
	var bw: float = width - arm_width * 2.0
	var bd: float = 0.18
	bm.size = Vector3(bw, back_height, bd)
	back.mesh = bm
	back.position = Vector3(0, seat_height + back_height * 0.5, -depth * 0.5 + bd * 0.5)
	back.material_override = _fabric
	add_child(back)

func _build_arms() -> void:
	var ah: float = seat_height + back_height * 0.45
	var arm := BoxMesh.new()
	arm.size = Vector3(arm_width, ah, depth)
	for sgn in [-1, 1]:
		var a := MeshInstance3D.new()
		a.name = "ArmL" if sgn < 0 else "ArmR"
		a.mesh = arm
		a.position = Vector3(sgn * (width * 0.5 - arm_width * 0.5), ah * 0.5, 0.0)
		a.material_override = _fabric_dark
		add_child(a)