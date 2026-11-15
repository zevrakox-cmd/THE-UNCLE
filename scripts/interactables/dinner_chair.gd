extends Interactable
const AM = preload("res://scripts/systems/achievement_manager.gd")

## The dinner table chair - YOUR chair. Ending C ("The Watch") by default;
## Ending G ("47", the secret true ending) when every collectible in the
## game has been found AND the player has answered the landline three times
## AND they have the hidden "chair_key" tucked into the rocking chair.
## All other "escape" attempts (front door code, car, police) have failed
## by the time the player can sit here.

var _sat: bool = false

func _ready() -> void:
	super._ready()
	add_to_group("dinner_chair")
	prompt = "Sit Down"
	enabled = false

func _process(delta: float) -> void:
	if _sat:
		return
	if Night.phase < Night.Phase.ACT_4:
		return
	# True ending prerequisites (story.md §4 — Ending C):
	#   * Tape 8 ("FOR ARHAM") found — the message Ravi left.
	#   * The three "escape" items (so the player has tried every door).
	# We don't gate on a hard 5:00 AM clock — ACT_4 begins at ~85% of the
	# 45-minute night (~38 min in), which is when the watch is "ready".
	if not ("for_aarav" in Game.tapes_found):
		return
	if not (Game.has_item("fuse") and Game.has_item("cutters") and Game.has_item("house_key")):
		return
	# Player has tried the "escape" path and has the tape. The only thing left
	# is the chair.
	enabled = true

func interact() -> void:
	if _sat:
		return
	_sat = true
	enabled = false

	# First-moments: fire the "first time sitting down" relax beat — soft
	# camera settle + an exhale-like low SFX, before the cinematic layer
	# takes over for the ending choreography.
	if Game and Game.has_method("get_first_moments"):
		var fm = Game.call("get_first_moments")
		if fm and fm.has_method("notify_chair_sat"):
			fm.call("notify_chair_sat", self)

	# AR memory overlay — the moment you sit, the room fills with the
	# 1987 family. Silhouettes only, sepia, no audio, ~6 seconds; runs
	# in parallel with the rest of the ending flow below.
	_play_family_memory()

	# Ending G prerequisites (the secret "47" true ending):
	#   * All 8 tapes
	#   * All 4 photos examined
	#   * All 7 notes read (achievement counter)
	#   * Landline answered 3 times
	#   * The chair_key pickup (hidden in the rocking chair on the porch)
	# If all five are satisfied, fire the secret ending instead of Ending C.
	var landline_answers := 0
	var lands := get_tree().get_nodes_in_group("landline")
	if lands.size() > 0 and "rings_answered" in lands[0]:
		landline_answers = int(lands[0].rings_answered)
	var secret_ok: bool = (
		Game.tapes_found.size() >= 8
		and AM.get_counter("photos_examined") >= 4
		and AM.get_counter("notes_read") >= 7
		and landline_answers >= 3
		and Game.has_item("chair_key")
	)

	if secret_ok:
		_secret_sit()
		return

	# Branching dialogue: the Guest (sitting across) asks
	# "Do you want to know why?" with three options. The choice routes
	# the rest of the run:
	#   Yes  → reveal Tape 8 in the note body (full explanation).
	#   No   → skip ahead, but the Guest gets up and chases the player.
	#   Stay → Ending C routes immediately, no chase.
	if Game.has_method("show_choices"):
		var prompt_text := "Across the table, the Guest speaks first.\n\nDo you want to know why?"
		var opts := [
			{
				"label": "Yes",
				"callable": Callable(self, "_on_chair_yes"),
			},
			{
				"label": "No",
				"callable": Callable(self, "_on_chair_no"),
			},
			{
				"label": "Stay",
				"callable": Callable(self, "_on_chair_stay"),
			},
		]
		Game.show_choices(prompt_text, opts)
		return
	# Fallback: if the choice overlay is unavailable for some reason,
	# fall through to the standard sit-down flow.
	_proceed_chair_sit(false)

func _on_chair_yes() -> void:
	# Reveal Tape 8 inside the sit-down note so the player reads it as
	# part of the answer.
	_proceed_chair_sit(true)

func _on_chair_no() -> void:
	# Skip the in-chair read; the Guest stands up and chases. We still
	# sit the player down so they can't escape, then schedule a chase
	# beat (the Guest AI listens on noise — we emit a loud noise to
	# wake the Guest up).
	_proceed_chair_sit(false)
	Game.emit_noise(global_position, 1.0)

func _on_chair_stay() -> void:
	# Stay → Ending C routes immediately, no chase. Same as the standard
	# sit-down path, but the Guest never moves from the chair.
	_proceed_chair_sit(false, true)

func _proceed_chair_sit(reveal_tape_8: bool = false, skip_chase: bool = false) -> void:
	# Ending C cinematic — camera tilts down / back, phone ring once, then
	# a typewriter line "Just come home.". Choreography runs in parallel
	# with the existing note flow.
	var seq: Node = null
	if is_instance_valid(Game):
		seq = Game.get("_ending_sequences")
	if seq and seq.has_method("play_ending_c"):
		seq.play_ending_c()

	# Make the landline actually ring so the story beat reads even if the
	# player closes the note fast. The note below describes the same moment
	# narratively — this is the audible counterpart.
	var landline := get_tree().get_first_node_in_group("landline")
	if landline and landline.has_method("force_ring"):
		landline.force_ring()

	var note_body := """You sit down. The chair is cold. The other chair, across from you, is already pulled out.

The plates are warm. You didn't notice that before. There's a smell — familiar, hospital-bland, but you can't place it.

The phone rings. The landline, upstairs.

For the first time all night, you know what to do. You sit and you wait and you let the phone ring until it stops, and then it rings again, and this time you go up the stairs and answer it.

Your voice, three years younger, says:

"I'm not coming home."

And you, in the chair, in your uncle's kitchen, finally say:

"I'm home."

Somewhere in the house, a door opens. Not the front door. A door you've never seen. And the humming finally, finally, stops."""
	if reveal_tape_8:
		note_body += "\n\n---\n\nTHE TAPE PLAYS:\n\n\"Noor. If you're hearing this, I'm sorry. I locked the doors so the house would keep you. I didn't know it would keep you forever. The plate is still warm because I never stopped cooking. — Nadeem, 1998.\""
	# Phone rings. Answer it.
	Game.open_note("THE DINNER TABLE", note_body)
	# Lock the player in place briefly
	var player: Node3D = Game.player
	if player:
		player.set_physics_process(false)
		var t := get_tree().create_timer(4.0)
		t.timeout.connect(_end_true)

func _end_true() -> void:
	# Cycle the watch: you're the uncle now.
	Game.open_note("THE UNCLE", """Years later. The phone buzzes.

A nephew you've never met, a number you don't recognize.

The voicemail drops. A kid's voice, flat and wrong, like every kid who ever sounded like the old Nadeem.

"Hi. Just... come home, okay?"

You sit in the chair. The plate is warm. You hum the lullaby, the one you don't remember learning, the one the kids always pick up.

"THE UNCLE"

[ENDING C — THE WATCH]

"SOME DOORS YOU OPEN. SOME YOU FORGIVE." """)
	Game.queue_ending("C", "THE WATCH")

## Secret Ending G path. The kitchen goes BRIGHT — 1998 — and the player
## sits across from young Ravi at a table with four chairs and four plates.
## Screen fades to WHITE (not black). Text: "47 missed calls. None of them
## unanswered. — THE HOUSE IS YOURS NOW."
func _secret_sit() -> void:
	var seq: Node = null
	if is_instance_valid(Game):
		seq = Game.get("_ending_sequences")
	if seq and seq.has_method("play_ending_g"):
		seq.play_ending_g()
	# Story note — the player reads this, then closes it; the WHITE fade
	# that EndingSequences scheduled lands during/after the close.
	if typeof(Game) != TYPE_NIL and Game != null and Game.has_method("queue_special_ending"):
		Game.queue_special_ending("G", "47", """You sit down.

The kitchen is not the kitchen you remember. The wallpaper is wrong — red flowers, faded by the sun. The window is open. The radio is on. The year on the newspaper folded by the plate is 1998.

Across the table, Nadeem is younger than you. Maybe your age. Maybe younger.

He looks up. He smiles.

"You came back," he says. "Sit down. Eat."

You take the chair — the empty one, the fourth one, the one that wasn't there a moment ago. The plates are warm. There are four of them.

The humming in the walls is not a hum anymore. It's a song. It's your song, and you know all the words.

The front door is open. It has been open the whole time.

You eat.

You stay.""")
	# Lock the player in place so the cinematic can run.
	var player: Node3D = Game.player
	if player:
		player.set_physics_process(false)


## AR-style "past selves" overlay — Feature 1 of MemoryOverlay.
## Triggered the moment the player sits down. The 1987 family (four
## silhouettes: grandma, your mother as a child, Uncle Nadeem as a teen,
## and a younger version of you) appear as ghosts around the dinner
## table, sepia-tinted, no audio, ~6 seconds. They drift a small
## distance during the hold to look alive without animating limbs.
func _play_family_memory() -> void:
	var overlay_script: GDScript = load("res://scripts/visual/memory_overlay.gd")
	if overlay_script == null:
		return  # overlay script missing — silently skip
	var overlay: Node = overlay_script.new()
	# Parent under the active scene so it lives for ~6s then frees.
	var host: Node = get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child(overlay)
	# Dinner-table anchor — slightly forward of the chair so the family
	# silhouettes cluster around where the actual table sits.
	var anchor_pos: Vector3 = global_position + Vector3(-0.6, 0.0, 0.4)
	var members: Array = [
		# Grandma — at the head of the table.
		{"pos": Vector3(0.0, 0.0, 1.2), "height": 1.55},
		# Mother as a child — across from grandma.
		{"pos": Vector3(-1.4, 0.0, -0.6), "height": 1.2},
		# Uncle Nadeem as a teenager — next to chair.
		{"pos": Vector3(0.8, 0.0, -0.4), "height": 1.55},
		# You, as a small child — by the chair.
		{"pos": Vector3(0.4, 0.0, 0.6), "height": 1.0},
	]
	if overlay.has_method("play_past_selves"):
		overlay.call("play_past_selves", anchor_pos, members, "1987")
