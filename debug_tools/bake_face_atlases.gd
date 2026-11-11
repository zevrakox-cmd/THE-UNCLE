extends SceneTree
## Deterministic UV normalization: rasterize original skinned-head UV triangles
## against the generated frontal projection. Both halves sample one continuous
## face, eliminating the mismatched center seam in generated UV atlases.
const ROOT := "res://assets/characters/"
const JOBS := {
	"officer": ["police/Character_17_Police.png", "police/Character_17_farhan.png", "police/Character_17_farhan_baked.png"],
	"player": ["aarav/Character_12.png", "aarav/Character_12_aarav.png", "aarav/Character_12_aarav_baked.png"],
	"uncle": ["Character_01.png", "Uncle_Nadeem.png", "Uncle_Nadeem_baked.png"],
	"monster": ["Character_01.png", "Uncle_Nadeem_monster.png", "Uncle_Nadeem_monster_baked.png"],
}
const SIZE := 512

func _initialize() -> void:
	for kind: String in JOBS:
		bake(kind)
	quit()

func bake(kind: String) -> void:
	var job: Array = JOBS[kind]
	var face_path := ROOT + "source_art/face_" + kind + ".png"
	if not FileAccess.file_exists(face_path):
		return
	var original := Image.load_from_file(ROOT + String(job[0]))
	var output := Image.load_from_file(ROOT + String(job[1]))
	original.convert(Image.FORMAT_RGBA8)
	output.convert(Image.FORMAT_RGBA8)
	original.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	output.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	# Preserve the original island alpha; generated atlas outlines aren't reliable.
	for y in SIZE:
		for x in SIZE:
			var c := output.get_pixel(x, y)
			c.a = original.get_pixel(x, y).a
			output.set_pixel(x, y, c)
	var face := Image.load_from_file(face_path)
	var model_kind := "uncle" if kind == "monster" else kind
	var triangles: Array = JSON.parse_string(FileAccess.get_file_as_string("res://evidence/codex_2026_11_11/face_projection_" + model_kind + ".json"))
	# First restore all original head islands (generated atlas heads have shifted).
	# Then project the coherent new face into their original coordinates.
	for projecting in [false, true]:
		for triangle: Array in triangles:
			rasterize(output, original, face, triangle, projecting)
	var result := output.save_png(ROOT + String(job[2]))
	print("[FACE-BAKE] ", kind, " triangles=", triangles.size(), " result=", result, " size=512")

func vec(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))

func rasterize(output: Image, original: Image, face: Image, tri: Array, projecting: bool) -> void:
	var a := vec(tri[0].uv) * SIZE
	var b := vec(tri[1].uv) * SIZE
	var c := vec(tri[2].uv) * SIZE
	var area := (b - a).cross(c - a)
	if absf(area) < 0.00001:
		return
	var lo := Vector2i(maxi(0, floori(minf(a.x, minf(b.x, c.x))) - 1), maxi(0, floori(minf(a.y, minf(b.y, c.y))) - 1))
	var hi := Vector2i(mini(SIZE - 1, ceili(maxf(a.x, maxf(b.x, c.x))) + 1), mini(SIZE - 1, ceili(maxf(a.y, maxf(b.y, c.y))) + 1))
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var p := Vector2(x + 0.5, y + 0.5)
			var wb := (p - a).cross(c - a) / area
			var wc := (b - a).cross(p - a) / area
			var wa := 1.0 - wb - wc
			if minf(wa, minf(wb, wc)) < -0.008:
				continue
			var base := original.get_pixel(x, y)
			if not projecting:
				output.set_pixel(x, y, base)
				continue
			var front := float(tri[0].front) * wa + float(tri[1].front) * wb + float(tri[2].front) * wc
			var strength := smoothstep(0.05, 0.45, front)
			if strength <= 0.0:
				continue
			var screen := vec(tri[0].screen) * wa + vec(tri[1].screen) * wb + vec(tri[2].screen) * wc
			var color := face.get_pixel(clampi(int(screen.x * face.get_width()), 0, face.get_width() - 1), clampi(int(screen.y * face.get_height()), 0, face.get_height() - 1))
			color.a = base.a
			output.set_pixel(x, y, base.lerp(color, strength))
