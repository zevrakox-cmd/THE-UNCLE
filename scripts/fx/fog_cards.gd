class_name FogCards
extends Node3D
## [P2-02] Cheap phone fog: a few soft haze sheets standing in window and doorway openings. The stand-in for volumetric
## fog where it is off (Compatibility, Low and Medium tiers). Each card uses fog_card.gdshader, which reads no screen or
## depth texture. Built once from the house's "window" and "front_door" nodes; atmosphere.gd sets the count per tier.
## Cards beyond CULL_DIST, or past the nearest N, are hidden, so the overdraw stays bounded.

const SHADER := "res://assets/shaders/fog_card.gdshader"
const SIZE := Vector2(1.3, 1.9)        # metres: a window-sized sheet
const CULL_DIST := 13.0                 # beyond this a card is hidden
const DRIFT := 0.02                     # UV drift per second; 0 under Reduce Motion
const MAX_CARDS := 8

var _cards: Array[MeshInstance3D] = []
var _mat: ShaderMaterial = null
var _count := 0
var _tick := 0.0


## Anchor positions (floor level, world space) of the window and doorway nodes, nearest-first order not guaranteed.
static func anchors(tree: SceneTree, cap: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for group in ["window", "front_door"]:
		for n in tree.get_nodes_in_group(group):
			if out.size() >= mini(cap, MAX_CARDS):
				return out
			if n is Node3D:
				out.append((n as Node3D).global_position)
	return out


## Creates one card per anchor. Call once, after the node is in the tree. Cards start hidden until set_tier.
func setup(anchor_points: Array[Vector3]) -> void:
	var shader := load(SHADER) as Shader
	if shader == null:
		return
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_mat.set_shader_parameter("fog_color", Color(0.42, 0.48, 0.58, 1.0))
	_mat.set_shader_parameter("drift_speed", DRIFT)
	var mesh := QuadMesh.new()
	mesh.size = SIZE
	for i in mini(anchor_points.size(), MAX_CARDS):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("psx_disable", true)
		mi.set_instance_shader_parameter("seed", float(i) * 3.1)
		add_child(mi)
		mi.global_position = anchor_points[i] + Vector3(0.0, SIZE.y * 0.5, 0.0)
		mi.visible = false
		_cards.append(mi)


## How many cards may show (0 on tiers with real volumetric fog), the Reduce Motion drift switch and the haze density.
func set_tier(count: int, reduce_motion: bool, density: float) -> void:
	_count = clampi(count, 0, _cards.size())
	if _mat != null:
		_mat.set_shader_parameter("drift_speed", 0.0 if reduce_motion else DRIFT)
		_mat.set_shader_parameter("density", density)
	if _count == 0:
		for c in _cards:
			c.visible = false


func _process(delta: float) -> void:
	if _count <= 0:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position
	# the nearest _count cards within CULL_DIST show; the rest are hidden (at most 8 cards: a plain selection is fine)
	var order: Array = []
	for i in _cards.size():
		order.append([_cards[i].global_position.distance_to(p), i])
	order.sort_custom(func(a, b): return a[0] < b[0])
	for k in order.size():
		var idx: int = order[k][1]
		_cards[idx].visible = k < _count and float(order[k][0]) < CULL_DIST
