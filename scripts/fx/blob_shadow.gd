class_name BlobShadow
extends MeshInstance3D
## [P2-02] Contact blob shadow under a character, for tiers without real character shadows (phones, Compatibility,
## shadows off). A flat soft quad that follows the target's feet. It is a plain unshaded quad with a shared radial
## texture: no shadow pass and no custom shader. The floor height comes from one ray every RAY_EVERY seconds.
## atmosphere.gd creates one per guest and frees nothing itself: it frees when its target is gone.

const RAY_EVERY := 0.1
const RAY_TOP := 0.9          # ray starts this high above the target's origin
const RAY_DEPTH := 2.5        # and reaches this far below it
const LIFT := 0.015           # keeps the blob off the floor to avoid z-fighting

static var _tex: Texture2D = null

var target: Node3D = null
var radius := 0.34
var _tick := 0.0
var _floor_y := 0.0


static func texture() -> Texture2D:
	if _tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(0.0, 0.0, 0.0, 0.75))   # dark centre
		g.set_color(1, Color(0.0, 0.0, 0.0, 0.0))    # fades out at the rim
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_tex = t
	return _tex


func _ready() -> void:
	top_level = true                              # world space: not moved by the character's transform
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	mesh = q
	rotation_degrees = Vector3(-90.0, 0.0, 0.0)  # lay the quad flat, facing up
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 1.0, 1.0, 1.0)    # the texture carries the colour and the alpha
	m.albedo_texture = texture()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_meta("psx_disable", true)


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		queue_free()
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = RAY_EVERY
		_floor_y = _find_floor()
	var p := target.global_position
	global_position = Vector3(p.x, _floor_y + LIFT, p.z)
	visible = target.is_visible_in_tree()


func _find_floor() -> float:
	var p := target.global_position
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0.0, RAY_TOP, 0.0), p - Vector3(0.0, RAY_DEPTH, 0.0))
	# never hit the character's own colliders (a capsule would put the blob at mid-body)
	var ex: Array[RID] = []
	if target is CollisionObject3D:
		ex.append((target as CollisionObject3D).get_rid())
	for c in target.find_children("*", "CollisionObject3D", true, false):
		ex.append((c as CollisionObject3D).get_rid())
	q.exclude = ex
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return p.y
	return (hit["position"] as Vector3).y
