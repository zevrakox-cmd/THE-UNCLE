extends SceneTree
## Phase C.1 probe: measures REAL world-space result of Uncle seating (facing, feet, hips, hands) vs chair/table.
func _init() -> void:
	var house: Node = (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	root.add_child(house)
	for i in 8: await process_frame
	var sqd = house.find_child("StoryQuestDirector", true, false)
	var uncle: Node3D = house.find_child("UncleNadeemActor", true, false)
	var sk: Skeleton3D = uncle.find_children("*", "Skeleton3D", true, false)[0]
	for n in house.find_children("Chair*", "Node3D", true, false):
		if n is Node3D:
			var s := ""
			for m in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
				var a: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
				s += " aabb=%s" % str(a)
				break
			print("CHAIR ", n.name, " gpos=", n.global_position, s)
	for nm in ["Table", "Dining"]:
		for n in house.find_children("*%s*" % nm, "MeshInstance3D", true, false):
			var a: AABB = (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()
			print("TABLE? ", n.name, " ", a)
	sqd._sit_uncle_at_table()
	await process_frame; await process_frame
	_report(sk, uncle, "SEATED")
	sqd._reset_uncle_skeletal_pose()
	uncle.position = Vector3(6.386, 0.6114, -6.888)
	await process_frame
	_report(sk, uncle, "STANDING-REST")
	quit()

func _g(sk: Skeleton3D, nm: String) -> Vector3:
	var i := sk.find_bone(nm)
	return sk.global_transform * sk.get_bone_global_pose(i).origin

func _report(sk: Skeleton3D, uncle: Node3D, tag: String) -> void:
	var L := _g(sk, "mixamorig_LeftUpLeg"); var R := _g(sk, "mixamorig_RightUpLeg")
	var fwd := (L - R).cross(Vector3.UP).normalized()
	print("== ", tag, " uncle yaw=", uncle.rotation_degrees.y, " BODY FORWARD(world)=", fwd)
	for b in ["Hips","Spine2","Head","LeftUpLeg","LeftLeg","LeftFoot","LeftToeBase","RightFoot","LeftArm","LeftForeArm","LeftHand","RightHand"]:
		print("  ", b, " ", _g(sk, "mixamorig_" + b))
