extends Node
const I18N := preload("res://scripts/systems/i18n.gd")

## DreamSequences — long-idle dream vignettes.
##
## The player is staring at the house, not moving, not looking at anything,
## not interacting. After 2 minutes of that, the house remembers them.
##
## Three dreams rotate (no-repeat until the cycle resets):
##   1. MEMORY_1 — dining room, plates steaming, Uncle Nadeem's chair is empty.
##                 Voice: "Sit down."
##   2. MEMORY_2 — outside the house, the yard is bright, the house dark.
##                 A kid-version of Arham walks toward the door.
##   3. MEMORY_3 — basement. The Guest sits in a chair, humming.
##                 Arham sits across from him. They share silence.
##
## Each dream is 15 seconds: ~2s fade-in, ~11s hold, ~2s fade-out.
## Each has its own procedural audio bed (no shared loop) so the dream
## soundscape never feels like stock ambience.
##
## Lifecycle:
##   * Spawned by Game._ready() as a child of Game, so it inherits the
##     PROCESS_MODE_ALWAYS flag Game sets on itself.
##   * Game.feed_input_event() resets the idle timer whenever the player
##     presses a key or moves the mouse meaningfully.
##   * Game.is_dream_active() lets other systems suppress their own
##     overlays while a dream is on-screen.

# --- Tunables ----------------------------------------------------------------

const IDLE_THRESHOLD_SEC := 120.0     # 2 minutes idle before dreaming
const DREAM_HOLD_SEC     := 11.0     # fully-visible hold (between fades)
const DREAM_FADE_SEC     := 2.0      # in & out
const DREAM_TOTAL_SEC    := DREAM_FADE_SEC + DREAM_HOLD_SEC + DREAM_FADE_SEC
const VOICE_LINE_DELAY   := 4.0      # seconds into the hold when voice plays

# Audio assets live under res://assets/audio/voice/ (same folder the
# ending_sequences.gd uses, so the directory already exists at runtime).
const VOICE_DIR       := "res://assets/audio/voice/"
const DREAM_BED_1     := VOICE_DIR + "dream1_dining_bed.tres"
const DREAM_BED_2     := VOICE_DIR + "dream2_yard_bed.tres"
const DREAM_BED_3     := VOICE_DIR + "dream3_basement_bed.tres"
const DREAM_VOICE_1   := VOICE_DIR + "dream1_sit_down.tres"
const DREAM_VOICE_2   := VOICE_DIR + "dream2_voice.tres"   # unused but reserved
const DREAM_VOICE_3   := VOICE_DIR + "dream3_hum.tres"

# Layer index for the dream CanvasLayer — sits above the gameplay HUD but
# below the ending-card layer so an ending can still come up.
const DREAM_LAYER := 92

# --- Dream definitions -------------------------------------------------------
# Each dream is a Dictionary describing visuals + audio bed. We avoid shared
# assets so the soundscape shifts between dreams.

const DREAMS: Array = [
	{
		"id": "memory_dining",
		"title": "MEMORY",
		"caption": "The dining room. Plates are steaming.\nUncle Nadeem's chair is empty.",
		"voice_line": "Sit down.",
		"voice_path": DREAM_VOICE_1,
		"bed_path": DREAM_BED_1,
		# A warm sepia tint with a slight vignette around the edges.
		"tint": Color(0.95, 0.78, 0.55, 0.34),
		# A single short vertical pip on each side mimics the dining-room
		# doorframe pulling in toward the centre of the screen.
		"shape": "frame",
	},
	{
		"id": "memory_yard",
		"title": "MEMORY",
		"caption": "Outside. The yard is bright.\nThe house is dark.",
		"voice_line": "",
		"voice_path": DREAM_VOICE_2,
		"bed_path": DREAM_BED_2,
		# Cold blue-grey. The screen reads as "outside at noon" but the
		# house stays black because the tint darkens the lower third.
		"tint": Color(0.55, 0.7, 0.9, 0.28),
		"shape": "horizon",
	},
	{
		"id": "memory_basement",
		"title": "MEMORY",
		"caption": "The basement. The Guest is sitting across from you.\nYou sit. No one speaks.",
		"voice_line": "",
		"voice_path": DREAM_VOICE_3,
		"bed_path": DREAM_BED_3,
		# Cool, near-black with a single warm pinprick at the centre —
		# the feeling of "two figures, one lamp between them".
		"tint": Color(0.18, 0.22, 0.32, 0.55),
		"shape": "lamp",
	},
]

# --- Runtime state -----------------------------------------------------------

var _idle_clock: float = 0.0          # seconds since the player last moved
var _dream_index: int = 0             # next dream to fire (rotates)
var _dream_active: bool = false
var _active_player: AudioStreamPlayer = null
var _active_bed_player: AudioStreamPlayer = null
var _dream_root: CanvasLayer = null

# Saved so a fresh idle threshold restart feels right after a dream ends.
var _post_dream_grace: float = 0.0    # seconds remaining where we DON'T retrigger

# Public API ------------------------------------------------------------------

## Reset the idle clock. Called by Game whenever the player presses a key or
## moves the mouse. We also swallow input while a dream is on-screen so the
## player can't accidentally skip a beat by leaning on the keyboard.
func feed_input_event() -> void:
	_idle_clock = 0.0

## True while a dream is on-screen. Game uses this to suppress notes,
        ## prompts, jump-scares, etc. so the dream gets a clean hold.
func is_dream_active() -> bool:
	return _dream_active

## Force-clear the idle timer (used at the start of a new run so the
## player isn't punished for the prior run's idle).
func reset_run() -> void:
	_idle_clock = 0.0
	_post_dream_grace = 0.0
	_dream_index = 0
	_stop_active_dream()

# --- _process ----------------------------------------------------------------

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Build a CanvasLayer host now so the first dream doesn't have to
	# construct one mid-tween.
	_dream_root = CanvasLayer.new()
	_dream_root.name = "DreamRoot"
	_dream_root.layer = DREAM_LAYER
	add_child(_dream_root)

func _process(delta: float) -> void:
	if not is_instance_valid(Game.player) or get_tree().get_first_node_in_group("story_director") != null:
		_idle_clock = 0.0
		return
	# While a dream is running, the tween chain drives its own timing.
	# We just hold the idle clock at zero so the next trigger waits until
	# the dream has ended + the post-grace window has elapsed.
	if _dream_active:
		_idle_clock = 0.0
		if _post_dream_grace > 0.0:
			_post_dream_grace = maxf(0.0, _post_dream_grace - delta)
		return

	# If a dream just ended, swallow idle accumulation during the grace
	# window so a dream can't fire back-to-back.
	if _post_dream_grace > 0.0:
		_post_dream_grace = maxf(0.0, _post_dream_grace - delta)
		_idle_clock = 0.0
		return

	# Don't dream while a UI overlay is open — the note / keypad / mirror
		# has the player's attention.
	if Game and Game.has_method("is_ui_open") and Game.is_ui_open():
		_idle_clock = 0.0
		return

	# Don't dream in the morning — Ending A already plays the dawn.
	if _is_morning_phase():
		return

	_idle_clock += delta
	if _idle_clock >= IDLE_THRESHOLD_SEC:
		_fire_next_dream()
		# Reset so we don't try to fire every frame; _fire_next_dream sets
		# the grace window so the next dream won't fire immediately.
		_idle_clock = 0.0

# --- Dream firing ------------------------------------------------------------

func _fire_next_dream() -> void:
	if _dream_active:
		return
	var dream: Dictionary = DREAMS[_dream_index % DREAMS.size()]
	_dream_index += 1
	_play_dream(dream)

func _play_dream(dream: Dictionary) -> void:
	_dream_active = true

	# Build the visual stack on the persistent CanvasLayer.
	var container := Control.new()
	container.name = "Dream_" + String(dream.get("id", "memory"))
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.modulate.a = 0.0
	_dream_root.add_child(container)

	# 1. Tint layer (full rect).
	var tint := ColorRect.new()
	tint.name = "DreamTint"
	tint.color = Color(
		float(dream.get("tint", Color(0.0, 0.0, 0.0, 0.3)).r),
		float(dream.get("tint", Color(0.0, 0.0, 0.0, 0.3)).g),
		float(dream.get("tint", Color(0.0, 0.0, 0.0, 0.3)).b),
		1.0)
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_child(tint)

	# 2. Shape layer — depends on dream type. The shape is a small
	#    silhouette/composition overlay that visualises the memory.
	var shape_root := Control.new()
	shape_root.name = "DreamShape"
	shape_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	shape_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_child(shape_root)
	_build_dream_shape(shape_root, String(dream.get("shape", "frame")))

	# 3. Caption block — TITLE + caption text, fades in mid-dream.
	var caption_block := _build_caption_block(dream)
	container.add_child(caption_block)

	# 4. Vignette — soft black corners so the dream reads as a "memory".
	var vignette := TextureRect.new()
	vignette.name = "DreamVignette"
	vignette.modulate = Color(0, 0, 0, 0.6)
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Radial fade from transparent centre to opaque corners. We build a
	# small GradientTexture2D and assign it as the rect's texture so the
	# alpha isn't a flat value across the whole screen.
	var grad := Gradient.new()
	grad.add_point(0.0, Color(1, 1, 1, 0))
	grad.add_point(0.6, Color(1, 1, 1, 0.05))
	grad.add_point(1.0, Color(1, 1, 1, 1))
	var grad_tex := GradientTexture2D.new()
	grad_tex.fill = GradientTexture2D.FILL_RADIAL
	grad_tex.fill_from = Vector2(0.5, 0.5)
	grad_tex.fill_to = Vector2(0.5, 0.5)
	grad_tex.gradient = grad
	vignette.texture = grad_tex
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	container.add_child(vignette)

	# --- Fade in -------------------------------------------------------
	var t := create_tween()
	t.tween_property(container, "modulate:a", 1.0, DREAM_FADE_SEC)
	# --- Hold (caption + voice) ----------------------------------------
	t.tween_interval(DREAM_HOLD_SEC)
	t.parallel().tween_callback(_play_dream_voice.bind(dream))
	t.parallel().tween_callback(_play_dream_bed.bind(dream))
	# Caption fades in at the start of the hold and fades out near the end.
	t.parallel().tween_property(caption_block, "modulate:a", 1.0, 1.5).set_delay(0.4)
	t.parallel().tween_property(caption_block, "modulate:a", 0.0, 1.0).set_delay(
		DREAM_HOLD_SEC - 1.5)
	# --- Fade out ------------------------------------------------------
	t.tween_property(container, "modulate:a", 0.0, DREAM_FADE_SEC)
	t.tween_callback(_on_dream_finished.bind(container))

func _on_dream_finished(container: Node) -> void:
	# Stop audio and free the visual stack. Order matters — we kill the
	# stream players BEFORE queue_free so the audio doesn't keep playing
	# while the container is being torn down.
	_stop_active_dream()
	if is_instance_valid(container):
		container.queue_free()
	_dream_active = false
	# Give a small grace window before the next dream can fire so we don't
	# pile up three in a row.
	_post_dream_grace = 30.0
	# Reset idle clock too — the next dream only triggers after another
	# long idle.
	_idle_clock = 0.0

# --- Visuals -----------------------------------------------------------------

func _build_caption_block(dream: Dictionary) -> Control:
	var block := Control.new()
	block.name = "DreamCaption"
	block.set_anchors_preset(Control.PRESET_CENTER)
	block.offset_top = -90.0
	block.offset_bottom = 90.0
	block.offset_left = -340.0
	block.offset_right = 340.0
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.modulate.a = 0.0

	# Title — small caps, dim, like a memory caption header.
	var title := Label.new()
	title.name = "Title"
	title.text = I18N.t(String(dream.get("title", "MEMORY")))
	I18N.style_text(title, I18N.ui_lang(), title.get_theme_font_size("font_size"))
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(0.85, 0.78, 0.65, 0.75))
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 2)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 0.0
	title.offset_bottom = 24.0
	block.add_child(title)

	# Caption body.
	var caption := Label.new()
	caption.name = "Caption"
	caption.text = String(dream.get("caption", ""))
	caption.add_theme_font_size_override("font_size", 26)
	caption.add_theme_color_override("font_color", Color(0.95, 0.88, 0.78, 0.95))
	caption.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	caption.add_theme_constant_override("shadow_offset_x", 2)
	caption.add_theme_constant_override("shadow_offset_y", 2)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.set_anchors_preset(Control.PRESET_TOP_WIDE)
	caption.offset_top = 30.0
	caption.offset_bottom = 120.0
	block.add_child(caption)

	# Voice line — sits below the caption, fades in later.
	var voice_text: String = String(dream.get("voice_line", ""))
	if voice_text != "":
		var voice_label := Label.new()
		voice_label.name = "Voice"
		voice_label.text = "\u201C" + voice_text + "\u201D"
		voice_label.add_theme_font_size_override("font_size", 32)
		voice_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.78, 1.0))
		voice_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
		voice_label.add_theme_constant_override("shadow_offset_x", 2)
		voice_label.add_theme_constant_override("shadow_offset_y", 2)
		voice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		voice_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
		voice_label.offset_top = 140.0
		voice_label.offset_bottom = 200.0
		voice_label.modulate.a = 0.0
		block.add_child(voice_label)
		# Fade the voice in 4s into the dream.
		var vt := get_tree().create_timer(DREAM_FADE_SEC + VOICE_LINE_DELAY)
		vt.timeout.connect(func() -> void:
			if is_instance_valid(voice_label):
				var fade := create_tween()
				fade.tween_property(voice_label, "modulate:a", 1.0, 1.0))
	return block

## Build the dream's "shape" — a simple silhouette/composition cue that hints
## at the memory without needing real 3D assets. We use dark ColorRects
## against the tint so the player sees:
##   * "frame"  — dining-room doorframe (two vertical bars + a horizontal top)
##   * "horizon" — a black band across the lower 40% of the screen (the dark house)
##   * "lamp"   — a single warm point in the centre (the lamp between two figures)
func _build_dream_shape(root: Control, shape: String) -> void:
	var shape_color := Color(0, 0, 0, 0.55)
	var vp := get_viewport().get_visible_rect().size
	match shape:
		"frame":
			# Two vertical doorframes left/right, slight perspective.
			var bar_w := 60.0
			var bar_h := vp.y * 0.85
			var left_bar := ColorRect.new()
			left_bar.color = shape_color
			left_bar.position = Vector2(0.0, vp.y * 0.075)
			left_bar.size = Vector2(bar_w, bar_h)
			left_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(left_bar)
			var right_bar := ColorRect.new()
			right_bar.color = shape_color
			right_bar.position = Vector2(vp.x - bar_w, vp.y * 0.075)
			right_bar.size = Vector2(bar_w, bar_h)
			right_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(right_bar)
			# Top header.
			var top_bar := ColorRect.new()
			top_bar.color = shape_color
			top_bar.position = Vector2(0.0, 0.0)
			top_bar.size = Vector2(vp.x, 30.0)
			top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(top_bar)
			# Steam wisps — three short pale vertical streaks rising from
			# the lower-centre "table".
			for i in 3:
				var steam := ColorRect.new()
				steam.color = Color(1.0, 0.95, 0.85, 0.12)
				var sx: float = vp.x * (0.42 + 0.08 * float(i))
				steam.position = Vector2(sx, vp.y * 0.7)
				steam.size = Vector2(14.0, 60.0)
				steam.mouse_filter = Control.MOUSE_FILTER_IGNORE
				root.add_child(steam)
		"horizon":
			# Dark band across the lower 40% — the dark house against the
			# bright yard.
			var dark_band := ColorRect.new()
			dark_band.color = Color(0.02, 0.02, 0.04, 0.92)
			dark_band.position = Vector2(0.0, vp.y * 0.6)
			dark_band.size = Vector2(vp.x, vp.y * 0.4)
			dark_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(dark_band)
			# Tiny silhouette of a kid (head + body) about a third of the
			# way in from the left, walking toward the door.
			var sil_color := Color(0.05, 0.05, 0.07, 0.95)
			var body := ColorRect.new()
			body.color = sil_color
			body.position = Vector2(vp.x * 0.32, vp.y * 0.78)
			body.size = Vector2(18.0, 48.0)
			body.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(body)
			var head := ColorRect.new()
			head.color = sil_color
			head.position = Vector2(vp.x * 0.32 - 2.0, vp.y * 0.74)
			head.size = Vector2(22.0, 22.0)
			head.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(head)
			# Door rectangle on the dark band — slightly brighter than the
			# band so it reads as a doorway, not just a wall.
			var door := ColorRect.new()
			door.color = Color(0.12, 0.08, 0.06, 0.85)
			door.position = Vector2(vp.x * 0.66, vp.y * 0.66)
			door.size = Vector2(60.0, vp.y * 0.34)
			door.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(door)
		"lamp":
			# Almost-black base + one warm square in the centre.
			var base := ColorRect.new()
			base.color = Color(0, 0, 0, 0.85)
			base.set_anchors_preset(Control.PRESET_FULL_RECT)
			base.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(base)
			# Two seated figures: small dark silhouettes on either side of
			# the centre, suggesting "two people, one lamp".
			var left_fig := ColorRect.new()
			left_fig.color = Color(0, 0, 0, 0.95)
			left_fig.position = Vector2(vp.x * 0.28, vp.y * 0.55)
			left_fig.size = Vector2(28.0, 90.0)
			left_fig.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(left_fig)
			var right_fig := ColorRect.new()
			right_fig.color = Color(0, 0, 0, 0.95)
			right_fig.position = Vector2(vp.x * 0.66, vp.y * 0.55)
			right_fig.size = Vector2(28.0, 90.0)
			right_fig.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(right_fig)
			# Lamp glow — warm radial gradient.
			var lamp_grad := Gradient.new()
			lamp_grad.add_point(0.0, Color(1, 1, 1, 1))
			lamp_grad.add_point(1.0, Color(1, 1, 1, 0))
			var lamp_tex := GradientTexture2D.new()
			lamp_tex.fill = GradientTexture2D.FILL_RADIAL
			lamp_tex.fill_from = Vector2(0.5, 0.5)
			lamp_tex.fill_to = Vector2(0.5, 0.5)
			lamp_tex.gradient = lamp_grad
			var lamp := TextureRect.new()
			lamp.modulate = Color(1.0, 0.85, 0.55, 1.0)
			lamp.texture = lamp_tex
			lamp.position = Vector2(vp.x * 0.45, vp.y * 0.42)
			lamp.size = Vector2(vp.x * 0.1, vp.y * 0.16)
			lamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(lamp)

# --- Audio -------------------------------------------------------------------

func _play_dream_voice(dream: Dictionary) -> void:
	var path: String = String(dream.get("voice_path", ""))
	if path == "":
		return
	var line: String = String(dream.get("voice_line", ""))
	if line == "":
		return
	var stream := _ensure_dream_voice(path, line)
	if stream == null:
		return
	if _active_player:
		_active_player.queue_free()
	_active_player = AudioStreamPlayer.new()
	_active_player.bus = "Voice"
	_active_player.volume_db = -3.0
	add_child(_active_player)
	_active_player.stream = stream
	_active_player.play()

func _play_dream_bed(dream: Dictionary) -> void:
	var path: String = String(dream.get("bed_path", ""))
	if path == "":
		return
	var stream := _ensure_dream_bed(path, dream)
	if stream == null:
		return
	if _active_bed_player:
		_active_bed_player.queue_free()
	_active_bed_player = AudioStreamPlayer.new()
	_active_bed_player.bus = "Ambient"
	_active_bed_player.volume_db = -10.0
	add_child(_active_bed_player)
	_active_bed_player.stream = stream
	_active_bed_player.play()

func _stop_active_dream() -> void:
	if _active_player and is_instance_valid(_active_player):
		_active_player.stop()
		_active_player.queue_free()
	_active_player = null
	if _active_bed_player and is_instance_valid(_active_bed_player):
		_active_bed_player.stop()
		_active_bed_player.queue_free()
	_active_bed_player = null

# --- Procedural audio -------------------------------------------------------

## Ensure a procedural voice line asset exists. Generates a soft whispered
## version of the supplied line so we don't need a voice actor.
func _ensure_dream_voice(path: String, line: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path)
	if not (OS.has_feature("editor") and Engine.is_editor_hint()):
		return null
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VOICE_DIR))
	var sr := 22050
	var dur := maxf(1.2, float(line.length()) * 0.18)
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# Slow amplitude envelope: fade-in, hold, fade-out.
		var env: float = 1.0
		if t < 0.18:
			env = t / 0.18
		elif t > dur - 0.32:
			env = maxf(0.0, (dur - t) / 0.32)
		# Filtered noise with a low formant oscillation so the whisper
		# sounds vaguely human-shaped rather than pure white noise.
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.06 * (wn - prev)
		var formant := sin(t * 175.0 * TAU) * 0.18
		var s: float = clampf((prev * 0.55 + formant) * env * 0.6, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, path)
	return a

## Ensure a procedural audio bed exists for a dream. The bed is a slow
## drone keyed to the dream's mood:
##   * memory_dining — two close sine partials at 196/294 Hz with a slow LFO
##   * memory_yard   — filtered wind noise + occasional bird-like chirps
##   * memory_basement — a low 55Hz drone + faint 110Hz overtone
func _ensure_dream_bed(path: String, dream: Dictionary) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path)
	if not (OS.has_feature("editor") and Engine.is_editor_hint()):
		return null
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VOICE_DIR))
	var id: String = String(dream.get("id", "memory_dining"))
	var sr := 22050
	var dur := float(DREAM_TOTAL_SEC)
	var n_total := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n_total * 2)
	var prev_lp: float = 0.0
	for i in range(n_total):
		var t := float(i) / sr
		var env: float = 1.0
		# Fade in / out the bed alongside the visual fade.
		if t < DREAM_FADE_SEC:
			env = t / DREAM_FADE_SEC
		elif t > dur - DREAM_FADE_SEC:
			env = maxf(0.0, (dur - t) / DREAM_FADE_SEC)
		var s: float = 0.0
		match id:
			"memory_dining":
				# Warm low drone, two close sine partials with a slow LFO.
				var lfo := 0.5 + 0.5 * sin(t * 0.6 * TAU)
				s += sin(t * 196.0 * TAU) * 0.30
				s += sin(t * 294.0 * TAU) * 0.22
				s += sin(t * (196.0 + lfo * 0.6) * TAU) * 0.10
			"memory_yard":
				# Wind-like filtered noise + a faint distant chirp at 4s.
				var wn := (randf() * 2.0 - 1.0)
				prev_lp = prev_lp + 0.025 * (wn - prev_lp)
				s = prev_lp * 0.55
				if t > 3.5 and t < 4.1:
					var chirp_env := clampf((t - 3.5) / 0.1, 0.0, 1.0) * clampf((4.1 - t) / 0.1, 0.0, 1.0)
					s += sin(t * 1800.0 * TAU) * 0.18 * chirp_env
			"memory_basement":
				# Low 55Hz drone + 110Hz overtone + faint hum.
				s += sin(t * 55.0 * TAU) * 0.35
				s += sin(t * 110.0 * TAU) * 0.18
				var hum_lfo := 0.5 + 0.5 * sin(t * 5.0 * TAU)
				s += sin(t * 220.0 * TAU) * 0.08 * hum_lfo
			_:
				s = 0.0
		s = clampf(s * env * 0.55, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, path)
	return a

# --- Helpers -----------------------------------------------------------------

func _is_morning_phase() -> bool:
	# The Night autoload exposes phase_name() and a Phase enum. We treat
	# anything tagged MORNING as "skip dreams"; the dawn has already come.
	if typeof(Night) == TYPE_NIL or Night == null:
		return false
	if not Night.has_method("phase_name"):
		return false
	var n: String = String(Night.phase_name()).to_upper()
	return n == "MORNING" or n == "DAWN"
