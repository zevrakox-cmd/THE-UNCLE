extends Interactable

## A readable note. Set the text in the Inspector (or from a script).
##
## Five "flavor" types are supported. Each one decorates the body the player
## reads so a glance at the fullscreen overlay tells you what kind of paper
## you're holding — a yellow sticky, a charred corner, a torn sheet, a
## blood-splattered scrap, or a water-damaged page. The visuals are conveyed
## through the body string itself (Unicode box-drawing + ASCII stamps) since
## the Game.open_note signature only accepts (title, body).
##
## Reader polish: opening a note plays a paper rustle, then freezes the world
## under the reader so the text sits still behind the ink. The pause is
## self-healing: Game runs with PROCESS_MODE_ALWAYS (its reader tweens and
## close-input keep working while the tree is paused), and Audio carries a
## watchdog that releases the pause if this note's close-listener is ever
## freed before note_closed can fire.

@export_multiline var note_text: String = "(the ink has faded)"

## Which flavor of note this is. Drives the corner stamp, the title prefix,
## and any framing text injected into the body.
enum NoteType {
	PLAIN,        ## Untouched sheet. Default behavior.
	STICKY,       ## Yellow square; red "URGENT" ink.
	BURNED,       ## One corner missing, charred edge.
	TORN,         ## Paper with a ripped silhouette.
	BLOOD,        ## A few drops in the corner.
	WATER,        ## Faded, smudged ink.
}

@export var note_type: NoteType = NoteType.PLAIN

# Visual stamps per type — drawn as text the player sees when the note opens.
# Kept short so they sit naturally above/below the body without dominating.
const _STAMPS := {
	NoteType.STICKY: "  +-----------+\n  |  > URGENT < |\n  +-----------+",
	NoteType.BURNED: "  ##@@\n   @@@@\n    @@",
	NoteType.TORN:   "  |/\\/\\/\\/\\\n  |/\\/\\/\\/\\|\n  |/\\/\\/\\/\\|",
	NoteType.BLOOD:  "        *  *\n      *\n    *",
	NoteType.WATER:  "  ~~~~~~~~~~~\n   ~ ~ ~ ~ ~",
}

# Title prefixes per type — applied automatically to the title argument.
const _TITLE_PREFIX := {
	NoteType.STICKY: "STICKY — ",
	NoteType.BURNED: "BURNED — ",
	NoteType.TORN:   "TORN — ",
	NoteType.BLOOD:  "BLOOD — ",
	NoteType.WATER:  "WATER — ",
}

# Body framing per type — prepended/appended to note_text when shown.
# Lets each type communicate the look of the physical paper without art assets.
const _BODY_HEADER := {
	NoteType.STICKY: "[yellow paper, red urgent lettering]\n\n",
	NoteType.BURNED: "[charred corner, brittle edge]\n\n",
	NoteType.TORN:   "[ripped along the right edge]\n\n",
	NoteType.BLOOD:  "[a few dark drops in the lower-right corner]\n\n",
	NoteType.WATER:  "[ink smeared; words run together]\n\n",
}

const _BODY_FOOTER := {
	NoteType.STICKY: "\n\n[...stuck to the surface, edges curling]",
	NoteType.BURNED: "\n\n[...the missing corner smells of smoke]",
	NoteType.TORN:   "\n\n[...torn from a larger sheet]",
	NoteType.BLOOD:  "\n\n[...damp near the corner]",
	NoteType.WATER:  "\n\n[...the paper warped as it dried]",
}

# Body mutations — how the actual text content gets shaped to match the look.
# STICKY is rendered in red caps (conveyed via a title tag the player sees).
# WATER is rendered lower-case with light "smudge" spacing.
# BURNED may lose its last character to suggest char burn-through.
const PAPER_RUSTLE_SFX := "fabric_paper"  # dry paper shuffle in the SFX registry

var _paused_world_for_read: bool = false

func _ready() -> void:
	super._ready()
	prompt = _prompt_for(note_type)
	_ensure_visual()


## Scene notes ship as bare collision volumes, so there is nothing to look at
## until the player happens to walk into one. Build a sheet sized to the note's
## own hit shape; bail out if a prop builder already parented a visual here.
func _ensure_visual() -> void:
	return


## Authored note heights assume furniture the procedural house does not always
## have, so a sheet parented at the node origin can hang in mid-air. Rest it on
## whatever world surface is actually below it. Runs after the builders and the
## item shuffle have settled, so it reads the final position.
func _snap_to_surface(mi: MeshInstance3D) -> void:
	await get_tree().create_timer(2.0).timeout
	if not is_instance_valid(mi):
		return
	var world := get_world_3d()
	if world == null:
		return
	var here := global_position
	var query := PhysicsRayQueryParameters3D.create(
		here + Vector3(0.0, 0.05, 0.0), here - Vector3(0.0, 1.8, 0.0), 1)
	query.exclude = [self]
	var hit: Dictionary = world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var gap: float = here.y - (hit["position"] as Vector3).y
	if gap <= 0.30:
		return
	mi.position = Vector3(0.0, (hit["position"] as Vector3).y - here.y + 0.008, 0.0)


## Reuses the existing NoteType flavor set so the paper reads as the same kind
## of document the fullscreen overlay stamps.
func _paper_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.9
	match note_type:
		NoteType.STICKY:
			mat.albedo_color = Color(0.86, 0.80, 0.36)
		NoteType.BURNED:
			mat.albedo_color = Color(0.34, 0.28, 0.22)
		NoteType.TORN:
			mat.albedo_color = Color(0.82, 0.79, 0.71)
		NoteType.BLOOD:
			mat.albedo_color = Color(0.78, 0.70, 0.66)
		NoteType.WATER:
			mat.albedo_color = Color(0.70, 0.73, 0.76)
		_:
			mat.albedo_color = Color(0.85, 0.83, 0.76)
	return mat


func _prompt_for(t: NoteType) -> String:
	match t:
		NoteType.STICKY: return "Read sticky"
		NoteType.BURNED: return "Read burned note"
		NoteType.TORN:   return "Read torn note"
		NoteType.BLOOD:  return "Read note"
		NoteType.WATER:  return "Read note"
		_: return "Read"

func interact() -> void:
	var title: String = _title_for(note_type)
	var body: String = _body_for(note_type)
	_play_paper_rustle()
	Game.open_note(title, body)
	_begin_world_pause()

## One dry paper shuffle, slightly random pitch. The sound your own hands
## make — deliberately never a UI "click".
func _play_paper_rustle() -> void:
	if Audio != null and Audio.has_method("play_sfx_by_id"):
		Audio.play_sfx_by_id(PAPER_RUSTLE_SFX, -9.0, randf_range(0.9, 1.12))

## Freeze the world under the reader. Safe by construction:
##   * If the pause menu already owns the tree, we do nothing (no tug-of-war).
##   * The meta flag "note_world_pause" marks WHO paused the tree, and the
##     watchdog in Audio releases it if this note is freed mid-read.
##   * Game PROCESS_MODE_ALWAYS keeps the reader's fade tweens and the
##     close-on-E input alive while the 3D world beneath is frozen.
func _begin_world_pause() -> void:
	if get_tree() == null or get_tree().paused:
		return
	if Game.has_method("is_note_open") and not Game.is_note_open():
		return
	if Game.has_signal("note_closed") and not Game.note_closed.is_connected(_on_note_closed):
		Game.note_closed.connect(_on_note_closed)
	Game.set_meta("note_world_pause", true)
	get_tree().paused = true
	_paused_world_for_read = true

func _on_note_closed(_title: String) -> void:
	_paused_world_for_read = false
	if Game.has_meta("note_world_pause"):
		Game.remove_meta("note_world_pause")
		get_tree().paused = false

func _exit_tree() -> void:
	# Hand the unpause over to the Audio watchdog if removed mid-read.
	if Game.has_signal("note_closed") and Game.note_closed.is_connected(_on_note_closed):
		Game.note_closed.disconnect(_on_note_closed)

func _title_for(t: NoteType) -> String:
	if t == NoteType.PLAIN:
		return "NOTE"
	var prefix: String = _TITLE_PREFIX.get(t, "NOTE")
	# PLAIN keeps "NOTE". All others get a flavor prefix so the title bar
	# itself communicates what kind of paper the player is reading.
	return prefix + "NOTE"

func _body_for(t: NoteType) -> String:
	var header: String = _BODY_HEADER.get(t, "")
	var footer: String = _BODY_FOOTER.get(t, "")
	var stamp: String = _STAMPS.get(t, "")
	var text: String = note_text

	match t:
		NoteType.STICKY:
			# Sticky notes are short and shouting. Strip to caps + tighten.
			text = text.to_upper()
		NoteType.BURNED:
			# Burned notes lose their last letter to suggest char burn-through.
			if text.length() > 0:
				text = text.substr(0, text.length() - 1)
		NoteType.TORN:
			# Torn notes keep body intact — the rip is implied by the header.
			pass
		NoteType.BLOOD:
			# Blood notes are intact; the drops are visual flavor only.
			pass
		NoteType.WATER:
			# Water-damaged text runs together and fades. Lower-case + smear.
			text = text.to_lower()
			text = text.replace(".", " . ")
			text = text.replace(",", " , ")

	var out: String = ""
	if stamp != "":
		out += stamp + "\n\n"
	if header != "":
		out += header
	out += text
	if footer != "":
		out += footer
	return out