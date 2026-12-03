extends Node

## Accessibility (autoload: "A11y")
## Persistent settings singleton. Loads/saves to user://settings.cfg.
## Reads input event data using InputMap.action_get_events and emits changes.
## All UI / gameplay systems should READ from this singleton.

const SAVE_PATH := "user://settings.cfg"

signal settings_changed

# Pending auto-save (a single timer that batches rapid changes like slider drag).
var _save_pending: SceneTreeTimer = null
const SAVE_DEBOUNCE_SEC := 0.35

# Public flag so game_manager / settings_menu can wait on it.
var settings_loaded: bool = false
var _authored_audio_db: Dictionary = {}

# --- Graphics --------------------------------------------------------------
# (Older settings files also hold psx_effects_enabled / scanline_intensity / vignette_enabled / look_version and
# accessibility/reduced_color from the removed PSX / CRT screen pass; they are not read and drop out on the next save.)
var brightness: float = 1.0

# --- Audio -----------------------------------------------------------------
var master_volume_db: float = 0.0   # -30..+6
var sfx_volume_db: float = 0.0
var ambient_volume_db: float = 0.0
var humming_volume_db: float = 0.0
var music_volume_db: float = 0.0     # -30..+6 (separate from SFX)
var voice_volume_db: float = 0.0     # -30..+6 (separate from ambient)

# --- Gameplay --------------------------------------------------------------
var invert_y_axis: bool = false
var sprint_toggle: bool = false
var crouch_toggle: bool = false
enum PromptSize { SMALL, MEDIUM, LARGE }
var prompt_size: PromptSize = PromptSize.MEDIUM
## Horror intensity: 0.0 = rare scares, 1.0 = frequent scares. Scales the
## chance / cooldown used by Game.jumpscare / random scare systems.
var horror_intensity: float = 0.5

# --- Accessibility ---------------------------------------------------------

# --- Accessibility ---------------------------------------------------------
var reduce_motion: bool = false
var high_contrast_prompts: bool = false
enum ColorBlind { NONE, CYAN, DEUTERANOPIA, PROTANOPIA, TRITANOPIA }
var color_blind_mode: ColorBlind = ColorBlind.NONE
var haptic_enabled: bool = true
var haptic_footsteps: bool = false
var haptic_strength: float = 1.0
var voice_acting_enabled: bool = false
var locale: String = "en"
## Language setup (first-run screen + Settings > Language): written language of menus/objectives ("en"/"ur"), language of the
## spoken lines ("en"/"ur"), and the subtitle language ("en"/"ur"/"off").
var ui_language: String = "en"
var voice_language: String = "en"
var voice_set: String = "original"   # English voices: "original" or "deepgram" (assets/audio/voice_final/en_dg)
## Voices (developer, 17 Nov): off by default - the characters are silent and their words type out on screen, the way the
## classic PSX horror games tell a story. English or Urdu voice acting is the player's choice (first run, the new-game
## card, Settings > Language). Off mutes the Voice bus only; every line still runs on its take's length, so the pacing
## of every scene is the same in all three modes.
var voices_on: bool = false:
	set(v):
		voices_on = v
		if settings_loaded:
			apply_audio()
var subtitle_language: String = "en"
var first_run_done: bool = false
## P1-17: the photosensitivity and brightness check is shown once on the first visit to the title, and again from Settings.
var photo_safety_seen: bool = false
## Endings gallery: the route ids the player has reached ("gate", "door", "car", "police", "caught").
## Recorded once per ending by the story director, kept under [progress] and never cleared by a settings reset.
var endings_found: Array = []

# Photosensitive-epilepsy safety: cap flashes at 0.3 alpha so rapid screen
# flashes don't trigger seizures. ON by default for medical safety.
var reduce_flashing: bool = false
## Substitute scary stinger audio with a silent visual flash — for deaf/HOH
## players who don't need the audio scare. When OFF (default), both audio +
## visual play normally.
var stinger_flash: bool = false
## Large mobile buttons: 1.5x scale on touch controls for low-vision players
## or players with motor difficulties on touchscreens.
var large_buttons: bool = false
## Cognitive aid: arrow at top of screen pointing to the nearest uncollected
## item (tape / pickup / fuse).
var show_direction_to_objective: bool = false
## Reduce jump scare intensity: 50% volume on stinger, no flash.
var reduce_jump_scares: bool = false:
	set(v):
		reduce_jump_scares = v
		# the audio side of it (Hydrogen): soft scare variants, stingers capped at -6 dB
		(load("res://scripts/audio/audio_mix.gd") as GDScript).call("set_gentle_scares", v)
## Disables blood splatter, drag trails, wound bursts and the catch splatter (GoreFX).
var reduce_gore: bool = false
## Hold-vs-toggle for jump action.
var jump_toggle: bool = false
## Hold-vs-toggle for flashlight action.
var flashlight_toggle: bool = true
var mouse_look_sensitivity: float = 1.0
var touch_look_sensitivity: float = 1.0
## [20 Nov] field of view (degrees, vertical, 16:9 framing): 0 = the game's own. Settings slider 60-95; the player
## applies it live through player_controller.apply_fov_setting().
var fov_deg: float = 0.0
var gyro_look: bool = false
## Subtitle size for in-game text prompts. Distinct from prompt_size which
## controls interaction-prompt buttons only.
enum SubtitleSize { SMALL, MEDIUM, LARGE }
var subtitle_size: SubtitleSize = SubtitleSize.MEDIUM
## Screen shake: ON by default. Disabling removes all shake on jumpscares,
## impacts, and stinger moments — for photosensitive / vestibular-sensitive
## players.
var screen_shake_enabled: bool = true
## One-handed mode: disables camera strafe (A/D). The player still turns with
## the mouse + uses W/S to walk forward/backward. For players who can only
## use one hand on the keyboard (e.g. after a stroke / injury) and need to
## keep their left hand on WASD only — no horizontal aiming required.
var one_handed_mode: bool = false
## Tap-to-interact (mobile-friendly): when on, every interactable that the
## player is *close enough* to can be activated by a single tap on screen
## without needing to first look at it. Used by the on-screen mobile controls
## + a future always-on tap target — for touch-only players who can't aim
## the camera precisely enough to find the interactable ray.
var tap_to_interact: bool = false
## Audio descriptions: spoken narration of what is happening in the scene
## for blind / low-vision players. When on, Game.narrate_scene() feeds short
## strings to the engine's TTS (or a screen reader via OS.tts) describing
## each new room, the Guest's position, and major scene transitions.
var audio_descriptions: bool = false
## Slow text: text-based UI (notes, messages, prompts) types out one character
## at a time instead of appearing instantly. Helps readers with cognitive
## load / dyslexia track reading pace. Rate is controlled by slow_text_cps.
var slow_text: bool = false
## Characters-per-second for slow text. 30 cps is roughly 180 wpm — the
## upper end of comfortable reading speed. Lower values slow down further.
var slow_text_cps: float = 30.0
## Hold-to-confirm: dangerous / irreversible actions (pick up items, open
## the front door, accept endings) require the player to hold the input for
## hold_confirm_seconds before they fire. Prevents accidental taps from
## committing to a one-way choice. Toggleable for players with motor
## difficulties who can't reliably time a tap.
var hold_to_confirm: bool = false
## Hold duration (seconds) before a hold-to-confirm action fires.
var hold_confirm_seconds: float = 0.5
## Active hold-to-confirm timer (set by begin_hold_confirm; read by
## _process_hold_confirm). -1 = no hold active. Public so the player HUD
## can render a progress ring without re-querying the autoload.
var hold_progress: float = -1.0
## High contrast UI: forces all interactive UI text + chrome to pure white
## on a pure-black background. For low-vision players who struggle to read
## the warm grey tones used elsewhere in the UI. Distinct from
## `high_contrast_prompts` which only affects the in-world interaction
## prompts — `high_contrast_ui` restyles the settings menu, dialog, HUD
## and on-screen buttons too.
var high_contrast_ui: bool = false
## Dyslexia-friendly font: requests the OpenDyslexic font if it is bundled
## in res://assets/fonts/ (filename "OpenDyslexic-Regular.otf"). If the
## font asset is not present, the setting is still persisted and a
## procedural substitute is applied at draw time (extra letter spacing
## + heavier weight + slightly increased line height).
var dyslexia_friendly_font: bool = false
## Extra letter spacing (em units) for the dyslexia-friendly procedural
## substitute. 0.05 is the commonly recommended value for OpenDyslexic.
var letter_spacing_em: float = 0.05
## Reduce motion strength: 0.0 (no effect, all motion preserved) to 1.0
## (motion fully disabled). Replaces the on/off reduce_motion toggle with
## a slider so the player can dial in a comfortable level — for example
## 0.3 keeps the camera bob but kills stinger zoom-pulses. The legacy
## `reduce_motion` bool is kept as a backwards-compatible master switch;
## when ON, motion is forced to 0 regardless of this slider.
var reduce_motion_strength: float = 0.0
## Audio description volume: scales the narration bus independently of
## master / voice. 1.0 = unity gain, 0.0 = silent. Lets blind players turn
## up the narration without boosting other voice lines.
var audio_descriptions_volume: float = 1.0
## Effective audio descriptions: ON when `audio_descriptions` is on AND
## the master narration volume is > 0. UI / systems should read this
## instead of `audio_descriptions` to know whether to actually narrate.
func audio_descriptions_active() -> bool:
	return audio_descriptions and audio_descriptions_volume > 0.0


# --- P2-08 accessibility depth ----------------------------------------------
## Subtitle background opacity: 0 = no box, 1 = solid black. The subtitle renderer reads subtitle_bg_color().
var subtitle_bg_alpha: float = 0.6:
	set(v):
		subtitle_bg_alpha = clampf(v, 0.0, 1.0)
## Global UI text scale (0.85 to 1.4), applied to the default theme font size by apply_ui_text_scale().
var ui_text_scale: float = 1.0:
	set(v):
		ui_text_scale = clampf(v, 0.85, 1.4)
		if settings_loaded:
			apply_ui_text_scale()
## Extra size for Urdu on top of the global scale. Menus 1.0-1.5 (default 1.2); subtitles 1.0-1.6 (default 1.35).
var urdu_ui_multiplier: float = 1.2:
	set(v):
		urdu_ui_multiplier = clampf(v, 1.0, 1.5)
var urdu_subtitle_multiplier: float = 1.35:
	set(v):
		urdu_subtitle_multiplier = clampf(v, 1.0, 1.6)
## Sound captions for deaf and hard-of-hearing players: key sounds show a caption with a direction arrow.
var sound_captions: bool = false
## Joypad buttons the player moved (action -> JoyButton index, -1 = unbound). Actions not listed keep the default.
var pad_remapped: Dictionary = {}
## Actions whose pad button can be moved. Throw stays on the LB chord in gamepad.gd.
const PAD_REMAP_ACTIONS := ["interact", "jump", "sprint", "crouch", "drop"]
const PAD_DEFAULTS := {"interact": JOY_BUTTON_A, "jump": JOY_BUTTON_X, "sprint": JOY_BUTTON_LEFT_STICK, "crouch": JOY_BUTTON_RIGHT_STICK, "drop": JOY_BUTTON_RIGHT_SHOULDER}
const PAD_BUTTON_NAMES := ["A", "B", "X", "Y", "View", "Guide", "Menu", "L3", "R3", "LB", "RB", "D-Up", "D-Down", "D-Left", "D-Right"]
const SOUND_CAPTION_SECONDS := 2.5
var _caption_box: PanelContainer = null
var _caption_label: Label = null
var _caption_token := 0
var _pad_clock := 0.0


func _process(delta: float) -> void:
	# Gamepad.install() puts an action's project-default pad button back every 2 s when it is missing, so the chosen
	# button is enforced here every quarter second.
	_pad_clock += delta
	if _pad_clock < 0.25:
		return
	_pad_clock = 0.0
	apply_pad_remaps()


## Font size for text at base_px. kind is "ui" or "subtitle"; Urdu adds its multiplier on top of the global scale.
func font_size_for(base_px: int, kind: String = "ui", urdu: bool = false) -> int:
	var mult := 1.0
	if urdu:
		mult = urdu_subtitle_multiplier if kind == "subtitle" else urdu_ui_multiplier
	return maxi(8, roundi(float(base_px) * ui_text_scale * mult))


## Urdu buttons get a taller minimum height so the joined script is not clipped.
func urdu_min_button_height(base_h: float) -> float:
	return base_h * urdu_ui_multiplier


func subtitle_bg_color() -> Color:
	return Color(0.0, 0.0, 0.0, subtitle_bg_alpha)


## Applies the subtitle box opacity and the subtitle font size to a subtitle renderer's panel and label.
## Call from the subtitle renderer (intro_director.gd subtitle path) after its text is set; lang is "ur" or "en".
func style_subtitle(box: PanelContainer, label: Label, base_px: int, lang: String) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = subtitle_bg_color()
	box.add_theme_stylebox_override("panel", sb)
	label.add_theme_font_size_override("font_size", font_size_for(base_px, "subtitle", lang == "ur"))


## Sets the default theme font size for controls without their own size. Controls with a theme override keep it.
func apply_ui_text_scale() -> void:
	ThemeDB.fallback_font_size = maxi(8, roundi(16.0 * ui_text_scale))


## The caption line for a sound: an arrow for where it came from, relative to where the listener faces. offset is the
## sound position minus the listener position; listener_yaw is the listener rotation about Y in radians.
## Returns "" when sound captions are off.
func sound_caption_text(text: String, offset: Vector3, listener_yaw: float) -> String:
	if not sound_captions or text == "":
		return ""
	var flat := Vector3(offset.x, 0.0, offset.z)
	if flat.length() < 0.5:
		return text
	var fwd := Vector3(-sin(listener_yaw), 0.0, -cos(listener_yaw))
	var right := Vector3(cos(listener_yaw), 0.0, -sin(listener_yaw))
	var ang := atan2(flat.dot(right), flat.dot(fwd))   # 0 = ahead, positive = to the right
	var arrow := "↑"
	if absf(ang) > 3.0 * PI / 4.0:
		arrow = "↓"
	elif absf(ang) > PI / 4.0:
		arrow = "→" if ang > 0.0 else "←"
	return "%s %s" % [arrow, text]


## Shows a sound caption on screen: a plain label, no motion and no flashing, so Reduce Motion and Reduce Flashing
## do not change it. The scare and Uncle sounds call it with the sound position relative to the listener.
func show_sound_caption(text: String, offset: Vector3 = Vector3.ZERO, listener_yaw: float = 0.0) -> void:
	var line := sound_caption_text(text, offset, listener_yaw)
	if line == "" or not is_inside_tree():
		return
	if _caption_label == null or not is_instance_valid(_caption_label):
		var layer := CanvasLayer.new()
		layer.name = "SoundCaptions"
		layer.layer = 110
		add_child(layer)
		_caption_box = PanelContainer.new()
		_caption_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_caption_box.anchor_left = 0.2
		_caption_box.anchor_right = 0.8
		_caption_box.anchor_top = 0.8
		_caption_box.anchor_bottom = 0.9
		_caption_box.visible = false
		layer.add_child(_caption_box)
		_caption_label = Label.new()
		_caption_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_caption_label.add_theme_font_size_override("font_size", font_size_for(22))
		_caption_label.add_theme_color_override("font_color", Color.WHITE)
		_caption_box.add_child(_caption_label)
	var sb := StyleBoxFlat.new()
	sb.bg_color = subtitle_bg_color()
	sb.set_content_margin_all(10.0)
	_caption_box.add_theme_stylebox_override("panel", sb)
	_caption_label.text = line
	_caption_box.visible = true
	_caption_token += 1
	var token := _caption_token
	get_tree().create_timer(SOUND_CAPTION_SECONDS).timeout.connect(func() -> void:
		if token == _caption_token and _caption_box != null and is_instance_valid(_caption_box):
			_caption_box.visible = false)


## The joypad button an action uses (its first button binding), or -1 when it has none.
func pad_button_for(action: String) -> int:
	if not InputMap.has_action(action):
		return -1
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			return (ev as InputEventJoypadButton).button_index
	return -1


func pad_default_button(action: String) -> int:
	return int(PAD_DEFAULTS.get(action, -1))


func pad_button_name(button: int) -> String:
	if button < 0 or button >= PAD_BUTTON_NAMES.size():
		return "Unassigned"
	return PAD_BUTTON_NAMES[button]


## Moves an action to another pad button. If another remappable action already has that button, the two swap, so one
## button never does two jobs. Returns the swapped action, or "" when nothing was swapped or the action is not remappable.
func remap_pad_action(action: String, button: int) -> String:
	if not (action in PAD_REMAP_ACTIONS) or not InputMap.has_action(action):
		return ""
	var old := pad_button_for(action)
	var swapped := ""
	if button >= 0:
		for other: String in PAD_REMAP_ACTIONS:
			if other != action and pad_button_for(other) == button:
				swapped = other
	if swapped != "":
		_set_pad_button(swapped, old)
		pad_remapped[swapped] = old
	_set_pad_button(action, button)
	pad_remapped[action] = button
	mark_dirty()
	return swapped


func apply_pad_remaps() -> void:
	for action: String in pad_remapped.keys():
		var want := int(pad_remapped[action])
		if (action in PAD_REMAP_ACTIONS) and InputMap.has_action(action) and not _pad_matches(action, want):
			_set_pad_button(action, want)


func _pad_matches(action: String, button: int) -> bool:
	var found := 0
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			found += 1
			if (ev as InputEventJoypadButton).button_index != button:
				return false
	return found == (1 if button >= 0 else 0)


func _set_pad_button(action: String, button: int) -> void:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			InputMap.action_erase_event(action, ev)
	if button >= 0:
		var jb := InputEventJoypadButton.new()
		jb.device = -1
		jb.button_index = button as JoyButton
		InputMap.action_add_event(action, jb)


# --- Input remapping -------------------------------------------------------
# Each action stores the chosen physical keycode (or 0 for unset / gamepad).
var remapped_keys: Dictionary = {
	"hold_breath": 0, "quick_turn": 0, "lean_left": 0, "lean_right": 0,
	"throw": 0,
	"drop": 0,
	"interact": 0,
	"flashlight": 0,
	"sprint": 0,
	"crouch": 0,
	"jump": 0,
	"ui_left": 0,
	"ui_right": 0,
	"ui_up": 0,
	"ui_down": 0,
}

const DEFAULT_KEYCODES := {
	"hold_breath": KEY_SPACE, "quick_turn": KEY_X, "lean_left": KEY_Q, "lean_right": KEY_E,
	"throw": KEY_Q,
	"drop": KEY_G,
	"interact": KEY_E,
	"flashlight": KEY_F,
	"sprint": KEY_SHIFT,
	"crouch": KEY_C,
	"jump": KEY_SPACE,
	"ui_left": KEY_A,
	"ui_right": KEY_D,
	"ui_up": KEY_W,
	"ui_down": KEY_S,
}

# --- First-launch tracking -------------------------------------------------
var first_launch_done: bool = false

func _ready() -> void:
	# User sliders are offsets from the project's authored bus mix. A 100%
	# slider preserves, for example, Ambient -4dB and Voice -1dB in the layout.
	for bus: String in ["Master", "Music", "SFX", "Voice", "Ambient"]:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0: _authored_audio_db[bus] = AudioServer.get_bus_volume_db(index)
	# Load BEFORE any node reads our values — this is an autoload so _ready
	# fires before main_menu.gd._ready(). Make sure first_launch_done is
	# in sync with what's actually on disk.
	load_settings()
	for action: String in remapped_keys:
		_apply_action_remap(action, int(remapped_keys[action]))
	settings_loaded = true
	apply_audio()
	var pad := Gamepad.new()   # controller: every action, right-stick look, glyphs, rumble (lives as long as the game)
	pad.name = "Gamepad"
	add_child(pad)
	apply_pad_remaps()
	# Cache the platform's TTS capability so narrate_scene() can skip work
	# without re-querying OS.has_feature() every frame.
	_detect_tts_support()
	# Sound captions hook into the game's existing noise signal. Deferred: the Game autoload may not be ready yet.
	call_deferred("_connect_sound_sources")

func _connect_sound_sources() -> void:
	if Game != null and Game.has_signal("noise_emitted") and not Game.noise_emitted.is_connected(_on_noise_emitted):
		Game.noise_emitted.connect(_on_noise_emitted)

func _on_noise_emitted(at: Vector3, _loudness: float) -> void:
	if not sound_captions:
		return
	var cam := get_viewport().get_camera_3d()
	var offset := at
	var yaw := 0.0
	if cam != null:
		offset = at - cam.global_position
		yaw = cam.global_rotation.y
	show_sound_caption("Noise", offset, yaw)

# ----------------------------------------------------------------------------
# Persistence
# ----------------------------------------------------------------------------
func load_settings() -> void:
	var cf := ConfigFile.new()
	var err := cf.load(SAVE_PATH)
	if err != OK:
		# No file yet — keep defaults. Caller may check first_launch_done.
		return
	brightness = cf.get_value("graphics", "brightness", brightness)
	master_volume_db = cf.get_value("audio", "master_volume_db", master_volume_db)
	sfx_volume_db = cf.get_value("audio", "sfx_volume_db", sfx_volume_db)
	ambient_volume_db = cf.get_value("audio", "ambient_volume_db", ambient_volume_db)
	# Audio v2 (2026-11-11): ambience is now recorded beds instead of the old synthesized loops. Configs that had the
	# Ambient bus muted (-80, set while the old ambience was in) get it back once; the slider still works after that.
	if int(cf.get_value("audio", "audio_version", 0)) < 2 and ambient_volume_db <= -79.0:
		ambient_volume_db = 0.0
	humming_volume_db = cf.get_value("audio", "humming_volume_db", humming_volume_db)
	music_volume_db = cf.get_value("audio", "music_volume_db", music_volume_db)
	voice_volume_db = cf.get_value("audio", "voice_volume_db", voice_volume_db)
	invert_y_axis = cf.get_value("gameplay", "invert_y_axis", invert_y_axis)
	sprint_toggle = cf.get_value("gameplay", "sprint_toggle", sprint_toggle)
	crouch_toggle = cf.get_value("gameplay", "crouch_toggle", crouch_toggle)
	prompt_size = cf.get_value("gameplay", "prompt_size", prompt_size)
	horror_intensity = cf.get_value("gameplay", "horror_intensity", horror_intensity)
	reduce_motion = cf.get_value("accessibility", "reduce_motion", reduce_motion)
	high_contrast_prompts = cf.get_value("accessibility", "high_contrast_prompts", high_contrast_prompts)
	color_blind_mode = cf.get_value("accessibility", "color_blind_mode", color_blind_mode)
	haptic_enabled = cf.get_value("accessibility", "haptic_enabled", haptic_enabled)
	haptic_footsteps = cf.get_value("accessibility", "haptic_footsteps", haptic_footsteps)
	haptic_strength = cf.get_value("accessibility", "haptic_strength", haptic_strength)
	first_launch_done = cf.get_value("meta", "first_launch_done", first_launch_done)
	voice_acting_enabled = cf.get_value("gameplay", "voice_acting_enabled", voice_acting_enabled)
	locale = cf.get_value("gameplay", "locale", locale)
	reduce_flashing = cf.get_value("accessibility", "reduce_flashing", reduce_flashing)
	stinger_flash = cf.get_value("accessibility", "stinger_flash", stinger_flash)
	large_buttons = cf.get_value("accessibility", "large_buttons", large_buttons)
	show_direction_to_objective = cf.get_value("accessibility", "show_direction_to_objective", show_direction_to_objective)
	reduce_jump_scares = cf.get_value("accessibility", "reduce_jump_scares", reduce_jump_scares)
	reduce_gore = cf.get_value("accessibility", "reduce_gore", reduce_gore)
	ui_language = cf.get_value("language", "ui_language", ui_language)
	voice_language = cf.get_value("language", "voice_language", voice_language)
	voice_set = cf.get_value("language", "voice_set", voice_set)
	voices_on = cf.get_value("language", "voices_on", voices_on)
	subtitle_language = cf.get_value("language", "subtitle_language", subtitle_language)
	first_run_done = cf.get_value("language", "first_run_done", first_run_done)
	photo_safety_seen = cf.get_value("accessibility", "photo_safety_seen", photo_safety_seen)
	var found: Variant = cf.get_value("progress", "endings_found", endings_found)
	if found is Array:
		endings_found = found.duplicate()
	jump_toggle = cf.get_value("gameplay", "jump_toggle", jump_toggle)
	flashlight_toggle = cf.get_value("gameplay", "flashlight_toggle", flashlight_toggle)
	gyro_look = cf.get_value("gameplay", "gyro_look", gyro_look)
	touch_look_sensitivity = cf.get_value("gameplay", "touch_look_sensitivity", touch_look_sensitivity)
	fov_deg = cf.get_value("gameplay", "fov_deg", fov_deg)
	mouse_look_sensitivity = cf.get_value("gameplay", "mouse_look_sensitivity", mouse_look_sensitivity)
	subtitle_size = cf.get_value("accessibility", "subtitle_size", subtitle_size)
	screen_shake_enabled = cf.get_value("accessibility", "screen_shake_enabled", screen_shake_enabled)
	one_handed_mode = cf.get_value("accessibility", "one_handed_mode", one_handed_mode)
	tap_to_interact = cf.get_value("accessibility", "tap_to_interact", tap_to_interact)
	audio_descriptions = cf.get_value("accessibility", "audio_descriptions", audio_descriptions)
	slow_text = cf.get_value("accessibility", "slow_text", slow_text)
	slow_text_cps = cf.get_value("accessibility", "slow_text_cps", slow_text_cps)
	hold_to_confirm = cf.get_value("accessibility", "hold_to_confirm", hold_to_confirm)
	hold_confirm_seconds = cf.get_value("accessibility", "hold_confirm_seconds", hold_confirm_seconds)
	high_contrast_ui = cf.get_value("accessibility", "high_contrast_ui", high_contrast_ui)
	dyslexia_friendly_font = cf.get_value("accessibility", "dyslexia_friendly_font", dyslexia_friendly_font)
	letter_spacing_em = cf.get_value("accessibility", "letter_spacing_em", letter_spacing_em)
	reduce_motion_strength = cf.get_value("accessibility", "reduce_motion_strength", reduce_motion_strength)
	audio_descriptions_volume = cf.get_value("accessibility", "audio_descriptions_volume", audio_descriptions_volume)

	# P2-08 accessibility depth
	subtitle_bg_alpha = cf.get_value("accessibility", "subtitle_bg_alpha", subtitle_bg_alpha)
	ui_text_scale = cf.get_value("accessibility", "ui_text_scale", ui_text_scale)
	urdu_ui_multiplier = cf.get_value("accessibility", "urdu_ui_multiplier", urdu_ui_multiplier)
	urdu_subtitle_multiplier = cf.get_value("accessibility", "urdu_subtitle_multiplier", urdu_subtitle_multiplier)
	sound_captions = cf.get_value("accessibility", "sound_captions", sound_captions)
	pad_remapped.clear()
	for pad_action: String in PAD_REMAP_ACTIONS:
		if cf.has_section_key("input_pad", pad_action):
			pad_remapped[pad_action] = int(cf.get_value("input_pad", pad_action, -1))
	# Remapped keys
	for action in remapped_keys.keys():
		remapped_keys[action] = cf.get_value("input", action, DEFAULT_KEYCODES.get(action, 0))

func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("graphics", "brightness", brightness)
	cf.set_value("audio", "master_volume_db", master_volume_db)
	cf.set_value("audio", "sfx_volume_db", sfx_volume_db)
	cf.set_value("audio", "ambient_volume_db", ambient_volume_db)
	cf.set_value("audio", "audio_version", 2)
	cf.set_value("audio", "humming_volume_db", humming_volume_db)
	cf.set_value("audio", "music_volume_db", music_volume_db)
	cf.set_value("audio", "voice_volume_db", voice_volume_db)
	cf.set_value("gameplay", "invert_y_axis", invert_y_axis)
	cf.set_value("gameplay", "sprint_toggle", sprint_toggle)
	cf.set_value("gameplay", "crouch_toggle", crouch_toggle)
	cf.set_value("gameplay", "prompt_size", prompt_size)
	cf.set_value("gameplay", "horror_intensity", horror_intensity)
	cf.set_value("accessibility", "reduce_motion", reduce_motion)
	cf.set_value("accessibility", "high_contrast_prompts", high_contrast_prompts)
	cf.set_value("accessibility", "color_blind_mode", color_blind_mode)
	cf.set_value("accessibility", "haptic_enabled", haptic_enabled)
	cf.set_value("accessibility", "haptic_footsteps", haptic_footsteps)
	cf.set_value("accessibility", "haptic_strength", haptic_strength)
	cf.set_value("meta", "first_launch_done", first_launch_done)
	cf.set_value("gameplay", "voice_acting_enabled", voice_acting_enabled)
	cf.set_value("gameplay", "locale", locale)
	cf.set_value("accessibility", "reduce_flashing", reduce_flashing)
	cf.set_value("accessibility", "stinger_flash", stinger_flash)
	cf.set_value("accessibility", "large_buttons", large_buttons)
	cf.set_value("accessibility", "show_direction_to_objective", show_direction_to_objective)
	cf.set_value("accessibility", "reduce_jump_scares", reduce_jump_scares)
	cf.set_value("accessibility", "reduce_gore", reduce_gore)
	cf.set_value("language", "ui_language", ui_language)
	cf.set_value("language", "voice_language", voice_language)
	cf.set_value("language", "voice_set", voice_set)
	cf.set_value("language", "voices_on", voices_on)
	cf.set_value("language", "subtitle_language", subtitle_language)
	cf.set_value("language", "first_run_done", first_run_done)
	cf.set_value("accessibility", "photo_safety_seen", photo_safety_seen)
	cf.set_value("progress", "endings_found", endings_found)
	cf.set_value("gameplay", "jump_toggle", jump_toggle)
	cf.set_value("gameplay", "flashlight_toggle", flashlight_toggle)
	cf.set_value("gameplay", "gyro_look", gyro_look)
	cf.set_value("gameplay", "touch_look_sensitivity", touch_look_sensitivity)
	cf.set_value("gameplay", "fov_deg", fov_deg)
	cf.set_value("gameplay", "mouse_look_sensitivity", mouse_look_sensitivity)
	cf.set_value("accessibility", "subtitle_size", subtitle_size)
	cf.set_value("accessibility", "screen_shake_enabled", screen_shake_enabled)
	cf.set_value("accessibility", "one_handed_mode", one_handed_mode)
	cf.set_value("accessibility", "tap_to_interact", tap_to_interact)
	cf.set_value("accessibility", "audio_descriptions", audio_descriptions)
	cf.set_value("accessibility", "slow_text", slow_text)
	cf.set_value("accessibility", "slow_text_cps", slow_text_cps)
	cf.set_value("accessibility", "hold_to_confirm", hold_to_confirm)
	cf.set_value("accessibility", "hold_confirm_seconds", hold_confirm_seconds)
	cf.set_value("accessibility", "high_contrast_ui", high_contrast_ui)
	cf.set_value("accessibility", "dyslexia_friendly_font", dyslexia_friendly_font)
	cf.set_value("accessibility", "letter_spacing_em", letter_spacing_em)
	cf.set_value("accessibility", "reduce_motion_strength", reduce_motion_strength)
	cf.set_value("accessibility", "audio_descriptions_volume", audio_descriptions_volume)

	cf.set_value("accessibility", "subtitle_bg_alpha", subtitle_bg_alpha)
	cf.set_value("accessibility", "ui_text_scale", ui_text_scale)
	cf.set_value("accessibility", "urdu_ui_multiplier", urdu_ui_multiplier)
	cf.set_value("accessibility", "urdu_subtitle_multiplier", urdu_subtitle_multiplier)
	cf.set_value("accessibility", "sound_captions", sound_captions)
	for pad_action: String in pad_remapped.keys():
		cf.set_value("input_pad", pad_action, pad_remapped[pad_action])
	for action in remapped_keys.keys():
		cf.set_value("input", action, remapped_keys[action])
	var err := cf.save(SAVE_PATH)
	if err != OK:
		push_warning("[A11y] Failed to save settings: %s" % err)
	settings_changed.emit()

## Call after a single property change to schedule a debounced write.
## This is how we make sure every change is persisted without spamming disk
## when the player drags a slider (which fires value_changed on every tick).
func mark_dirty() -> void:
	if _save_pending != null and is_instance_valid(_save_pending):
		# Already scheduled — leave the existing timer alone.
		return
	_save_pending = get_tree().create_timer(SAVE_DEBOUNCE_SEC)
	_save_pending.timeout.connect(_on_save_pending_timeout)

func _on_save_pending_timeout() -> void:
	_save_pending = null
	save_settings()

## Forces an immediate write (cancels any debounce). Use on app-quit hooks
## or when the player is about to leave the menu.
func reset_to_defaults() -> void:
	# Read the script's declared defaults without running another autoload.
	# Preserve onboarding/tutorial history: this button resets preferences.
	var defaults := (get_script() as GDScript).new() as Node
	for property: Dictionary in (get_script() as GDScript).get_script_property_list():
		var key := String(property.name)
		if key.begins_with("_") or key in ["settings_loaded", "first_run_done", "first_launch_done", "endings_found", "photo_safety_seen"]:
			continue
		if not (int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var value: Variant = defaults.get(key)
		if value is Dictionary or value is Array:
			value = value.duplicate(true)
		if typeof(value) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_DICTIONARY, TYPE_ARRAY]:
			set(key, value)
	defaults.free()
	apply_audio()

func flush() -> void:
	if _save_pending != null and is_instance_valid(_save_pending):
		_save_pending = null
	save_settings()

## The five ways out. Order is also the gallery order (A, C, D, E, B).
const ENDING_IDS := ["gate", "door", "car", "police", "caught"]

## Remember one ending the player reached. Called once by the story director when the end screen opens.
func record_ending(route: String) -> void:
	if not ENDING_IDS.has(route) or endings_found.has(route):
		return
	endings_found.append(route)
	mark_dirty()
	flush()

# ----------------------------------------------------------------------------
# Color helpers
# ----------------------------------------------------------------------------
func crosshair_color(hot: bool) -> Color:
	# Color blind mode shifts warm yellow to cyan; high contrast = pure white
	if color_blind_mode == ColorBlind.CYAN:
		return Color(0.2, 0.95, 1.0, 1.0) if hot else Color(0.2, 0.85, 0.95, 0.85)
	# Deuteranopia / protanopia (red-green): swap warm yellow for bright blue
	# to avoid confusion with red enemy / hazard indicators.
	if color_blind_mode == ColorBlind.DEUTERANOPIA or color_blind_mode == ColorBlind.PROTANOPIA:
		return Color(0.3, 0.7, 1.0, 1.0) if hot else Color(0.3, 0.7, 1.0, 0.85)
	# Tritanopia (blue-yellow): swap warm yellow for magenta — distinguishable
	# across all common dichromacies.
	if color_blind_mode == ColorBlind.TRITANOPIA:
		return Color(0.95, 0.3, 0.85, 1.0) if hot else Color(0.85, 0.4, 0.75, 0.85)
	if high_contrast_prompts:
		return Color(1.0, 1.0, 1.0, 1.0) if hot else Color(1.0, 1.0, 1.0, 0.9)
	if hot:
		return Color(0.86, 0.10, 0.09, 1.0)   # Chilla palette: the crosshair turns blood-red on an interactable
	return Color(0.86, 0.83, 0.76, 0.8)

func prompt_color() -> Color:
	if high_contrast_prompts or color_blind_mode == ColorBlind.CYAN:
		return Color(1.0, 1.0, 1.0)
	return Color(0.86, 0.83, 0.76)

## UI foreground color for high-contrast mode. Returns pure white when
## `high_contrast_ui` is on, otherwise the normal warm label color.
func ui_text_color() -> Color:
	if high_contrast_ui:
		return Color(1.0, 1.0, 1.0, 1.0)
	return Color(0.86, 0.83, 0.76, 1.0)

## UI background color for high-contrast mode. Returns pure black when
## `high_contrast_ui` is on, otherwise the dim panel color.
func ui_bg_color() -> Color:
	if high_contrast_ui:
		return Color(0.0, 0.0, 0.0, 1.0)
	return Color(0.028, 0.026, 0.030, 0.97)

## Effective motion scale: 0.0 (no reduction) to 1.0 (all motion killed).
## Honors the master `reduce_motion` bool first; otherwise returns the
## player's slider value clamped to [0, 1].
func motion_scale() -> float:
	if reduce_motion:
		return 1.0
	return clampf(reduce_motion_strength, 0.0, 1.0)

func prompt_size_px() -> int:
	match prompt_size:
		PromptSize.SMALL: return 20
		PromptSize.MEDIUM: return 26
		PromptSize.LARGE: return 34
	return 26

# ----------------------------------------------------------------------------
# Input remapping
# ----------------------------------------------------------------------------
func remap_action(action: String, keycode: int) -> void:
	if not remapped_keys.has(action):
		return
	remapped_keys[action] = keycode
	_apply_action_remap(action, keycode)

func reset_remappings() -> void:
	pad_remapped.clear()
	for pad_action: String in PAD_REMAP_ACTIONS:
		_set_pad_button(pad_action, pad_default_button(pad_action))

	for action in remapped_keys.keys():
		remapped_keys[action] = DEFAULT_KEYCODES.get(action, 0)
		_apply_action_remap(action, remapped_keys[action])

func _apply_action_remap(action: String, keycode: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	if keycode == 0:
		keycode = DEFAULT_KEYCODES[action]
		remapped_keys[action] = keycode
	# Replace any Key events for this action with a single Key event for keycode.
	# Gamepad / mouse events are kept untouched.
	var events := InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	var has_gamepad := false
	for ev in events:
		if not (ev is InputEventKey):
			InputMap.action_add_event(action, ev)
			has_gamepad = true
	var new_event := InputEventKey.new()
	new_event.physical_keycode = keycode
	InputMap.action_add_event(action, new_event)

func keycode_name(keycode: int) -> String:
	if keycode <= 0:
		return "—"
	# OS.get_keycode_string handles most printable keys; for special keys we
	# fall back to a friendly label.
	var s := OS.get_keycode_string(keycode)
	if s != "":
		return s
	match keycode:
		KEY_SPACE: return "Space"
		KEY_SHIFT: return "Shift"
		KEY_ESCAPE: return "Esc"
		KEY_TAB: return "Tab"
		_: return "Key %d" % keycode

# ----------------------------------------------------------------------------
# Haptic feedback (mobile)
# ----------------------------------------------------------------------------

## Haptic pattern identifiers supported by vibrate().
##  - "strong" / "medium" / "light" / "very_light": one-shot pulse presets.
##  - "scare_pulse": 3 short bursts (~120 ms each) used at jump-scare moments.
##  - "breath": 5 long slow pulses (~400 ms each) mimicking deep breathing.
##  - "heartbeat": 2 strong pulses matching a heart rhythm (lub-dub).
##  - "warning": rapid continuous taps (8 short pulses) for hazard alerts.
##  - "achievement": 1 long celebratory pulse (~800 ms) for unlocks / goals.
const HAPTIC_PATTERNS := [
	"strong", "medium", "light", "very_light",
	"scare_pulse", "breath", "heartbeat", "warning", "achievement",
]

# Sequence-based patterns require timed steps. Each entry is
# [duration_ms, gap_after_ms, amplitude]. Sequences play out one step at a
# time using a one-shot SceneTreeTimer so we don't block the main loop.
const HAPTIC_SEQUENCES := {
	"scare_pulse": [
		[80, 80, 220],
		[80, 80, 220],
		[80, 0, 220],
	],
	"breath": [
		[400, 600, 120],
		[400, 600, 120],
		[400, 600, 140],
		[400, 600, 140],
		[400, 0, 160],
	],
	"heartbeat": [
		[120, 100, 255],
		[180, 0, 230],
	],
	"warning": [
		[60, 40, 230],
		[60, 40, 230],
		[60, 40, 230],
		[60, 40, 230],
		[60, 40, 230],
		[60, 40, 230],
		[60, 40, 230],
		[60, 0, 230],
	],
	"achievement": [
		[800, 0, 210],
	],
}

## Currently playing sequence (so repeated calls to the same pattern can be
## detected and skipped rather than overlapping with themselves).
var _haptic_sequence: Array = []
var _haptic_seq_index: int = 0
var _haptic_seq_timer: SceneTreeTimer = null
var _haptic_seq_active_id: StringName = &""

func vibrate(id: String = "light", intensity: float = 1.0) -> void:
	# New signature: vibrate(id: String, intensity: float = 1.0).
	# `id` may be one of HAPTIC_PATTERNS; `intensity` is an extra scale on top of
	# the player's saved `haptic_strength` (use 0.0 to cancel / no-op).
	if haptic_enabled and Gamepad.using_pad:
		Gamepad.rumble(id, clampf(haptic_strength * intensity, 0.0, 1.0))
	if not haptic_enabled or not OS.has_feature("android"):
		return
	var effective_strength: float = clampf(haptic_strength * intensity, 0.0, 1.0)
	if effective_strength <= 0.0:
		return

	# Sequence-based patterns play out over multiple frames.
	if HAPTIC_SEQUENCES.has(id):
		if _haptic_seq_active_id == StringName(id):
			# Already playing this pattern — ignore to avoid stacking.
			return
		_haptic_sequence = HAPTIC_SEQUENCES[id]
		_haptic_seq_index = 0
		_haptic_seq_active_id = StringName(id)
		_play_haptic_seq_step()
		return

	# One-shot presets — original behavior, preserved verbatim.
	var duration_ms := 0
	var amplitude := -1  # -1 = default intensity
	match id:
		"strong":
			duration_ms = int(500 * effective_strength)
			amplitude = 255
		"medium":
			duration_ms = int(200 * effective_strength)
			amplitude = 180
		"light":
			duration_ms = int(50 * effective_strength)
			amplitude = 100
		"very_light":
			if not haptic_footsteps:
				return
			duration_ms = int(10 * effective_strength)
			amplitude = 60
		_:
			duration_ms = 50
	if duration_ms <= 0:
		return
	# Godot's Input.vibrate_handheld supports duration + amplitude (Android).
	if amplitude > 0:
		Input.vibrate_handheld(duration_ms, amplitude)
	else:
		Input.vibrate_handheld(duration_ms)

## Internal: play the next step in the active haptic sequence, then schedule
## the following gap (if any). Uses a one-shot SceneTreeTimer so we don't
## block the main loop.
func _play_haptic_seq_step() -> void:
	if _haptic_seq_index >= _haptic_sequence.size():
		_haptic_sequence = []
		_haptic_seq_active_id = &""
		_haptic_seq_timer = null
		return
	var step: Array = _haptic_sequence[_haptic_seq_index]
	var duration_ms: int = int(int(step[0]) * clampf(haptic_strength, 0.0, 1.0))
	var gap_ms: int = int(step[1])
	var amplitude: int = int(step[2])
	if duration_ms > 0:
		Input.vibrate_handheld(duration_ms, amplitude)
	_haptic_seq_index += 1
	if gap_ms > 0 and _haptic_seq_index < _haptic_sequence.size():
		_haptic_seq_timer = get_tree().create_timer(float(gap_ms) / 1000.0)
		_haptic_seq_timer.timeout.connect(_play_haptic_seq_step)
	else:
		# Final step finished — clear active state on the next idle frame.
		var cleanup: SceneTreeTimer = get_tree().create_timer(0.001)
		cleanup.timeout.connect(_finish_haptic_seq)

func _finish_haptic_seq() -> void:
	_haptic_sequence = []
	_haptic_seq_index = 0
	_haptic_seq_active_id = &""
	_haptic_seq_timer = null

# ----------------------------------------------------------------------------
# Apply master volume to AudioServer immediately.
# ----------------------------------------------------------------------------
func apply_audio() -> void:
	for bus: String in ["Master", "Music", "SFX", "Voice", "Ambient"]:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0: AudioServer.set_bus_volume_db(index, effective_audio_db(bus))
	var voice_bus := AudioServer.get_bus_index("Voice")
	if voice_bus >= 0:
		AudioServer.set_bus_mute(voice_bus, not voices_on)

func effective_audio_db(bus: String, dynamic_offset: float = 0.0) -> float:
	var preferences := {"Master":master_volume_db, "Music":music_volume_db, "SFX":sfx_volume_db, "Voice":voice_volume_db, "Ambient":ambient_volume_db}
	var setting := float(preferences.get(bus, 0.0))
	if setting <= -79.0: return -80.0
	return float(_authored_audio_db.get(bus, 0.0)) + setting + dynamic_offset

# ----------------------------------------------------------------------------
# Flash alpha cap (photosensitive-epilepsy safety)
# ----------------------------------------------------------------------------
## Return a safe alpha for sudden screen flashes. Caps at 0.3 if reduce_flashing
## is on, otherwise passes through.
func safe_flash_alpha(requested: float) -> float:
	if reduce_flashing:
		return minf(requested, 0.3)
	return requested

## Reset the per-run seen-tutorials list so the player can re-watch the
## tutorial hints. Wired to a button in the Accessibility settings tab.
func reset_seen_tutorials() -> void:
	if typeof(Game) != TYPE_NIL and Game != null and "seen_tutorials" in Game:
		Game.seen_tutorials.clear()
		# If the tutorial overlay is currently alive, clear its internal
		# seen-set too so the next trigger re-fires the hint.
		if Game.has_method("get_tutorial_overlay"):
			var ov: Variant = Game.call("get_tutorial_overlay")
			if ov != null and ov.has_method("reset"):
				ov.call("reset")

# ----------------------------------------------------------------------------
# ONE-HANDED MODE — turn the camera with W/S only (no A/D strafe).
# ----------------------------------------------------------------------------
## Effective horizontal rotation action ("ui_left" / "ui_right" / "") for
## the given raw axis string. When one_handed_mode is on we blank out the
## "ui_left" / "ui_right" inputs so the player can't accidentally strafe.
## Called by player_controller._physics_process() to remap on the fly.
func effective_rotation_axis(raw: String) -> String:
	if one_handed_mode and (raw == "ui_left" or raw == "ui_right"):
		return ""
	return raw

## True when the player is allowed to strafe horizontally with A/D right
## now. Convenience accessor so gameplay code doesn't need to call the
## helper directly.
func can_strafe() -> bool:
	return not one_handed_mode

# ----------------------------------------------------------------------------
# TAP-TO-INTERACT (mobile / motor accessibility).
# ----------------------------------------------------------------------------
## Emitted when a tap-to-interact request fires for the closest reachable
## Interactable. Game listens for this and runs the interact() callback
## without requiring the player to aim the camera at the node.
signal tap_to_interact_requested(target_path: NodePath)
## Emitted when the player taps anywhere while tap_to_interact is enabled
## and no interactable is close enough — game_manager flashes a small hint
## ("Nothing to interact with here.") instead.
signal tap_to_interact_missed
## Maximum world-space distance a tap-to-interact can reach. Mirrors the
## player's interact ray length (2.5 m) plus a generous slack so a player
## who is just walking past an object can still tap it.
const TAP_INTERACT_RADIUS: float = 3.0

## Process a tap event from the touch screen. Picks the closest Interactable
## within TAP_INTERACT_RADIUS of the player and emits
## tap_to_interact_requested with its node path. Returns true if a target
## was found.
func request_tap_interact(player_pos: Vector3) -> bool:
	if not tap_to_interact:
		return false
	var tree := get_tree() if is_inside_tree() else null
	if tree == null:
		return false
	var best: Node = null
	var best_dist: float = INF
	for node in tree.get_nodes_in_group("interactable"):
		if node is Node3D and node.has_method("can_interact") and bool(node.call("can_interact")):
			var n3d := node as Node3D
			var d: float = player_pos.distance_to(n3d.global_position)
			if d < best_dist:
				best_dist = d
				best = node
	if best == null or best_dist > TAP_INTERACT_RADIUS:
		tap_to_interact_missed.emit()
		return false
	tap_to_interact_requested.emit(best.get_path())
	return true

# ----------------------------------------------------------------------------
# AUDIO DESCRIPTIONS (blind / low-vision accessibility).
# ----------------------------------------------------------------------------
## Speak `text` aloud via the engine's TTS (when supported). Called from
## game_manager.narrate_scene() and individual scene transitions. Returns
## true if TTS is available; false on platforms without it (most desktops
## during dev). When disabled, narration becomes a soft UI chime.
signal scene_narrated(text: String)
var _tts_supported: bool = false

func _detect_tts_support() -> void:
	# OS.has_feature() returns true on Android + iOS, which both ship with
	# text-to-speech engines. Desktop / headless builds return false and we
	# silently no-op the narration in those contexts.
	_tts_supported = OS.has_feature("android") or OS.has_feature("ios")

## Speak a scene description aloud. `text` is also surfaced through the
## `scene_narrated` signal so the in-game caption layer can mirror the line
## for hearing players / players with audio-description captions enabled.
## No-op when audio_descriptions is off or TTS isn't supported.
func narrate_scene(text: String) -> void:
	if not audio_descriptions:
		return
	scene_narrated.emit(text)
	if not _tts_supported:
		return
	# DisplayServer.tts_* may not be present on every backend — guard with
	# has_method() so headless / HTML5 builds still load cleanly.
	if DisplayServer.has_method("tts_speak"):
		DisplayServer.call("tts_speak", text, "Voice")

# ----------------------------------------------------------------------------
# SLOW TEXT (cognitive / dyslexia accessibility).
# ----------------------------------------------------------------------------
## Number of seconds it takes to type out `text` at the current
## slow_text_cps rate. Returns 0.0 when slow_text is off so callers can
## safely call without an `if` branch.
func slow_text_duration(text: String) -> float:
	if not slow_text or text.is_empty():
		return 0.0
	var cps: float = maxf(slow_text_cps, 1.0)
	# Add 0.2s slack so the last character lands *just* before the fade-out
	# in show_message()'s hold interval.
	return float(text.length()) / cps + 0.2

## Per-character delay in seconds. Returns 0.0 when slow_text is off.
func slow_text_char_delay() -> float:
	if not slow_text:
		return 0.0
	return 1.0 / maxf(slow_text_cps, 1.0)

# ----------------------------------------------------------------------------
# HOLD-TO-CONFIRM (motor / accidental-tap accessibility).
# ----------------------------------------------------------------------------
## Begin a hold-to-confirm action. `key` is an arbitrary label the requester
## uses to identify which action is pending (e.g. "pickup", "open_door").
## When the player has held any "ui_accept" input for hold_confirm_seconds
## the `hold_completed` signal fires with the same key.
signal hold_started(key: String)
signal hold_completed(key: String)
signal hold_cancelled(key: String)
## Active hold state. Internal; read hold_progress for UI display.
var _hold_active: bool = false
var _hold_key: String = ""
var _hold_elapsed: float = 0.0
var _hold_required: float = 0.5

## Begin a hold timer. While running, _process_tick() advances _hold_elapsed
## by the per-frame delta. When it crosses hold_confirm_seconds (or the
## per-key override) we emit hold_completed. Calling again with the same
## key restarts the timer; a different key cancels the old one.
func begin_hold_confirm(key: String, seconds: float = -1.0) -> void:
	if not hold_to_confirm:
		# Fast-path: when the feature is off we fire the completion signal
		# immediately so callers don't need to branch.
		hold_completed.emit(key)
		return
	if _hold_active and _hold_key != key:
		# Different action pre-empted — cancel the old one.
		hold_cancelled.emit(_hold_key)
	_hold_active = true
	_hold_key = key
	_hold_elapsed = 0.0
	_hold_required = seconds if seconds > 0.0 else hold_confirm_seconds
	hold_progress = 0.0
	hold_started.emit(key)

## Called every frame from game_manager._process(). Advances the timer;
## emits hold_completed when the threshold is crossed.
func _process_hold_confirm(delta: float, holding: bool) -> void:
	if not _hold_active:
		hold_progress = -1.0
		return
	if not holding:
		# Player released the input before the timer fired.
		hold_cancelled.emit(_hold_key)
		_hold_active = false
		_hold_key = ""
		hold_progress = -1.0
		return
	_hold_elapsed += delta
	hold_progress = clampf(_hold_elapsed / _hold_required, 0.0, 1.0)
	if _hold_elapsed >= _hold_required:
		var finished_key: String = _hold_key
		_hold_active = false
		_hold_key = ""
		hold_progress = -1.0
		hold_completed.emit(finished_key)

## Cancel an active hold (e.g. menu opened, player died). Safe to call
## when no hold is active.
func cancel_hold_confirm() -> void:
	if not _hold_active:
		return
	hold_cancelled.emit(_hold_key)
	_hold_active = false
	_hold_key = ""
	hold_progress = -1.0

## True while a hold-to-confirm is in progress. Read by the player HUD to
## decide whether to draw the progress ring + by the input layer to know
## whether to suppress the immediate action.
func is_holding() -> bool:
	return _hold_active
