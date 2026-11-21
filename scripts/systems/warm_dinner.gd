extends Node3D

const Gate := preload("res://scripts/systems/blackout_scare_gate.gd")
const Serving := preload("res://scripts/props/dinner_serving.gd")

var fired := false
var _tick := 0.0


func _process(delta: float) -> void:
	_tick += delta
	if _tick < 0.25:
		return
	_tick = 0.0
	var director := get_parent()
	var house := director.get_parent()
	if not house.has_node("SetDressing") or not Gate.allows(director):
		return
	var dressing := director.get("table_dressing") as Node3D
	if dressing == null:
		return
	var chachu := dressing.get_node_or_null("ServedDinnerChachu") as Node3D
	if chachu == null:
		return
	var noor: Node3D
	var closest := INF
	for portion in dressing.find_children("ServedDinner?", "Node3D", false, false):
		var distance: float = portion.global_position.distance_squared_to(Vector3(8.2, 1.5, -6.89))
		if distance < closest:
			closest = distance
			noor = portion
	if noor == null:
		return
	var model := house.get_node("HouseModel")
	var noor_dish := model.find_child("Dish_00" + String(noor.name).right(1), true, false) as Node3D
	if noor_dish == null:
		return
	dressing.show()
	var serving_bowl := dressing.get_node_or_null("ServingBowlSalan") as Node3D
	if serving_bowl != null:
		serving_bowl.hide()
	for i in range(1, 4):
		var dish := model.find_child("Dish_%03d" % i, true, false) as Node3D
		if dish != null:
			dish.visible = dish == noor_dish
		var portion := dressing.get_node_or_null("ServedDinner%d" % i) as Node3D
		if portion != null:
			portion.visible = portion == noor
	var chachu_dish := dressing.get_node_or_null("ChachuDinnerPlate") as Node3D
	if chachu_dish != null:
		chachu_dish.show()
	noor.scale = Vector3(0.65, 0.8, 0.7)
	noor.show()
	chachu.show()
	var tea := get_tree().get_nodes_in_group("blackout_tea")
	var tray_target := (noor.global_position + chachu.global_position) * 0.5 + Vector3(0, 0.06, -0.27)
	if not tea.is_empty():
		var tray := tea[0] as Node3D
		var former_position := tray.global_position
		tray.global_position = tray_target
		Serving._settle(model, tray)
		var offset := tray.global_position - former_position
		for cup in get_tree().get_nodes_in_group("blackout_tea_cups"):
			cup.global_position += offset
			cup.show()
		tray.show()
	var mesh := _steam_mesh()
	for portion in [noor, chachu]:
		_steam(mesh, portion.global_position + Vector3.UP * 0.045)
	for cup in get_tree().get_nodes_in_group("blackout_tea_cups"):
		var bounds := Serving._world_aabb(cup)
		_steam(mesh, Vector3(cup.global_position.x, bounds.end.y, cup.global_position.z))
	fired = true
	set_process(false)
	print("[WarmDinner] two place settings, %d steam emitters" % get_child_count())


func _steam_mesh() -> QuadMesh:
	var alpha := Gradient.new()
	alpha.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	alpha.colors = PackedColorArray([Color(0.84, 0.86, 0.89, 0.34), Color(0.84, 0.86, 0.89, 0.14), Color(0.84, 0.86, 0.89, 0.0)])
	var sprite := GradientTexture2D.new()
	sprite.width = 32
	sprite.height = 32
	sprite.gradient = alpha
	sprite.fill = GradientTexture2D.FILL_RADIAL
	sprite.fill_from = Vector2(0.5, 0.5)
	sprite.fill_to = Vector2(0.98, 0.5)
	var material := StandardMaterial3D.new()
	material.albedo_texture = sprite
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.105, 0.14)
	mesh.material = material
	return mesh


func _steam(mesh: QuadMesh, origin: Vector3) -> void:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.22, 0.66, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var particles := CPUParticles3D.new()
	particles.mesh = mesh
	particles.amount = 4
	particles.lifetime = 2.2
	particles.preprocess = 1.1
	particles.fixed_fps = 20
	particles.direction = Vector3.UP
	particles.spread = 16.0
	particles.gravity = Vector3(0.01, 0.035, 0)
	particles.initial_velocity_min = 0.06
	particles.initial_velocity_max = 0.14
	particles.scale_amount_min = 0.7
	particles.scale_amount_max = 1.45
	particles.color_ramp = fade
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)
	particles.global_position = origin
	particles.emitting = true
