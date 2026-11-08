extends Interactable

## A family photo lying around the house. Most are pure atmosphere (flavor text).
## ONE per run has the door code (4 digits) written on the back.
## One of them is the TRICK: it reads "OPEN SESAME" or another fake phrase.
## Door code is randomized on _ready() so each run is different.
##
## Upgrade — "Chilla's Art" delivery:
##   * On interact, the photo zooms to a fullscreen sepia overlay (a CRT-style
##     viewfinder, NOT a plain note). Player feels like they pick it up,
##     bring it close, and study it.
##   * Real-code photo: shows the code on the back, then auto-copies it to the
##     player's "memory" with a Game.show_message confirmation. The front door
##     gets the same code set on it.
##   * Trick photo (Photo4_Trick): shows the "OPEN SESAME" text, then a hard
##     but brief jumpscare (face flash) — the photo "looks back" for one beat.

@export var photo_index: int = 0  # 0..4
@export var is_trick: bool = false
@export var caption: String = "Family, summer 2003. The light is wrong in every photo in this house."

static var _shared_run_code: String = ""
var _code: String = ""
var _photo_overlay: Control = null

func _ready() -> void:
	super._ready()
	# Unified code across all photos so inspecting one doesn't invalidate another
	if _shared_run_code == "":
		_shared_run_code = "%04d" % [randi() % 10000]
	_code = _shared_run_code
	prompt = "Examine Photo"
	call_deferred("_sync_door_code")

func _sync_door_code() -> void:
	var doors := get_tree().get_nodes_in_group("front_door")
	if doors.size() > 0 and doors[0].has_method("set_door_code"):
		doors[0].set_door_code(_shared_run_code)

func interact() -> void:
	if is_trick:
		_show_trick_photo()
		return
	_show_code_photo()

# ------------------------------------------------------------------------------
# Sepia viewfinder overlay (one-shot, built on demand). The body text is the
# same as the old note copy, but visually the player is looking through a
# old polaroid up to the light.
# ------------------------------------------------------------------------------
func _build_photo_overlay(title_text: String, body_text: String, on_close: Callable) -> void:
	# Tear down any prior overlay.
	if _photo_overlay and is_instance_valid(_photo_overlay):
		_photo_overlay.queue_free()

	_photo_overlay = Control.new()
	_photo_overlay.name = "PhotoViewfinder"
	_photo_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_photo_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	Game._ui.add_child(_photo_overlay)

	# Room-darkening backdrop so it really feels like a close-up viewfinder.
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.01, 0.0, 0.92)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo_overlay.add_child(backdrop)

	# The "photo" itself: authentic weathered story artwork
	var photo := TextureRect.new()
	var tex_path := "res://assets/story_art/family_portrait.png"
	if is_trick:
		tex_path = "res://assets/story_art/creepy_child_drawing.png"
	if ResourceLoader.exists(tex_path):
		photo.texture = load(tex_path)
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.set_anchors_preset(Control.PRESET_CENTER)
	photo.offset_left = -260.0
	photo.offset_right = 260.0
	photo.offset_top = -280.0
	photo.offset_bottom = 240.0
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo_overlay.add_child(photo)

	# Soft horizontal "scanline" streaks — a few faint rects to suggest a
	# faded polaroid being held up to the light.
	for i in range(0, 16):
		var streak := ColorRect.new()
		streak.color = Color(0.18, 0.10, 0.04, 0.10 + (0.06 if (i % 2 == 0) else 0.0))
		streak.set_anchors_preset(Control.PRESET_TOP_WIDE)
		streak.offset_top = (520.0 / 16.0) * float(i)
		streak.offset_bottom = streak.offset_top + 6.0
		streak.mouse_filter = Control.MOUSE_FILTER_IGNORE
		photo.add_child(streak)

	# Vignette: dark corners.
	var vignette := ColorRect.new()
	vignette.color = Color(0.0, 0.0, 0.0, 0.6)
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo.add_child(vignette)

	# Title (caption above the photo).
	var title := Label.new()
	title.text = title_text
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 60.0
	title.offset_bottom = 100.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.95, 0.88, 0.74))
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 2)
	_photo_overlay.add_child(title)

	# Body text below the photo (the "caption / what the photo says").
	var body := Label.new()
	body.text = body_text
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 80.0
	body.offset_right = -80.0
	body.offset_top = 600.0
	body.offset_bottom = -120.0
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	body.add_theme_font_size_override("font_size", 22)
	body.add_theme_color_override("font_color", Color(0.92, 0.85, 0.72))
	body.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	body.add_theme_constant_override("shadow_offset_x", 1)
	body.add_theme_constant_override("shadow_offset_y", 1)
	_photo_overlay.add_child(body)

	# Hint label at the bottom: how to close.
	var hint := Label.new()
	hint.text = "[E] — put the photo down"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_top = -70.0
	hint.offset_bottom = -40.0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(0.7, 0.65, 0.55))
	_photo_overlay.add_child(hint)

	# Fade-in.
	_photo_overlay.modulate.a = 0.0
	var fade_in := create_tween()
	fade_in.tween_property(_photo_overlay, "modulate:a", 1.0, 0.25)

	# Hook the close callback into Game._ui unhandled input by listening on
	# the overlay itself: press [E] or [Esc] to close.
	_photo_overlay.set_meta("on_close", on_close)
	# We install a one-shot input handler on the Game autoload by polling.
	Game.set_meta("photo_close_pending", true)

func _show_code_photo() -> void:
	# Compose the body — same as before, but cite the photo_index and caption
	# so each photo feels distinct, not a copy-paste.
	var body_text := """%s

You flip it over.

In Ravi's handwriting, careful and slow, as if he copied it down from somewhere:

> %s

He used your birthday. Of course he did. %s.

He always remembered.

You put the photo in your pocket, and the number with it.""" % [caption, _code, _code]
	_show_photo("FAMILY PHOTO", body_text, _on_code_close)

func _on_code_close() -> void:
	# Auto-memorize the code and feed the front door the same code.
	var doors := get_tree().get_nodes_in_group("front_door")
	if doors.size() > 0:
		doors[0].set_door_code(_code)
	Game.show_message("Code memorized: " + _code, 4.0)

func _show_trick_photo() -> void:
	var body_text := """%s

You flip it over.

On the back, in Ravi's handwriting:

> OPEN SESAME

Smudged. Like he wrote it, then immediately regretted it.

You think: he's been doing this for a while. Drawing people in, then drawing them out. The promise. The dinner.

You put the photo down. You don't think you'll ever look at it the same way.""" % caption
	_show_photo("FAMILY PHOTO", body_text, _on_trick_close)

func _on_trick_close() -> void:
	# Brief jumpscare: a warm face-flash, no image needed — a hard warm-red
	# screen flash for 0.15s + a flash to black. Reads as "the photo looked
	# back at you".
	Game.flash_screen(Color(0.85, 0.08, 0.05), 0.9, 0.15)
	var t := get_tree().create_timer(0.15)
	t.timeout.connect(func() -> void: Game.flash_screen(Color(0, 0, 0), 1.0, 0.25))
	Game.emit_noise(global_position, 0.5)
	Game.show_message("It blinked first.", 2.0)

# ------------------------------------------------------------------------------
# Common overlay helper + close polling. The overlay lives as a meta on Game so
# it survives across frames without us wiring up a custom input node.
# ------------------------------------------------------------------------------
func _show_photo(title_text: String, body_text: String, on_close: Callable) -> void:
	_build_photo_overlay(title_text, body_text, on_close)
	# Start the close-polling helper on the Game autoload (it's an autoload,
	# so its _process will pick up the meta flag and close the overlay).
	_install_close_poller()
	# First-moments: fire the "first time looking at a photo" cinematic
	# so the viewfinder has that slow zoom-in feel for the very first photo.
	if Game and Game.has_method("get_first_moments"):
		var fm = Game.call("get_first_moments")
		if fm and fm.has_method("notify_photo_examined"):
			fm.call("notify_photo_examined", self)

func _install_close_poller() -> void:
	# We poll Game._unhandled_input by adding a tiny hook. The simplest way is
	# to use a Timer that polls each frame until the meta flag is cleared.
	# Guard: only one poll alive at a time so re-interacting doesn't spawn
	# multiple pollers that fight over the same overlay.
	if _close_poll and is_instance_valid(_close_poll):
		return
	var poll := Timer.new()
	poll.wait_time = 0.05
	poll.one_shot = false
	poll.autostart = true
	poll.timeout.connect(_poll_close.bind(poll))
	Game.add_child(poll)
	_close_poll = poll

var _close_poll: Timer = null

func _poll_close(poll: Timer) -> void:
	# Stop polling when the overlay is gone or the meta flag is cleared.
	if _photo_overlay == null or not is_instance_valid(_photo_overlay):
		poll.queue_free()
		if poll == _close_poll:
			_close_poll = null
		Game.set_meta("photo_close_pending", false)
		return
	if not Game.has_meta("photo_close_pending") or not Game.get_meta("photo_close_pending", false):
		poll.queue_free()
		if poll == _close_poll:
			_close_poll = null
		_photo_overlay.queue_free()
		_photo_overlay = null
		return
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_cancel"):
		var on_close: Callable = _photo_overlay.get_meta("on_close", Callable())
		Game.set_meta("photo_close_pending", false)
		poll.queue_free()
		if poll == _close_poll:
			_close_poll = null
		# Fade out
		var t := create_tween()
		t.tween_property(_photo_overlay, "modulate:a", 0.0, 0.2)
		t.tween_callback(func() -> void:
			if _photo_overlay and is_instance_valid(_photo_overlay):
				_photo_overlay.queue_free()
			_photo_overlay = null
		)
		if on_close.is_valid():
			on_close.call()
