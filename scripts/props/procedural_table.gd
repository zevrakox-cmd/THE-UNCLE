extends Node3D
class_name ProceduralTable

## ProceduralTable — a simple 4-legged wooden dining/kitchen table built from
## BoxMesh primitives. The top is a single thick plank; the 4 legs taper
## slightly toward the bottom; a thin apron connects them just under the top.
##
## Structure (children, added in _ready):
##   Top     — thick rectangular tabletop
##   Apron   — 4 thin rails connecting the legs just under the top
##   Leg[4]  — 4 vertical legs (FL, FR, BL, BR)
##
## Origin sits at the floor directly under the center of the tabletop; +Y is
## up; the long axis is X.

@export var width: float = 1.4
@export var depth: float = 0.8
@export var height: float = 0.75
@export var top_thickness: float = 0.05
@export var leg_size: float = 0.06
@export var wood_color: Color = Color(0.42, 0.28, 0.18)
@export var wood_dark: Color = Color(0.28, 0.18, 0.10)

var _top_mat: StandardMaterial3D
var _dark_mat: StandardMaterial3D

func _ready() -> void:
	_top_mat = StandardMaterial3D.new()
	_top_mat.albedo_color = wood_color
	_top_mat.roughness = 0.8
	_top_mat.metallic = 0.05
	_dark_mat = StandardMaterial3D.new()
	_dark_mat.albedo_color = wood_dark
	_dark_mat.roughness = 0.85
	_dark_mat.metallic = 0.05
	_build_top()
	_build_apron()
	_build_legs()

func _build_top() -> void:
	var top := MeshInstance3D.new()
	top.name = "Top"
	var tm := BoxMesh.new()
	tm.size = Vector3(width, top_thickness, depth)
	top.mesh = tm
	top.position = Vector3(0, height - top_thickness * 0.5, 0.0)
	top.material_override = _top_mat
	add_child(top)

func _build_apron() -> void:
	var apron_t: float = 0.025
	var apron_h: float = 0.08
	var apron_y: float = height - top_thickness - apron_h * 0.5
	# Front and back rails (spanning width along X).
	for sgn in [-1, 1]:
		var rail := MeshInstance3D.new()
		rail.name = "ApronFB" if sgn > 0 else "ApronBK"
		var rm := BoxMesh.new()
		rm.size = Vector3(width - leg_size * 0.5, apron_h, apron_t)
		rail.mesh = rm
		rail.position = Vector3(0, apron_y, sgn * (depth * 0.5 - apron_t * 0.5))
		rail.material_override = _dark_mat
		add_child(rail)
	# Left and right rails (spanning depth along Z).
	for sgn in [-1, 1]:
		var rail := MeshInstance3D.new()
		rail.name = "ApronL" if sgn < 0 else "ApronR"
		var rm := BoxMesh.new()
		rm.size = Vector3(apron_t, apron_h, depth - leg_size * 0.5)
		rail.mesh = rm
		rail.position = Vector3(sgn * (width * 0.5 - apron_t * 0.5), apron_y, 0.0)
		rail.material_override = _dark_mat
		add_child(rail)

func _build_legs() -> void:
	var leg_h: float = height - top_thickness - 0.08
	var leg_y: float = leg_h * 0.5
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var leg := MeshInstance3D.new()
			leg.name = "Leg%s%s" % ["F" if sz > 0 else "B", "R" if sx > 0 else "L"]
			var lm := BoxMesh.new()
			lm.size = Vector3(leg_size, leg_h, leg_size)
			leg.mesh = lm
			leg.position = Vector3(sx * (width * 0.5 - leg_size * 0.5), leg_y, sz * (depth * 0.5 - leg_size * 0.5))
			leg.material_override = _dark_mat
			add_child(leg)