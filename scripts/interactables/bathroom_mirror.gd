extends Interactable

## The bathroom mirror. The classic Chilla's Art reflection-lag jumpscare.
## Press E to look -> the reflection lags by 0.4s -> reveals a face behind you
## that isn't in the room. Played only ONCE per game.
##
## Upgrade — "Chilla's Art" delivery (3-stage scare):
##   * First use: full scare (the reflection-lag + bathtub reveal).
##   * Second use: the mirror is normal — but the fluorescent light *flickers*
##     faster and a faint whispered message appears.
##   * Third use: the mirror is normal — but the *reflection smiles* (just a
##     text stinger; you don't get to see it, the player only learns about it
##     from the on-screen message).
##
## The "fluorescent flicker" is simulated by repeated screen-flash calls with
# a thin ColorRect overlay managed here. The mirror overlay itself is a
# fullscreen sepia-tinted viewfinder with the reflection text, so each look
## feels like leaning in close.

const FIRST_LOOK_TEXT := """You lean in. The fluorescent light above the sink is the only light in the house that still works properly.

For a moment, you just look at yourself. Tired. Thirty years older than you remember, somehow.

Then you notice.

Your reflection is half a second behind.

It blinks. You don't.

You lean back. Your reflection doesn't.

Behind you, in the reflection, standing in the bathtub — a tall shape. Wearing a stained undershirt. Looking directly at the mirror. At you.

You spin around.

The bathroom is empty.

When you turn back, the mirror is fine. The reflection is normal. There is no one in the tub.

But the fluorescent light has started to flicker.

And somewhere, in another part of the house, the humming is closer."""

const SECOND_LOOK_TEXT := """You look again.

The mirror is fine. The reflection matches you perfectly — for once.

But the fluorescent light above the sink is flickering faster. Almost in time with your breathing.

You try to ignore it.

A whisper, from the direction of the bathtub:

'you've been here before, Aarav.'

You didn't hear it.

Did you?"""

const THIRD_LOOK_TEXT := """You look one last time.

The mirror is fine. The reflection matches you.

You are about to step back when the message appears, in your own reflection's handwriting, at the bottom of the glass:

i smiled first.

You didn't smile.

Your reflection did."""

var _uses: int = 0
var _mirror_overlay: Control = null
var _flicker_overlay: ColorRect = null
var _flicker_tween: Tween = null
var _close_poll: Timer = null
# Mirror-glass layout. Centralised so the visuals can be tweaked without
# digging through half a dozen setters.
const MIRROR_HALF_WIDTH := 380.0
const MIRROR_HALF_HEIGHT := 300.0
const STREAK_COUNT := 8
const STREAK_SPAN := 600.0
const STREAK_TOP_OFFSET := 30.0
const STREAK_HEIGHT := 18.0
# Polling cadence for the mirror close-detection (also used by the photo overlay).
const CLOSE_POLL_INTERVAL := 0.05

## Sets the default interact prompt to "Look in Mirror".
func _ready() -> void:
	super._ready()
	prompt = "Look in Mirror"

## Triggers the appropriate 3-stage mirror scare depending on the use count.
func interact() -> void:
	_build_mirror_overlay()
	_uses += 1
	match _uses:
		1:
			_show_first_look()
		2:
			_show_second_look()
		_:
			_show_third_look()

func _build_mirror_overlay() -> void:
	if _mirror_overlay != null and is_instance_valid(_mirror_overlay):
		return
	_mirror_overlay = Control.new()
	_mirror_overlay.name = "MirrorView"
	_mirror_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mirror_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	Game._ui.add_child(_mirror_overlay)

	# Room darkening — the player is in front of the mirror with the
	# fluorescent the only light.
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.0, 0.0, 0.0, 0.7)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mirror_overlay.add_child(backdrop)

	# Mirror glass — a cool blue-gray with a vignette.
	var glass := ColorRect.new()
	glass.color = Color(0.18, 0.22, 0.28, 0.92)
	glass.set_anchors_preset(Control.PRESET_CENTER)
	glass.offset_left = -MIRROR_HALF_WIDTH
	glass.offset_right = MIRROR_HALF_WIDTH
	glass.offset_top = -MIRROR_HALF_HEIGHT
	glass.offset_bottom = MIRROR_HALF_HEIGHT
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mirror_overlay.add_child(glass)

	# Faint "condensation" streaks — a few horizontal semi-transparent rects.
	for i in range(0, STREAK_COUNT):
		var streak := ColorRect.new()
		streak.color = Color(0.85, 0.88, 0.92, 0.05)
		streak.set_anchors_preset(Control.PRESET_TOP_WIDE)
		streak.offset_top = (STREAK_SPAN / float(STREAK_COUNT)) * float(i) + STREAK_TOP_OFFSET
		streak.offset_bottom = streak.offset_top + STREAK_HEIGHT
		streak.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glass.add_child(streak)

	# Mirror title (top of glass).
	var title := Label.new()
	title.name = "Title"
	title.text = "THE MIRROR"
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 16.0
	title.offset_bottom = 44.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.85, 0.92, 0.95))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.add_child(title)

	# Mirror body text.
	var body := Label.new()
	body.name = "Body"
	body.text = ""
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 28.0
	body.offset_right = -28.0
	body.offset_top = 60.0
	body.offset_bottom = -56.0
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	body.add_theme_font_size_override("font_size", 16)
	body.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96))
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.add_child(body)

	# Hint label at the bottom.
	var hint := Label.new()
	hint.text = "[E] — look away"
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_top = -38.0
	hint.offset_bottom = -14.0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.55, 0.62, 0.65))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.add_child(hint)

	# Flicker overlay — a thin rect that we'll pulse on/off for the
	# fluorescent flicker effect (second use).
	_flicker_overlay = ColorRect.new()
	_flicker_overlay.color = Color(0.92, 0.96, 1.0, 0.0)
	_flicker_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flicker_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mirror_overlay.add_child(_flicker_overlay)

	# Close poller.
	_install_close_poller()

## Freeze or unfreeze the player while the mirror overlay is up. Uses a
## dedicated flag on Game so it doesn't accidentally trigger the note / ending
## flow when `_note_open` would route through `_finish_note_close()`.
func _lock_player(frozen: bool) -> void:
	if Game:
		Game._mirror_open = frozen

func _set_mirror_text(text: String) -> void:
	if _mirror_overlay == null:
		return
	var title := _mirror_overlay.find_child("Title", true, false) as Label
	var body := _mirror_overlay.find_child("Body", true, false) as Label
	if title:
		title.text = "THE MIRROR"
	if body:
		body.text = text

func _show_first_look() -> void:
	_mirror_overlay.visible = true
	_set_mirror_text(FIRST_LOOK_TEXT)
	_lock_player(true)
	# The classic hard cut: flash the mirror overlay briefly to white-blue,
	# then back. The "behind-you reveal" reads as a sudden palette swap.
	Game.flash_screen(Color(0.85, 0.92, 1.0), 0.6, 0.18)
	Game.emit_noise(global_position, 0.6)
	# After the flash, the mirror overlay stays visible (the body text reads
	# the moment of recognition). The player has to look away.
	# Move Guest near the player briefly so the scare has a real follow-up.
	var timer := get_tree().create_timer(0.5)
	timer.timeout.connect(_after_mirror)
	prompt = "Mirror (look again?)"

func _show_second_look() -> void:
	_mirror_overlay.visible = true
	_set_mirror_text(SECOND_LOOK_TEXT)
	_lock_player(true)
	# Fluorescent flicker: a fast alpha pulse on the flicker overlay for 3s.
	_start_flicker(3.0, 0.18)
	# Whisper message pop-up.
	Game.show_message("Whisper from the bathtub: 'you've been here before, Aarav.'", 3.0)
	prompt = "Mirror (look again?)"

func _show_third_look() -> void:
	_mirror_overlay.visible = true
	_set_mirror_text(THIRD_LOOK_TEXT)
	_lock_player(true)
	# No scare — but a single hard beat: a quick flash to white, then to
	# black, to imply the reflection *did* move. The text reveals it.
	Game.flash_screen(Color(0.95, 0.95, 1.0), 0.9, 0.08)
	var t := get_tree().create_timer(0.12)
	t.timeout.connect(func() -> void: Game.flash_screen(Color(0, 0, 0), 1.0, 0.25))
	Game.show_message("Your reflection smiled. You didn't.", 3.0)
	prompt = "Mirror"

func _start_flicker(duration: float, max_alpha: float) -> void:
	if _flicker_overlay == null:
		return
	if _flicker_tween and _flicker_tween.is_valid():
		_flicker_tween.kill()
	_flicker_tween = create_tween()
	_flicker_tween.set_loops(int(duration / 0.12) + 1)
	# 0.06s on (max_alpha), 0.06s off — fast strobe.
	for i in range(int(duration / 0.12) + 1):
		_flicker_tween.tween_property(_flicker_overlay, "color:a", max_alpha, 0.04)
		_flicker_tween.tween_property(_flicker_overlay, "color:a", 0.0, 0.04)
	# Reset at end.
	_flicker_tween.tween_property(_flicker_overlay, "color:a", 0.0, 0.05)

func _after_mirror() -> void:
	# Same follow-up as before: park the Guest behind the player briefly.
	var guest := get_tree().get_first_node_in_group("guest")
	if guest and Game.player:
		var p: Node3D = Game.player
		var behind := -p.global_transform.basis.z
		guest.global_position = p.global_position + behind * 3.0
		guest.state = 0  # DORMANT
		guest.set_physics_process(false)
		var t := get_tree().create_timer(4.0)
		t.timeout.connect(_re_enable_guest.bind(guest))

func _re_enable_guest(guest: Node) -> void:
	if is_instance_valid(guest):
		guest.set_physics_process(true)

# ------------------------------------------------------------------------------
# Close poller — same trick as the photo overlay.
# ------------------------------------------------------------------------------
func _install_close_poller() -> void:
	# Guard: only one poll alive per mirror at a time. Re-interacting while
	# the previous overlay is still up shouldn't spawn a second poll that
	# could double-free the overlay or call _lock_player(false) twice.
	if _close_poll and is_instance_valid(_close_poll):
		return
	var poll := Timer.new()
	poll.wait_time = CLOSE_POLL_INTERVAL
	poll.one_shot = false
	poll.autostart = true
	poll.timeout.connect(_poll_close.bind(poll))
	Game.add_child(poll)
	_close_poll = poll

func _poll_close(poll: Timer) -> void:
	if _mirror_overlay == null or not is_instance_valid(_mirror_overlay):
		poll.queue_free()
		if poll == _close_poll:
			_close_poll = null
		return
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_cancel"):
		poll.queue_free()
		if poll == _close_poll:
			_close_poll = null
		# Fade out
		var t := create_tween()
		t.tween_property(_mirror_overlay, "modulate:a", 0.0, 0.2)
		t.tween_callback(func() -> void:
			if _mirror_overlay and is_instance_valid(_mirror_overlay):
				_mirror_overlay.visible = false
				_mirror_overlay.modulate.a = 1.0
			if _flicker_tween and _flicker_tween.is_valid():
				_flicker_tween.kill()
			_lock_player(false)
		)
		# Belt-and-braces: ensure no straggler poll survives past the fade so
		# the Game tree doesn't accumulate Timer nodes on every re-look.
		if _close_poll and is_instance_valid(_close_poll):
			_close_poll.queue_free()
			_close_poll = null
