extends Interactable

## WallPhoto — a framed photo on the dining-room east wall.
## Built by story_details.gd._spawn_photo(). Interacting with the photo opens
## the fullscreen PhotoViewer with a procedurally-generated image + caption.
##
## The body inherits Interactable-like setup: collision_layer = 8 so the
## player's interact raycast targets it. We mirror the small bit of
## Interactable behaviour (prompt + interaction guard) here to avoid
## pulling a class into a separate file.

@export var photo_index: int = 0

var _interactable: bool = true
var _prompt: String = "Examine Photo"

func _ready() -> void:
	super._ready()
	collision_mask = 0
	add_to_group("wall_photo")

func get_prompt() -> String:
	return _prompt

func can_interact() -> bool:
	return _interactable

func interact() -> void:
	if not _interactable:
		return
	# Find PhotoViewer (registered by scripts/props/photo_viewer.gd)
	var viewer := get_tree().get_first_node_in_group("photo_viewer")
	if viewer == null:
		# Fall back: drop the Game note overlay with the caption text.
		Game.open_note(_title_for(photo_index), _caption_for(photo_index))
		return
	var titles: Array[String] = ["PHOTO 1 — EID", "PHOTO 2 — THE PORCH", "PHOTO 3 — YOU. LAST NIGHT."]
	var captions: Array[String] = [
		"Noor, age 8. Eid at Dadi's. Chachu Nadeem lifts him up for the camera.",
		"Chachu Nadeem on the porch of the house in Gulgasht Colony. Two chairs. One is always empty.",
		"Noor, last night. Getting out of the car at the gate. Taken from inside the house.",
	]
	var tints: Array[Color] = [
		Color(0.95, 0.78, 0.55),
		Color(0.55, 0.62, 0.72),
		Color(0.18, 0.18, 0.22),
	]
	var idx: int = clampi(photo_index, 0, titles.size() - 1)
	# story v3 photo art (Package D1) is not delivered yet: the viewer draws a procedural print until it is
	var textures: Array[String] = [
		"res://assets/textures/props/house/family_dadi.png",
		"res://assets/textures/props/house/family_chacha_young.png",
		"",
	]
	var tex: String = textures[idx] if idx < textures.size() else ""
	if tex != "" and ResourceLoader.exists(tex) and viewer.has_method("open_texture"):
		viewer.call("open_texture", titles[idx], captions[idx], tex)
	else:
		viewer.call("open_procedural", titles[idx], captions[idx], 0xA9A9 + idx * 31, tints[idx])

func _title_for(idx: int) -> String:
	var titles := ["PHOTO 1 — EID", "PHOTO 2 — THE PORCH", "PHOTO 3 — YOU. LAST NIGHT."]
	if idx < 0 or idx >= titles.size():
		return "PHOTO"
	return titles[idx]

func _caption_for(idx: int) -> String:
	var captions := [
		"Noor, age 8. Eid at Dadi's. Chachu Nadeem lifts him up for the camera.",
		"Chachu Nadeem on the porch of the house in Gulgasht Colony. Two chairs. One is always empty.",
		"Noor, last night. Getting out of the car at the gate. Taken from inside the house.",
	]
	if idx < 0 or idx >= captions.size():
		return ""
	return captions[idx]