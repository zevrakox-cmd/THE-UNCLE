extends Interactable

## The "knocking door" fake scare from the story bible.
## After Act 3, if you idle 60s near any door, the Guest says:
## "You left the door open, Aarav."
## Then 3 knocks. If the player opens the door: instant jumpscare.
## Notes already warn them not to.
##
## Upgrade — "Chilla's Art" delivery:
##   * Act 3: 3 knocks + the warning line (basic, exists).
##   * Act 4: knocks + the door handle *physically turns* (we rotate the
##     body a few degrees back-and-forth, simulating a hand testing it
##     from the other side). If the player opens → jumpscare (exists).
##   * If the player ignores Act 4 (walks away mid-sequence): after the
##     3rd knock sequence ends, the door *silently unlocks itself* and
##     a soft Game.show_message hints at it ("The door feels different,
##     somehow. Lighter."). The player can discover later by interact().
##
## We don't own the door model (no separate door node); we use the
## StaticBody3D itself as the rotating mesh stand-in. The "handle turn"
## is a small rotation on the body axis — players feel it as motion.

var _used: bool = false
var _idle_timer: float = 0.0
var _knocking_active: bool = false
var _auto_unlocked: bool = false
var _sequence_count: int = 0  # how many knock sequences have played this run
# How close the player has to be + how long they need to idle before the
# knocking sequence fires.
const IDLE_TRIGGER_DIST := 4.0
const IDLE_TRIGGER_SEC := 60.0
# Knock cadence (seconds between each knock) — Act 3 vs Act 4 timings.
const ACT3_KNOCK1_DELAY := 3.5
const ACT3_KNOCK2_DELAY := 4.7
const ACT3_KNOCK3_DELAY := 5.9
const ACT3_RESET_DELAY := 7.0
const ACT3_KNOCK_LOUDNESS := 0.5
const ACT4_KNOCK1_DELAY := 3.2
const ACT4_KNOCK2_DELAY := 4.4
const ACT4_KNOCK3_DELAY := 5.6
const ACT4_AFTER_DELAY := 7.5
const ACT4_KNOCK_LOUDNESS := 0.7
# Handle jiggle: degrees of rotation in each direction, per-phase duration.
const HANDLE_TURN_DEG := 3.0
const HANDLE_TURN_OUT_S := 0.18
const HANDLE_TURN_BACK_S := 0.22

func _ready() -> void:
	super._ready()
	prompt = ""
	enabled = false

func _process(delta: float) -> void:
	if not Game.player:
		return
	var dist := global_position.distance_to(Game.player.global_position)
	if Night.phase < Night.Phase.ACT_3:
		_idle_timer = 0.0
		return
	if dist < IDLE_TRIGGER_DIST:
		_idle_timer += delta
		if _idle_timer > IDLE_TRIGGER_SEC and not _knocking_active:
			_trigger_knocking()
	else:
		_idle_timer = 0.0
		if _knocking_active:
			# Player walked away mid-sequence — drop back to idle.
			_knocking_active = false
			prompt = ""
			enabled = false

func _trigger_knocking() -> void:
	_knocking_active = true
	prompt = "Front Door"
	enabled = true
	_sequence_count += 1
	# Cutscenes: notify the orchestrator that the FIRST knock sequence has
	# just started so it can run the slow camera pan beat.
	if Game and Game.has_method("get_cutscenes"):
		var cs: Node = Game.call("get_cutscenes")
		if cs != null and cs.has_method("notify_first_knock"):
			cs.call("notify_first_knock", self)
	if Night.phase >= Night.Phase.ACT_4:
		Game.show_message("You left the door open, Aarav.", 3.0)
		Game.emit_noise(global_position, ACT4_KNOCK_LOUDNESS)
		_act_4_knock_sequence()
	else:
		Game.show_message("You left the door open, Aarav.", 3.0)
		# Three knocks via show_message chains
		var t1 := get_tree().create_timer(ACT3_KNOCK1_DELAY)
		t1.timeout.connect(func(): Game.show_message("*knock*", 1.0))
		var t2 := get_tree().create_timer(ACT3_KNOCK2_DELAY)
		t2.timeout.connect(func(): Game.show_message("*knock*", 1.0))
		var t3 := get_tree().create_timer(ACT3_KNOCK3_DELAY)
		t3.timeout.connect(func(): Game.show_message("*knock knock*", 1.5))
		Game.emit_noise(global_position, ACT3_KNOCK_LOUDNESS)
		# After the act-3 sequence ends naturally, allow another sequence to
		# trigger later (player can idle again).
		var t_reset := get_tree().create_timer(ACT3_RESET_DELAY)
		t_reset.timeout.connect(func() -> void: _knocking_active = false)

func _act_4_knock_sequence() -> void:
	# Three knocks, but the *third* one comes with the handle turn — a quick
	# rotation tween on the door body, simulating a hand testing it from
	# the outside. If the player opens during/after this, jumpscare. If the
	# player walks away, the door auto-unlocks silently.
	var t1 := get_tree().create_timer(ACT4_KNOCK1_DELAY)
	t1.timeout.connect(func(): Game.show_message("*knock*", 1.0))
	var t2 := get_tree().create_timer(ACT4_KNOCK2_DELAY)
	t2.timeout.connect(func(): Game.show_message("*knock*", 1.0))
	# Third knock: handle turn.
	var t3 := get_tree().create_timer(ACT4_KNOCK3_DELAY)
	t3.timeout.connect(func() -> void:
		Game.show_message("*knock knock*", 1.5)
		_animate_handle_turn()
	)
	# If the player is still nearby when the sequence ends and hasn't opened,
	# they get a soft "door feels different" hint. If they've walked away,
	# the door silently unlocks for discovery later.
	var t_after := get_tree().create_timer(ACT4_AFTER_DELAY)
	t_after.timeout.connect(_after_act_4_sequence)

func _animate_handle_turn() -> void:
	# Rotate the body back and forth a few degrees — the "handle jiggle".
	var tw := create_tween()
	tw.tween_property(self, "rotation:z", deg_to_rad(HANDLE_TURN_DEG), HANDLE_TURN_OUT_S)
	tw.tween_property(self, "rotation:z", deg_to_rad(-HANDLE_TURN_DEG), HANDLE_TURN_BACK_S)
	tw.tween_property(self, "rotation:z", 0.0, HANDLE_TURN_OUT_S)
	# Tiny noise pulse — the Guest is touching the door from the other side.
	Game.emit_noise(global_position, ACT4_KNOCK_LOUDNESS)

func _after_act_4_sequence() -> void:
	_knocking_active = false
	if _auto_unlocked:
		return
	if not Game.player:
		return
	var still_close := global_position.distance_to(Game.player.global_position) < IDLE_TRIGGER_DIST
	if still_close:
		Game.show_message("The handle twitched. You step back.", 2.5)
	else:
		# Player walked away. Silently unlock the door for later discovery
		# WITHOUT triggering Ending D. We use a dedicated "soft_unlock" call so
		# the front door becomes openable but stays in the "chain/cutters/code"
		# pathway — not the bright forgiveness ending.
		_auto_unlocked = true
		Game.show_message("The door feels different, somehow. Lighter.", 3.0)
		prompt = "Open Door (unlocked?)"
		var fd := get_tree().get_first_node_in_group("front_door")
		if fd and fd.has_method("soft_unlock"):
			fd.call("soft_unlock")

func interact() -> void:
	# If the door has auto-unlocked (Ending D hook), and the front_door is in
	# the unlock state, this object itself just becomes a regular door —
	# open it, get the Ending D scene via front_door.
	if _auto_unlocked:
		Game.show_message("You turn the handle. It opens.", 2.5)
		# Reuse the front_door's ending D flow if the player presses through.
		var fd := get_tree().get_first_node_in_group("front_door")
		if fd and fd.has_method("interact"):
			fd.interact()
		return
	if not _knocking_active:
		# Normal door behavior
		Game.show_message("It's just a door.", 2.0)
		return
	if _used:
		return
	_used = true
	# Instant jumpscare - the warnings were real
	Game.flash_screen(Color(0.9, 0, 0), 1.0, 0.2)
	Game.open_note(".", """The door opens.

There is a face.

There is no face.

There is a room you've never seen in this house. It is large. It is dark. The dinner table is in the middle of it. Two chairs. Two plates.

Someone is sitting in the other chair.

You do not see their face. You will never see their face.

But they are humming.

The door slams shut by itself.

You do not open it again.""")
	# Lose a random inventory item
	if Game.inventory.size() > 0:
		var i: int = randi() % Game.inventory.size()
		var lost: String = Game.inventory[i]
		Game.inventory.remove_at(i)
		Game.show_message("The " + lost + " is gone from your hands.", 3.0)
