extends Node3D
class_name ProceduralChair

## ProceduralChair — a wooden dining chair built from BoxMesh primitives. A
## flat seat, four slightly tapered legs, and a tall backrest with two
## horizontal slats.
##
## Structure (children, added in _ready):
##   Seat       — flat plank that the player sits on
##   LegFL/FR/BL/BR — 4 vertical legs
##   Back       — vertical post-pairing the backrest
##   BackSlats  — 2 horizontal cross-slats on the backrest
##
## Origin sits at the floor directly under the center of the seat; +Y is up;
## the chair faces +Z (the backrest is at -Z).

@export var seat_width: float = 0.42
@export var seat_depth: float = 0.42
@export var seat_thickness: float = 0.04
@export var seat_height: float = 0.45
@export var back_height: float = 0.55
@export var leg_size: float = 0.04
@export var wood_color: Color = Color(0.40, 0.25, 0.14)
@export var wood_dark: Color = Color(0.26, 0.15, 0.08)

var _top_mat: StandardMaterial3D
var _dark_mat: StandardMaterial3D

func _ready() -> void:
	_top_mat = StandardMaterial3D.new()
	_top_mat.albedo_color = wood_color
	_top_mat.roughness = 0.85
	_top_mat.metallic = 0.05
	_dark_mat = StandardMaterial3D.new()
	_dark_mat.albedo_color = wood_dark
	_dark_mat.roughness = 0.9
	_dark_mat.metallic = 0.05
	_build_seat()
	_build_legs()
	_build_back()

func _build_seat() -> void:
	var seat := MeshInstance3D.new()
	seat.name = "Seat"
	var sm := BoxMesh.new()
	sm.size = Vector3(seat_width, seat_thickness, seat_depth)
	seat.mesh = sm
	seat.position = Vector3(0, seat_height - seat_thickness * 0.5, 0.0)
	seat.material_override = _top_mat
	add_child(seat)

func _build_legs() -> void:
	var leg_h: float = seat_height - seat_thickness
	var leg_y: float = leg_h * 0.5
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var leg := MeshInstance3D.new()
			leg.name = "Leg%s%s" % ["F" if sz > 0 else "B", "R" if sx > 0 else "L"]
			var lm := BoxMesh.new()
			lm.size = Vector3(leg_size, leg_h, leg_size)
			leg.mesh = lm
			leg.position = Vector3(
				sx * (seat_width * 0.5 - leg_size * 0.5),
				leg_y,
				sz * (seat_depth * 0.5 - leg_size * 0.5)
			)
			leg.material_override = _dark_mat
			add_child(leg)

func _build_back() -> void:
	# Two vertical posts at the back of the seat (left and right).
	var post_w: float = leg_size
	var post_h: float = back_height
	var post_z: float = -seat_depth * 0.5 + post_w * 0.5
	var post_top: float = seat_height + post_h * 0.5
	for sx in [-1, 1]:
		var post := MeshInstance3D.new()
		post.name = "BackPost%s" % ("R" if sx > 0 else "L")
		var pm := BoxMesh.new()
		pm.size = Vector3(post_w, post_h, post_w)
		post.mesh = pm
		post.position = Vector3(sx * (seat_width * 0.5 - post_w * 0.5), post_top, post_z)
		post.material_override = _dark_mat
		add_child(post)
	# Two horizontal slats across the back posts.
	for i in 2:
		var slat := MeshInstance3D.new()
		slat.name = "BackSlat%d" % (i + 1)
		var slm := BoxMesh.new()
		slm.size = Vector3(seat_width - post_w * 0.5, post_w * 0.8, post_w * 0.7)
		slat.mesh = slm
		var y: float = seat_height + post_h * 0.25 + float(i) * (post_h * 0.35)
		slat.position = Vector3(0, y, post_z)
		slat.material_override = _dark_mat
		add_child(slat)