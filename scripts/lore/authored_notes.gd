extends Node

const Note := preload("res://scripts/lore/authored_note.gd")
const FRIDGE_NOTE_ID := "fridge-reminder"
const FRIDGE_DOOR_NAME := "Refrigerator_Door_001"
const FRIDGE_CABINET_NAME := "Refrigerator_001"
const WALL_NOTE_DIRECTIONS := [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]
const WALL_NOTE_REACH := 0.5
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
var _fridge_door: Node3D
var _fridge_closed_transform := Transform3D.IDENTITY
var _fridge_closed_supports: Array[AABB] = []
var _fridge_note_mount: RemoteTransform3D

## Paper (CC0, Argon 16 Nov): the yellow sticky note goes on the fridge door, the rest are A4 sheets. They were the
## house's thick Book_02 hardcover stood on edge, which stuck out of the fridge door and the window sill.
const PAPER_A4 := "res://assets/props/diary/loose_note_a4.glb"
const PAPER_STICKY := "res://assets/props/diary/loose_note_yellow.glb"
const STICKY_IDS := ["fridge-reminder", "grocery-list-two"]
const DIARY := "res://assets/props/diary/diary_closed.glb"
const DIARY_IDS := ["chachu-diary"]
const Archive := preload("res://scripts/ui/notes_archive.gd")   # P2-06: the found-notes set lives there

func _ready() -> void:
	_director = get_parent()
	# P2-06: a note counts as read once its reader closes (Game.note_closed carries the title it showed)
	var game := get_node_or_null("/root/Game")
	if game != null and game.has_signal("note_closed") and not game.is_connected("note_closed", _on_note_closed):
		game.connect("note_closed", _on_note_closed)
	_capture_closed_fridge()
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


## P2-06: marks the authored note whose reader just closed as found (read). Other reader titles are ignored.
func _on_note_closed(title: String) -> void:
	Archive.mark_found(Archive.id_for_title(title))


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
	# Always try the fridge's exact closed geometry before consulting live physics.
	# Continue can apply the open angle before this deferred pass.
	var fridge_note := _notes.get(FRIDGE_NOTE_ID) as Node3D
	var fridge_mounted := _settle_fridge_note(fridge_note, PLACEMENTS[FRIDGE_NOTE_ID][1])
	var space := (get_parent() as Node3D).get_world_3d().direct_space_state if get_parent() is Node3D else null
	if space == null:
		var vp := get_viewport()
		if vp == null or vp.world_3d == null:
			return
		space = vp.world_3d.direct_space_state
	for id: String in _notes:
		if int(PLACEMENTS[id][0]) >= 26 or (id == FRIDGE_NOTE_ID and fridge_mounted):
			continue
		var note := _notes[id] as Node3D
		var p: Vector3 = PLACEMENTS[id][1]
		if bool(note.get_meta("on_wall", false)):
			var best: Dictionary = {}
			var best_d := 1e9
			for dir: Vector3 in WALL_NOTE_DIRECTIONS:
				var q := PhysicsRayQueryParameters3D.create(p, p + dir * WALL_NOTE_REACH, 1)
				var hit := space.intersect_ray(q)
				if not hit.is_empty() and p.distance_to(hit.position) < best_d:
					best_d = p.distance_to(hit.position)
					best = hit
			if not best.is_empty():
				_apply_wall_note_pose(note, best.position, best.normal)
				continue
		note.global_basis = Basis.IDENTITY
		var q2 := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.35, p + Vector3.DOWN * 1.2, 1)
		var hit2 := space.intersect_ray(q2)
		if not hit2.is_empty():
			note.global_position = (hit2.position as Vector3) + Vector3.UP * 0.003


## Called before the StoryQuestDirector defers checkpoint restore. The stock
## collision builder makes a box from this exact cabinet mesh's world AABB
## and deliberately excludes the two moving door leaves.
func _capture_closed_fridge() -> void:
	var house: Node = _director.get_parent() if _director != null else null
	if house == null:
		return
	var model := house.get_node_or_null(^"HouseModel")
	if model == null:
		return
	_fridge_door = model.find_child(FRIDGE_DOOR_NAME, true, false) as Node3D
	if not is_instance_valid(_fridge_door):
		return
	_fridge_closed_transform = _fridge_door.global_transform
	var cabinet := model.find_child(FRIDGE_CABINET_NAME, true, false) as MeshInstance3D
	if is_instance_valid(cabinet) and cabinet.mesh != null:
		_fridge_closed_supports.append(cabinet.global_transform * cabinet.mesh.get_aabb())
	# A compatible shortened import might lack the cabinet. In that case use
	# only the real lower leaf's closed bounds, never an unrelated live ray hit.
	var leaf := _fridge_door as MeshInstance3D
	if is_instance_valid(leaf) and leaf.mesh != null:
		_fridge_closed_supports.append(_fridge_closed_transform * leaf.mesh.get_aabb())


static func _hit_closed_support(p: Vector3, box: AABB) -> Dictionary:
	if not box.has_volume() or p.y < box.position.y or p.y > box.end.y:
		return {}
	var best: Dictionary = {}
	var best_d := INF
	for dir: Vector3 in WALL_NOTE_DIRECTIONS:
		var axis: int = 0 if dir.x != 0.0 else 2
		var cross_axis: int = 2 - axis
		if p[cross_axis] < box.position[cross_axis] or p[cross_axis] > box.end[cross_axis]:
			continue
		var face: float = box.position[axis] if dir[axis] > 0.0 else box.end[axis]
		var dist: float = (face - p[axis]) * dir[axis]
		if dist >= 0.0 and dist <= WALL_NOTE_REACH and dist < best_d:
			best_d = dist
			best = {"position": p + dir * dist, "normal": -dir}
	return best


static func _apply_wall_note_pose(note: Node3D, point: Vector3, normal: Vector3) -> void:
	var n := normal.normalized()
	# Face +Y points out; long side +Z runs down. Keep the original 4 mm gap.
	var down := (Vector3.DOWN - n * n.dot(Vector3.DOWN)).normalized()
	var side := n.cross(down).normalized()
	note.global_basis = Basis(side, n, down)
	note.global_position = point + n * 0.004


func _settle_fridge_note(note: Node3D, p: Vector3) -> bool:
	if not is_instance_valid(note) or not is_instance_valid(_fridge_door):
		return false
	if is_instance_valid(_fridge_note_mount):
		return true
	if is_zero_approx(_fridge_closed_transform.basis.determinant()):
		return false
	for bounds: AABB in _fridge_closed_supports:
		var hit := _hit_closed_support(p, bounds)
		if hit.is_empty():
			continue
		_apply_wall_note_pose(note, hit.position, hit.normal)
		var mount := RemoteTransform3D.new()
		mount.name = "FridgeReminderMount"
		mount.use_global_coordinates = true
		mount.transform = _fridge_closed_transform.affine_inverse() * note.global_transform
		_fridge_door.add_child(mount)
		# The whole existing note follows (paper and its existing ray target);
		# do not move its StoryNotes path or add collision to the door.
		mount.remote_path = mount.get_path_to(note)
		_fridge_note_mount = mount
		return true
	return false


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
