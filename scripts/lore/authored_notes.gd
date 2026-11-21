extends Node

const Note := preload("res://scripts/lore/authored_note.gd")
const PLACEMENTS := {
	"fridge-reminder": [8, Vector3(8.37, 1.65, -9.08), Vector3(90, 0, 0)],
	"dadi-prayer-card": [10, Vector3(0.81, 5.01, -5.94), Vector3.ZERO],
	"missing-person-flyer": [8, Vector3(4.44, 1.4, 0.35), Vector3.ZERO],   # lies flat on the sill
	"grocery-list-two": [13, Vector3(7.2, 1.68, -10.8), Vector3.ZERO],
	"mothers-unsent-letter": [22, Vector3(2.55, -1.25, -25.4), Vector3(90, 0, 0)],
	"chachu-diary": [22, Vector3(4.12, -1.3, -25.86), Vector3.ZERO],   # the real Nadeem's diary, left end of the cellar workbench
	# [21 Nov] folklore threads (docs/research/HORROR_RESEARCH_2026-11-21.md): dropped from above, they settle on the floor
	"colony-warning": [8, Vector3(1.75, 1.0, -2.35), Vector3.ZERO],   # pushed under the front door
	"hamzad-page": [10, Vector3(-0.1, 4.5, -5.0), Vector3.ZERO],      # upstairs, on the floor near Dadi's card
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

## Paper (CC0, Argon 16 Nov): the yellow sticky note goes on the fridge door, the rest are A4 sheets. They were the
## house's thick Book_02 hardcover stood on edge, which stuck out of the fridge door and the window sill.
const PAPER_A4 := "res://assets/props/diary/loose_note_a4.glb"
const PAPER_STICKY := "res://assets/props/diary/loose_note_yellow.glb"
const STICKY_IDS := ["fridge-reminder", "grocery-list-two"]
const DIARY := "res://assets/props/diary/diary_closed.glb"
const DIARY_IDS := ["chachu-diary"]

func _ready() -> void:
	_director = get_parent()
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
		var paper := _paper_visual(DIARY if id in DIARY_IDS else (PAPER_STICKY if id in STICKY_IDS else PAPER_A4))
		if paper != null:
			paper.name = "Paper"
			note.add_child(paper)
		add_child(note)
		note.global_position = placement[1]
		note.set_meta("on_wall", Vector3(placement[2]).x > 45.0)
		_notes[id] = note
	_update_stage()
	_settle_all.call_deferred()


## A flat sheet lying in the note's XZ plane, its face up (+Y), 3 mm thick for the collision-free visual.
func _paper_visual(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var inst := (load(path) as PackedScene).instantiate() as Node3D
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 1
	return inst


## Notes before the captivity rest on real surfaces: wall notes snap flat against the nearest wall or door within
## 0.5 m (a sticky note on the fridge door), the others drop onto the surface below them. The captive-house notes
## (stage 26) are moved by EscapeHouse, so they are left alone here.
func _settle_all() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := (get_parent() as Node3D).get_world_3d().direct_space_state if get_parent() is Node3D else null
	if space == null:
		var vp := get_viewport()
		if vp == null or vp.world_3d == null:
			return
		space = vp.world_3d.direct_space_state
	for id: String in _notes:
		if int(PLACEMENTS[id][0]) >= 26:
			continue
		var note := _notes[id] as Node3D
		var p: Vector3 = PLACEMENTS[id][1]
		if bool(note.get_meta("on_wall", false)):
			var best: Dictionary = {}
			var best_d := 1e9
			for dir: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
				var q := PhysicsRayQueryParameters3D.create(p, p + dir * 0.5, 1)
				var hit := space.intersect_ray(q)
				if not hit.is_empty() and p.distance_to(hit.position) < best_d:
					best_d = p.distance_to(hit.position)
					best = hit
			if not best.is_empty():
				var n: Vector3 = (best.normal as Vector3).normalized()
				# the sheet's face (+Y) points out of the wall, its long side (+Z) runs down the wall
				var up := n
				var down := (Vector3.DOWN - n * n.dot(Vector3.DOWN)).normalized()
				var side := up.cross(down).normalized()   # x = y × z keeps the basis right-handed
				note.global_basis = Basis(side, up, down)
				note.global_position = (best.position as Vector3) + n * 0.004
				continue
		note.global_basis = Basis.IDENTITY
		var q2 := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.35, p + Vector3.DOWN * 1.2, 1)
		var hit2 := space.intersect_ray(q2)
		if not hit2.is_empty():
			note.global_position = (hit2.position as Vector3) + Vector3.UP * 0.003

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
