extends Node3D
class_name ProceduralBed

## ProceduralBed — a single bed frame with mattress, sheets, blanket, pillow,
## and a tall headboard. Built from BoxMesh primitives.
##
## Structure (children, added in _ready):
##   FrameSideL / FrameSideR — 2 long planks running along the length
##   FrameFoot  — short plank at the foot of the bed
##   Headboard  — tall plank at the head of the bed
##   Legs[4]    — 4 short legs
##   Slats      — thin support planks spanning the frame
##   Mattress   — soft mattress on top of the frame
##   Sheet      — white sheet layer over the mattress
##   Blanket    — folded blanket covering most of the bed (lower portion)
##   Pillow     — pillow at the head
##
## Origin sits at the floor under the center of the bed; +Y is up; +Z is the
## head of the bed (where the headboard and pillow are).

@export var width: float = 1.4
@export var length: float = 2.1
@export var frame_height: float = 0.30
@export var headboard_height: float = 0.80
@export var headboard_thickness: float = 0.06
@export var wood_color: Color = Color(0.35, 0.22, 0.13)
@export var sheet_color: Color = Color(0.92, 0.90, 0.86)
@export var blanket_color: Color = Color(0.45, 0.20, 0.25)
@export var pillow_color: Color = Color(0.96, 0.94, 0.88)
@export var mattress_color: Color = Color(0.85, 0.80, 0.65)

var _wood: StandardMaterial3D
var _sheet: StandardMaterial3D
var _blanket: StandardMaterial3D
var _pillow: StandardMaterial3D
var _mattress: StandardMaterial3D

func _ready() -> void:
	_wood = StandardMaterial3D.new()
	_wood.albedo_color = wood_color
	_wood.roughness = 0.85
	_wood.metallic = 0.05
	_sheet = StandardMaterial3D.new()
	_sheet.albedo_color = sheet_color
	_sheet.roughness = 0.95
	_blanket = StandardMaterial3D.new()
	_blanket.albedo_color = blanket_color
	_blanket.roughness = 0.95
	_pillow = StandardMaterial3D.new()
	_pillow.albedo_color = pillow_color
	_pillow.roughness = 0.95
	_mattress = StandardMaterial3D.new()
	_mattress.albedo_color = mattress_color
	_mattress.roughness = 0.95
	_build_frame()
	_build_headboard()
	_build_legs()
	_build_slats()
	_build_mattress()
	_build_sheets()

func _build_frame() -> void:
	var plank_t: float = 0.03
	var inner_w: float = width - plank_t * 2.0
	var side := BoxMesh.new()
	side.size = Vector3(plank_t, frame_height, length)
	var sl := MeshInstance3D.new()
	sl.name = "FrameSideL"
	sl.mesh = side
	sl.position = Vector3(-width * 0.5 + plank_t * 0.5, frame_height * 0.5, 0.0)
	sl.material_override = _wood
	add_child(sl)
	var sr := MeshInstance3D.new()
	sr.name = "FrameSideR"
	sr.mesh = side
	sr.position = Vector3(width * 0.5 - plank_t * 0.5, frame_height * 0.5, 0.0)
	sr.material_override = _wood
	add_child(sr)
	var foot := MeshInstance3D.new()
	foot.name = "FrameFoot"
	var fm := BoxMesh.new()
	fm.size = Vector3(width, frame_height, plank_t)
	foot.mesh = fm
	foot.position = Vector3(0, frame_height * 0.5, -length * 0.5 + plank_t * 0.5)
	foot.material_override = _wood
	add_child(foot)

func _build_headboard() -> void:
	var hb := MeshInstance3D.new()
	hb.name = "Headboard"
	var hm := BoxMesh.new()
	hm.size = Vector3(width, headboard_height, headboard_thickness)
	hb.mesh = hm
	hb.position = Vector3(0, headboard_height * 0.5, length * 0.5 - headboard_thickness * 0.5)
	hb.material_override = _wood
	add_child(hb)

func _build_legs() -> void:
	var leg_h: float = 0.10
	var leg_t: float = 0.05
	var lm := BoxMesh.new()
	lm.size = Vector3(leg_t, leg_h, leg_t)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var leg := MeshInstance3D.new()
			leg.name = "Leg%s%s" % ["F" if sz > 0 else "B", "R" if sx > 0 else "L"]
			leg.mesh = lm
			leg.position = Vector3(
				sx * (width * 0.5 - leg_t * 0.5),
				leg_h * 0.5,
				sz * (length * 0.5 - leg_t * 0.5)
			)
			leg.material_override = _wood
			add_child(leg)

func _build_slats() -> void:
	var slats := MeshInstance3D.new()
	slats.name = "Slats"
	var sm := BoxMesh.new()
	sm.size = Vector3(width - 0.08, 0.015, length - 0.06)
	slats.mesh = sm
	slats.position = Vector3(0, frame_height + 0.005, 0.0)
	slats.material_override = _wood
	add_child(slats)

func _build_mattress() -> void:
	var mh: float = 0.18
	var mat := MeshInstance3D.new()
	mat.name = "Mattress"
	var mm := BoxMesh.new()
	mm.size = Vector3(width - 0.08, mh, length - 0.08)
	mat.mesh = mm
	mat.position = Vector3(0, frame_height + 0.015 + mh * 0.5, 0.0)
	mat.material_override = _mattress
	add_child(mat)

func _build_sheets() -> void:
	var mh: float = 0.18
	var sheet_base: float = frame_height + 0.015 + mh
	# Sheet — thin white layer covering the entire mattress top.
	var sheet := MeshInstance3D.new()
	sheet.name = "Sheet"
	var sm := BoxMesh.new()
	sm.size = Vector3(width - 0.06, 0.02, length - 0.06)
	sheet.mesh = sm
	sheet.position = Vector3(0, sheet_base + 0.01, 0.0)
	sheet.material_override = _sheet
	add_child(sheet)
	# Blanket — covers the lower 2/3 of the bed (toward the foot).
	var blanket := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var bl_h: float = 0.06
	var bl_len: float = (length - 0.10) * 0.66
	bm.size = Vector3(width - 0.06, bl_h, bl_len)
	blanket.name = "Blanket"
	blanket.mesh = bm
	# +Z is the head, so "toward the foot" means starting at -(length-0.10)/2.
	# The old 0.25 factor centred it at +0.16, which draped the blanket over the
	# head half and left the foot bare on top of the pillow.
	blanket.position = Vector3(0, sheet_base + 0.02 + bl_h * 0.5, -(length - 0.10) * 0.5 + bl_len * 0.5)
	blanket.material_override = _blanket
	add_child(blanket)
	# Pillow — single pillow at the head, slightly tucked under the blanket.
	var pillow := MeshInstance3D.new()
	pillow.name = "Pillow"
	var pm := BoxMesh.new()
	var pw: float = (width - 0.20) * 0.5
	pm.size = Vector3(pw, 0.12, 0.35)
	pillow.mesh = pm
	# pw is the pillow's full width, so -pw*0.5-0.02 is the left slot of a
	# two-pillow pair — it pushed the whole pillow into the left half of a
	# 1.4m bed. This is a single pillow, so it belongs on the centreline.
	pillow.position = Vector3(0.0, sheet_base + 0.02 + 0.06, length * 0.5 - 0.30)
	pillow.material_override = _pillow
	add_child(pillow)