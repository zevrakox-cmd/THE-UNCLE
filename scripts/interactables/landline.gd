extends Interactable

## The old landline upstairs (Ending D trigger). Rings at random moments;
## answer all 3 rings across the night. Each answer gets darker, then warmer.
##
## Branching dialogue points (this file owns three):
##   1. First-night ring (ring #1): after the child's voice, the line asks
##      "Do you want to come home?" with three options:
##        A) Yes       — Enabling pathway unlocks Ending D early.
##        B) No        — Continue the standard Ending C / survival pathway.
##        C) "I'm already here" — loop / break the fourth wall.
##   2. 48th call (2:14 AM): the night-clock triggers this final call at the
##      end of the run. Answering routes to Ending G ("47"); declining keeps
##      the standard Ending A/C route.

var rings_answered: int = 0
var _landline_cinematic: Node = null
var _first_night_choice_done: bool = false
var _answer_d_unlocked: bool = false
var _48th_call_active: bool = false

const ANSWERS := [
	"""You lift the receiver. Static. Long, breathing static.

Then — a child, humming. The lullaby. Softly, endlessly, like the tape.

It stops mid-note. The line goes dead.""",
	"""The receiver is warm this time.

Static. Breathing. The child again — but the humming is closer now, like the phone itself is being hummed into.

A voice, small, not a child's exactly:

"he never locked it. you just never tried the handle."

Click.""",
	"""You lift the receiver before it finishes the first ring.

The child hums the lullaby to the end. All of it. The whole song.

Then, clearly, kindly:

"go down. he kept your plate warm."

The front door, downstairs, unlocks itself. The chain loosens. The keypad glows once and goes dark — whatever code it wanted, it's no longer interested.

The handle waits for you.""",
]

func _ready() -> void:
	super._ready()
	add_to_group("landline")
	prompt = "Answer Phone"
	enabled = false  # only interactable while ringing
	# The domestic/captive narrative replaced this unrelated tape-era phone
	# ending. Keep the prop without scheduling its old red-border/call events.
	if get_parent().has_node("StoryQuestDirector"):
		return
	_schedule_ring()

func _schedule_ring() -> void:
	# First ring after 3-6 minutes, then every 4-8 minutes until answered out.
	var wait := randf_range(180.0, 360.0)
	get_tree().create_timer(wait).timeout.connect(_start_ringing)

func _start_ringing() -> void:
	if rings_answered >= 3:
		return
	enabled = true
	prompt = "Answer Phone"
	Game.show_message("The phone is ringing. Upstairs.", 3.0)
	# First-moments: fire the "first time the phone rings" flinch beat.
	if Game and Game.has_method("get_first_moments"):
		var fm = Game.call("get_first_moments")
		if fm and fm.has_method("notify_phone_ring"):
			fm.call("notify_phone_ring")
	# Visual ring indicator for deaf/HOH players — pulses a red border
	# around the screen while the phone is ringing.
	if Game.has_method("set_landline_ring_indicator"):
		Game.call("set_landline_ring_indicator", true)
	# Rings for 45 seconds, then stops and reschedules; the old bell rings in bursts while it is live
	_ring_burst()
	get_tree().create_timer(45.0).timeout.connect(_stop_ringing)


func _ring_burst() -> void:
	if not enabled or not is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = load("res://assets/audio/real/cc0/landline_ring.tres") as AudioStream
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	p.volume_db = -4.0
	p.max_distance = 30.0
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	get_tree().create_timer(6.5).timeout.connect(_ring_burst)

func _stop_ringing() -> void:
	if enabled and rings_answered < 3:
		enabled = false
		Game.show_message("It stopped.", 2.0)
		if Game.has_method("set_landline_ring_indicator"):
			Game.call("set_landline_ring_indicator", false)
		_schedule_ring()

func interact() -> void:
	enabled = false
	if Game.has_method("set_landline_ring_indicator"):
		Game.call("set_landline_ring_indicator", false)
	# AR memory overlay — the receiver is "warm" because the line still
	# holds 1997 fragments of conversation. Speech bubbles anchored to
	# the phone fade in/out, sepia, no audio. Runs in parallel with the
	# existing landline cinematic + note flow below.
	_play_landline_memory()
	# 48th-call branching: when the night-clock triggers the final ring at
	# 2:14 AM, the interact() routes to a 2-choice prompt (Answer/Decline)
	# instead of opening the standard landline note.
	if _48th_call_active:
		_48th_call_active = false
		_present_48th_choice()
		return
	var idx: int = clampi(rings_answered, 0, ANSWERS.size() - 1)
	# First-night branching: AFTER the first ring's note is dismissed, the
	# voice asks "Do you want to come home?" with three choices. We defer
	# the prompt until the note is closed (close_note signal), so the
	# branching moment feels like a deliberate second beat rather than
	# slamming over the lullaby.
	if idx == 0 and not _first_night_choice_done:
		_first_night_choice_done = true
		Game.open_note("THE LANDLINE", ANSWERS[0])
		# Defer the branching prompt until the note closes so the player
		# reads the lullaby first. Connect a one-shot listener.
		Game.note_closed.connect(_on_first_night_note_closed, CONNECT_ONE_SHOT)
	else:
		Game.open_note("THE LANDLINE", ANSWERS[idx])
	rings_answered += 1
	if rings_answered >= 3:
		Game.show_message("A key turns in the front door lock, downstairs.", 4.0)
		# Ending D unlock signal — the front door interactable listens for this group
		get_tree().call_group("front_door", "on_landline_completed")

	# Cinematic layer: phone lean, ambient duck, line crackle, voice line.
	# Build the helper lazily; re-use across the run.
	if _landline_cinematic == null:
		var LandlineCinematic := load("res://scripts/visual/landline_cinematic.gd")
		_landline_cinematic = LandlineCinematic.new()
		_landline_cinematic.name = "LandlineCinematic"
		get_tree().current_scene.add_child(_landline_cinematic)
	var voice_id := "landline_" + str(clampi(idx + 1, 1, 3))
	_landline_cinematic.call("play", self, voice_id)

## 48th-call branching prompt — Answer (Ending G) or Decline (normal).
func _present_48th_choice() -> void:
	if not Game.has_method("show_choices"):
		_on_48th_answer()  # fall through to Ending G if overlay is unavailable
		return
	var prompt_text := "Call #48. 2:14 AM.\n\nA number you recognize. A voice you don't.\n\nDo you pick up?"
	var opts := [
		{
			"label": "Answer",
			"callable": Callable(self, "_on_48th_answer"),
		},
		{
			"label": "Decline",
			"callable": Callable(self, "_on_48th_decline"),
		},
	]
	Game.show_choices(prompt_text, opts)

func _on_48th_answer() -> void:
	# Answering the 48th call routes to Ending G ("47"). The cinematic
	# lives in ending_sequences.gd; we just queue the ending card with
	# the same body the secret Ending G sit-down uses so the player
	# sees the matching payoff text.
	Game.show_message("You pick up. The line is quiet. Then, all at once, 47 voices — every nephew, every uncle — say: \"Come home.\"", 4.0)
	if Game.has_method("queue_special_ending"):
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
	elif Game.has_method("queue_ending"):
		Game.queue_ending("G", "47")
	# Cinematic warm-light shift.
	var seq: Node = null
	if is_instance_valid(Game):
		seq = Game.get("_ending_sequences")
	if seq and seq.has_method("play_ending_g"):
		seq.play_ending_g()

func _on_48th_decline() -> void:
	# Declining keeps the normal Ending A/C route — the 48th call is
	# declined and the night proceeds.
	Game.show_message("You let it ring. The line goes quiet. Somewhere, a clock starts over.", 3.0)

## Called after the first-ring lullaby note is closed. Brings up the
## "Do you want to come home?" branching prompt with three options.
func _on_first_night_note_closed() -> void:
	if not Game.has_method("show_choices"):
		return
	var prompt_text := "A voice, on the line, asks:\n\nDo you want to come home?"
	var opts := [
		{
			"label": "Yes",
			"callable": Callable(self, "_on_first_night_yes"),
		},
		{
			"label": "No",
			"callable": Callable(self, "_on_first_night_no"),
		},
		{
			"label": "I'm already here",
			"callable": Callable(self, "_on_first_night_already_here"),
		},
	]
	Game.show_choices(prompt_text, opts)

func _on_first_night_yes() -> void:
	# "Yes" → Ending D pathway is enabled. The third ring will unlock the
	# front door and trigger Ending D even if the player hasn't found the
	# rest of the escape items.
	_answer_d_unlocked = true
	Game.show_message("The voice, soft: \"Good. Plate's warming.\"", 3.0)

func _on_first_night_no() -> void:
	# "No" → standard Ending C pathway. No special routing; the player
	# continues the normal run.
	Game.show_message("A click. The line goes quiet.", 2.5)

func _on_first_night_already_here() -> void:
	# Loop / fourth-wall break — the line laughs, then resets.
	Game.show_message("The line laughs — long, warm. The house shivers once, and resets.", 3.5)
	# Force the landline back to its first ring so the night "loops" a beat.
	rings_answered = 0
	_first_night_choice_done = false
	_schedule_ring()

## Trigger the 48th call (2:14 AM) — the secret Ending G beat. Called by
## the night-clock at the end of the run.
func trigger_48th_call() -> void:
	if rings_answered >= 3:
		return
	# Don't re-arm if the player has already completed the trilogy.
	enabled = true
	_48th_call_active = true
	prompt = "Answer Phone"
	Game.show_message("The phone rings once. 2:14 AM.", 4.0)
	if Game.has_method("set_landline_ring_indicator"):
		Game.call("set_landline_ring_indicator", true)
	# The 48th call only rings once — short window so the choice feels
	# urgent. After it expires, normal schedule resumes.
	get_tree().create_timer(20.0).timeout.connect(_stop_48th_call)

func _stop_48th_call() -> void:
	if enabled:
		enabled = false
		_48th_call_active = false
		if Game.has_method("set_landline_ring_indicator"):
			Game.call("set_landline_ring_indicator", false)
		Game.show_message("It stopped. You didn't pick up in time.", 2.5)

## Has the 48th-call Ending G pathway been unlocked this run?
func is_answer_d_unlocked() -> bool:
	return _answer_d_unlocked

func force_ring() -> void:
	if rings_answered >= 3:
		return
	enabled = true
	prompt = "Answer Phone"
	Game.show_message("The phone is ringing. Upstairs.", 3.0)
	if Game.has_method("set_landline_ring_indicator"):
		Game.call("set_landline_ring_indicator", true)
	get_tree().create_timer(45.0).timeout.connect(_stop_ringing)


## AR-style "past conversations" overlay — Feature 2 of MemoryOverlay.
## Triggered every time the player picks up the receiver. Three sepia
## speech bubbles pop in (one per call), each ~3s visible, then fade.
## Lines are 1997 — 30 years before the present. No audio.
func _play_landline_memory() -> void:
	var overlay_script: GDScript = load("res://scripts/visual/memory_overlay.gd")
	if overlay_script == null:
		return
	var overlay: Node = overlay_script.new()
	var host: Node = get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child(overlay)
	var anchor_pos: Vector3 = global_position + Vector3(0.0, 0.15, 0.0)
	var lines: Array = [
		"Nadeem: \"I'll be home by 7. Keep my plate warm.\"",
		"Mami: \"Don't tell your uncle I called.\"",
		"Grandma: \"He's already home. He just hasn't come in yet.\"",
	]
	if overlay.has_method("play_past_conversations"):
		overlay.call("play_past_conversations", anchor_pos, lines, "1997")
