extends Interactable

## A pen on the dining table. Click E — leaves a "scribble" mark on the table
## (a procedural small mesh, accumulated). The pen stays where it is; only the
## scribble appears.

var _scribble_count: int = 0
const MAX_SCRIBBLES := 12
# Dining-table top y (matches house_builder.gd table placement at y_top=0.75)
# plus a tiny epsilon so the scribble doesn't z-fight with the surface.
const TABLE_TOP_Y := 0.75
const SCRIBBLE_LIFT := 0.012
const SCRIBBLE_HALF_X := 0.4
const SCRIBBLE_HALF_Z := 0.2

func _ready() -> void:
	super._ready()
	add_to_group("pen")
	prompt = "Scribble"

func interact() -> void:
	if _scribble_count >= MAX_SCRIBBLES:
		Game.show_message("The pen is out of ink.", 1.5)
		return
	_scribble_count += 1
	# Visual: drop a small flat mesh on the dining table surface as a
	# procedural scribble. We don't own the dining table's transform — we
	# spawn the scribble under `builder` and offset into world coordinates.
	# Use the parent's world transform.
	var root := get_parent()
	if root == null:
		return
	var scribble_mesh := MeshInstance3D.new()
	var quad := BoxMesh.new()
	quad.size = Vector3(0.18, 0.002, 0.04)
	scribble_mesh.mesh = quad
	var local := Vector3(
		randf_range(-SCRIBBLE_HALF_X, SCRIBBLE_HALF_X),
		TABLE_TOP_Y + SCRIBBLE_LIFT,
		randf_range(-SCRIBBLE_HALF_Z, SCRIBBLE_HALF_Z)
	)
	scribble_mesh.position = local
	scribble_mesh.rotation.y = randf_range(-PI, PI)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.04, 0.04, 0.05)
	mat.roughness = 0.9
	scribble_mesh.material_override = mat
	root.add_child(scribble_mesh)
	Game.show_message("Scribble, scribble.", 1.2)