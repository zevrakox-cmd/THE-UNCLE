extends SceneTree
## Protect the mirrored-house fix, including props without normals/indices.
const BATCHER := preload("res://scripts/systems/static_geometry_batcher.gd")
var failures: Array[String] = []
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
	print("[BATCH-SURFACE] ", "PASS " if ok else "FAIL ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for mirrored: bool in [false, true]:
		for indexed: bool in [false, true]:
			for shaded: bool in [false, true]:
				test_surface(mirrored, indexed, shaded)
	var result := {"checks": checks, "failures": failures, "passed": failures.is_empty()}
	var file := FileAccess.open("res://evidence/manual_feedback_2026_11_11/batch_surface_assertions.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t"))
	file.close()
	await process_frame
	await process_frame
	print("[BATCH-SURFACE] FINISHED ", JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)

func test_surface(mirrored: bool, indexed: bool, shaded: bool) -> void:
	var label := "mirror=%s indexed=%s shaded=%s " % [mirrored, indexed, shaded]
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	var vertices := PackedVector3Array([Vector3.ZERO, Vector3(1, 0, 1), Vector3(0, 1, 0)])
	var uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN])
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var normal := (vertices[1]-vertices[0]).cross(vertices[2]-vertices[0]).normalized()
	if shaded:
		arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([normal, normal, normal])
		var tangent := (vertices[1]-vertices[0]).normalized()
		arrays[Mesh.ARRAY_TANGENT] = PackedFloat32Array([
			tangent.x, tangent.y, tangent.z, 1, tangent.x, tangent.y, tangent.z, 1,
			tangent.x, tangent.y, tangent.z, 1])
	if indexed:
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	var source := ArrayMesh.new()
	source.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var basis := Basis(Vector3(-2 if mirrored else 2, 0, 0), Vector3(0.2, 3, 0), Vector3(0, 0, 0.5))
	var transform := Transform3D(basis, Vector3(11, -2, 5))
	var baked: ArrayMesh = BATCHER.bake_surface(source, 0, transform)
	var out := baked.surface_get_arrays(0)
	var points: PackedVector3Array = out[Mesh.ARRAY_VERTEX]
	check(points.size() == 3 and points[0].is_equal_approx(transform.origin) and points[1].is_equal_approx(transform*vertices[1]), label+"world placement")
	check(out[Mesh.ARRAY_TEX_UV] == uv, label+"UVs retained")
	check(source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == vertices, label+"original mesh unchanged")
	var indices: PackedInt32Array = out[Mesh.ARRAY_INDEX] if out[Mesh.ARRAY_INDEX] != null else PackedInt32Array([0, 1, 2])
	var face_normal := (points[indices[1]]-points[indices[0]]).cross(points[indices[2]]-points[indices[0]]).normalized()
	var expected_normal := (basis.inverse().transposed()*normal).normalized()
	check(face_normal.dot(expected_normal) > 0.999, label+"front-face orientation retained")
	if shaded:
		var normals: PackedVector3Array = out[Mesh.ARRAY_NORMAL]
		var tangents: PackedFloat32Array = out[Mesh.ARRAY_TANGENT]
		var tangent := Vector3(tangents[0], tangents[1], tangents[2])
		# ArrayMesh packs normals; compare direction rather than exact components.
		print("[BATCH-SURFACE] normal alignment=", normals[0].dot(expected_normal), " length=", normals[0].length())
		check(normals[0].dot(expected_normal) > 0.9999 and absf(normals[0].length()-1.0) < 0.001, label+"normal survives nonuniform scale")
		check(absf(tangent.dot(normals[0])) < 0.0001 and is_equal_approx(tangent.length(), 1.0), label+"orthonormal tangent")
		check(tangents[3] == (-1.0 if mirrored else 1.0), label+"tangent handedness")
