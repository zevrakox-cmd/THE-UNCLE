extends Node

const Note := preload("res://scripts/lore/authored_note.gd")
const PLACEMENTS := {
	"fridge-reminder": [8, Vector3(8.37, 1.65, -9.08), Vector3(90, 0, 0)],
	"dadi-prayer-card": [10, Vector3(0.81, 5.01, -5.94), Vector3.ZERO],
	"missing-person-flyer": [8, Vector3(4.44, 1.4, 0.35), Vector3(90, 0, 0)],
	"grocery-list-two": [13, Vector3(7.2, 1.68, -10.8), Vector3.ZERO],
	"mothers-unsent-letter": [22, Vector3(2.55, -1.25, -25.4), Vector3(90, 0, 0)],
	"guest-ledger": [26, Vector3(365.63, 1.0, -130.10), Vector3.ZERO],
	"box-note": [26, Vector3(366.0, 1.0, -130.10), Vector3.ZERO],
	"other-house-note": [26, Vector3(365.83, 1.0, -130.48), Vector3.ZERO],
	# captive-house notes: EscapeHouse moves every stage-26 note to a random surface each game
	"missing-boy-diary": [26, Vector3(366.2, 1.0, -130.8), Vector3.ZERO],
	"bus-pass-note": [26, Vector3(366.4, 1.0, -130.8), Vector3.ZERO],
	"chachu-room-list": [26, Vector3(366.6, 1.0, -130.8), Vector3.ZERO],
	"family-photo-back": [26, Vector3(366.8, 1.0, -130.8), Vector3.ZERO],
}
var _director: Node
var _notes: Dictionary = {}
var _stage := -1

func _ready() -> void:
	_director = get_parent()
	var house_model := _director.get_parent().find_child("HouseModel", true, false)
	var book := house_model.find_child("Book_02", true, false) as MeshInstance3D
	if book == null or book.mesh == null:
		push_error("Authored notes require the supplied House Book_02 mesh")
		return
	var data: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/notes.json"))
	for entry: Dictionary in data:
		var id := String(entry.id)
		var placement: Array = PLACEMENTS[id]
		var note := Note.new()
		note.name = "Note_" + id.replace("-", "_")
		note.entry = entry
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.30, 0.30, 0.30)
		shape.shape = box
		note.add_child(shape)
		var visual := MeshInstance3D.new()
		visual.mesh = book.mesh
		visual.material_override = book.material_override
		for surface in book.mesh.get_surface_count():
			visual.set_surface_override_material(surface, book.get_surface_override_material(surface))
		visual.layers = 1
		var bounds := book.mesh.get_aabb()
		var orientation := Basis(Vector3.RIGHT, PI * 0.5)
		var oriented_bounds: AABB = Transform3D(orientation, Vector3.ZERO) * bounds
		var scale_factor := 0.25 / maxf(oriented_bounds.size.x, oriented_bounds.size.z)
		visual.basis = orientation.scaled(Vector3.ONE * scale_factor)
		visual.position = -(visual.basis * bounds.get_center())
		note.rotation_degrees = placement[2]
		note.add_child(visual)
		add_child(note)
		note.global_position = placement[1]
		_notes[id] = note
	_update_stage()

func _process(_delta: float) -> void:
	_update_stage()

func _update_stage() -> void:
	var current := int(_director.get("current_stage"))
	if current == _stage:
		return
	_stage = current
	for id: String in _notes:
		var gate := int(PLACEMENTS[id][0])
		var available := current >= gate and (current == 26 if gate == 26 else current < 26)
		(_notes[id] as Node).call("set_available", available)
