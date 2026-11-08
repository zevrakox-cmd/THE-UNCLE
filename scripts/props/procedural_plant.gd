extends Node3D
class_name ProceduralPlant

## ProceduralPlant — a potted fern built from primitive meshes. A clay pot
## (truncated cone via CylinderMesh) with a soil cap on top and 14 procedural
## fronds (small elongated spheres attached to thin cylinders) radiating
## outward from the soil.
##
## Structure (children, added in _ready):
##   Pot         — clay pot (truncated cone)
##   Rim         — thicker rim ring at the top of the pot
##   Soil        — dark soil disc visible at the top of the pot
##   Stem[14]    — 14 frond stems fanning outward
##   Frond[14]   — 14 leaf clusters at the tips of the stems
##
## Origin sits at the floor under the center of the pot; +Y is up.

@export var pot_height: float = 0.40
@export var pot_top_radius: float = 0.22
@export var pot_bottom_radius: float = 0.16
@export var frond_count: int = 14
@export var frond_height: float = 0.55
@export var pot_color: Color = Color(0.55, 0.32, 0.18)
@export var rim_color: Color = Color(0.45, 0.26, 0.15)
@export var soil_color: Color = Color(0.18, 0.10, 0.06)
@export var leaf_color: Color = Color(0.18, 0.45, 0.18)
@export var leaf_dark: Color = Color(0.10, 0.30, 0.10)
@export var frond_seed: int = 0xFE2D

var _pot: StandardMaterial3D
var _rim: StandardMaterial3D
var _soil: StandardMaterial3D

func _ready() -> void:
	_pot = StandardMaterial3D.new()
	_pot.albedo_color = pot_color
	_pot.roughness = 0.95
	_rim = StandardMaterial3D.new()
	_rim.albedo_color = rim_color
	_rim.roughness = 0.9
	_soil = StandardMaterial3D.new()
	_soil.albedo_color = soil_color
	_soil.roughness = 1.0
	_build_pot()
	_build_soil()
	_build_fronds()

func _build_pot() -> void:
	var pot := MeshInstance3D.new()
	pot.name = "Pot"
	var pm := CylinderMesh.new()
	pm.top_radius = pot_top_radius
	pm.bottom_radius = pot_bottom_radius
	pm.height = pot_height
	pot.mesh = pm
	pot.position = Vector3(0, pot_height * 0.5, 0.0)
	pot.material_override = _pot
	add_child(pot)
	# Rim ring — slightly larger cylinder at the top.
	var rim := MeshInstance3D.new()
	rim.name = "Rim"
	var rm := CylinderMesh.new()
	rm.top_radius = pot_top_radius * 1.08
	rm.bottom_radius = pot_top_radius * 1.08
	rm.height = 0.025
	rim.mesh = rm
	rim.position = Vector3(0, pot_height - 0.012, 0.0)
	rim.material_override = _rim
	add_child(rim)

func _build_soil() -> void:
	var soil := MeshInstance3D.new()
	soil.name = "Soil"
	var sm := CylinderMesh.new()
	sm.top_radius = pot_top_radius * 0.95
	sm.bottom_radius = pot_top_radius * 0.95
	sm.height = 0.04
	soil.mesh = sm
	soil.position = Vector3(0, pot_height - 0.025, 0.0)
	soil.material_override = _soil
	add_child(soil)

func _build_fronds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = frond_seed
	var base_y: float = pot_height - 0.025
	for i in frond_count:
		var ang: float = rng.randf_range(0.0, TAU)
		var tilt: float = rng.randf_range(0.45, 1.0)  # radians from vertical
		var len: float = frond_height * rng.randf_range(0.75, 1.15)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		# tilt is measured FROM vertical, so the vertical leg is cos and the
		# sideways leg is sin. Swapping them rendered every frond at 90°-tilt:
		# upright ones sprawled and sprawling ones stood straight up.
		var tip: Vector3 = dir * (sin(tilt) * len) + Vector3(0, cos(tilt) * len, 0)
		# Stem — thin cylinder from origin to tip.
		var stem := MeshInstance3D.new()
		stem.name = "Stem%d" % (i + 1)
		var stm := CylinderMesh.new()
		stm.top_radius = 0.006
		stm.bottom_radius = 0.008
		stm.height = len
		stem.mesh = stm
		stem.position = Vector3(0, base_y, 0) + tip * 0.5
		# Default cylinder axis is +Y; rotate so it points along `tip` normalized.
		var tip_n: Vector3 = tip.normalized()
		var axis: Vector3 = tip_n.cross(Vector3.UP)
		var dot_v: float = tip_n.dot(Vector3.UP)
		if axis.length() < 0.001:
			if dot_v > 0.0:
				stem.rotation = Vector3.ZERO
			else:
				stem.rotation = Vector3(deg_to_rad(180.0), 0, 0)
		else:
			var q := Quaternion(axis.normalized(), acos(clampf(dot_v, -1.0, 1.0)))
			stem.transform.basis = Basis(q)
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(0.30, 0.45, 0.18)
		smat.roughness = 0.9
		stem.material_override = smat
		add_child(stem)
		# Frond cluster — multiple spheres along the tip to suggest leaves.
		var cluster_center: Vector3 = Vector3(0, base_y, 0) + tip
		var leaves: int = 5
		for j in leaves:
			var leaf := MeshInstance3D.new()
			leaf.name = "Frond%d_Leaf%d" % [i + 1, j + 1]
			var lm := SphereMesh.new()
			var lr: float = rng.randf_range(0.04, 0.07)
			lm.radius = lr
			lm.height = lr * 2.0
			leaf.mesh = lm
			var off := Vector3(
				rng.randf_range(-0.10, 0.10),
				rng.randf_range(-0.05, 0.05),
				rng.randf_range(-0.10, 0.10)
			)
			leaf.position = cluster_center + off
			var lmat := StandardMaterial3D.new()
			lmat.albedo_color = leaf_color if rng.randf() > 0.5 else leaf_dark
			lmat.roughness = 0.9
			leaf.material_override = lmat
			add_child(leaf)