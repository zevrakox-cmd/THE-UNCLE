extends Node3D
class_name ProceduralPiano

## ProceduralPiano — an upright piano built from BoxMesh primitives. A tall
## rectangular cabinet with a keyboard shelf extending at the front, a row of
## 7 full octaves of black & white keys, and a hinged top lid angled upward.
##
## Structure (children, added in _ready):
##   Cabinet       — main tall wooden body
##   BackPanel     — thin back panel
##   Keyboard       — horizontal shelf holding the keys (extends at front)
##   WhiteKey[52]  — 52 white piano keys
##   BlackKey[35]  — 35 black piano keys (5 per octave x 7 whole octaves)
##   Lid           — angled top lid above the cabinet
##   MusicStand    — thin angled shelf above the keys for sheet music
##   Pedals        — 3 small cylinders at the floor under the keyboard
##   Legs[2]       — two thin vertical legs supporting the front of the keys
##
## Origin sits at the floor under the center of the cabinet; +Y is up; the
## keyboard faces +Z (the player sits/stands at +Z looking at -Z).

@export var width: float = 1.4
@export var height: float = 1.2
@export var depth: float = 0.55
@export var keyboard_extend: float = 0.15
@export var white_key_count: int = 52
@export var wood_color: Color = Color(0.12, 0.08, 0.06)
@export var wood_dark: Color = Color(0.04, 0.03, 0.02)
@export var white_key_color: Color = Color(0.96, 0.94, 0.88)
@export var black_key_color: Color = Color(0.06, 0.05, 0.05)

var _wood: StandardMaterial3D
var _wood_dark: StandardMaterial3D
var _white: StandardMaterial3D
var _black: StandardMaterial3D
var _metal: StandardMaterial3D

func _ready() -> void:
	_wood = StandardMaterial3D.new()
	_wood.albedo_color = wood_color
	_wood.roughness = 0.55
	_wood.metallic = 0.05
	_wood_dark = StandardMaterial3D.new()
	_wood_dark.albedo_color = wood_dark
	_wood_dark.roughness = 0.6
	_wood_dark.metallic = 0.05
	_white = StandardMaterial3D.new()
	_white.albedo_color = white_key_color
	_white.roughness = 0.4
	_white.metallic = 0.1
	_black = StandardMaterial3D.new()
	_black.albedo_color = black_key_color
	_black.roughness = 0.4
	_black.metallic = 0.15
	_metal = StandardMaterial3D.new()
	_metal.albedo_color = Color(0.65, 0.55, 0.30)
	_metal.metallic = 0.85
	_metal.roughness = 0.4
	_build_cabinet()
	_build_keyboard()
	_build_keys()
	_build_lid()
	_build_music_stand()
	_build_pedals()
	_build_legs()

func _build_cabinet() -> void:
	var cab := MeshInstance3D.new()
	cab.name = "Cabinet"
	var cm := BoxMesh.new()
	cm.size = Vector3(width, height, depth)
	cab.mesh = cm
	cab.position = Vector3(0, height * 0.5, 0.0)
	cab.material_override = _wood
	add_child(cab)
	var back := MeshInstance3D.new()
	back.name = "BackPanel"
	var bm := BoxMesh.new()
	bm.size = Vector3(width - 0.04, height - 0.04, 0.02)
	back.mesh = bm
	back.position = Vector3(0, height * 0.5, -depth * 0.5 + 0.01)
	back.material_override = _wood_dark
	add_child(back)

func _build_keyboard() -> void:
	var kb := MeshInstance3D.new()
	kb.name = "Keyboard"
	var km := BoxMesh.new()
	km.size = Vector3(width - 0.05, 0.04, keyboard_extend)
	kb.mesh = km
	kb.position = Vector3(0, height * 0.62, depth * 0.5 + keyboard_extend * 0.5)
	kb.material_override = _wood_dark
	add_child(kb)

func _build_keys() -> void:
	var y_base: float = height * 0.62 + 0.02
	var white_w: float = (width - 0.10) / float(white_key_count)
	var white_d: float = keyboard_extend * 0.85
	var white_h: float = 0.025
	var black_w: float = white_w * 0.6
	var black_d: float = white_d * 0.6
	var black_h: float = 0.04
	# White keys.
	for i in white_key_count:
		var k := MeshInstance3D.new()
		k.name = "WhiteKey%d" % (i + 1)
		var wm := BoxMesh.new()
		wm.size = Vector3(white_w * 0.95, white_h, white_d)
		k.mesh = wm
		var x: float = -(width - 0.10) * 0.5 + white_w * float(i) + white_w * 0.5
		k.position = Vector3(x, y_base + white_h * 0.5, depth * 0.5 + white_d * 0.5)
		k.material_override = _white
		add_child(k)
	# Black keys — placed on white keys #0,1,3,4,5 of each octave (C# D# F# G# A#).
	# Seven offsets here would be one per white key; an octave only has five
	# black keys, and offsets 7 and 8 duplicate the next octave's first two.
	var black_pattern := [0, 1, 3, 4, 5]
	var octaves: int = white_key_count / 7
	var bk_index: int = 0
	for o in octaves:
		for p in black_pattern:
			var wi: int = o * 7 + p
			var k := MeshInstance3D.new()
			k.name = "BlackKey%d" % (bk_index + 1)
			var bm := BoxMesh.new()
			bm.size = Vector3(black_w, black_h, black_d)
			k.mesh = bm
			var wx: float = -(width - 0.10) * 0.5 + white_w * float(wi) + white_w * 0.5 + white_w * 0.5
			k.position = Vector3(wx, y_base + white_h + black_h * 0.5, depth * 0.5 + black_d * 0.5)
			k.material_override = _black
			add_child(k)
			bk_index += 1

func _build_lid() -> void:
	var lid := MeshInstance3D.new()
	lid.name = "Lid"
	var lm := BoxMesh.new()
	lm.size = Vector3(width - 0.05, 0.03, depth * 0.85)
	lid.mesh = lm
	lid.position = Vector3(0, height - 0.015, -depth * 0.5 + depth * 0.85 * 0.5)
	lid.rotation.x = deg_to_rad(-22.0)
	lid.material_override = _wood_dark
	add_child(lid)

func _build_music_stand() -> void:
	var ms := MeshInstance3D.new()
	ms.name = "MusicStand"
	var mm := BoxMesh.new()
	mm.size = Vector3(width * 0.7, 0.015, depth * 0.4)
	ms.mesh = mm
	ms.position = Vector3(0, height * 0.85, depth * 0.5 + depth * 0.2)
	ms.rotation.x = deg_to_rad(-12.0)
	ms.material_override = _wood_dark
	add_child(ms)

func _build_pedals() -> void:
	for sgn in [-1, 0, 1]:
		var ped := MeshInstance3D.new()
		ped.name = "Pedal%d" % (sgn + 2)
		var cm := CylinderMesh.new()
		cm.top_radius = 0.02
		cm.bottom_radius = 0.02
		cm.height = 0.03
		ped.mesh = cm
		var x: float = float(sgn) * 0.10
		ped.position = Vector3(x, 0.015, depth * 0.5 + keyboard_extend - 0.04)
		ped.material_override = _metal
		add_child(ped)

func _build_legs() -> void:
	var leg_h: float = height * 0.62
	var leg_t: float = 0.05
	var lm := BoxMesh.new()
	lm.size = Vector3(leg_t, leg_h, leg_t)
	for sx in [-1, 1]:
		var leg := MeshInstance3D.new()
		leg.name = "Leg%s" % ("R" if sx > 0 else "L")
		leg.mesh = lm
		leg.position = Vector3(sx * (width * 0.5 - leg_t * 0.5), leg_h * 0.5, depth * 0.5 + keyboard_extend - leg_t * 0.5)
		leg.material_override = _wood_dark
		add_child(leg)