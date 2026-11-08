extends Node3D
class_name ProceduralChandelier

## ProceduralChandelier — a 4-arm brass chandelier built entirely from primitive
## meshes (CylinderMesh + SphereMesh). Each arm extends horizontally from the
## central column and supports a candle (cylinder) topped with a flame bulb
## (sphere). The whole assembly hangs from a thin chain attached at the origin
## so the player can `position` the chandelier where the ceiling meets the
## down-rod top.
##
## Structure (children, added in _ready):
##   Rod         — top vertical cylinder connecting to the ceiling
##   Hub         — central brass sphere at the bottom of the rod
##   Arms[4]     — horizontal cylinders extending in 4 cardinal directions
##   ArmCup[4]   — small brass spheres at the end of each arm
##   Candle[4]   — short ivory cylinders standing in the cups
##   Flame[4]    — warm emissive spheres on top of each candle
##   Chain       — thin cylinder from origin to the rod top (visible only if
##                 there's a gap between origin and ceiling)

const ARM_COUNT: int = 4
const ROD_HEIGHT: float = 0.20
const HUB_RADIUS: float = 0.06
const ARM_LENGTH: float = 0.55
const ARM_RADIUS: float = 0.015
const CUP_RADIUS: float = 0.025
const CANDLE_RADIUS: float = 0.025
const CANDLE_HEIGHT: float = 0.18
const FLAME_RADIUS: float = 0.035

var _brass: StandardMaterial3D
var _candle: StandardMaterial3D
var _flame: StandardMaterial3D

func _ready() -> void:
	_materials()
	_build()

func _materials() -> void:
	# Brass: warm metallic gold.
	_brass = StandardMaterial3D.new()
	_brass.albedo_color = Color(0.72, 0.55, 0.20)
	_brass.metallic = 0.85
	_brass.roughness = 0.35
	_brass.metallic_specular = 0.7
	# Candle: ivory wax.
	_candle = StandardMaterial3D.new()
	_candle.albedo_color = Color(0.95, 0.92, 0.82)
	_candle.roughness = 0.85
	# Flame: warm emissive sphere (no real light, just visual glow).
	_flame = StandardMaterial3D.new()
	_flame.albedo_color = Color(1.0, 0.78, 0.35)
	_flame.emission_enabled = true
	_flame.emission = Color(1.0, 0.72, 0.28)
	_flame.emission_energy_multiplier = 1.6
	_flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

func _build() -> void:
	# Top rod (cylinder pointing down from origin to the hub).
	var rod := MeshInstance3D.new()
	rod.name = "Rod"
	var rod_mesh := CylinderMesh.new()
	rod_mesh.top_radius = ARM_RADIUS * 1.2
	rod_mesh.bottom_radius = ARM_RADIUS * 1.2
	rod_mesh.height = ROD_HEIGHT
	rod.mesh = rod_mesh
	rod.position = Vector3(0, -ROD_HEIGHT * 0.5, 0)
	rod.material_override = _brass
	add_child(rod)

	# Central hub (sphere) at the bottom of the rod.
	var hub := MeshInstance3D.new()
	hub.name = "Hub"
	var hub_mesh := SphereMesh.new()
	hub_mesh.radius = HUB_RADIUS
	hub_mesh.height = HUB_RADIUS * 2.0
	hub.mesh = hub_mesh
	hub.position = Vector3(0, -ROD_HEIGHT, 0)
	hub.material_override = _brass
	add_child(hub)

	# 4 arms radiating from the hub at 0, 90, 180, 270 degrees.
	for i in ARM_COUNT:
		var ang: float = TAU * float(i) / float(ARM_COUNT)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		# Arm cylinder: rotated 90deg about Z so it lies horizontally pointing
		# along +X in local space, then positioned along `dir` from the hub.
		var arm := MeshInstance3D.new()
		arm.name = "Arm%d" % (i + 1)
		var arm_mesh := CylinderMesh.new()
		arm_mesh.top_radius = ARM_RADIUS
		arm_mesh.bottom_radius = ARM_RADIUS
		arm_mesh.height = ARM_LENGTH
		arm.mesh = arm_mesh
		# Place arm so its near end sits at the hub surface, far end at +ARM_LENGTH.
		arm.position = Vector3(0, -ROD_HEIGHT, 0) + dir * (HUB_RADIUS + ARM_LENGTH * 0.5)
		# Default cylinder axis is +Y; rotate about Z by 90 to lie along +X then
		# rotate around Y by `ang` so it points along `dir`.
		arm.rotation.z = deg_to_rad(90.0)
		arm.rotation.y = -ang
		arm.material_override = _brass
		add_child(arm)

		# Arm end-cap cup (sphere).
		var cup := MeshInstance3D.new()
		cup.name = "ArmCup%d" % (i + 1)
		var cup_mesh := SphereMesh.new()
		cup_mesh.radius = CUP_RADIUS
		cup_mesh.height = CUP_RADIUS * 2.0
		cup.mesh = cup_mesh
		cup.position = Vector3(0, -ROD_HEIGHT, 0) + dir * (HUB_RADIUS + ARM_LENGTH)
		cup.material_override = _brass
		add_child(cup)

		# Candle (cylinder) standing upright in the cup.
		var candle := MeshInstance3D.new()
		candle.name = "Candle%d" % (i + 1)
		var candle_mesh := CylinderMesh.new()
		candle_mesh.top_radius = CANDLE_RADIUS * 0.95
		candle_mesh.bottom_radius = CANDLE_RADIUS
		candle_mesh.height = CANDLE_HEIGHT
		candle.mesh = candle_mesh
		var cup_top: Vector3 = cup.position + Vector3(0, CUP_RADIUS, 0)
		candle.position = cup_top + Vector3(0, CANDLE_HEIGHT * 0.5, 0)
		candle.material_override = _candle
		add_child(candle)

		# Flame (sphere) on top of the candle, slightly squashed.
		var flame := MeshInstance3D.new()
		flame.name = "Flame%d" % (i + 1)
		var flame_mesh := SphereMesh.new()
		flame_mesh.radius = FLAME_RADIUS
		flame_mesh.height = FLAME_RADIUS * 2.4
		flame.mesh = flame_mesh
		flame.position = cup_top + Vector3(0, CANDLE_HEIGHT + FLAME_RADIUS * 1.2, 0)
		flame.material_override = _flame
		add_child(flame)

	# Optional chain (visible only if origin sits above the rod top — caller
	# places the chandelier at ceiling height so the chain is normally not
	# needed). We don't add it by default to keep the assembly self-contained.