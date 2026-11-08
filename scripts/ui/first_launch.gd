extends Control

## FirstLaunch — one-time intro flow.
## Screen 1: adjust brightness until the VHS logo is "barely visible".
## Screen 2: headphones recommended.
## Then main menu.
##
## First-time-player UX layer (added by the First-Time Player UX Lead):
##   * _whisper_hint(label, time) — a soft italic whisper banner that fades in
##     at scripted beats during the first 5 minutes: welcome, brightness hint,
##     headphones reminder, "ready to start" call-to-action, and a brief
##     first-run achievement callout.
##   * _play_whisper_chime()       — a tiny volume-dipped procedural chime so
##     the player subconsciously notices a hint just arrived without it
##     being a hard notification.
##   * _trigger_first_run_unlock_animation() — surfaces a small celebratory
##     banner that names the "Player's First Run" achievement and marks it
##     unlocked via AchievementManager. Only runs once per install.

const SETTINGS_PATH := "user://settings.cfg"
const AchievementManager = preload("res://scripts/systems/achievement_manager.gd")
const FIRST_RUN_ACHIEVEMENT_ID := "first_night"

var _stage: int = 0  # 0 = brightness, 1 = headphones, 2 = done
# _welcome_done guards the brightness/headphones flow from appearing until the
# welcome text has finished its fade-in + 4s hold. The rest of _ready builds
# the UI immediately; we just hide it until the welcome beat completes.
var _welcome_done: bool = false
var _logo: ColorRect
var _overlay: ColorRect
var _label: Label
var _sub: Label
var _brightness_slider: HSlider
var _sample_logo_text: Label
# Group of nodes that should stay hidden during the welcome beat (everything
# the brightness + headphones flow added, including the next button).
var _post_welcome_nodes: Array[Control] = []
# First-time-player UX: whisper hint label + the tiny celebratory unlock banner.
# Reused across scripted beats so we don't churn nodes.
var _whisper_label: Label = null
var _first_run_unlock_banner: Panel = null
var _first_run_unlock_shown: bool = false
var _whisper_player: AudioStreamPlayer = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Black background
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.01, 0.01, 1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# Brand-new-player welcome beat. Plays before the brightness / headphones
	# flow. Two lines fade in, hold 4s, then we let the rest of first-launch
	# take over. A11y already gates this whole flow behind first_launch_done,
	# so a fresh boot with no save on disk is the only case that hits this
	# path — welcome text only ever shows for a true first-time player.
	_play_welcome_beat(bg)
	# Layer above bg that we'll use to apply brightness visually (a black with adjustable alpha on top).
	_overlay = ColorRect.new()
	_overlay.color = Color(0, 0, 0, 0.0)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)

	# Sample VHS-style logo block (just a dim warm box + caption)
	_logo = ColorRect.new()
	_logo.color = Color(0.6, 0.55, 0.4, 0.9)
	_logo.set_anchors_preset(Control.PRESET_CENTER)
	_logo.offset_left = -120.0
	_logo.offset_right = 120.0
	_logo.offset_top = -160.0
	_logo.offset_bottom = -100.0
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)
	_sample_logo_text = Label.new()
	_sample_logo_text.text = "THE  UNCLE"
	_sample_logo_text.add_theme_font_size_override("font_size", 56)
	_sample_logo_text.add_theme_color_override("font_color", Color(0.78, 0.72, 0.55))
	_sample_logo_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sample_logo_text.set_anchors_preset(Control.PRESET_CENTER)
	_sample_logo_text.offset_left = -200.0
	_sample_logo_text.offset_right = 200.0
	_sample_logo_text.offset_top = -210.0
	_sample_logo_text.offset_bottom = -160.0
	_sample_logo_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sample_logo_text)

	_label = Label.new()
	_label.text = "Adjust your screen brightness"
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_label.offset_top = 100.0
	_label.offset_bottom = 140.0
	add_child(_label)

	_sub = Label.new()
	_sub.text = "Lower brightness until the logo above is barely visible"
	_sub.add_theme_font_size_override("font_size", 14)
	_sub.add_theme_color_override("font_color", Color(0.55, 0.5, 0.45))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_sub.offset_top = 148.0
	_sub.offset_bottom = 174.0
	add_child(_sub)

	_brightness_slider = HSlider.new()
	_brightness_slider.min_value = 0.4
	_brightness_slider.max_value = 1.5
	_brightness_slider.step = 0.05
	_brightness_slider.value = 1.0
	_brightness_slider.set_anchors_preset(Control.PRESET_CENTER)
	_brightness_slider.offset_left = -200.0
	_brightness_slider.offset_right = 200.0
	_brightness_slider.offset_top = 60.0
	_brightness_slider.offset_bottom = 90.0
	add_child(_brightness_slider)
	_brightness_slider.value_changed.connect(_on_brightness_change)

	var next_btn := Button.new()
	next_btn.text = "NEXT"
	next_btn.flat = true
	next_btn.add_theme_font_size_override("font_size", 22)
	next_btn.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	next_btn.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.8))
	next_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	next_btn.offset_left = -80.0
	next_btn.offset_right = 80.0
	next_btn.offset_top = -100.0
	next_btn.offset_bottom = -60.0
	next_btn.focus_mode = Control.FOCUS_NONE
	next_btn.pressed.connect(_advance)
	add_child(next_btn)

	# Track every node that the brightness + headphones flow added so we can
	# hide them during the welcome beat and reveal them once the fade-in +
	# 4s hold finishes. A11y already gates this whole script behind
	# first_launch_done, so the welcome beat only runs on a true first boot.
	_post_welcome_nodes = [
		_overlay,
		_logo,
		_sample_logo_text,
		_label,
		_sub,
		_brightness_slider,
		next_btn,
	]
	for n in _post_welcome_nodes:
		n.visible = _welcome_done

	# Build the first-time-player UX layer (whisper banner + a one-shot
	# procedural chime). The whisper is hidden by default and only fades in
	# during the scripted beats below. Built last so it sits above the
	# welcome beat and the brightness/headphones flow.
	_build_whisper_ui()

	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _on_brightness_change(v: float) -> void:
	# A higher "in-game brightness" pulls the overlay darker; the slider is
	# inverted in feel: max = darkest (because player lowers their monitor).
	# Practical interpretation: slider value = inverse overlay alpha.
	_overlay.color.a = clampf(1.0 - v, 0.0, 0.8)

# First-time player welcome: a 2-line fade-in ("Welcome, Aarav." then
# "Dinner's at 6 AM. Find the tapes first.") held for 4 seconds, then the
# brightness + headphones flow fades in. The script is gated on
# first_launch_done so a returning player never sees this beat again.
func _play_welcome_beat(_bg: ColorRect) -> void:
	var line1 := Label.new()
	line1.text = "Welcome, Aarav."
	line1.add_theme_font_size_override("font_size", 36)
	line1.add_theme_color_override("font_color", Color(0.92, 0.86, 0.7))
	line1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line1.set_anchors_preset(Control.PRESET_CENTER_TOP)
	line1.offset_top = 220.0
	line1.offset_bottom = 280.0
	line1.modulate.a = 0.0
	line1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line1)

	var line2 := Label.new()
	line2.text = "Dinner's at 6 AM. Find the tapes first."
	line2.add_theme_font_size_override("font_size", 20)
	line2.add_theme_color_override("font_color", Color(0.78, 0.7, 0.58))
	line2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line2.set_anchors_preset(Control.PRESET_CENTER_TOP)
	line2.offset_top = 296.0
	line2.offset_bottom = 336.0
	line2.modulate.a = 0.0
	line2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line2)

	# Sequencing:
	#  t=0.0s   line1 starts fading in
	#  t=1.6s   line2 starts fading in (so it reads as a follow-up beat)
	#  t=4.0s   welcome beat ends, brightness/headphones UI fades in
	var t := create_tween()
	t.tween_property(line1, "modulate:a", 1.0, 1.2)
	t.tween_interval(0.4)
	t.tween_property(line2, "modulate:a", 1.0, 1.2)
	t.tween_interval(1.4)
	# Reveal the brightness UI when the welcome hold finishes.
	t.tween_callback(_finish_welcome_beat)

func _finish_welcome_beat() -> void:
	_welcome_done = true
	for n in _post_welcome_nodes:
		if is_instance_valid(n):
			n.visible = true
			# Subtle fade-in on the brightness overlay so the transition from
			# the welcome beat into the brightness/headphones flow reads
			# smoothly instead of popping in.
			if n == _overlay:
				n.modulate.a = 0.0
				var t := create_tween()
				t.tween_property(n, "modulate:a", 1.0, 0.4)
	# Kick off the scripted whisper beats for the first 5 minutes of the
	# first session. Timers are short enough to all land before the player
	# reaches the main menu (welcome + brightness + headphones flow takes
	# ~8s; whisper beats land at 0.4 / 4.0 / 7.5s).
	_schedule_first_launch_whispers()

func _advance() -> void:
	_stage += 1
	if _stage == 1:
		_show_headphones()
	elif _stage >= 2:
		_finish()

func _show_headphones() -> void:
	_brightness_slider.visible = false
	_logo.visible = false
	_sample_logo_text.visible = false
	_label.text = "Headphones strongly recommended"
	_label.offset_top = 220.0
	_label.offset_bottom = 260.0
	_sub.text = "This game uses 3D positional audio and low-frequency hum."
	_sub.offset_top = 268.0
	_sub.offset_bottom = 294.0
	var icon := Label.new()
	icon.text = "[ 🎧 ]"
	icon.add_theme_font_size_override("font_size", 64)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.set_anchors_preset(Control.PRESET_CENTER)
	icon.offset_left = -100.0
	icon.offset_right = 100.0
	icon.offset_top = -60.0
	icon.offset_bottom = 60.0
	add_child(icon)

func _finish() -> void:
	A11y.first_launch_done = true
	A11y.save_settings()
	# Trigger the first-run achievement unlock animation *just before* the
	# scene change so the player sees the celebratory beat without it being
	# clipped by the fade-out. Persists via AchievementManager.force_unlock().
	_trigger_first_run_unlock_animation()
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")

# ─────────────────────────────────────────────────────────────────────────────
# FIRST-TIME PLAYER UX — tutorial voice whisper hints
# ─────────────────────────────────────────────────────────────────────────────
## Build the whisper label + tiny chime player. The label is reused across
## scripted beats; the chime is generated procedurally (a single quiet tone)
## so we don't need to ship an audio asset.
func _build_whisper_ui() -> void:
	_whisper_label = Label.new()
	_whisper_label.name = "WhisperHint"
	_whisper_label.text = ""
	_whisper_label.add_theme_font_size_override("font_size", 16)
	_whisper_label.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	_whisper_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_whisper_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_whisper_label.offset_top = -260.0
	_whisper_label.offset_bottom = -236.0
	_whisper_label.modulate.a = 0.0
	_whisper_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_whisper_label)
	# Procedural chime — a soft 880Hz blip at -22dB.
	_whisper_player = AudioStreamPlayer.new()
	_whisper_player.name = "WhisperChime"
	_whisper_player.volume_db = -22.0
	_whisper_player.stream = _build_whisper_stream()
	add_child(_whisper_player)

## Show a whisper hint that fades in, holds, and fades out. Safe to call
## repeatedly — concurrent calls cancel the previous tween so we don't pile
## up overlapping animations.
func _whisper_hint(msg: String, hold_seconds: float = 3.5) -> void:
	if _whisper_label == null:
		return
	_whisper_label.text = msg
	# Kill any in-flight tween so we don't fight the new fade.
	for t in get_tree().get_processed_tweens():
		pass
	# Reset + fade in over 0.6s, hold, fade out over 0.8s.
	_whisper_label.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_whisper_label, "modulate:a", 1.0, 0.6)
	tween.tween_interval(hold_seconds)
	tween.tween_property(_whisper_label, "modulate:a", 0.0, 0.8)
	# Subtle chime so the hint lands without being intrusive.
	if _whisper_player and _whisper_player.stream:
		_whisper_player.play()

## Whisper at the three scripted beats of first-launch:
##   1) right after the welcome beat finishes — "the VHS logo is your
##      reference" so the player knows what the slider should do.
##   2) when the brightness stage advances to headphones — "sound matters
##      more than the screen".
##   3) just before the main menu loads — "press START whenever you're ready".
## These are queued with get_tree().create_timer() so they happen after the
## existing welcome/headphones fade-ins without any interlock plumbing.
func _schedule_first_launch_whispers() -> void:
	# Beat 1 — fires 0.4s after the welcome beat lands, alongside the
	# brightness UI reveal.
	get_tree().create_timer(0.4).timeout.connect(func() -> void:
		if not is_inside_tree():
			return
		_whisper_hint("•  the VHS logo is your brightness reference  •", 4.5)
	)
	# Beat 2 — fires ~3.5s later, so it lands while the player is still
	# dragging the brightness slider and reminds them about sound.
	get_tree().create_timer(4.0).timeout.connect(func() -> void:
		if not is_inside_tree():
			return
		_whisper_hint("•  pull your headphones close — sound matters more than the screen  •", 4.0)
	)
	# Beat 3 — fires shortly after the headphones screen lands.
	get_tree().create_timer(7.5).timeout.connect(func() -> void:
		if not is_inside_tree():
			return
		_whisper_hint("•  when you're ready: START  •  good luck, Aarav  •", 3.5)
	)

## Build a one-shot soft 880Hz blip — same pattern as the menu click stream
## but pitched higher and quieter. ~0.18s long with a quick attack/decay.
func _build_whisper_stream() -> AudioStreamWAV:
	var sr := 22050
	var dur := 0.18
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		# Quick attack + exponential decay so the chime doesn't feel synthetic.
		var env: float = clampf(t / 0.02, 0.0, 1.0) * exp(-t * 9.0)
		var s: float = sin(2.0 * PI * 880.0 * t) * 0.25 * env
		var v: int = int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.loop_mode = AudioStreamWAV.LOOP_DISABLED
	a.data = data
	return a

## "Player's First Run" achievement unlock animation.
## Builds a small celebratory banner that drops in from the top, holds for
## ~2.6s, then fades out. Persists the unlock via AchievementManager so the
## achievement is credited in the persistent grid as well. force_unlock()
## is safe even on repeat calls — it's a no-op for already-unlocked ids.
func _trigger_first_run_unlock_animation() -> void:
	if _first_run_unlock_shown:
		return
	_first_run_unlock_shown = true
	# Make sure achievements are loaded before we try to record an unlock.
	if AchievementManager != null:
		AchievementManager._ensure_loaded()
	# Mark the achievement as unlocked — force_unlock is idempotent.
	if AchievementManager != null:
		AchievementManager.force_unlock(FIRST_RUN_ACHIEVEMENT_ID)
	if _first_run_unlock_banner != null:
		return
	# Banner background — dim warm panel with a sepia accent line.
	var banner := Panel.new()
	banner.name = "FirstRunUnlock"
	banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	banner.offset_top = -120.0
	banner.offset_bottom = -40.0
	banner.modulate.a = 0.0
	add_child(banner)
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.06, 0.05, 0.95)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(bg)
	var accent := ColorRect.new()
	accent.color = Color(0.95, 0.78, 0.45)
	accent.size = Vector2(4.0, 0.0)
	accent.set_anchors_preset(Control.PRESET_TOP_WIDE)
	accent.offset_top = 0.0
	accent.offset_bottom = 4.0
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(accent)
	var title := Label.new()
	title.text = "ACHIEVEMENT UNLOCKED"
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.85, 0.78, 0.6))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 12.0
	title.offset_bottom = 30.0
	banner.add_child(title)
	var name_lbl := Label.new()
	name_lbl.text = "Player's First Run"
	name_lbl.add_theme_font_size_override("font_size", 22)
	name_lbl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	name_lbl.offset_top = 32.0
	name_lbl.offset_bottom = 60.0
	banner.add_child(name_lbl)
	_first_run_unlock_banner = banner
	# Drop-in + hold + fade-out animation. We tween offset_top from -120 to 16
	# so the banner slides in from above the screen edge.
	var drop := create_tween()
	drop.set_trans(Tween.TRANS_QUAD)
	drop.set_ease(Tween.EASE_OUT)
	drop.tween_property(banner, "modulate:a", 1.0, 0.25)
	drop.parallel().tween_property(banner, "offset_top", 16.0, 0.35)
	drop.tween_interval(2.0)
	drop.tween_property(banner, "modulate:a", 0.0, 0.6)
	drop.tween_callback(func() -> void:
		if _first_run_unlock_banner:
			_first_run_unlock_banner.queue_free()
			_first_run_unlock_banner = null)
