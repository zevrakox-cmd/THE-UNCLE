"""Apply bounded visual fixes; keep the shared scene/renderer configuration untouched."""
from pathlib import Path
import re
ROOT=Path(__file__).resolve().parents[1]
def function(text,label,replacement):
 pattern=r'^func '+re.escape(label)+r'\([^\n]*\n.*?(?=^func |\Z)'
 text,count=re.subn(pattern,lambda m:replacement+'\n\n',text,count=1,flags=re.M|re.S)
 if count!=1:raise ValueError('Function not found '+label)
 return text
p=ROOT/'scripts/visual/light_artist.gd';text=p.read_text(encoding='utf8')
text=function(text,'attach_flashlight_cone','''func attach_flashlight_cone(spot: SpotLight3D) -> void:
	# Compatibility hook: illumination comes from the real spotlight and the
	# renderer's fog. A translucent cylinder is visible geometry, not light.
	_attached_flashlight = spot
	if is_instance_valid(_flashlight_cone):
		_flashlight_cone.queue_free()
	_flashlight_cone = null
	_flashlight_cone_mat = null''')
text=function(text,'_tick_flashlight_cone','''func _tick_flashlight_cone(_delta: float) -> void:
	# Retained for existing callers; never recreate or re-enable the old mesh.
	pass''')
text=text.replace('billboards, a visible flashlight cone,','billboards, physical flashlight illumination,').replace('add a faint cone mesh in','retain the spotlight hook in').replace("front of the player's flashlight so the cone of light is visible.","the player's flashlight; it no longer creates visible cone geometry.")
p.write_text(text,encoding='utf8')
p=ROOT/'scripts/systems/story_quest_director.gd';text=p.read_text(encoding='utf8')
text=function(text,'_dress_dining_table','''func _dress_dining_table() -> void:
	if table_dressing != null:
		return
	table_dressing = Node3D.new()
	table_dressing.name = "TableDressing"
	add_child(table_dressing)
	preload("res://scripts/props/dinner_serving.gd").apply(get_parent(), table_dressing)''')
p.write_text(text,encoding='utf8')
p=ROOT/'scripts/player/player_controller.gd';text=p.read_text(encoding='utf8')
text=function(text,'_calibrate_flashlight_mount','''func _calibrate_flashlight_mount() -> void:
	if flashlight_model == null or _arms_anim == null:
		return
	_play_arms_clip(VM_HOLD_CLIP, 0.0)
	_arms_anim.advance(0.0)
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(flashlight_model):
		return
	var attachment: Node3D = flashlight_model.get_parent() as Node3D
	var skeleton: Skeleton3D = arms.find_child("Skeleton3D", true, false) as Skeleton3D
	var held: Basis = Basis(Vector3.UP, deg_to_rad(6.0)) * Basis(Vector3.RIGHT, deg_to_rad(3.0))
	if not _arms_tilted:
		_arms_tilted = true
		var pivot: Vector3 = camera.to_local(attachment.global_position)
		var previous_offset: Vector3 = arms.position
		arms.transform = Transform3D(held, pivot) * Transform3D(Basis.IDENTITY, -pivot) * arms.transform
		_arms_design_pos += arms.position - previous_offset
		_fit_viewmodel_to_aspect()
		await get_tree().process_frame
		if not is_instance_valid(flashlight_model):
			return
		# The closed fist's knuckle line is the handle axis. Correct its roll/
		# angle around the palm rather than pushing a camera-aligned torch
		# through the wrist. The hidden upper-arm mount absorbs the adjustment.
		if skeleton != null:
			var index_bone: int = skeleton.find_bone("f_index.01.R")
			var pinky_bone: int = skeleton.find_bone("f_pinky.01.R")
			if index_bone >= 0 and pinky_bone >= 0:
				var across: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(index_bone).origin) - skeleton.to_global(skeleton.get_bone_global_pose(pinky_bone).origin)
				var desired_axis: Vector3 = camera.global_basis.orthonormalized() * held * Vector3.BACK
				if across.length_squared() > 0.0001:
					var world_turn: Basis = Basis(Quaternion(across.normalized(), desired_axis.normalized()))
					var camera_reference: Basis = camera.global_basis.orthonormalized()
					var local_turn: Basis = camera_reference.inverse() * world_turn * camera_reference
					pivot = camera.to_local(attachment.global_position)
					previous_offset = arms.position
					arms.transform = Transform3D(local_turn, pivot) * Transform3D(Basis.IDENTITY, -pivot) * arms.transform
					_arms_design_pos += arms.position - previous_offset
					_fit_viewmodel_to_aspect()
					await get_tree().process_frame
					await get_tree().process_frame
	if not is_instance_valid(flashlight_model):
		return
	var camera_frame: Basis = camera.global_basis.orthonormalized()
	var hand_frame: Basis = attachment.global_basis.orthonormalized()
	flashlight_model.basis = hand_frame.inverse() * camera_frame * held * Basis(Vector3.UP, -PI * 0.5) * Basis.from_scale(Vector3.ONE * 0.9)
	var grip_centre: Vector3 = Vector3.ZERO
	var point_count: int = 0
	if skeleton != null:
		for bone_label: String in ["palm.02.R", "f_middle.01.R", "f_middle.02.R", "f_middle.03.R"]:
			var bone_index: int = skeleton.find_bone(bone_label)
			if bone_index >= 0:
				grip_centre += skeleton.to_global(skeleton.get_bone_global_pose(bone_index).origin)
				point_count += 1
	if point_count == 4:
		grip_centre /= float(point_count)
		# Grip the rear barrel; its lens is at -X. The model's Y midpoint is -3.7mm.
		flashlight_model.position = attachment.to_local(grip_centre - flashlight_model.global_basis * Vector3(0.04, -0.0037, 0.0))
	else:
		flashlight_model.position = hand_frame.inverse() * camera_frame * held * Vector3(0.0, 0.035, -0.025)
	_flashlight_model_base_pos = flashlight_model.position
	_flashlight_model_base_rot = flashlight_model.rotation
	var bounds: AABB = AABB()
	var first_mesh: bool = true
	for child: Node in flashlight_model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance: MeshInstance3D = child as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var local_bounds: AABB = flashlight_model.global_transform.affine_inverse() * mesh_instance.global_transform * mesh_instance.get_aabb()
		bounds = local_bounds if first_mesh else bounds.merge(local_bounds)
		first_mesh = false
	if not first_mesh:
		_torch_lens_local = Vector3(bounds.position.x, bounds.get_center().y, bounds.get_center().z)
		_torch_lens_ready = true
	if not flashlight_on:
		_play_arms_clip(VM_LOWER_CLIP, 0.0)''')
old='\tflashlight.global_position = desired if hit.is_empty() else hit.position-(desired-start).normalized()*.045'
new=old+'\n\t# The asset emits along -X; SpotLight3D emits along -Z.\n\tflashlight.global_basis = flashlight_model.global_basis.orthonormalized() * Basis(Vector3.UP, PI * 0.5)'
if new not in text:
 if old not in text:raise ValueError('Light origin hook missing')
 text=text.replace(old,new,1)
p.write_text(text,encoding='utf8')
print('Applied cone removal, measured dinner serving, and physical torch grip')
