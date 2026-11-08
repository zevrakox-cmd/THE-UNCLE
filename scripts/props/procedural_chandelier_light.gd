extends Node3D
class_name ProceduralChandelierLight

## ProceduralChandelierLight — like ProceduralChandelier but with an OmniLight3D
## in the centre so the candles actually illuminate the room. The visual brass
## + candle assembly is identical to the unlit chandelier; we only add a light
## node (plus a faint flicker animation if `flicker` is on).
##
## Structure (children, added in _ready):
##   Rod         — top vertical cylinder connecting to the ceiling
##   Hub         — central brass sphere at the bottom of the rod
##   Arms[4]     — horizontal cylinders extending in 4 cardinal directions
##   ArmCup[4]   — small brass spheres at the end of each arm
##   Candle[4]   — short ivory cylinders standing in the cups
##   Flame[4]    — warm emissive spheres on top of each candle
##   Light       — OmniLight3D in the centre; energy = sum of all flame intensities
##
## The light's energy flickers gently when `flicker` is true (a subtle sin-wave
## modulation around the base energy) so the chandelier feels alive.

const ARM_COUNT: int = 4
const ROD_HEIGHT: float = 0.20
const HUB_RADIUS: float = 0.06
const ARM_LENGTH: float = 0.55
const ARM_RADIUS: float = 0.015
const CUP_RADIUS: float = 0.025
const CANDLE_RADIUS: float = 0.025
const CANDLE_HEIGHT: float = 0.18
const FLAME_RADIUS: float = 0.035

## Warm tint of the OmniLight3D (candle-like by default).
@export var light_color: Color = Color(1.0, 0.78, 0.40)
## Base energy multiplier applied to the OmniLight3D each frame.
@export var light_energy: float = 0.8
## Range (metres) the OmniLight3D illuminates.
@export var light_range: float = 6.0
## When true, the light energy flickers with a two-frequency sine modulation.
@export var flicker: bool = true
## Amplitude of the flicker modulation (0..1) relative to base light_energy.
@export var flicker_amount: float = 0.12
## Speed multiplier for the flicker waveform.
@export var flicker_speed: float = 2.5

var _brass: StandardMaterial3D
var _candle: StandardMaterial3D
var _flame: StandardMaterial3D
var _light: OmniLight3D
var _t: float = 0.0

func _ready() -> void:
	_materials()
	_build_visual()
	_build_light()
	set_process(true)

func _materials() -> void:
	_brass = StandardMaterial3D.new()
	_brass.albedo_color = Color(0.72, 0.55, 0.20)
	_brass.metallic = 0.85
	_brass.roughness = 0.35
	_brass.metallic_specular = 0.7
	_candle = StandardMaterial3D.new()
	_candle.albedo_color = Color(0.95, 0.92, 0.82)
	_candle.roughness = 0.85
	_flame = StandardMaterial3D.new()
	_flame.albedo_color = Color(1.0, 0.78, 0.35)
	_flame.emission_enabled = true
	_flame.emission = Color(1.0, 0.72, 0.28)
	_flame.emission_energy_multiplier = 1.6
	_flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

func _build_visual() -> void:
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

	var hub := MeshInstance3D.new()
	hub.name = "Hub"
	var hub_mesh := SphereMesh.new()
	hub_mesh.radius = HUB_RADIUS
	hub_mesh.height = HUB_RADIUS * 2.0
	hub.mesh = hub_mesh
	hub.position = Vector3(0, -ROD_HEIGHT, 0)
	hub.material_override = _brass
	add_child(hub)

	for i in ARM_COUNT:
		var ang: float = TAU * float(i) / float(ARM_COUNT)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var arm := MeshInstance3D.new()
		arm.name = "Arm%d" % (i + 1)
		var arm_mesh := CylinderMesh.new()
		arm_mesh.top_radius = ARM_RADIUS
		arm_mesh.bottom_radius = ARM_RADIUS
		arm_mesh.height = ARM_LENGTH
		arm.mesh = arm_mesh
		arm.position = Vector3(0, -ROD_HEIGHT, 0) + dir * (HUB_RADIUS + ARM_LENGTH * 0.5)
		arm.rotation.z = deg_to_rad(90.0)
		arm.rotation.y = -ang
		arm.material_override = _brass
		add_child(arm)

		var cup := MeshInstance3D.new()
		cup.name = "ArmCup%d" % (i + 1)
		var cup_mesh := SphereMesh.new()
		cup_mesh.radius = CUP_RADIUS
		cup_mesh.height = CUP_RADIUS * 2.0
		cup.mesh = cup_mesh
		cup.position = Vector3(0, -ROD_HEIGHT, 0) + dir * (HUB_RADIUS + ARM_LENGTH)
		cup.material_override = _brass
		add_child(cup)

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

		var flame := MeshInstance3D.new()
		flame.name = "Flame%d" % (i + 1)
		var flame_mesh := SphereMesh.new()
		flame_mesh.radius = FLAME_RADIUS
		flame_mesh.height = FLAME_RADIUS * 2.4
		flame.mesh = flame_mesh
		flame.position = cup_top + Vector3(0, CANDLE_HEIGHT + FLAME_RADIUS * 1.2, 0)
		flame.material_override = _flame
		add_child(flame)

func _build_light() -> void:
	_light = OmniLight3D.new()
	_light.name = "Light"
	_light.color = light_color
	_light.light_energy = light_energy
	_light.omni_range = light_range
	# Place the light at the hub so it sits at the chandelier's centre.
	_light.position = Vector3(0, -ROD_HEIGHT, 0)
	# Mark as baked by default so the perf optimizer can pick it up; the
	# caller can override to REALTIME if they want a dynamic flicker that
	# actually affects lighting at runtime.
	_light.light_bake_mode = Light3D.BAKE_STATIC
	add_child(_light)

func _process(delta: float) -> void:
	if not flicker or _light == null:
		return
	_t += delta * flicker_speed
	# Two-frequency sin gives a more candle-like flicker than a single sine.
	var mod: float = sin(_t) * 0.6 + sin(_t * 2.3 + 1.2) * 0.4
	_light.light_energy = light_energy * (1.0 + mod * flicker_amount)