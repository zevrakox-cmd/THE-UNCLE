extends Node

const Gate := preload("res://scripts/systems/blackout_scare_gate.gd")
const RANGE := 3.0

var changed := 0
var _tick := 0.0
var _photos: Array[MeshInstance3D] = []


func _physics_process(delta: float) -> void:
	_tick += delta
	if _tick < 0.12:
		return
	_tick = 0.0
	if _photos.is_empty() and changed == 0:
		if not get_parent().get_parent().has_node("SetDressing"):
			return
		for photo in get_tree().get_nodes_in_group("blackout_photos"):
			_photos.append(photo as MeshInstance3D)
		if _photos.is_empty():
			set_physics_process(false)
			return
	var director := get_parent()
	var player := director.get("player") as CharacterBody3D
	if not Gate.allows(director) or not bool(player.call("is_flashlight_on")):
		return
	var camera := player.get_viewport().get_camera_3d()
	if camera == null:
		return
	var start := camera.global_position
	var end := start - camera.global_basis.z * RANGE
	for photo in _photos:
		if not is_instance_valid(photo) or not photo.is_visible_in_tree():
			continue
		var a := photo.to_local(start)
		var b := photo.to_local(end)
		if a.z <= 0.0 or b.z >= 0.0:
			continue
		var point := a.lerp(b, a.z / (a.z - b.z))
		var half_size := (photo.mesh as QuadMesh).size * 0.5
		if absf(point.x) > half_size.x or absf(point.y) > half_size.y:
			continue
		var target := photo.to_global(point)
		var query := PhysicsRayQueryParameters3D.create(start, target - (target - start).normalized() * 0.025, 1 | 16, [player.get_rid()])
		if not camera.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			continue
		_alter(photo)
		_photos.erase(photo)
		if _photos.is_empty():
			set_physics_process(false)
		return


func _alter(photo: MeshInstance3D) -> void:
	var original := photo.material_override as StandardMaterial3D
	var image := original.albedo_texture.get_image()
	if image == null or image.is_empty():
		return
	if image.is_compressed() and image.decompress() != OK:
		return
	var size := Vector2(image.get_size())
	image.resize(maxi(1, roundi(size.x * 80.0 / size.y)), 80, Image.INTERPOLATE_LANCZOS)
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			var gray := pixel.lerp(Color(pixel.get_luminance(), pixel.get_luminance(), pixel.get_luminance(), pixel.a), 0.4)
			image.set_pixel(x, y, gray * Color(0.6, 0.66, 0.62))
	var altered := original.duplicate() as StandardMaterial3D
	altered.albedo_texture = ImageTexture.create_from_image(image)
	photo.material_override = altered
	changed += 1
	print("[TorchPhotos] changed ", photo.get_parent().name)
