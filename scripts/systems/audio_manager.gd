extends Node

## AudioManager (autoload: "Audio")
## Centralized audio for: humming lullaby, stingers, footsteps, ambient, wind,
## TV static, heartbeat, door creaks, voice lines. Recorded SFX are provided by
## the compatibility catalog; legacy generators are editor-only authoring tools.
##
## Bus layout (set up by scripts/build/setup_audio_bus.gd):
##   Master  — small room reverb
##   Ambient — low-pass 400Hz (muffled drone in distant rooms)
##   Music   — stereo widener
##   SFX     — default
##   Voice   — limiter at -3dB

const LULLABY_PATH := "res://assets/audio/lullaby.tres"
const FOOTSTEP_PATH := "res://assets/audio/footstep.tres"
const FOOTSTEP_B_PATH := "res://assets/audio/footstep_b.tres"
const STINGER_PATH := "res://assets/audio/stinger_a.tres"
const STINGER_A_PATH := "res://assets/audio/stinger_a.tres"
const STINGER_B_PATH := "res://assets/audio/stinger_b.tres"
const STINGER_C_PATH := "res://assets/audio/stinger_c.tres"
const AMBIENT_PATH := "res://assets/audio/ambient.tres"
const WIND_PATH := "res://assets/audio/wind.tres"
const TV_STATIC_PATH := "res://assets/audio/tv_static.tres"
const HEARTBEAT_PATH := "res://assets/audio/heartbeat.tres"
const CREAK_PATH := "res://assets/audio/creak.tres"
const RecordedSFX := preload("res://scripts/audio/recorded_sfx.gd")
const RecordingLoader := preload("res://scripts/audio/recorded_sfx_loader.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
const ExtraPrefs := preload("res://scripts/ui/mobile/extra_prefs.gd")
var _recording_loader: ResourceFormatLoader = null


func _init() -> void:
	# Register before _ready/scene loads, so direct legacy loads also get recordings.
	_recording_loader = RecordingLoader.new()
	ResourceLoader.add_resource_format_loader(_recording_loader, true)


func _enter_tree() -> void:
	get_tree().node_added.connect(_on_recorded_player_added)


func _on_recorded_player_added(node: Node) -> void:
	# PhoneUI is protected. Replace only its anonymous synthesized vibration at
	# player insertion, before PhoneUI calls play(); imported notification audio is untouched.
	var node_script: Script = node.get_script() as Script
	if node_script != null and node_script.resource_path == "res://scripts/ui/phone_ui.gd":
		# Its field is typed AudioStreamWAV. An empty compatibility sentinel skips
		# _make_buzz entirely; the child-player hook below supplies recorded Vorbis.
		if node.get("_buzz_stream") == null:
			node.set("_buzz_stream", AudioStreamWAV.new())
	if node is AudioStreamPlayer:
		var player: AudioStreamPlayer = node as AudioStreamPlayer
		var host: Node = player.get_parent()
		if host != null and host.is_in_group("phone_ui") and player.stream is AudioStreamWAV:
			if player.stream.resource_path.is_empty():
				player.stream = RecordedSFX.stream("phone_vibrate")


func _exit_tree() -> void:
	if _recording_loader != null:
		ResourceLoader.remove_resource_format_loader(_recording_loader)


## Set only by tools/bake_generated_audio.gd (headless). Runtime and editor play never
## write to res://, so a read-only Android package and an editor session load the baked files.
static var bake_mode: bool = false

func _can_generate_audio() -> bool:
	return bake_mode

## Autoloads are looked up at run time, not named in code: `godot --script` (the bake tool)
## does not register autoload identifiers, so a direct `Game.` reference fails to compile there.
func _autoload(node_name: String) -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null(node_name)

func _game_player() -> Node3D:
	var g: Node = _autoload("Game")
	if g == null:
		return null
	var p: Variant = g.get("player")
	return p as Node3D if is_instance_valid(p) else null   # the player is freed across scene reloads

func _a11y_db(bus: String, db: float) -> float:
	var a: Node = _autoload("A11y")
	if a != null and a.has_method("effective_audio_db"):
		return float(a.call("effective_audio_db", bus, db))
	return db

func _live_tension() -> float:
	var t: Node = _autoload("Tension")
	if t != null and t.has_method("get_tension"):
		return clampf(float(t.call("get_tension")), 0.0, 1.0)
	return 0.0

# 5 procedural sound categories (15 one-shots total, 3 variants each).
const SFX_DIR := "res://assets/audio/sfx/"
const SFX_WOOD_FLOOR := SFX_DIR + "wood_floor.tres"
const SFX_WOOD_DOOR := SFX_DIR + "wood_door.tres"
const SFX_WOOD_FURNIT := SFX_DIR + "wood_furniture.tres"
const SFX_GLASS_CLINK := SFX_DIR + "glass_clink.tres"
const SFX_GLASS_BREAK := SFX_DIR + "glass_break.tres"
const SFX_GLASS_RING := SFX_DIR + "glass_ring.tres"
const SFX_FABRIC_CLOTH := SFX_DIR + "fabric_cloth.tres"
const SFX_FABRIC_PAPER := SFX_DIR + "fabric_paper.tres"
const SFX_FABRIC_BLANKET := SFX_DIR + "fabric_blanket.tres"
const SFX_METAL_CLANK := SFX_DIR + "metal_clank.tres"
const SFX_METAL_RING := SFX_DIR + "metal_ring.tres"
const SFX_METAL_SCRAPE := SFX_DIR + "metal_scrape.tres"
const SFX_WATER_DRIP := SFX_DIR + "water_drip.tres"
const SFX_WATER_SPLASH := SFX_DIR + "water_splash.tres"
const SFX_WATER_POUR := SFX_DIR + "water_pour.tres"

const SFX_REGISTRY := {
	"wood_floor": SFX_WOOD_FLOOR,
	"wood_door": SFX_WOOD_DOOR,
	"wood_furniture": SFX_WOOD_FURNIT,
	"glass_clink": SFX_GLASS_CLINK,
	"glass_break": SFX_GLASS_BREAK,
	"glass_ring": SFX_GLASS_RING,
	"fabric_cloth": SFX_FABRIC_CLOTH,
	"fabric_paper": SFX_FABRIC_PAPER,
	"fabric_blanket": SFX_FABRIC_BLANKET,
	"metal_clank": SFX_METAL_CLANK,
	"metal_ring": SFX_METAL_RING,
	"metal_scrape": SFX_METAL_SCRAPE,
	"water_drip": SFX_WATER_DRIP,
	"water_splash": SFX_WATER_SPLASH,
	"water_pour": SFX_WATER_POUR,
}

const SFX_WOOD_IDS := ["wood_floor", "wood_door", "wood_furniture"]
const SFX_GLASS_IDS := ["glass_clink", "glass_break", "glass_ring"]
const SFX_FABRIC_IDS := ["fabric_cloth", "fabric_paper", "fabric_blanket"]
const SFX_METAL_IDS := ["metal_clank", "metal_ring", "metal_scrape"]
const SFX_WATER_IDS := ["water_drip", "water_splash", "water_pour"]
const SFX_CATEGORY_IDS := {
	"wood": SFX_WOOD_IDS,
	"glass": SFX_GLASS_IDS,
	"fabric": SFX_FABRIC_IDS,
	"metal": SFX_METAL_IDS,
	"water": SFX_WATER_IDS,
}

# 10 ambient house layers (procedural; lazily generated on first boot).
# Each lives on the Ambient bus so the low-pass / room tone affects them
# the same way it affects the existing ambient drone and wind. They are
# intended to be faint and atmospheric — these are the "house is alive"
# background that fills the space between events.
const AMB_RAIN_ROOF := "res://assets/audio/amb_rain_roof.tres"           # 30s loop
const AMB_WIND_CHIMNEY := "res://assets/audio/amb_wind_chimney.tres"     # 30s loop
const AMB_CLOCK_PARLOR := "res://assets/audio/amb_clock_parlor.tres"     # ticking — front room
const AMB_CLOCK_HALL := "res://assets/audio/amb_clock_hall.tres"         # ticking — hallway
const AMB_CLOCK_KITCHEN := "res://assets/audio/amb_clock_kitchen.tres"   # ticking — kitchen
const AMB_RAT_SCRATCH := "res://assets/audio/amb_rat_scratch.tres"       # one-shot, triggered occasionally
const AMB_WOOD_CREAK := "res://assets/audio/amb_wood_creak.tres"         # one-shot, house settling
const AMB_DOG_BARK := "res://assets/audio/amb_dog_bark.tres"             # one-shot, far away
const AMB_CAR_STREET := "res://assets/audio/amb_car_street.tres"         # one-shot, very distant
const AMB_PIPES_DRIP := "res://assets/audio/amb_pipes_drip.tres"         # one-shot, slow irregular
const AMB_FURNITURE_SETTLE := "res://assets/audio/amb_furniture_settle.tres"  # one-shot, small creaks
const AMB_WIND_CHIMES := "res://assets/audio/amb_wind_chimes.tres"       # 12s loop, back porch

# 5 additional ambient categories — mechanical, nature, body, indoor,
# outdoor. Each category has 3 variants for variety, all on the Ambient
# bus so the room tone is consistent with the existing 12 layers.
# --- Mechanical ---
const AMB_PIPES_RATTLE := "res://assets/audio/amb_pipes_rattle.tres"       # loop, basement
const AMB_GEAR_TURN := "res://assets/audio/amb_gear_turn.tres"             # one-shot, clockwork
const AMB_ELECTRIC_HUM := "res://assets/audio/amb_electric_hum.tres"       # loop, fridge / mains
# --- Nature ---
const AMB_RAIN_WINDOW := "res://assets/audio/amb_rain_window.tres"         # loop, indoors on glass
const AMB_WIND_TREES := "res://assets/audio/amb_wind_trees.tres"           # loop, leaves outside
const AMB_WATER_STREAM := "res://assets/audio/amb_water_stream.tres"       # loop, distant brook
# --- Body ---
const AMB_BREATH_OWN := "res://assets/audio/amb_breath_own.tres"           # loop, player's breath
const AMB_HEARTBEAT_OWN := "res://assets/audio/amb_heartbeat_own.tres"     # loop, player's heart
const AMB_FOOTSTEP_OWN := "res://assets/audio/amb_footstep_own.tres"       # one-shot, own steps
# --- Indoor ---
const AMB_FAN_HUM := "res://assets/audio/amb_fan_hum.tres"                 # loop, ceiling fan
const AMB_FRIDGE_DRONE := "res://assets/audio/amb_fridge_drone.tres"       # loop, kitchen
const AMB_CLOCK_GRANDMA := "res://assets/audio/amb_clock_grandma.tres"     # loop, grandma's mantel
# --- Outdoor ---
const AMB_DOG_BARK_FAR := "res://assets/audio/amb_dog_bark_far.tres"       # one-shot, very distant
const AMB_CAR_PASS := "res://assets/audio/amb_car_pass.tres"               # one-shot, pass-by
const AMB_VOICES_DISTANT := "res://assets/audio/amb_voices_distant.tres"   # loop, neighbours

# id -> resource path for all 12+15=27 ambient layers so callers can play
# by id without hardcoding file paths. Matches the STINGER_REGISTRY pattern.
const AMBIENT_LAYER_REGISTRY := {
	"rain_roof": AMB_RAIN_ROOF,
	"wind_chimney": AMB_WIND_CHIMNEY,
	"clock_parlor": AMB_CLOCK_PARLOR,
	"clock_hall": AMB_CLOCK_HALL,
	"clock_kitchen": AMB_CLOCK_KITCHEN,
	"rat_scratch": AMB_RAT_SCRATCH,
	"wood_creak": AMB_WOOD_CREAK,
	"dog_bark": AMB_DOG_BARK,
	"car_street": AMB_CAR_STREET,
	"pipes_drip": AMB_PIPES_DRIP,
	"furniture_settle": AMB_FURNITURE_SETTLE,
	"wind_chimes": AMB_WIND_CHIMES,
	# Mechanical
	"pipes_rattle": AMB_PIPES_RATTLE,
	"gear_turn": AMB_GEAR_TURN,
	"electric_hum": AMB_ELECTRIC_HUM,
	# Nature
	"rain_window": AMB_RAIN_WINDOW,
	"wind_trees": AMB_WIND_TREES,
	"water_stream": AMB_WATER_STREAM,
	# Body
	"breath_own": AMB_BREATH_OWN,
	"heartbeat_own": AMB_HEARTBEAT_OWN,
	"footstep_own": AMB_FOOTSTEP_OWN,
	# Indoor
	"fan_hum": AMB_FAN_HUM,
	"fridge_drone": AMB_FRIDGE_DRONE,
	"clock_grandma": AMB_CLOCK_GRANDMA,
	# Outdoor
	"dog_bark_far": AMB_DOG_BARK_FAR,
	"car_pass": AMB_CAR_PASS,
	"voices_distant": AMB_VOICES_DISTANT,
}

# Loop layers (auto-play on _ready). One-shot layers (timed triggers) live
# in AMBIENT_ONESHOT_IDS and are dispatched by the scheduler.
const AMBIENT_LOOP_IDS := [
	"rain_window",
]
const AMBIENT_ONESHOT_IDS := [
	"clock_parlor",
	"clock_hall",
	"clock_kitchen",
	"rat_scratch",
	"wood_creak",
	"dog_bark",
	"car_street",
	"pipes_drip",
	"furniture_settle",
	"gear_turn",
	"footstep_own",
	"dog_bark_far",
	"car_pass",
]

# Procedural stingers for chase / hide / tension moments. All generated on
# first use (or at boot via _ensure_audio_files), saved as .tres files
# alongside the original stinger_a/b/c set. Each id maps to (path, duration).
const STINGER_GHOST_BREATH_PATH := "res://assets/audio/stinger_ghost_breath.tres"
const STINGER_METAL_SCRAPE_PATH := "res://assets/audio/stinger_metal_scrape.tres"
const STINGER_DOLL_LAUGH_PATH := "res://assets/audio/stinger_doll_laugh.tres"
const STINGER_WOLF_HOWL_PATH := "res://assets/audio/stinger_wolf_howl.tres"
const STINGER_DRIP_2_PATH := "res://assets/audio/stinger_drip_2.tres"
const STINGER_STATIC_BURST_PATH := "res://assets/audio/stinger_static_burst.tres"
const STINGER_BONE_CRACK_PATH := "res://assets/audio/stinger_bone_crack.tres"
const STINGER_WIND_GUST_STRONG_PATH := "res://assets/audio/stinger_wind_gust_strong.tres"
const STINGER_CLOCK_CHIME_PATH := "res://assets/audio/stinger_clock_chime.tres"
const STINGER_HEART_STOP_PATH := "res://assets/audio/stinger_heart_stop.tres"
const STINGER_TAPE_REWIND_PATH := "res://assets/audio/stinger_tape_rewind.tres"
const STINGER_PHONE_RING_LOUD_PATH := "res://assets/audio/stinger_phone_ring_loud.tres"
const STINGER_GLASS_SHATTER_PATH := "res://assets/audio/stinger_glass_shatter.tres"
const STINGER_CHILD_SCREAM_PATH := "res://assets/audio/stinger_child_scream.tres"
const STINGER_DEEP_GROAN_PATH := "res://assets/audio/stinger_deep_groan.tres"
# Rooster crow — used by the Act 4 -> Morning transition beat (scary
# choreographer). A single clear "cock-a-doodle-doo" so the player hears
# the dawn breaking without it sounding like another stinger.
const STINGER_ROOSTER_CROW_PATH := "res://assets/audio/generated/stinger_rooster_crow.tres"

# id -> resource path. Centralised registry so play_stinger_by_id can look up
# any procedural stinger in the set without callers caring about filenames.
const STINGER_REGISTRY := {
	"ghost_breath": STINGER_GHOST_BREATH_PATH,
	"metal_scrape": STINGER_METAL_SCRAPE_PATH,
	"doll_laugh": STINGER_DOLL_LAUGH_PATH,
	"wolf_howl": STINGER_WOLF_HOWL_PATH,
	"drip_2": STINGER_DRIP_2_PATH,
	"static_burst": STINGER_STATIC_BURST_PATH,
	"bone_crack": STINGER_BONE_CRACK_PATH,
	"wind_gust_strong": STINGER_WIND_GUST_STRONG_PATH,
	"clock_chime": STINGER_CLOCK_CHIME_PATH,
	"heart_stop": STINGER_HEART_STOP_PATH,
	"tape_rewind": STINGER_TAPE_REWIND_PATH,
	"phone_ring_loud": STINGER_PHONE_RING_LOUD_PATH,
	"glass_shatter": STINGER_GLASS_SHATTER_PATH,
	"child_scream": STINGER_CHILD_SCREAM_PATH,
	"deep_groan": STINGER_DEEP_GROAN_PATH,
	"rooster_crow": STINGER_ROOSTER_CROW_PATH,
}

const HEARTBEAT_RANGE := 8.0

# ---------------------------------------------------------------------------
# Audio levels — master limiter, master compressor, sub-bass boost, vocal
# clarity EQ, and dynamic bass swell. All values are in dB where applicable.
# ---------------------------------------------------------------------------
# Master limiter (always on): prevents clipping when stingers, footsteps and
# voice overlap. ceiling_db caps the absolute peak; soft_clip_db adds a soft
# knee so transient peaks roll off instead of squaring off.
const MASTER_LIMITER_CEILING_DB := -0.3
const MASTER_LIMITER_THRESHOLD_DB := -1.5
const MASTER_LIMITER_SOFT_CLIP_DB := 1.5
# Master compressor (always on): evens out loud vs quiet sections. Threshold
# is conservative so a quiet room stays quiet; ratio of 4:1 catches the
# peaks without pumping the dynamic range.
const MASTER_COMPRESSOR_THRESHOLD_DB := -18.0
const MASTER_COMPRESSOR_RATIO := 4.0
const MASTER_COMPRESSOR_ATTACK_US := 8.0
const MASTER_COMPRESSOR_RELEASE_MS := 120.0
const MASTER_COMPRESSOR_GAIN_DB := 2.0  # makeup gain so compressed peaks match
# Sub-bass boost (headphones only). Adds a low-shelf at 80Hz with +5dB gain
# so headphone listeners get the full weight of stinger sub-drops and the
# heartbeat. Always present on the bus; toggled via set_headphones().
const SUB_BASS_FREQ_HZ := 80.0
const SUB_BASS_GAIN_DB_HEADPHONES := 5.0
const SUB_BASS_GAIN_DB_OFF := 0.0
# Vocal clarity EQ: a peak filter centred at 2.5kHz (presence range) with
# +3dB boost so whispered voice lines cut through ambient drone / wind.
# A small dip at 400Hz (mud range) reduces boxiness in the procedurally
# generated voice.
const VOCAL_CLARITY_FREQ_HZ := 2500.0
const VOCAL_CLARITY_GAIN_DB := 3.0
const VOCAL_CLARITY_Q := 1.0
const VOCAL_MUD_FREQ_HZ := 400.0
const VOCAL_MUD_GAIN_DB := -1.5
# Dynamic bass: when chase mode is on, the Music bus gets a slow LFO
# swell (0.15Hz, +/-3dB on the shelf gain) so the bass feels like it's
# breathing. When chase is off, the music settles to a flat shelf.
const CHASE_BASS_LFO_HZ := 0.15
const CHASE_BASS_SWELL_DB := 3.0
const CHASE_BASS_SHELF_HZ := 100.0
const CHASE_BASS_SHELF_GAIN_ON := 4.0
const CHASE_BASS_SHELF_GAIN_OFF := 0.0

# State for runtime effects.
var _chase_active: bool = false
var _headphones_active: bool = false
var _chase_tween: Tween = null
var _chase_phase: float = 0.0  # LFO phase for the bass swell
# Effect handles so we can reconfigure at runtime without rebuilding buses.
var _master_limiter: AudioEffectLimiter = null
var _master_compressor: AudioEffectCompressor = null
var _sub_bass_eq: AudioEffectLowShelfFilter = null
var _voice_clarity_eq: AudioEffectEQ6 = null
var _chase_bass_eq: AudioEffectLowShelfFilter = null

# Procedural music tracks (10 themes for menu / intro / acts / endings).
# All generated on first use; saved as .tres under assets/audio/music/.
const MUSIC_DIR := "res://assets/audio/real/music/"
const MUSIC_MENU := "res://assets/audio/real/music/menu_horror_drone.ogg"   # real CC0 psychological dread drone
const MUSIC_INTRO := MUSIC_DIR + "intro_piano.ogg"          # 42s sad piano (CC0 Freesound #859607)
const MUSIC_ACT1 := MUSIC_DIR + "act1_lonely.ogg"           # 48s lonely dark strings (CC0 #507741)
const MUSIC_ACT2 := MUSIC_DIR + "act2_dread.ogg"            # 48s increasing dread (CC0 #387223)
const MUSIC_ACT3 := MUSIC_DIR + "act3_chase.ogg"            # 48s urgent suspense (CC0 #387221)
const MUSIC_ACT4 := MUSIC_DIR + "act4_climax.ogg"           # 48s dark climax (CC0 #387222)
const MUSIC_ENDING_A := MUSIC_DIR + "ending_a_sunrise.ogg"  # 36s sunrise (CC0 #547381)
const MUSIC_ENDING_B := MUSIC_DIR + "ending_b_sad.ogg"      # 30.5s sad loop (CC0 #844461)
const MUSIC_ENDING_C := MUSIC_DIR + "ending_c_revelation.ogg" # 32.5s revelation (CC0 #813038)
const MUSIC_ENDING_D := MUSIC_DIR + "ending_d_bittersweet.ogg" # 32.5s bittersweet (CC0 #844459)

# id -> resource path. Public lookup so callers can play any theme by id.
const MUSIC_REGISTRY := {
	"menu": MUSIC_MENU,
	"intro": MUSIC_INTRO,
	"act1": MUSIC_ACT1,
	"act2": MUSIC_ACT2,
	"act3": MUSIC_ACT3,
	"act4": MUSIC_ACT4,
	"ending_a": MUSIC_ENDING_A,
	"ending_b": MUSIC_ENDING_B,
	"ending_c": MUSIC_ENDING_C,
	"ending_d": MUSIC_ENDING_D,
}

# Per-track target duration in seconds (used by generators + docs).
const MUSIC_DURATIONS := {
	"menu": 30.0,
	"intro": 45.0,
	"act1": 60.0,
	"act2": 60.0,
	"act3": 60.0,
	"act4": 60.0,
	"ending_a": 30.0,
	"ending_b": 30.0,
	"ending_c": 45.0,
	"ending_d": 45.0,
}

# ---------------------------------------------------------------------------
# TENSION MUSIC LAYERS (5 responsive layers for the TENSION MUSIC LEAD pass).
# Each layer fades in / out based on the current Tension.get_tension() value
# (0..1). The 5 layers are stacked so the music dynamically responds to how
# pressured the moment feels:
#
#   calm_drone     tension < 0.30  -> low ambient hum (55Hz + 55.7Hz detune)
#   tense_hum      0.30..0.70     -> higher hum (110Hz + 220Hz pulse)
#   panic_strings  tension > 0.70  -> violin-like (440Hz w/ vibrato + harmonics)
#   stinger_music  one-shot       -> brief music spike on scares (loud swell)
#   silence_music  toggle         -> fades all music to silence during quiet
#
# Each layer lives on its own AudioStreamPlayer on the Music bus. They cross-
# fade continuously (volume_db per layer tracks tension) so the player hears
# the music texture change smoothly as the house closes in. The stinger_music
# layer is a one-shot triggered by scare systems; silence_music suppresses
# all 4 ambient layers via a multiplicative gate.
# ---------------------------------------------------------------------------
const MUSIC_CALM_DRONE_PATH := MUSIC_DIR + "calm_drone.ogg"        # 30s loop (CC0 #700511)
const MUSIC_TENSE_HUM_PATH := MUSIC_DIR + "tense_hum.ogg"          # 36s loop (CC0 #448216)
const MUSIC_PANIC_STRINGS_PATH := MUSIC_DIR + "panic_strings.ogg"  # 36s loop (CC0 #642313)
const MUSIC_STINGER_SPIKE_PATH := MUSIC_DIR + "stinger_music.ogg"  # 1.5s one-shot (CC0 #271945)
# Silence is not a file; it's a logical layer (fades others to silence).

# id -> resource path. Public lookup so callers can reference any of the
# 4 ambient tension layers by id. Stinger + silence use trigger methods
# rather than an id (they're one-shot / state).
const TENSION_MUSIC_REGISTRY := {
	"calm_drone": MUSIC_CALM_DRONE_PATH,
	"tense_hum": MUSIC_TENSE_HUM_PATH,
	"panic_strings": MUSIC_PANIC_STRINGS_PATH,
}

# Target volume per layer (dB). The active layer sits near its target; the
# other layers cross-fade toward -80dB as the tension band shifts.
const TENSION_CALM_DB := -28.0          # subtle room tone
const TENSION_TENSE_DB := -14.0         # adaptive rise when Uncle is near
const TENSION_PANIC_DB := -9.0          # full chase music layer
const TENSION_STINGER_DB := -2.0        # loud scare spike
const TENSION_SILENCE_GATE_DB := -80.0  # when silent, layers fade to this
# Tension thresholds that switch the dominant layer. Same numbers as the brief.
const TENSION_CALM_MAX := 0.30          # below -> calm_drone dominant
const TENSION_TENSE_MAX := 0.70         # 0.30..0.70 -> tense_hum dominant
# Above TENSION_TENSE_MAX -> panic_strings dominant.
# Each layer cross-fades over a 1.5s window around its threshold so transitions
# feel smooth rather than stepped.
const TENSION_CROSSFADE_SECONDS := 1.5
# Stinger one-shot durations and cooldown so consecutive scares don't stack
# into a wall of overlapping spikes.
const TENSION_STINGER_DURATION := 1.0   # matches generator duration
const TENSION_STINGER_COOLDOWN := 0.5   # ignore re-trigger within this window

# Voice line paths (procedurally generated on first use).
const VOICE_DIR := "res://assets/audio/voice/"
const VOICE_CATCH := VOICE_DIR + "catch.tres"
const VOICE_ENDING_A := VOICE_DIR + "ending_a.tres"
const VOICE_ENDING_B := VOICE_DIR + "ending_b.tres"
const VOICE_ENDING_C := VOICE_DIR + "ending_c.tres"
const VOICE_ENDING_D := VOICE_DIR + "ending_d.tres"
const VOICE_LANDLINE_1 := VOICE_DIR + "landline_1.tres"
const VOICE_LANDLINE_2 := VOICE_DIR + "landline_2.tres"
const VOICE_LANDLINE_3 := VOICE_DIR + "landline_3.tres"
const VOICE_SHH := VOICE_DIR + "shh.tres"
const VOICE_KNOCK := VOICE_DIR + "knock_warning.tres"

# 5 character voice variations — procedurally generated with distinct
# timbre / pitch / pacing per character. Each lives in its own .tres file
# so callers can play them by id without touching the shared voice line
# set above.
#   voice_mother       — The Mother      (female, higher pitch, 220Hz)
#   voice_grandmother  — The Grandmother (very old, slow, 95Hz)
#   voice_aarav        — Arham (child)   (320Hz, faster)
#   voice_stranger     — The Stranger    (distorted, 75Hz, heavy vibrato)
#   voice_house        — The House       (deep rumbling bass, 50Hz, slow)
const VOICE_MOTHER := VOICE_DIR + "voice_mother.tres"
const VOICE_GRANDMOTHER := VOICE_DIR + "voice_grandmother.tres"
const VOICE_ARHAM := VOICE_DIR + "voice_aarav.tres"
const VOICE_STRANGER := VOICE_DIR + "voice_stranger.tres"
const VOICE_HOUSE := VOICE_DIR + "voice_house.tres"

# id -> resource path. Centralised registry so play_character_voice() can
# look up any of the 5 character voices by id without callers hardcoding
# file paths.
const CHARACTER_VOICE_REGISTRY := {
	"voice_mother": VOICE_MOTHER,
	"voice_grandmother": VOICE_GRANDMOTHER,
	"voice_aarav": VOICE_ARHAM,
	"voice_stranger": VOICE_STRANGER,
	"voice_house": VOICE_HOUSE,
}

# Character voice ids in display order (used by get_character_voices()).
const CHARACTER_VOICE_IDS := [
	"voice_mother",
	"voice_grandmother",
	"voice_aarav",
	"voice_stranger",
	"voice_house",
]

# Per-line pitch jitter + word rate for voice generation. Slightly varies
# pitch per line so voice lines don't all sound identical.
const VOICE_LINE_PITCH := {
	"catch": 110.0,
	"ending_a": 116.0,
	"ending_b": 108.0,
	"ending_c": 113.0,
	"ending_d": 110.0,
	"landline_1": 124.0,  # higher pitch — the child
	"landline_2": 122.0,
	"landline_3": 119.0,
	"shh": 96.0,
	"knock_warning": 104.0,
	# Narrative moment voice lines (20 procedural). Each line has a distinct
	# pitch and a distinct character voice:
	#   Ravi      — warm, slightly low  (~99-110Hz)
	#   The Guest — eerie, broken      (~84-90Hz low or 119-132Hz high)
	#   Narrator  — calm mid           (~115-118Hz)
	"voice_welcome": 102.0,    # Ravi — warm
	"voice_door_open": 105.0,  # Ravi — calm instruction
	"voice_hungry": 121.0,     # The Guest — pleading, mid-high
	"voice_wait": 88.0,        # The Guest — low, hollow
	"voice_why": 126.0,        # The Guest — pleading, high
	"voice_sorry": 100.0,      # Ravi — heavy, apologetic
	"voice_stay": 93.0,        # The Guest — low command
	"voice_proud": 104.0,      # Ravi — gentle
	"voice_love": 106.0,       # Ravi — tender
	"voice_never": 90.0,       # The Guest — low, broken
	"voice_died": 84.0,        # The Guest — sub-bass
	"voice_watch": 108.0,      # Ravi — handover
	"voice_grandma": 110.0,    # Ravi — softer, reminiscing
	"voice_young": 128.0,      # The Guest — memory, high
	"voice_song": 115.0,       # Narrator — calm, even
	"voice_tea": 103.0,        # Ravi — domestic, warm
	"voice_food": 119.0,       # The Guest — cold scold
	"voice_sleep": 107.0,      # Ravi — bedtime
	"voice_dawn": 109.0,       # Ravi — relief
	"voice_goodbye": 86.0,     # The Guest — low farewell
	# Guest voice lines (10) — short, direct, varying pitch so each feels
	# like its own utterance. Word counts vary from 1 to 3 so generated
	# durations differ — pitch + word count give each its own sonic identity.
	"voice_thirsty": 118.0,    # The Guest — mid-high
	"voice_tired": 89.0,       # The Guest — low, exhausted
	"voice_alone": 85.0,       # The Guest — low, hollow
	"voice_come": 125.0,       # The Guest — bright beckon
	"voice_leave": 122.0,      # The Guest — high, sharp
	"voice_help": 115.0,       # The Guest — urgent, mid
	"voice_please": 98.0,      # The Guest — quiet plea
	"voice_thanks": 104.0,     # The Guest — calmer, grateful
	# Guest conversation pieces (5) — extended dialogue beyond the 10 short
	# voice lines above. Each carries its own pitch so the longer lines
	# still feel like distinct utterances — Narrator sits at a gentle mid,
	# Ravi stays warm, The Guest drops low for the patient, mournful lines.
	"voice_remember": 116.0,   # Narrator — gentle prompt
	"voice_promise": 94.0,     # Ravi — weighted, low vow
	"voice_table": 101.0,      # Ravi — domestic, present
	"voice_cold": 92.0,        # The Guest — low, shivering
	"voice_wait_long": 87.0,   # The Guest — hollow, drained
	# Guest emotional lines (5) — laugh / sigh / whisper / call / warning.
	# Each has a distinct pitch so the emotional read is consistent across
	# procedural re-generations and the player can hear the Guest's mood.
	"voice_guest_laugh": 130.0,   # The Guest — bright, brittle
	"voice_guest_sigh": 80.0,     # The Guest — low, heavy
	"voice_guest_whisper": 95.0,  # The Guest — hushed, urgent
	"voice_guest_call": 105.0,    # The Guest — beckoning
	"voice_guest_warning": 98.0,  # The Guest — sharp, alarmed
}
const VOICE_LINE_WORDS := {
	"catch": "There you are. Dinner's getting cold.",
	"ending_a": "Welcome home, Noor.",
	"ending_b": "You were never leaving.",
	"ending_c": "Just come home.",
	"ending_d": "There you are. Dinner's getting cold.",
	"landline_1": "Shh. He's sleeping.",
	"landline_2": "He never locked it. You just never tried the handle.",
	"landline_3": "Go down. He kept your plate warm.",
	"shh": "Shh. He's sleeping.",
	"knock_warning": "Don't open the door.",
	# Narrative moment voice lines (20). Each line has a distinct word count
	# so generated durations differ — a 2-word line is short, an 8-word
	# line is long. Word count and pitch together give each moment its own
	# sonic identity.
	"voice_welcome": "Welcome home, Noor.",
	"voice_door_open": "The door is open. Walk through.",
	"voice_hungry": "I'm so hungry.",
	"voice_wait": "I waited for you.",
	"voice_why": "Why did you leave?",
	"voice_sorry": "I'm sorry. For all of it.",
	"voice_stay": "Stay.",
	"voice_proud": "I'm proud of you.",
	"voice_love": "I love you.",
	"voice_never": "I never stopped loving you.",
	"voice_died": "I died waiting.",
	"voice_watch": "The watch is yours now.",
	"voice_grandma": "Dadi's here. She says hello.",
	"voice_young": "When you were young, you loved this song.",
	"voice_song": "Do you remember the song?",
	"voice_tea": "Tea's ready. Sweet, just how you like it.",
	"voice_food": "The food is getting cold.",
	"voice_sleep": "You can sleep now. I'll watch.",
	"voice_dawn": "Dawn is coming. We're safe.",
	"voice_goodbye": "Goodbye. For now. For always.",
	# Guest voice lines (10) — short, direct utterances.
	"voice_thirsty": "I'm so thirsty.",
	"voice_tired": "I'm so tired.",
	"voice_alone": "I'm so alone.",
	"voice_come": "Come here.",
	"voice_leave": "Leave.",
	"voice_help": "Help me.",
	"voice_please": "Please.",
	"voice_thanks": "Thank you.",
	# Guest emotional lines (5) — laugh / sigh / whisper / call / warning.
	# Word counts vary from 1 to 3 so generated durations differ from the
	# standard Guest utterance set; pitch + word count give each emotional
	# line its own sonic identity.
	"voice_guest_laugh": "Hehe...",
	"voice_guest_sigh": "Haaaaaah.",
	"voice_guest_whisper": "wait...",
	"voice_guest_call": "Noor...",
	"voice_guest_warning": "don't open that",
	# Guest conversation pieces (5) — longer lines that extend the Guest's
	# vocabulary beyond the short interjections above. Word counts vary from
	# 4 to 7 so generated durations differ, giving each its own sonic identity.
	"voice_remember": "Do you remember the song?",
	"voice_promise": "I promised I would stay.",
	"voice_table": "The table is set.",
	"voice_cold": "It's so cold in here.",
	"voice_wait_long": "I've been waiting. So long.",
}

# Ending special sound paths (also procedural, generated lazily).
const ENDING_DIR := "res://assets/audio/ending/"
const ENDING_CHORD := ENDING_DIR + "chord.tres"
const ENDING_WHISPER := ENDING_DIR + "whisper.tres"
const ENDING_RING := ENDING_DIR + "ring.tres"
const ENDING_TYPE := ENDING_DIR + "type_click.tres"

# Guest ambient vocalization paths (procedural humming variations, generated
# on first use). All play at random when the Guest is nearby and not chasing.
const VOCAL_DIR := "res://assets/audio/vocal/"
const VOCAL_LONG_LOW_HUM := VOCAL_DIR + "long_low_hum.tres"      # 4-6s gentle hum
const VOCAL_STUTTER_HUM := VOCAL_DIR + "stutter_hum.tres"        # 1-2s broken
const VOCAL_WHISPERED_SHH := VOCAL_DIR + "whispered_shh.tres"    # 2-3s repeated "shh"
const VOCAL_BREATHING := VOCAL_DIR + "breathing.tres"            # 3-4s inhale-exhale
const VOCAL_TAPPING := VOCAL_DIR + "tapping.tres"                # 3-4s finger taps
const VOCAL_HUM_WALK := VOCAL_DIR + "hum_walk.tres"              # 4s footsteps+hum
const VOCAL_SIGH := VOCAL_DIR + "sigh.tres"                      # 1s deep sigh
const VOCAL_HELLO := VOCAL_DIR + "hello_repeat.tres"             # 1.5s whispered "hello"
const VOCAL_COUNTING := VOCAL_DIR + "counting.tres"              # 3s whispered 1,2,3...
const VOCAL_DIFF_SONG := VOCAL_DIR + "different_song.tres"       # 4s alternate melody

# 5 guest whisper dialogue lines. Each is a procedurally generated utterance
# that maps to one of the 5 emotions the Guest can convey: apology, longing,
# anger, fear, joy. Wired through _get_vocal_stream() so callers (notably
# GuestVocalizer) can pick any of them by id.
const VOCAL_WHISPER_SORRY := VOCAL_DIR + "whisper_sorry.tres"    # 1.6s "I'm sorry, I didn't mean to scare you"
const VOCAL_WHISPER_MISS := VOCAL_DIR + "whisper_miss.tres"      # 2.0s "I miss you, where are you?"
const VOCAL_WHISPER_ANGRY := VOCAL_DIR + "whisper_angry.tres"    # 1.4s "Why did you leave me alone?"
const VOCAL_WHISPER_FEAR := VOCAL_DIR + "whisper_fear.tres"      # 1.8s "I heard something, did you?"
const VOCAL_WHISPER_JOY := VOCAL_DIR + "whisper_joy.tres"        # 1.6s "You came back, you came back"

# 10 additional Guest expressions (hum / sing / weep / mutter / growl /
# gasp / cough / sigh / laugh / tap). Each is procedurally generated on
# first use, with a duration matching the design brief. Wired through
# _get_vocal_stream() so GuestVocalizer can pick any of them by id.
const VOCAL_HUM := VOCAL_DIR + "hum.tres"              # 3.0s low soft hum
const VOCAL_SING := VOCAL_DIR + "sing.tres"            # 4.0s lullaby snippet
const VOCAL_WEEP := VOCAL_DIR + "weep.tres"            # 3.0s quiet weeping
const VOCAL_MUTTER := VOCAL_DIR + "mutter.tres"        # 2.0s indistinct mumbling
const VOCAL_GROWL := VOCAL_DIR + "growl.tres"          # 1.5s low growl
const VOCAL_GASP := VOCAL_DIR + "gasp.tres"            # 0.5s sudden sharp inhale
const VOCAL_COUGH := VOCAL_DIR + "cough.tres"          # 1.0s dry cough
const VOCAL_SIGH_LONG := VOCAL_DIR + "sigh_long.tres"  # 2.0s long exhale
const VOCAL_LAUGH := VOCAL_DIR + "laugh.tres"          # 1.5s soft sad laugh
const VOCAL_TAP := VOCAL_DIR + "tap.tres"              # 3.0s rhythmic tapping

const VOCAL_IDS := [
  "long_low_hum",
  "stutter_hum",
  "whispered_shh",
  "breathing",
  "tapping",
  "hum_walk",
  "sigh",
  "hello_repeat",
  "counting",
  "different_song",
  # 5 whisper dialogue variants — emotional utterances the Guest can fire
  # when the right narrative moment comes up (apology / longing / anger /
  # fear / joy).
  "whisper_sorry",
  "whisper_miss",
  "whisper_angry",
  "whisper_fear",
  "whisper_joy",
  # 10 additional Guest expressions (hum / sing / weep / mutter / growl /
  # gasp / cough / sigh / laugh / tap). Short, distinct utterances the
  # Guest can fire when nearby and not in chase / dormant.
  "hum",
  "sing",
  "weep",
  "mutter",
  "growl",
  "gasp",
  "cough",
  "sigh_long",
  "laugh",
  "tap",
]

var _sfx: AudioStreamPlayer
var _humming: AudioStreamPlayer3D
var _stinger: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _tv_static: AudioStreamPlayer
var _voice: AudioStreamPlayer
var _footstep_pool: Array[AudioStreamPlayer3D] = []
var _creak_pool: Array[AudioStreamPlayer3D] = []
var _vocal_pool: Array[AudioStreamPlayer3D] = []  # ambient hum variations
var _music_pool: Array[AudioStreamPlayer] = []  # crossfade pool (2 players)
var _music_loaded: Dictionary = {} # id -> AudioStream (cache)
var _music_current: String = ""    # id currently playing on _music_pool[0]
var _music_next: String = ""       # id fading in on _music_pool[1]
var _humming_pos: Vector3 = Vector3.ZERO
var _humming_active: bool = false
var _heart_timer: float = 0.0
var _heart_playing: bool = false
var _tv_static_on: bool = false
var _voice_loaded: Dictionary = {}  # id -> AudioStream (cache)
var _ending_loaded: Dictionary = {} # id -> AudioStream (cache)
var _vocal_loaded: Dictionary = {} # id -> AudioStream (cache)

# --- Tension music layers -----------------------------------------------
# Each ambient loop layer (calm / tense / panic) has its own player on the
# Music bus. The stinger one-shot layer uses a separate player so it can
# spike on top of whichever loop is currently dominant.
var _tens_calm_player: AudioStreamPlayer = null
var _tens_tense_player: AudioStreamPlayer = null
var _tens_panic_player: AudioStreamPlayer = null
var _tens_stinger_player: AudioStreamPlayer = null
var _tens_loaded: Dictionary = {}        # id -> AudioStream (cache)
# Cached target volumes (dB) per layer, recomputed each frame from tension.
var _tens_calm_vol: float = TENSION_CALM_DB
var _tens_tense_vol: float = -80.0
var _tens_panic_vol: float = -80.0
# Silence gate — when true, all 3 ambient layers are forced to -80dB so the
# music disappears for the duration of the quiet moment. Stinger bypasses
# the gate (scares must still be heard).
var _tens_silence_active: bool = false
var _story_score := preload("res://scripts/systems/story_soundscape.gd").new()
# Stinger cooldown (in seconds since the last fire) so consecutive scares
# don't pile up into a wall of overlapping spikes.
var _tens_stinger_cooldown: float = 0.0

# 10 ambient house layers — see AMBIENT_LAYER_REGISTRY. Each loop layer
# has its own dedicated player on the Ambient bus. One-shot layers share
# a small pool (4 players) so they can overlap without cutting each other
# off (eg. a dog bark at the same time as a furniture creak).
var _amb_loop_players: Dictionary = {}        # id -> AudioStreamPlayer
var _amb_oneshot_pool: Array[AudioStreamPlayer] = []
var _amb_loaded: Dictionary = {}              # id -> AudioStream (cache)
# Per-layer scheduler timers. Each one-shot layer has its own random
# interval so the house doesn't feel mechanical.
var _amb_oneshot_timers: Dictionary = {}      # id -> float (time until next)
# Per-clock-track player so each room has its own ticking clock running
# independently. These loop forever once started.
var _amb_clock_players: Dictionary = {}       # id -> AudioStreamPlayer
# Wind chimes uses a slow LFO fade so they breathe in and out instead of
# looping audibly.
var _amb_wind_chimes_tween: Tween = null

# Audio reflections — make the house feel larger by playing a delayed echo of
# every positional sound at the "other side" of the room. Each echo is
# scheduled 0.3-0.6s after the original, runs through a low-pass filter to
# suggest high-frequency absorption by a real wall, and is mixed at 30%
# volume. Reflection players reuse the same 3D node pool as the originals
# (footstep / creak / vocal / sfx pools) so we never spawn a player.
const REFLECTION_KEYS := ["footstep", "voice", "creak", "stinger", "heartbeat"]
const REFLECTION_DELAY_MIN := 0.3
const REFLECTION_DELAY_MAX := 0.6
const REFLECTION_VOLUME_SCALE := 0.30  # echo at 30% of original
# Approximate room offset for the "other side" echo. The echo sounds like it
# bounced off the far wall, so we push it across the room on a horizontal
# axis (X) with a small Y nudge so the listener hears depth, not a doubled
# sample at the same spot.
const REFLECTION_ROOM_OFFSET := Vector3(8.0, 0.4, -4.0)
const REFLECTION_LP_CUTOFF_HZ := 1400.0  # mild muffling (reflected highs absorbed by wall)
# Per-key reflection pool of dedicated AudioStreamPlayer3D nodes. Each one
# carries its own low-pass AudioEffectFilter, so the echo doesn't inherit
# the original's dry signal. Keyed by "footstep" / "voice" / "creak" /
# "stinger" / "heartbeat".
var _reflection_pool: Dictionary = {}        # key -> Array[AudioStreamPlayer3D]

# Live pitch multiplier (used by tension system). Affects voice + heartbeat.
var _voice_pitch: float = 1.0

func _ready() -> void:
	# Generate all audio files if missing (procedural — no external assets)
	_ensure_audio_files()
	# Ensure buses exist (helps when EditorScript hasn't been run yet).
	_ensure_buses()
	# Restore the player's Bluetooth latency choice (set on the Audio tab of Settings).
	# "== true" rather than bool(): the key is not in extra_prefs DEFAULTS yet, so the read can be null.
	_bluetooth_audio = ExtraPrefs.get_pref("bluetooth_audio_enabled") == true
	_load_output_latency_ms()
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = "SFX"
	add_child(_sfx)

	# Lullaby goes to Music bus so the stereo widener affects it
	_stinger = AudioStreamPlayer.new()
	_stinger.bus = "Music"
	_stinger.volume_db = 4.0
	add_child(_stinger)

	# Ambient drone → Ambient bus (low-pass, muffled)
	_ambient = AudioStreamPlayer.new()
	_ambient.bus = "Ambient"
	_ambient.autoplay = false
	_ambient.volume_db = -12.0
	add_child(_ambient)

	# Wind → Ambient bus (also muffled, like the drone)
	_wind = AudioStreamPlayer.new()
	_wind.bus = "Ambient"
	_wind.volume_db = -24.0
	add_child(_wind)

	# TV static → Ambient bus so it shares the muffled room tone
	_tv_static = AudioStreamPlayer.new()
	_tv_static.bus = "Ambient"
	_tv_static.volume_db = -12.0
	add_child(_tv_static)

	# Footstep pool (3 players to avoid cutting off rapid steps)
	for i in 3:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.max_distance = 24.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_footstep_pool.append(p)

	# Creak pool (2 players — doors occasionally overlap)
	for i in 2:
		var c := AudioStreamPlayer3D.new()
		c.bus = "SFX"
		c.max_distance = 32.0
		c.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(c)
		_creak_pool.append(c)

	# Vocal pool (3 players — ambient hum variations can stack briefly)
	for i in 3:
		var v := AudioStreamPlayer3D.new()
		v.bus = "Music"
		v.max_distance = 14.0
		add_child(v)
		_vocal_pool.append(v)

	# Music pool (2 players for A/B crossfade). Both on Music bus so the
	# stereo widener + reverb downstream catch the loops.
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "Music"
		m.volume_db = -80.0
		add_child(m)
		_music_pool.append(m)

	# Tension music layers (5 responsive layers). 3 looping players
	# (calm / tense / panic) + 1 stinger one-shot player, all on the Music
	# bus. They start muted (-80dB) and the per-frame tension crossfader
	# raises whichever layer(s) match the current band. The stinger player
	# stays muted at idle and is only fired by play_tension_stinger().
	_tens_calm_player = AudioStreamPlayer.new()
	_tens_calm_player.bus = "Music"
	_tens_calm_player.volume_db = -80.0
	add_child(_tens_calm_player)
	_tens_tense_player = AudioStreamPlayer.new()
	_tens_tense_player.bus = "Music"
	_tens_tense_player.volume_db = -80.0
	add_child(_tens_tense_player)
	_tens_panic_player = AudioStreamPlayer.new()
	_tens_panic_player.bus = "Music"
	_tens_panic_player.volume_db = -80.0
	add_child(_tens_panic_player)
	_tens_stinger_player = AudioStreamPlayer.new()
	_tens_stinger_player.bus = "Music"
	_tens_stinger_player.volume_db = -80.0
	add_child(_tens_stinger_player)
	# Pre-load streams (or generate) so the first frame doesn't have to wait
	# on disk I/O. Cached in _tens_loaded for repeat lookups.
	_ensure_tension_music_streams()

	# Humming 3D source → Music bus (so the stereo widener catches the lullaby)
	_humming = AudioStreamPlayer3D.new()
	_humming.bus = "Music"
	_humming.max_distance = 25.0
	add_child(_humming)
	_humming_active = false

	# Dedicated voice player → Voice bus (limiter)
	_voice = AudioStreamPlayer.new()
	_voice.bus = "Voice"
	_voice.volume_db = 4.0
	add_child(_voice)

	# Audio reflection pools — one shared AudioStreamPlayer3D per "key"
	# sound type (footstep / voice / creak / stinger / heartbeat). Players
	# are recycled (2 per key) so the reflection doesn't grow the node count.
	# Each echo runs through a dedicated low-pass to colour it like a wall
	# reflection (highs absorbed by the surface).
	for key in REFLECTION_KEYS:
		var arr: Array[AudioStreamPlayer3D] = []
		for i in 2:
			var r := AudioStreamPlayer3D.new()
			r.bus = "SFX"
			r.max_distance = 14.0
			add_child(r)
			arr.append(r)
		_reflection_pool[key] = arr

	# Autostart ambient drone + wind loop on game start
	if USE_SYNTH_AMBIENCE and ResourceLoader.exists(AMBIENT_PATH):
		set_ambient(load(AMBIENT_PATH), -18.0)
	if USE_SYNTH_AMBIENCE and ResourceLoader.exists(WIND_PATH):
		_wind.stream = load(WIND_PATH)
		_wind.play()

	# 10 ambient house layers — create dedicated players and a one-shot pool.
	# All on the Ambient bus so the muffled room tone is consistent.
	for id in AMBIENT_LOOP_IDS:
		var p := AudioStreamPlayer.new()
		p.bus = "Ambient"
		p.volume_db = -24.0
		p.autoplay = false
		add_child(p)
		_amb_loop_players[id] = p
	for id in ["clock_parlor", "clock_hall", "clock_kitchen"]:
		var cp := AudioStreamPlayer.new()
		cp.bus = "Ambient"
		cp.volume_db = -22.0
		cp.autoplay = false
		add_child(cp)
		_amb_clock_players[id] = cp
	for i in 4:
		var op := AudioStreamPlayer.new()
		op.bus = "Ambient"
		op.volume_db = -16.0
		add_child(op)
		_amb_oneshot_pool.append(op)
	# Initialise per-layer one-shot timers with randomised first-fires so
	# the layers don't all kick off at the exact same boot moment.
	for id in AMBIENT_ONESHOT_IDS:
		_amb_oneshot_timers[id] = _amb_initial_delay(id)
	# Start the loop layers (rain / wind-chimney / wind-chimes) and the
	# room clocks.
	_start_loop_layers()

	# Proximity-dread systems: the binaural low drone + the "hiding" mix
	# (ambient duck + wood muffle + close-SFX lift + muffled breath loop).
	# Built last so every bus this section depends on already exists.
	_init_dread_audio()

func _ensure_buses() -> void:
	# Create any missing buses (idempotent). Lets the manager work even if
	# the bus layout file wasn't loaded by the project (eg. headless tests).
	var names: Array[String] = ["Ambient", "Music", "SFX", "Voice", "GuestSFX"]
	for i in range(names.size()):
		var n: String = names[i]
		if AudioServer.get_bus_index(n) == -1:
			AudioServer.add_bus(AudioServer.bus_count)
			AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	_init_balance_effects()
	_init_level_effects()
	_init_audio_polish()
	_init_sound_enhancements()


# ---------------------------------------------------------------------------
# AUDIO BALANCE — 5 features added for the AUDIO BALANCE LEAD pass:
#   1. Dynamic range compression   (AudioEffectCompressor on SFX)
#   2. EQ presets                  (4 presets via 6-band EQ on SFX)
#   3. Reverb zones                (room-specific reverb on Master)
#   4. Sound occlusion             (low-pass filter on SFX, on-demand)
#   5. Listener orientation        (front/back gain computed each frame)
# ---------------------------------------------------------------------------

# Feature 1 — Dynamic range compression.
# Loud sounds get quieter, quiet sounds get louder. Applied to the SFX bus so
# transient stinger hits and the heartbeat don't clip while the footstep
# whispers are still audible.
const COMPRESSOR_THRESHOLD_DB := -18.0
const COMPRESSOR_RATIO := 4.0
const COMPRESSOR_ATTACK_US := 8.0
const COMPRESSOR_RELEASE_MS := 120.0
const COMPRESSOR_GAIN_DB := 2.0  # makeup gain so the SFX bed isn't pulled down
var _compressor: AudioEffectCompressor = null
var _compressor_enabled: bool = true

# Feature 2 — EQ presets. 4 settings, all driven through a single
# AudioEffectEQ6 on the SFX bus. 6 bands: 60 / 250 / 1k / 2.5k / 5k / 12k Hz.
# Each preset is a fixed gain array (dB per band). Default is "flat".
const EQ_PRESETS := {
	"flat":      [ 0.0,  0.0,  0.0,  0.0,  0.0,  0.0],
	"bass":      [ 6.0,  4.0,  1.0,  0.0,  0.0,  0.0],
	"treble":    [ 0.0,  0.0,  0.0,  1.0,  4.0,  6.0],
	"vocal":     [-1.0, -2.0,  1.0,  3.0,  2.0, -1.0],
}
var _eq: AudioEffectEQ6 = null
var _eq_current: String = "flat"

# Feature 3 — Reverb zones. Different rooms have different reverb tails.
# A zone is just (id, room_size, dry, wet). The master bus already has a
# reverb effect (set up by setup_audio_bus.gd); we re-use that effect and
# mutate it on the fly when a zone is requested. The lookup table maps
# the project's room ids to characteristic acoustic settings.
const REVERB_ZONES := {
	# id              room_size  dry    wet    damping  spread
	"default":   [0.40, 0.70, 0.30, 0.60, 0.70],
	"bathroom":  [0.20, 0.50, 0.55, 0.20, 0.95],   # small, hard, very reflective
	"kitchen":   [0.30, 0.65, 0.40, 0.50, 0.80],   # mid tile, medium reverb
	"dining":    [0.45, 0.75, 0.25, 0.65, 0.60],   # wood + tablecloth, less echo
	"hallway":   [0.60, 0.60, 0.50, 0.55, 0.85],   # long corridor, smeared
	"parlor":    [0.55, 0.70, 0.35, 0.70, 0.65],   # carpeted sitting room
	"bedroom":   [0.40, 0.80, 0.20, 0.75, 0.55],   # soft furnishings
	"basement":  [0.80, 0.55, 0.65, 0.30, 0.90],   # big, cold, concrete
}
var _reverb_zone_current: String = "default"
var _reverb_effect: AudioEffectReverb = null
var _reverb_effect_amb: AudioEffectReverb = null

# Feature 4 — Sound occlusion. When a 3D sound is "behind a wall" the
# player's raycast would tell us; the caller passes `occluded = true` and
# we lower the player's volume and apply a low-pass filter. We use a
# dedicated AudioEffectLowPassFilter on the SFX bus and toggle the cutoff
# frequency. When nothing is occluded, the cutoff is at the Nyquist limit
# (effectively bypass). When occluded, the cutoff drops to ~700Hz so the
# highs are attenuated as if behind drywall.
const OCCLUSION_OPEN_HZ := 20500.0
const OCCLUSION_MUFFLED_HZ := 700.0
const OCCLUSION_VOLUME_DB := -6.0
var _occlusion_lp: AudioEffectLowPassFilter = null
var _occlusion_active_count: int = 0  # how many sources are currently occluded

# Feature 5 — Listener orientation. Sounds in front of the camera are
# louder; sounds behind are quieter. The caller updates the listener
# forward each frame (from the Camera3D basis). apply_orientation_gain
# returns a volume_db offset the caller adds to the base volume.
# Front = 0dB, 90deg = -2dB, behind = -6dB. Front-most cone gets a
# small +1dB bonus for sub-30deg sources.
const ORIENT_FRONT_BONUS_DB := 1.0
const ORIENT_FRONT_BONUS_COS := 0.866  # ~30deg
const ORIENT_REAR_CUT_DB := -6.0
const ORIENT_REAR_COS := -0.30          # ~107deg — anything past this is "behind"
var _listener_forward: Vector3 = Vector3.FORWARD


func _init_balance_effects() -> void:
	# Add compressor on SFX bus (idempotent — skip if already there).
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx < 0:
		return
	# Helper: remove an effect by class name so we don't double-insert.
	# (We re-insert ours at the end of the bus chain.)
	_remove_effect_of_type(sfx_idx, "AudioEffectCompressor")
	_remove_effect_of_type(sfx_idx, "AudioEffectEQ6")
	_remove_effect_of_type(sfx_idx, "AudioEffectLowPassFilter")

	# 1) Compressor
	_compressor = AudioEffectCompressor.new()
	_compressor.threshold = COMPRESSOR_THRESHOLD_DB
	_compressor.ratio = COMPRESSOR_RATIO
	_compressor.attack_us = COMPRESSOR_ATTACK_US
	_compressor.release_ms = COMPRESSOR_RELEASE_MS
	_compressor.gain = COMPRESSOR_GAIN_DB
	AudioServer.add_bus_effect(sfx_idx, _compressor)
	# 2026-11-11: off. Stacked with the Master compressor it squashed every footstep/scare by ~13 dB and flattened the
	# dynamics a horror mix lives on. Measured: whole game ~35 dB too quiet with the old chain.
	AudioServer.set_bus_effect_enabled(sfx_idx, AudioServer.get_bus_effect_count(sfx_idx) - 1, false)

	# 2) EQ
	_eq = AudioEffectEQ6.new()
	_apply_eq_preset(_eq_current)
	AudioServer.add_bus_effect(sfx_idx, _eq)
	AudioServer.set_bus_effect_enabled(sfx_idx, AudioServer.get_bus_effect_count(sfx_idx) - 1, true)

	# 4) Occlusion low-pass (default open). Toggle cutoff to "muffle".
	_occlusion_lp = AudioEffectLowPassFilter.new()
	_occlusion_lp.cutoff_hz = OCCLUSION_OPEN_HZ
	_occlusion_lp.resonance = 0.5   # 0.5 = flat (Butterworth); 0.2 was over-damped and dulled the whole bus
	_occlusion_lp.gain = 1.0
	AudioServer.add_bus_effect(sfx_idx, _occlusion_lp)
	# Off unless something is actually muffled: even "open" at 20.5 kHz it cost ~20 dB on the SFX bus (2026-11-11).
	AudioServer.set_bus_effect_enabled(sfx_idx, AudioServer.get_bus_effect_count(sfx_idx) - 1, false)

	# 3) Reverb — find existing reverb on Master, cache reference.
	# The room reverb used to sit on Master, which wrapped the dialogue (Voice bus) and the music in a "hollow empty room".
	# It now lives on the SFX and Ambient buses only (world sounds); Voice and Music stay dry and close.
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		for k in range(AudioServer.get_bus_effect_count(master_idx) - 1, -1, -1):
			if AudioServer.get_bus_effect(master_idx, k) is AudioEffectReverb:
				AudioServer.remove_bus_effect(master_idx, k)
	var amb_idx := AudioServer.get_bus_index("Ambient")
	for bi in [sfx_idx, amb_idx]:
		if bi < 0:
			continue
		var rv := AudioEffectReverb.new()
		AudioServer.add_bus_effect(bi, rv)
		if bi == sfx_idx:
			_reverb_effect = rv
		else:
			_reverb_effect_amb = rv
	_apply_reverb_zone(_reverb_zone_current)

	# Audio polish lead — wire up the dedicated "ReverbSend" aux bus and the
	# 3-band EQ. Done in code so headless tests / new projects without the
	# bus layout .tres still get the audio polish surface.
	_ensure_reverb_send_bus()
	_ensure_polaris_eq()


func _remove_effect_of_type(bus_idx: int, type_name: String) -> void:
	# Walk the bus's effect chain and remove any effect whose class matches
	# the given class name. Idempotent — does nothing if not present.
	for k in range(AudioServer.get_bus_effect_count(bus_idx) - 1, -1, -1):
		var fx: AudioEffect = AudioServer.get_bus_effect(bus_idx, k)
		if fx == null:
			continue
		if fx.get_class() == type_name:
			AudioServer.remove_bus_effect(bus_idx, k)


# ----- Public API: feature 1 — dynamic range compression --------------------

func set_compression_enabled(enabled: bool) -> void:
	## Toggle the SFX-bus compressor. When disabled, loud transient hits may
	## clip but the quiet ambient details stay as-recorded.
	_compressor_enabled = enabled
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx < 0 or _compressor == null:
		return
	# The compressor was added as the first new effect; toggle the last
	# AudioEffectCompressor on the bus.
	for k in range(AudioServer.get_bus_effect_count(sfx_idx)):
		if AudioServer.get_bus_effect(sfx_idx, k) == _compressor:
			AudioServer.set_bus_effect_enabled(sfx_idx, k, enabled)
			return


func get_compression_enabled() -> bool:
	return _compressor_enabled


# ----- Public API: feature 2 — EQ presets -----------------------------------

func set_eq_preset(preset: String) -> void:
	## Switch the SFX bus EQ to one of the 4 presets: "flat", "bass",
	## "treble", "vocal". Unknown ids fall back to "flat".
	if not EQ_PRESETS.has(preset):
		push_warning("[Audio] Unknown EQ preset: " + preset + " (using flat)")
		preset = "flat"
	_eq_current = preset
	if _eq:
		_apply_eq_preset(preset)


func _apply_eq_preset(preset: String) -> void:
	var gains: Array = EQ_PRESETS[preset]
	# AudioEffectEQ6 has 6 bands; order is bands[0..5] (low → high).
	# Use frequency-band index when possible; fall back to setting all.
	for i in range(6):
		var g: float = float(gains[i])
		_eq.set_band_gain_db(i, g)


func get_eq_preset() -> String:
	return _eq_current


func get_eq_presets() -> Array:
	return EQ_PRESETS.keys()


# ----- Public API: feature 3 — reverb zones ---------------------------------

func set_reverb_zone(zone_id: String) -> void:
	## Switch the master bus reverb to a room-specific preset. Known zones:
	## default, bathroom, kitchen, dining, hallway, parlor, bedroom, basement.
	## Unknown ids fall back to "default".
	if not REVERB_ZONES.has(zone_id):
		push_warning("[Audio] Unknown reverb zone: " + zone_id + " (using default)")
		zone_id = "default"
	_reverb_zone_current = zone_id
	_apply_reverb_zone(zone_id)


func _apply_reverb_zone(zone_id: String) -> void:
	if _reverb_effect == null:
		return
	var p: Array = REVERB_ZONES[zone_id]
	# Order: room_size, dry, wet, damping, spread. Wet is scaled down: world sounds only, never a washed-out room.
	for rv in [_reverb_effect, _reverb_effect_amb]:
		if rv == null:
			continue
		rv.room_size = float(p[0])
		rv.dry = 1.0
		rv.wet = float(p[2]) * 0.45
		rv.damping = float(p[3])
		rv.spread = float(p[4])
		rv.predelay_msec = 18.0


func get_reverb_zone() -> String:
	return _reverb_zone_current


func get_reverb_zones() -> Array:
	return REVERB_ZONES.keys()


# ----- Public API: feature 4 — sound occlusion ------------------------------

func begin_occlusion() -> void:
	## Mark that one more 3D source is currently occluded. Call when a
	## raycast / trigger reports the player can't see the source.
	_occlusion_active_count = maxi(0, _occlusion_active_count + 1)
	_update_occlusion_filter()


func end_occlusion() -> void:
	## Mark that one fewer 3D source is occluded. When the count hits zero
	## the filter opens back up so un-muffled sounds are restored.
	_occlusion_active_count = maxi(0, _occlusion_active_count - 1)
	_update_occlusion_filter()


func set_occlusion(active: bool) -> void:
	## Convenience toggle: true == begin one occlusion source, false == end.
	if active:
		begin_occlusion()
	else:
		end_occlusion()


func is_occluded() -> bool:
	return _occlusion_active_count > 0


func get_occlusion_volume_offset_db() -> float:
	## Return the volume offset to apply to an occluded source. 0.0 when
	## nothing is occluded, -6dB when at least one source is muffled.
	if _occlusion_active_count > 0:
		return OCCLUSION_VOLUME_DB
	return 0.0


func _update_occlusion_filter() -> void:
	if _occlusion_lp == null:
		return
	var muffled := _occlusion_active_count > 0
	_occlusion_lp.cutoff_hz = OCCLUSION_MUFFLED_HZ if muffled else OCCLUSION_OPEN_HZ
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx < 0:
		return
	for k in AudioServer.get_bus_effect_count(sfx_idx):
		if AudioServer.get_bus_effect(sfx_idx, k) == _occlusion_lp:
			AudioServer.set_bus_effect_enabled(sfx_idx, k, muffled)


# ----- Public API: feature 5 — listener orientation -------------------------

func update_listener_orientation(forward: Vector3) -> void:
	## Call once per frame (or whenever the camera turns) with the camera's
	## forward vector (the -Z basis column in Godot 4). Stored for
	## apply_orientation_gain().
	if forward.length_squared() > 0.0001:
		_listener_forward = forward.normalized()


func get_listener_forward() -> Vector3:
	return _listener_forward


func apply_orientation_gain(source_pos: Vector3, listener_pos: Vector3) -> float:
	## Compute the volume_db offset to apply to a 3D source based on its
	## direction relative to the listener. Front = +1dB, side = 0dB,
	## behind = -6dB. Returns a value the caller adds to base volume_db.
	if _listener_forward == Vector3.ZERO:
		return 0.0
	var to_source: Vector3 = source_pos - listener_pos
	if to_source.length_squared() < 0.0001:
		return 0.0
	to_source = to_source.normalized()
	var cos_a: float = _listener_forward.dot(to_source)
	# Past the rear threshold → full rear cut.
	if cos_a <= ORIENT_REAR_COS:
		return ORIENT_REAR_CUT_DB
	# Within the front cone → small bonus.
	if cos_a >= ORIENT_FRONT_BONUS_COS:
		return ORIENT_FRONT_BONUS_DB
	# Otherwise smoothly interpolate from front bonus (cos=0.866) to
	# rear cut (cos=-0.30).
	var t: float = (cos_a - ORIENT_REAR_COS) / (ORIENT_FRONT_BONUS_COS - ORIENT_REAR_COS)
	return lerp(ORIENT_REAR_CUT_DB, ORIENT_FRONT_BONUS_DB, t)


func set_voice_pitch(pitch: float) -> void:
	## Public API — lets tension system pitch voice + heartbeat live.
	## 1.0 = normal. >1.0 = higher / faster (panic). <1.0 = lower / slower.
	_voice_pitch = clampf(pitch, 0.5, 2.0)
	if _voice and _voice.playing:
		_voice.pitch_scale = _voice_pitch

func play_sfx(stream: AudioStream, volume_db: float = 0.0) -> void:
	if stream:
		_sfx.stream = stream
		_sfx.volume_db = volume_db
		_sfx.play()

# ------------------------------------------------------------------------------
# MENU POLISH SFX (UI hook)
# Called from main_menu.gd whenever a menu-level SFX event fires. We accept
# a procedural stream + volume and route it through the SFX bus so all menu
# interactions share the same mix level.
# ------------------------------------------------------------------------------
func menu_sfx(kind: String, volume_db: float = -8.0) -> void:
	# kind: "click" | "hover" | "transition" | "open" | "close"
	# The main menu owns its own AudioStreamWAV generation so we do not
	# couple this manager to a specific UI; callers may pass a stream via
	# play_sfx() directly. menu_sfx() here exists as a documented hook
	# so other UI scripts (settings, credits, pause) can extend the same
	# vocabulary without inventing new function names.
	if kind == "" or kind == "none":
		return
	# Reserved for future shared SFX resources. Currently a no-op stub.
	push_warning("[Audio] menu_sfx stub called: " + kind)


# ---------------------------------------------------------------------------
# Audio reflections — play a sound AND its echo at the other side of the
# room after 0.3-0.6s. The echo runs through a dedicated low-pass so it
# sounds like the wall absorbed the highs. Volume of the echo is 30% of
# the original.
#
# Designed to make the house feel larger than the geometry actually is —
# every footstep / voice / creak / stinger / heartbeat now has a faint
# "is somebody else in the next room?" tail. Players shouldn't consciously
# notice it; it just gives the rooms a sense of volume.
# ---------------------------------------------------------------------------
func play_sound_with_reflection(sound: AudioStream, position: Vector3, volume_db: float = 0.0, pitch_scale: float = 1.0, key: String = "footstep") -> void:
	## Play the original sound AND schedule a wall-reflected echo.
	## `key` selects the reflection pool (must be one of REFLECTION_KEYS) so
	## different sound types don't fight for the same echo player.
	if sound == null:
		return
	# Play the original on the shared SFX player (positional 3D).
	play_sfx_3d(sound, position, volume_db, pitch_scale)
	# Schedule the echo via a one-shot SceneTreeTimer — no need to manage a
	# queue inside this autoload.
	var delay: float = randf_range(REFLECTION_DELAY_MIN, REFLECTION_DELAY_MAX)
	var t := get_tree().create_timer(delay)
	t.timeout.connect(_fire_reflection.bind(sound, position, volume_db, pitch_scale, key))


func _fire_reflection(sound: AudioStream, position: Vector3, volume_db: float, pitch_scale: float, key: String) -> void:
	## Internal — runs after the reflection delay. Picks a free echo player
	## from the per-key pool, places it at the "other side" of the room, and
	## plays the sound through the dedicated low-pass bus effect.
	if sound == null:
		return
	var arr: Array = _reflection_pool.get(key, [])
	if arr.is_empty():
		return
	var echo_pos: Vector3 = position + REFLECTION_ROOM_OFFSET
	var echo_vol: float = volume_db - 12.0  # ~30% amplitude (20*log10(0.30) ~= -10.5dB, give a hair more headroom)
	# Try to reuse a free player; otherwise steal the first one.
	var p: AudioStreamPlayer3D = null
	for r in arr:
		if not r.playing:
			p = r
			break
	if p == null:
		p = arr[0]
	p.global_position = echo_pos
	p.stream = sound
	p.volume_db = echo_vol
	p.pitch_scale = pitch_scale
	p.play()


func play_sfx_3d(sound: AudioStream, position: Vector3, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	## Internal helper — plays `sound` as a one-shot 3D source at `position`.
	## Picks from the footstep pool (3D, SFX bus) so callers don't have to
	## know which player owns positional playback.
	if sound == null:
		return
	if _footstep_pool.is_empty():
		return
	var p: AudioStreamPlayer3D = null
	for fp in _footstep_pool:
		if not fp.playing:
			p = fp
			break
	if p == null:
		p = _footstep_pool[0]
	p.global_position = position
	p.stream = sound
	p.volume_db = volume_db
	p.pitch_scale = pitch_scale
	p.play()


# ---------------------------------------------------------------------------
# Procedural VOICE LINES
# 110Hz fundamental + 2 harmonics + filtered noise + chest-resonance sub +
# per-word vibrato. Per-line pitch jitter so the voice doesn't sound robotic.
# Duration ~0.3s per word.
# ---------------------------------------------------------------------------
func play_voice(id: String, volume_db: float = 0.0) -> void:
	var stream := _get_voice_stream(id)
	if stream == null:
		return
	if _voice.playing:
		_voice.stop()
	_voice.stream = stream
	# Per-voice pitch jitter: each voice id has its own session-stable pitch
	# offset (derived from the session seed) so repeated playbacks of the
	# same line feel slightly different. _voice_pitch is the live tension
	# multiplier; we stack it on top of the per-voice offset.
	_voice.pitch_scale = _voice_pitch * _get_voice_pitch_jitter(id)
	_voice.volume_db = volume_db
	_voice.play()
	# Inform the ducking system that a voice line just started. The ducking
	# tick will fade the Music bus down by DUCK_AMOUNT_DB until the voice
	# finishes playing.
	_begin_voice_duck(stream.get_length() if stream != null else 1.0)


# ---------------------------------------------------------------------------
# Character voice API (5 character variations)
# Each character has its own dedicated pitch, pacing, and timbre. The
# generation routines below produce distinct waveforms (filtered noise,
# vibrato depth, harmonic ratios) so the five characters never sound
# alike, even when saying the same word.
# ---------------------------------------------------------------------------
func play_character_voice(id: String, volume_db: float = 0.0) -> void:
	## Play one of the 5 procedural character voices. IDs:
	##   voice_mother / voice_grandmother / voice_aarav
	##   voice_stranger / voice_house
	## Unknown ids are silently ignored so callers don't need to null-check.
	var stream := _get_character_voice_stream(id)
	if stream == null:
		return
	if _voice.playing:
		_voice.stop()
	_voice.stream = stream
	_voice.volume_db = volume_db
	# Each character keeps its own intrinsic pacing — do NOT scale by the
	# shared _voice_pitch (that's reserved for the standard voice lines).
	# A small live offset is still applied so the character voices still
	# feel reactive to chase / tension moments.
	var ps := 1.0
	match id:
		"voice_aarav": ps = 1.0 + (_voice_pitch - 1.0) * 0.5   # child speeds up faster
		"voice_stranger": ps = _voice_pitch                   # stranger tracks exactly
		"voice_grandmother": ps = 1.0 + (_voice_pitch - 1.0) * 0.25  # elder reacts slowly
		"voice_mother": ps = _voice_pitch                     # mother tracks exactly
		"voice_house": ps = 1.0 + (_voice_pitch - 1.0) * 0.2   # house barely shifts
	# Per-voice pitch jitter — same offset table as play_voice() so character
	# voices feel consistent with the standard voice set, but stacked on top
	# of the character's intrinsic pacing multiplier.
	ps *= _get_voice_pitch_jitter(id)
	_voice.pitch_scale = ps
	_voice.play()
	# Trigger audio ducking — character voices are rare so the dip is brief.
	_begin_voice_duck(stream.get_length() if stream != null else 1.0)


func _get_character_voice_stream(id: String) -> AudioStream:
	## Lazily generate / load the 5 character voice .tres files. Returns
	## null for unknown ids so callers can treat the API as safe.
	if not CHARACTER_VOICE_REGISTRY.has(id):
		return null
	if _voice_loaded.has(id):
		return _voice_loaded[id]
	var path: String = String(CHARACTER_VOICE_REGISTRY[id])
	if ResourceLoader.exists(path):
		var s: AudioStream = load(path)
		_voice_loaded[id] = s
		return s
	# Generate on demand. Each generator handles its own pitch, noise
	# colour, vibrato, and pacing.
	if not _can_generate_audio():
		return null
	if _can_generate_audio():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VOICE_DIR))
	match id:
		"voice_mother": _generate_voice_mother(path)
		"voice_grandmother": _generate_voice_grandmother(path)
		"voice_aarav": _generate_voice_aarav(path)
		"voice_stranger": _generate_voice_stranger(path)
		"voice_house": _generate_voice_house(path)
	if ResourceLoader.exists(path):
		var s2: AudioStream = load(path)
		_voice_loaded[id] = s2
		return s2
	return null


func get_character_voices() -> Array:
	## Return the list of all 5 character voice ids in registration order.
	return CHARACTER_VOICE_IDS


func _get_voice_stream(id: String) -> AudioStream:
	if _voice_loaded.has(id):
		return _voice_loaded[id]
	# Drop-in override: res://assets/audio/voice/custom/<id>.ogg replaces the
	# generated voice .tres (see the enemy-pass rendering sheet §4). Missing
	# files fall through to procedural generation unchanged.
	var custom := _custom_voice_override(id)
	if custom != null:
		_voice_loaded[id] = custom
		return custom
	var path := _voice_path_for_id(id)
	if ResourceLoader.exists(path):
		var s: AudioStream = load(path)
		_voice_loaded[id] = s
		return s
	# Generate on demand and save.
	if not _can_generate_audio():
		return null
	if _can_generate_audio():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VOICE_DIR))
	var pitch: float = float(VOICE_LINE_PITCH.get(id, 110.0))
	var text: String = String(VOICE_LINE_WORDS.get(id, "Hmm."))
	var sr := 22050
	var word_count := 1
	for w in text.split(" "):
		if w != "":
			word_count += 1
	var dur: float = maxf(0.5, float(word_count) * 0.3)
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Slight pitch wobble so it sounds like a person.
		var wobble: float = 1.0 + 0.04 * sin(t * 4.0 * TAU)
		var f0 := pitch * wobble
		# Word envelope: gate every ~0.30s for ~0.08s "silent gap" so words feel
		# distinct rather than a continuous drone.
		var slot := fmod(t, 0.30)
		var word_env: float = 1.0
		if slot < 0.04:
			word_env = slot / 0.04
		elif slot > 0.22:
			word_env = max(0.0, (0.30 - slot) / 0.08)
		# Overall fade-in/out so the line doesn't click on/off.
		var attack := clampf(t / 0.05, 0.0, 1.0)
		var release := clampf((dur - t) / 0.10, 0.0, 1.0)
		var env := attack * release * word_env
		# Fundamental + harmonics (softer 2nd, 3rd)
		var s := 0.0
		s += sin(t * f0 * TAU) * 0.28
		s += sin(t * (f0 * 2.0) * TAU) * 0.16
		s += sin(t * (f0 * 3.0) * TAU) * 0.09
		# Chest resonance — sub-octave fundamental at lower amplitude adds
		# body so the voice sounds like it's coming from a person, not a chip.
		s += sin(t * (f0 * 0.5) * TAU) * 0.10
		# Filtered breath noise (1-pole LP, very low cutoff)
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.06 * (wn - prev)
		s += prev * 0.18
		s = clampf(s * env * 0.78, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, path)
	_voice_loaded[id] = a
	return a


func _voice_path_for_id(id: String) -> String:
	match id:
		"catch": return VOICE_CATCH
		"ending_a": return VOICE_ENDING_A
		"ending_b": return VOICE_ENDING_B
		"ending_c": return VOICE_ENDING_C
		"ending_d": return VOICE_ENDING_D
		"landline_1": return VOICE_LANDLINE_1
		"landline_2": return VOICE_LANDLINE_2
		"landline_3": return VOICE_LANDLINE_3
		"shh": return VOICE_SHH
		# Narrative moment voice lines (20) — explicit paths so callers
		# (narrative triggers, ending sequences, flashback systems) get the
		# correct resource even if VOICE_DIR is re-pointed elsewhere.
		"voice_welcome":   return VOICE_DIR + "voice_welcome.tres"
		"voice_door_open": return VOICE_DIR + "voice_door_open.tres"
		"voice_hungry":    return VOICE_DIR + "voice_hungry.tres"
		"voice_wait":      return VOICE_DIR + "voice_wait.tres"
		"voice_why":       return VOICE_DIR + "voice_why.tres"
		"voice_sorry":     return VOICE_DIR + "voice_sorry.tres"
		"voice_stay":      return VOICE_DIR + "voice_stay.tres"
		"voice_proud":     return VOICE_DIR + "voice_proud.tres"
		"voice_love":      return VOICE_DIR + "voice_love.tres"
		"voice_never":     return VOICE_DIR + "voice_never.tres"
		"voice_died":      return VOICE_DIR + "voice_died.tres"
		"voice_watch":     return VOICE_DIR + "voice_watch.tres"
		"voice_grandma":   return VOICE_DIR + "voice_grandma.tres"
		"voice_young":     return VOICE_DIR + "voice_young.tres"
		"voice_song":      return VOICE_DIR + "voice_song.tres"
		"voice_tea":       return VOICE_DIR + "voice_tea.tres"
		"voice_food":      return VOICE_DIR + "voice_food.tres"
		"voice_sleep":     return VOICE_DIR + "voice_sleep.tres"
		"voice_dawn":      return VOICE_DIR + "voice_dawn.tres"
		"voice_goodbye":   return VOICE_DIR + "voice_goodbye.tres"
		# Guest voice lines (10) — explicit paths so callers get the correct
		# resource even if VOICE_DIR is re-pointed elsewhere.
		"voice_thirsty":   return VOICE_DIR + "voice_thirsty.tres"
		"voice_tired":     return VOICE_DIR + "voice_tired.tres"
		"voice_alone":     return VOICE_DIR + "voice_alone.tres"
		"voice_come":      return VOICE_DIR + "voice_come.tres"
		"voice_leave":     return VOICE_DIR + "voice_leave.tres"
		"voice_help":      return VOICE_DIR + "voice_help.tres"
		"voice_please":    return VOICE_DIR + "voice_please.tres"
		"voice_thanks":    return VOICE_DIR + "voice_thanks.tres"
		# Guest emotional lines (5) — explicit paths so callers get the
		# correct resource even if VOICE_DIR is re-pointed elsewhere.
		"voice_guest_laugh":    return VOICE_DIR + "voice_guest_laugh.tres"
		"voice_guest_sigh":     return VOICE_DIR + "voice_guest_sigh.tres"
		"voice_guest_whisper":  return VOICE_DIR + "voice_guest_whisper.tres"
		"voice_guest_call":     return VOICE_DIR + "voice_guest_call.tres"
		"voice_guest_warning":  return VOICE_DIR + "voice_guest_warning.tres"
		# Guest conversation pieces (5) — explicit paths so callers get the
		# correct resource even if VOICE_DIR is re-pointed elsewhere.
		"voice_remember":  return VOICE_DIR + "voice_remember.tres"
		"voice_promise":   return VOICE_DIR + "voice_promise.tres"
		"voice_table":     return VOICE_DIR + "voice_table.tres"
		"voice_cold":      return VOICE_DIR + "voice_cold.tres"
		"voice_wait_long": return VOICE_DIR + "voice_wait_long.tres"
		"knock_warning": return VOICE_KNOCK
		_: return VOICE_DIR + id + ".tres"


# ------------------------------------------------------------------------------
# TAPE AUDIO — the VHS recordings (res://assets/audio/voice/tape_<id>.ogg).
# Dedicated API on purpose: _voice_path_for_id() would route a "tape_<id>"
# lookup at a .tres and silently procedural-generate a fake voice instead of
# the real recording. This API plays the actual ogg and never writes to
# res:// — a missing file just returns 0.0 and the caller falls back to
# text-only pacing.
# ------------------------------------------------------------------------------
var _tape_audio: AudioStreamPlayer = null
var _tape_audio_loaded: Dictionary = {}   # id -> AudioStream cache


func _ensure_tape_audio_player() -> void:
	if _tape_audio == null:
		_tape_audio = AudioStreamPlayer.new()
		_tape_audio.bus = "Voice"
		_tape_audio.volume_db = 1.0
		add_child(_tape_audio)


func play_tape_audio(id: String, volume_db: float = 1.0) -> float:
	## Start a tape recording and return its length in seconds. Returns 0.0
	## when the ogg is missing — callers treat that as "no audio".
	_ensure_tape_audio_player()
	var s: AudioStream = null
	if _tape_audio_loaded.has(id):
		s = _tape_audio_loaded[id]
	else:
		var path := VOICE_DIR + "tape_" + id + ".ogg"
		if ResourceLoader.exists(path):
			s = load(path)
			_tape_audio_loaded[id] = s
	if s == null:
		_tape_audio.stop()
		return 0.0
	_tape_audio.stream = s
	_tape_audio.volume_db = volume_db
	_tape_audio.play()
	return s.get_length()


func stop_tape_audio() -> void:
	if _tape_audio != null and _tape_audio.playing:
		_tape_audio.stop()


func tape_audio_position() -> float:
	if _tape_audio != null and _tape_audio.playing:
		return _tape_audio.get_playback_position()
	return 0.0


func is_tape_audio_playing() -> bool:
	return _tape_audio != null and _tape_audio.playing


## While the story director runs, only its scripted scares sting (JumpScareFX, after a silence window). Random
## stingers from the old survival systems are dropped: one earned scare per act, never a random loud noise.
func _story_owns_scares() -> bool:
	return _cached_story_director() != null


func play_stinger(stream: AudioStream = null, volume_db: float = 3.0) -> void:
	if _story_owns_scares():
		return
	if stream == null:
		# Pick a random variant from the three pre-generated stingers
		var variants: Array[String] = [STINGER_A_PATH, STINGER_B_PATH, STINGER_C_PATH]
		var pick: String = variants[randi() % variants.size()]
		if ResourceLoader.exists(pick):
			stream = load(pick)
	if stream == null and ResourceLoader.exists(STINGER_PATH):
		# Only use the default when no explicit/variant recording was available
		stream = load(STINGER_PATH)
	if stream:
		_stinger.stream = stream
		_stinger.volume_db = minf(volume_db, -3.0)
		_stinger.play()

## Play a named procedural stinger (chase/hide/tension set). Returns true if
## a stream was loaded and dispatched. Falls back to a random classic stinger
## if the id is unknown so callers don't have to null-check.
func play_stinger_by_id(id: String, volume_db: float = 3.0) -> bool:
	if _story_owns_scares():
		return false
	var path: String = String(STINGER_REGISTRY.get(id, ""))
	if path == "":
		# Unknown id — fall back to the classic random stinger pick so the
		# gameplay moment still gets *something* audible.
		play_stinger(null, volume_db)
		return false
	if not ResourceLoader.exists(path):
		# Lazy-generate if missing (e.g. .tres deleted between boots).
		_generate_stinger_for_id(id, path)
	if ResourceLoader.exists(path):
		var s: AudioStream = load(path)
		_stinger.stream = s
		_stinger.volume_db = minf(volume_db, -3.0)
		_stinger.play()
		return true
	play_stinger(null, volume_db)
	return false

## --- Output latency (P2-11) ----------------------------------------------------
## Bluetooth headsets add about 150 ms that the engine does not report, so the player can opt in.
const BLUETOOTH_EXTRA_LATENCY_SEC := 0.15
var _bluetooth_audio: bool = false

## Seconds from the mixer producing a sound to the listener hearing it: the engine-reported
## output latency, plus the Bluetooth allowance when the player has enabled it.
func get_audio_latency_sec() -> float:
	var lat: float = AudioServer.get_output_latency()
	if _bluetooth_audio:
		lat += BLUETOOTH_EXTRA_LATENCY_SEC
	lat += float(_output_latency_ms) / 1000.0
	return maxf(lat, 0.0)

## Stored by the settings screen (and restored on boot from the saved settings).
func set_bluetooth_audio(enabled: bool) -> void:
	_bluetooth_audio = enabled

func is_bluetooth_audio() -> bool:
	return _bluetooth_audio

## Player-set extra output delay (Settings v2, Audio tab): 0-300 ms in 10 ms steps, added on
## top of the engine-reported latency. Saved to its own file so it survives a settings rewrite.
const OUTPUT_LATENCY_MAX_MS := 300
const OUTPUT_LATENCY_STEP_MS := 10
const OUTPUT_LATENCY_PATH := "user://audio_latency.cfg"
var _output_latency_ms: int = 0

func get_output_latency_ms() -> int:
	return _output_latency_ms

func set_output_latency_ms(ms: int) -> void:
	var snapped_ms := clampi(roundi(float(ms) / OUTPUT_LATENCY_STEP_MS) * OUTPUT_LATENCY_STEP_MS, 0, OUTPUT_LATENCY_MAX_MS)
	_output_latency_ms = snapped_ms
	var cf := ConfigFile.new()
	cf.set_value("audio", "output_latency_ms", snapped_ms)
	cf.save(OUTPUT_LATENCY_PATH)

func _load_output_latency_ms() -> void:
	var cf := ConfigFile.new()
	if cf.load(OUTPUT_LATENCY_PATH) == OK:
		_output_latency_ms = clampi(int(cf.get_value("audio", "output_latency_ms", 0)), 0, OUTPUT_LATENCY_MAX_MS)

## Start a stinger now and run `on_visual` after the output latency, so the picture lands
## with the sound instead of ahead of it. `on_visual` fires even when no stream was found
## (the caller decides what the picture shows). Timer ignores time scale, so slow motion
## does not stretch the delay.
func play_stinger_synced(id: String, on_visual: Callable, volume_db: float = 3.0) -> bool:
	var delay: float = get_audio_latency_sec()
	var ok: bool = play_stinger_by_id(id, volume_db)
	if not on_visual.is_valid():
		return ok
	if delay <= 0.0:
		on_visual.call()
		return ok
	var fire: Callable = func() -> void:
		if on_visual.is_valid():
			on_visual.call()
	get_tree().create_timer(delay, true, false, true).timeout.connect(fire, CONNECT_ONE_SHOT)
	return ok

## Dispatch a stinger generator by id for the lazy fallback path.
func _generate_stinger_for_id(id: String, path: String) -> void:
	if not _can_generate_audio():
		return
	if _can_generate_audio():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/audio/"))
	match id:
		"ghost_breath": _generate_stinger_ghost_breath(path)
		"metal_scrape": _generate_stinger_metal_scrape(path)
		"doll_laugh": _generate_stinger_doll_laugh(path)
		"wolf_howl": _generate_stinger_wolf_howl(path)
		"drip_2": _generate_stinger_drip_2(path)
		"static_burst": _generate_stinger_static_burst(path)
		"bone_crack": _generate_stinger_bone_crack(path)
		"wind_gust_strong": _generate_stinger_wind_gust_strong(path)
		"clock_chime": _generate_stinger_clock_chime(path)
		"heart_stop": _generate_stinger_heart_stop(path)
		"tape_rewind": _generate_stinger_tape_rewind(path)
		"phone_ring_loud": _generate_stinger_phone_ring_loud(path)
		"glass_shatter": _generate_stinger_glass_shatter(path)
		"child_scream": _generate_stinger_child_scream(path)
		"deep_groan": _generate_stinger_deep_groan(path)
		"rooster_crow": _generate_stinger_rooster_crow(path)

func set_ambient(stream: AudioStream, volume_db: float = -12.0) -> void:
	if stream:
		_ambient.stream = stream
		_ambient.volume_db = volume_db
		_ambient.play()

func play_tv_static(on: bool) -> void:
	_tv_static_on = on
	if on:
		if ResourceLoader.exists(TV_STATIC_PATH):
			_tv_static.stream = load(TV_STATIC_PATH)
		_tv_static.play()
	else:
		_tv_static.stop()

func start_humming(pos: Vector3 = Vector3.ZERO, stream: AudioStream = null) -> void:
	if stream == null and ResourceLoader.exists(LULLABY_PATH):
		stream = load(LULLABY_PATH)
	if stream:
		_humming.stream = stream
	_humming_active = true
	_humming_pos = pos
	_humming.global_position = pos
	if _humming.stream:
		# Fade the lullaby in from silence — the hum should feel like it
		# was always there, not announce itself.
		_humming.volume_db = -30.0
		_humming.play()
		var tween := create_tween()
		tween.tween_property(_humming, "volume_db", -14.0, 6.0)

func stop_humming() -> void:
	_humming_active = false
	if _humming != null and is_instance_valid(_humming):
		_humming.stop()

func play_creak(position: Vector3, pitch_jitter: float = 1.0) -> void:
	var stream: AudioStream = null
	if ResourceLoader.exists(CREAK_PATH):
		stream = load(CREAK_PATH)
	if stream == null:
		return
	# Procedural per-door pitch variation so each creak sounds distinct.
	# pitch_jitter 0.85..1.15 in 5-cent steps.
	var ps := clampf(pitch_jitter, 0.85, 1.15)
	for c in _creak_pool:
		if not c.playing:
			c.global_position = position
			c.stream = stream
			c.volume_db = 0.0
			c.pitch_scale = ps
			c.play()
			return
	var oldest := _creak_pool[0]
	oldest.global_position = position
	oldest.stream = stream
	oldest.volume_db = 0.0
	oldest.pitch_scale = ps
	oldest.play()

# ---------------------------------------------------------------------------
# SFX category play API -- play_sfx_by_id / play_sfx_in_category / etc.
# Routes through the SFX bus so the new wood/glass/fabric/metal/water
# sounds share the same compressor, EQ and occlusion filter as the existing
# stingers. Cache mirrors the STINGER_REGISTRY lazy-load pattern so callers
# don't pay the disk I/O on every trigger.
# ---------------------------------------------------------------------------
var _sfx_loaded: Dictionary = {}  # id -> AudioStream

func _get_sfx_stream(id: String) -> AudioStream:
	if not SFX_REGISTRY.has(id):
		return null
	if _sfx_loaded.has(id):
		return _sfx_loaded[id]
	var path: String = String(SFX_REGISTRY[id])
	if ResourceLoader.exists(path):
		var s: AudioStream = load(path)
		_sfx_loaded[id] = s
		return s
	return null

func play_sfx_by_id(id: String, volume_db: float = 0.0, pitch_scale: float = 1.0) -> bool:
	## Play a named procedural interaction sound by id. Unknown ids are
	## silently ignored so callers don't have to null-check. Returns true
	## if a stream was loaded and dispatched.
	var stream := _get_sfx_stream(id)
	if stream == null:
		return false
	_sfx.stream = stream
	_sfx.volume_db = volume_db
	_sfx.pitch_scale = pitch_scale
	_sfx.play()
	return true

func play_sfx_in_category(category: String, volume_db: float = 0.0, pitch_scale: float = 1.0) -> bool:
	## Pick a random variant within a category ("wood" / "glass" / "fabric" /
	## "metal" / "water") and play it. Returns false if the category is
	## unknown or the picked stream failed to load.
	var ids: Array = SFX_CATEGORY_IDS.get(category, [])
	if ids.is_empty():
		return false
	var pick: String = ids[randi() % ids.size()]
	return play_sfx_by_id(pick, volume_db, pitch_scale)

func play_sfx_3d_by_id(id: String, position: Vector3, volume_db: float = 0.0, pitch_scale: float = 1.0) -> bool:
	## Play a named SFX as a positional 3D source at `position`. Uses the
	## shared footstep pool (3D, SFX bus) so callers don't have to manage
	## players. Falls back to non-positional if the pool is unavailable.
	var stream := _get_sfx_stream(id)
	if stream == null:
		return false
	if _footstep_pool.is_empty():
		return play_sfx_by_id(id, volume_db, pitch_scale)
	var p: AudioStreamPlayer3D = null
	for fp in _footstep_pool:
		if not fp.playing:
			p = fp
			break
	if p == null:
		p = _footstep_pool[0]
	p.global_position = position
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch_scale
	p.play()
	return true

func get_sfx_ids() -> Array:
	## Return all 15 SFX ids in registry order (for debug / iteration).
	return SFX_REGISTRY.keys()

func get_sfx_categories() -> Array:
	## Return all 5 category names ("wood" / "glass" / "fabric" / "metal" / "water").
	return SFX_CATEGORY_IDS.keys()

# ------------------------------------------------------------------------------
# Guest ambient vocalizations — 10 procedural humming variations played at
# random while the Guest is nearby, not chasing, and not in DORMANT.
# Volume scales with distance: louder near 1m, faded near 10m.
# ------------------------------------------------------------------------------
func play_guest_vocalization(id: String, position: Vector3 = Vector3.INF, volume_db: float = -10.0) -> void:
	var stream := _get_vocal_stream(id)
	if stream == null:
		return
	if _vocal_pool.is_empty():
		return
	# Pick a free player from the pool; otherwise recycle the oldest.
	var p: AudioStreamPlayer3D = null
	for v in _vocal_pool:
		if not v.playing:
			p = v
			break
	if p == null:
		p = _vocal_pool[0]
	p.global_position = position
	p.stream = stream
	p.volume_db = volume_db
	# Subtle 5% pitch jitter so repeats of the same id don't feel mechanical.
	p.pitch_scale = randf_range(0.95, 1.05)
	p.play()


## Drop-in override probe for guest/AI voice lines. Directory contract:
## res://assets/audio/voice/custom/<id>.ogg — checked ahead of every
## procedural generator; cache handled by each caller. From the enemy-pass
## rendering sheet (TheUncle_AI_Review_Pack/07_ENEMY_SYSTEMS_PASS, §4).
func _custom_voice_override(id: String) -> AudioStream:
	var p := VOICE_DIR + "custom/" + id + ".ogg"
	if ResourceLoader.exists(p):
		return load(p)
	return null


func _get_vocal_stream(id: String) -> AudioStream:
	# Curated nonverbal CC0 recordings take precedence; spoken override IDs are unchanged.
	var recorded: AudioStream = RecordedSFX.stream("res://assets/audio/vocal/" + id + ".tres")
	if recorded != null:
		_vocal_loaded[id] = recorded
		return recorded
	if _vocal_loaded.has(id):
		return _vocal_loaded[id]
	# Drop-in override: a real recording at
	# res://assets/audio/voice/custom/<id>.ogg beats the generated synth.
	# A missing file falls straight through to the procedural pipeline.
	var custom := _custom_voice_override(id)
	if custom != null:
		_vocal_loaded[id] = custom
		return custom
	var path: String
	match id:
		"long_low_hum": path = VOCAL_LONG_LOW_HUM
		"stutter_hum": path = VOCAL_STUTTER_HUM
		"whispered_shh": path = VOCAL_WHISPERED_SHH
		"breathing": path = VOCAL_BREATHING
		"tapping": path = VOCAL_TAPPING
		"hum_walk": path = VOCAL_HUM_WALK
		"sigh": path = VOCAL_SIGH
		"hello_repeat": path = VOCAL_HELLO
		"counting": path = VOCAL_COUNTING
		"different_song": path = VOCAL_DIFF_SONG
		"whisper_sorry": path = VOCAL_WHISPER_SORRY
		"whisper_miss": path = VOCAL_WHISPER_MISS
		"whisper_angry": path = VOCAL_WHISPER_ANGRY
		"whisper_fear": path = VOCAL_WHISPER_FEAR
		"whisper_joy": path = VOCAL_WHISPER_JOY
		"hum": path = VOCAL_HUM
		"sing": path = VOCAL_SING
		"weep": path = VOCAL_WEEP
		"mutter": path = VOCAL_MUTTER
		"growl": path = VOCAL_GROWL
		"gasp": path = VOCAL_GASP
		"cough": path = VOCAL_COUGH
		"sigh_long": path = VOCAL_SIGH_LONG
		"laugh": path = VOCAL_LAUGH
		"tap": path = VOCAL_TAP
		_: return null
	if ResourceLoader.exists(path):
		var s: AudioStream = load(path)
		_vocal_loaded[id] = s
		return s
	# Generate on demand.
	if not _can_generate_audio():
		return null
	if _can_generate_audio():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VOCAL_DIR))
	match id:
		"long_low_hum": _generate_long_low_hum(path)
		"stutter_hum": _generate_stutter_hum(path)
		"whispered_shh": _generate_whispered_shh(path)
		"breathing": _generate_breathing_vocal(path)
		"tapping": _generate_tapping(path)
		"hum_walk": _generate_hum_walk(path)
		"sigh": _generate_sigh(path)
		"hello_repeat": _generate_hello_repeat(path)
		"counting": _generate_counting(path)
		"different_song": _generate_different_song(path)
		"whisper_sorry": _generate_whisper_sorry(path)
		"whisper_miss": _generate_whisper_miss(path)
		"whisper_angry": _generate_whisper_angry(path)
		"whisper_fear": _generate_whisper_fear(path)
		"whisper_joy": _generate_whisper_joy(path)
		"hum": _generate_hum(path)
		"sing": _generate_sing(path)
		"weep": _generate_weep(path)
		"mutter": _generate_mutter(path)
		"growl": _generate_growl(path)
		"gasp": _generate_gasp(path)
		"cough": _generate_cough(path)
		"sigh_long": _generate_sigh_long(path)
		"laugh": _generate_laugh(path)
		"tap": _generate_tap(path)
	if ResourceLoader.exists(path):
		var s2: AudioStream = load(path)
		_vocal_loaded[id] = s2
		return s2
	return null

# ------------------------------------------------------------------------------
# Ending special sounds (procedural). Lazily generated, cached in _ending_loaded.
# Used by ending_sequences.gd for the four endings.
# ------------------------------------------------------------------------------
func play_ending_sound(id: String, volume_db: float = 0.0) -> void:
	var stream := _get_ending_stream(id)
	if stream == null:
		return
	_voice.stream = stream
	_voice.volume_db = volume_db
	_voice.pitch_scale = _voice_pitch
	_voice.play()


func _get_ending_stream(id: String) -> AudioStream:
	if _ending_loaded.has(id):
		return _ending_loaded[id]
	var path: String
	match id:
		"chord": path = ENDING_CHORD
		"whisper": path = ENDING_WHISPER
		"ring": path = ENDING_RING
		"type": path = ENDING_TYPE
		_: return null
	if ResourceLoader.exists(path):
		var s: AudioStream = load(path)
		_ending_loaded[id] = s
		return s
	if not _can_generate_audio():
		return null
	if _can_generate_audio():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ENDING_DIR))
	match id:
		"chord": _generate_ending_chord(path)
		"whisper": _generate_ending_whisper(path)
		"ring": _generate_ending_ring(path)
		"type": _generate_ending_type(path)
	if ResourceLoader.exists(path):
		var s2: AudioStream = load(path)
		_ending_loaded[id] = s2
		return s2
	return null

# ------------------------------------------------------------------------------
# Procedural audio file generation (if not already on disk)
# ------------------------------------------------------------------------------
# ------------------------------------------------------------------------------
# TENSION MUSIC LAYERS (5 responsive layers for the TENSION MUSIC LEAD pass)
#
# Public API:
#   play_tension_stinger()       -> fire the 1s music spike (loud swell)
#   set_tension_music_silence(b) -> force all 3 ambient layers to silence
#                                    (stingers still play). Auto-clears after
#                                    `TENSION_STINGER_DURATION` seconds.
#   get_tension_music_layer(id)  -> resolve an id to its current volume (dB)
#   update_tension_music(delta)  -> manual tick (also called from _process)
#   _update_tension_music_layers  -> internal: crossfades per frame
#
# Layer-to-band mapping (driven by Tension.get_tension() in [0,1]):
#   tension <  TENSION_CALM_MAX (0.30)  -> calm_drone dominant
#   TENSION_CALM_MAX <= t < 0.70       -> tense_hum dominant
#   t >= TENSION_TENSE_MAX (0.70)       -> panic_strings dominant
# Each layer crossfades linearly over TENSION_CROSSFADE_SECONDS so the
# music texture shifts smoothly as the house closes in.
# ------------------------------------------------------------------------------

func _ensure_tension_music_streams() -> void:
	## Lazy-load (or generate) the 4 tension music files and assign them to
	## their dedicated players. Cached in _tens_loaded so repeat lookups are
	## free. Idempotent — safe to call from _ready() and again later if any
	## .tres is deleted between boots.
	for id in TENSION_MUSIC_REGISTRY.keys():
		var path: String = String(TENSION_MUSIC_REGISTRY[id])
		if not ResourceLoader.exists(path):
			_generate_tension_music_for_id(id, path)
		if ResourceLoader.exists(path):
			var stream: AudioStream = load(path) as AudioStream
			if stream is AudioStreamOggVorbis:
				(stream as AudioStreamOggVorbis).loop = true
			_tens_loaded[id] = stream
	# Stinger one-shot (separate file, not in the looping registry).
	if not ResourceLoader.exists(MUSIC_STINGER_SPIKE_PATH):
		_generate_tension_music_stinger(MUSIC_STINGER_SPIKE_PATH)
	if ResourceLoader.exists(MUSIC_STINGER_SPIKE_PATH):
		var stinger_stream: AudioStream = load(MUSIC_STINGER_SPIKE_PATH) as AudioStream
		if stinger_stream is AudioStreamOggVorbis:
			(stinger_stream as AudioStreamOggVorbis).loop = false
		_tens_loaded["stinger_music"] = stinger_stream
	# Assign loaded streams to players. autoplay=false so the players stay
	# silent until the crossfader lifts them.
	if _tens_calm_player and _tens_loaded.has("calm_drone"):
		_tens_calm_player.stream = _tens_loaded["calm_drone"]
		_tens_calm_player.autoplay = false
		_tens_calm_player.play()
	if _tens_tense_player and _tens_loaded.has("tense_hum"):
		_tens_tense_player.stream = _tens_loaded["tense_hum"]
		_tens_tense_player.autoplay = false
		_tens_tense_player.play()
	if _tens_panic_player and _tens_loaded.has("panic_strings"):
		_tens_panic_player.stream = _tens_loaded["panic_strings"]
		_tens_panic_player.autoplay = false
		_tens_panic_player.play()
	# Stinger is one-shot; stream is set on each trigger so the player stays
	# idle until play_tension_stinger() is called.


func play_tension_stinger() -> void:
	## Fire the 1s music-spike stinger (loud swell + a downward pitch dive).
	## Bypasses the silence gate and the per-frame crossfader, so it can be
	## heard during quiet moments. Subject to TENSION_STINGER_COOLDOWN so
	## consecutive scares don't pile up.
	if _tens_stinger_player == null:
		return
	if _tens_stinger_cooldown > 0.0:
		return
	var stream: AudioStream = _tens_loaded.get("stinger_music", null)
	if stream == null:
		# Lazy-load on first trigger.
		if not ResourceLoader.exists(MUSIC_STINGER_SPIKE_PATH):
			_generate_tension_music_stinger(MUSIC_STINGER_SPIKE_PATH)
		if ResourceLoader.exists(MUSIC_STINGER_SPIKE_PATH):
			stream = load(MUSIC_STINGER_SPIKE_PATH)
			_tens_loaded["stinger_music"] = stream
	if stream == null:
		return
	_tens_stinger_player.stream = stream
	_tens_stinger_player.volume_db = TENSION_STINGER_DB
	_tens_stinger_player.play()
	_tens_stinger_cooldown = TENSION_STINGER_DURATION + TENSION_STINGER_COOLDOWN


func set_tension_music_silence(active: bool) -> void:
	## Public API — when `active` is true, all 3 ambient layers fade to
	## -80dB. Use during scripted quiet beats (chair-turn, blackout, etc).
	## Stingers still play. Setting to false restores the normal tension-
	## driven crossfader.
	_tens_silence_active = active


func get_tension_music_layer(id: String) -> float:
	## Return the current volume (dB) of one of the 3 ambient layers.
	## Returns 0.0 for unknown ids. Useful for debug HUDs.
	match id:
		"calm_drone": return _tens_calm_vol
		"tense_hum": return _tens_tense_vol
		"panic_strings": return _tens_panic_vol
		_: return 0.0


func update_tension_music(delta: float) -> void:
	## Public alias for the per-frame crossfader. Callers can also just rely
	## on _process() to tick it; this is here for systems that want to
	## force a refresh (e.g. when the tension value is jumped artificially).
	_update_tension_music_layers(delta)


func _update_tension_music_layers(delta: float) -> void:
	if _cached_story_director() != null:
		# The story score below owns the three adaptive stems. Avoid playing
		# the legacy survival game's three extra tension layers on top.
		for player in [_tens_calm_player, _tens_tense_player, _tens_panic_player]:
			if player != null:
				if not player.stream_paused: player.stream_paused = true
		return
	for player in [_tens_calm_player, _tens_tense_player, _tens_panic_player]:
		if player != null and player.stream_paused: player.stream_paused = false
	## Per-frame: read Tension.get_tension() and route it into 3 layer target
	## volumes. Then move each player's current volume_db toward its target
	## over TENSION_CROSSFADE_SECONDS so transitions feel smooth.
	##
	## Layer-target mapping (linear ramps across a 0.30-wide crossfade
	## window centred on each threshold):
	##   calm_drone    : full at t=0, fades to -80dB by t=0.45
	##   tense_hum     : 0 at t=0.15, full at t=0.45..0.55, fades to 0 by t=0.85
	##   panic_strings : 0 at t=0.55, full at t=1.0
	##
	## These overlap intentionally so a single tension value can blend two
	## adjacent layers (e.g. at t=0.5 both calm_drone and tense_hum are
	## partially audible) — the crossfader picks the smoother path.
	if _tens_stinger_cooldown > 0.0:
		_tens_stinger_cooldown = maxf(0.0, _tens_stinger_cooldown - delta)
	# Read live tension (0..1). If the autoload isn't available, treat as
	# 0.0 (calm) so the music is at its most innocuous default.
	var tension: float = 0.0
	tension = _live_tension()
	# Compute per-layer target (dB). When the silence gate is on, all 3
	# ambient layers are forced to -80dB.
	var target_calm: float = TENSION_CALM_DB
	var target_tense: float = -80.0
	var target_panic: float = -80.0
	if not _tens_silence_active:
		# Calm layer: full at 0, linear fade to 0 by tension=0.45.
		if tension < 0.45:
			var k: float = 1.0 - (tension / 0.45)
			target_calm = lerp(TENSION_CALM_DB, -80.0, 1.0 - k)
		else:
			target_calm = -80.0
		# Tense layer: ramps in 0.15..0.45, holds 0.45..0.55, ramps out 0.55..0.85.
		if tension >= 0.15 and tension < 0.45:
			var k2: float = (tension - 0.15) / 0.30
			target_tense = lerp(-80.0, TENSION_TENSE_DB, k2)
		elif tension >= 0.45 and tension < 0.55:
			target_tense = TENSION_TENSE_DB
		elif tension >= 0.55 and tension < 0.85:
			var k3: float = 1.0 - ((tension - 0.55) / 0.30)
			target_tense = lerp(-80.0, TENSION_TENSE_DB, k3)
		# Panic layer: ramps in 0.55..0.85, full by 0.85.
		if tension >= 0.55:
			var k4: float = clampf((tension - 0.55) / 0.30, 0.0, 1.0)
			target_panic = lerp(-80.0, TENSION_PANIC_DB, k4)
	else:
		target_calm = TENSION_SILENCE_GATE_DB
		target_tense = TENSION_SILENCE_GATE_DB
		target_panic = TENSION_SILENCE_GATE_DB
	# Move current volumes toward targets. Use a time-based lerp so the rate
	# is independent of frame rate (TENSION_CROSSFADE_SECONDS to traverse
	# the full dB range).
	var step: float = clampf(delta / maxf(0.001, TENSION_CROSSFADE_SECONDS), 0.0, 1.0)
	_tens_calm_vol = lerp(_tens_calm_vol, target_calm, step)
	_tens_tense_vol = lerp(_tens_tense_vol, target_tense, step)
	_tens_panic_vol = lerp(_tens_panic_vol, target_panic, step)
	# Apply to players (only if non-null, in case _ready hasn't run yet).
	if _tens_calm_player:
		_tens_calm_player.volume_db = _tens_calm_vol
	if _tens_tense_player:
		_tens_tense_player.volume_db = _tens_tense_vol
	if _tens_panic_player:
		_tens_panic_player.volume_db = _tens_panic_vol


func _generate_tension_music_for_id(id: String, path: String) -> void:
	if not _can_generate_audio():
		return
	## Dispatch table for lazy tension-music generation. Mirrors the boot
	## _ensure_audio_files calls so first-boot and on-demand paths agree.
	if _can_generate_audio():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MUSIC_DIR))
	match id:
		"calm_drone": _generate_tension_music_calm_drone(path)
		"tense_hum": _generate_tension_music_tense_hum(path)
		"panic_strings": _generate_tension_music_panic_strings(path)

# ------------------------------------------------------------------------------
# Music themes (10 procedural tracks: menu / intro / act1-4 / endings a-d).
# Public API: play_music(id), stop_music(fade), crossfade_music(id).
# Internally uses a 2-player pool so crossfades are click-free.
# ------------------------------------------------------------------------------
func play_music(id: String, volume_db: float = -6.0, fade_seconds: float = 2.0) -> void:
	## Play a music theme by id. If a different track is already playing it
	## will crossfade over `fade_seconds`. Returns silently if id is unknown.
	if not MUSIC_REGISTRY.has(id):
		push_warning("[Audio] Unknown music id: " + id)
		return
	if _music_current == id:
		# Same track — just lift the volume to the requested target.
		var same: AudioStreamPlayer = _music_pool[0]
		var tw := create_tween()
		tw.tween_property(same, "volume_db", volume_db, fade_seconds)
		return
	var stream := _get_music_stream(id)
	if stream == null:
		return
	# Player A = current (fading out). Player B = next (fading in).
	var cur: AudioStreamPlayer = _music_pool[0]
	var nxt: AudioStreamPlayer = _music_pool[1]
	# Stop any in-flight tween by manually cancelling volume changes via property.
	var tw_out := create_tween()
	tw_out.tween_property(cur, "volume_db", -80.0, fade_seconds)
	tw_out.tween_callback(Callable(cur, "stop"))
	# Configure next player.
	nxt.stop()
	nxt.stream = stream
	nxt.volume_db = -80.0
	nxt.play()
	var tw_in := create_tween()
	tw_in.tween_property(nxt, "volume_db", volume_db, fade_seconds)
	# Swap roles so the next call crossfades from the new current.
	_music_pool[0] = nxt
	_music_pool[1] = cur
	_music_next = id
	_music_current = id


func stop_music(fade_seconds: float = 1.5) -> void:
	## Fade both music players to silence and stop them.
	for p in _music_pool:
		if p.playing:
			var tw := create_tween()
			tw.tween_property(p, "volume_db", -80.0, fade_seconds)
			tw.tween_callback(Callable(p, "stop"))
	_music_current = ""
	_music_next = ""


func crossfade_music(id: String, fade_seconds: float = 3.0) -> void:
	## Alias used by event scripts — same semantics as play_music() but the
	## default fade is longer so transitions feel cinematic.
	play_music(id, -6.0, fade_seconds)


func get_current_music() -> String:
	## Exposed for save/load + debug HUDs.
	return _music_current


func _get_music_stream(id: String) -> AudioStream:
	if _music_loaded.has(id):
		return _music_loaded[id]
	var path: String = String(MUSIC_REGISTRY.get(id, ""))
	if path == "":
		return null
	if ResourceLoader.exists(path):
		var baked: AudioStream = load(path)
		if baked is AudioStreamOggVorbis:
			(baked as AudioStreamOggVorbis).loop = true
		_music_loaded[id] = baked
		return baked
	if not _can_generate_audio():
		return null
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MUSIC_DIR))
	_generate_music_for_id(id, path)
	if ResourceLoader.exists(path):
		var s: AudioStream = load(path)
		_music_loaded[id] = s
		return s
	return null


func _generate_music_for_id(id: String, path: String) -> void:
	if not _can_generate_audio():
		return
	## Dispatch table for lazy music generation. Mirrors the boot
	## _ensure_audio_files calls so first-boot and on-demand paths agree.
	match id:
		"menu": _generate_music_menu(path)
		"intro": _generate_music_intro(path)
		"act1": _generate_music_act1(path)
		"act2": _generate_music_act2(path)
		"act3": _generate_music_act3(path)
		"act4": _generate_music_act4(path)
		"ending_a": _generate_music_ending_a(path)
		"ending_b": _generate_music_ending_b(path)
		"ending_c": _generate_music_ending_c(path)
		"ending_d": _generate_music_ending_d(path)

func _ensure_audio_files() -> void:
	if not _can_generate_audio():
		return
	_ensure_wav(LULLABY_PATH, _generate_lullaby)
	_ensure_wav(FOOTSTEP_PATH, _generate_footstep)
	_ensure_wav(FOOTSTEP_B_PATH, _generate_footstep_b)
	_ensure_wav(STINGER_A_PATH, _generate_stinger_a)
	_ensure_wav(STINGER_B_PATH, _generate_stinger_b)
	_ensure_wav(STINGER_C_PATH, _generate_stinger_c)
	_ensure_wav(AMBIENT_PATH, _generate_ambient)
	_ensure_wav(WIND_PATH, _generate_wind)
	_ensure_wav(TV_STATIC_PATH, _generate_tv_static)
	_ensure_wav(HEARTBEAT_PATH, _generate_heartbeat)
	_ensure_wav(CREAK_PATH, _generate_creak)
	# Chase / hide / tension stingers (procedural; generated on first boot).
	_ensure_wav(STINGER_GHOST_BREATH_PATH, _generate_stinger_ghost_breath)
	_ensure_wav(STINGER_METAL_SCRAPE_PATH, _generate_stinger_metal_scrape)
	_ensure_wav(STINGER_DOLL_LAUGH_PATH, _generate_stinger_doll_laugh)
	_ensure_wav(STINGER_WOLF_HOWL_PATH, _generate_stinger_wolf_howl)
	_ensure_wav(STINGER_DRIP_2_PATH, _generate_stinger_drip_2)
	_ensure_wav(STINGER_STATIC_BURST_PATH, _generate_stinger_static_burst)
	_ensure_wav(STINGER_BONE_CRACK_PATH, _generate_stinger_bone_crack)
	_ensure_wav(STINGER_WIND_GUST_STRONG_PATH, _generate_stinger_wind_gust_strong)
	_ensure_wav(STINGER_CLOCK_CHIME_PATH, _generate_stinger_clock_chime)
	_ensure_wav(STINGER_HEART_STOP_PATH, _generate_stinger_heart_stop)
	_ensure_wav(STINGER_TAPE_REWIND_PATH, _generate_stinger_tape_rewind)
	_ensure_wav(STINGER_PHONE_RING_LOUD_PATH, _generate_stinger_phone_ring_loud)
	_ensure_wav(STINGER_GLASS_SHATTER_PATH, _generate_stinger_glass_shatter)
	_ensure_wav(STINGER_CHILD_SCREAM_PATH, _generate_stinger_child_scream)
	_ensure_wav(STINGER_DEEP_GROAN_PATH, _generate_stinger_deep_groan)
	_ensure_wav(STINGER_ROOSTER_CROW_PATH, _generate_stinger_rooster_crow)
	# Music themes — generated on first boot so .tres exist before any caller
	# asks for them (no first-play jank).
	if _can_generate_audio():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MUSIC_DIR))
	_ensure_wav(MUSIC_MENU, _generate_music_menu)
	_ensure_wav(MUSIC_INTRO, _generate_music_intro)
	_ensure_wav(MUSIC_ACT1, _generate_music_act1)
	_ensure_wav(MUSIC_ACT2, _generate_music_act2)
	_ensure_wav(MUSIC_ACT3, _generate_music_act3)
	_ensure_wav(MUSIC_ACT4, _generate_music_act4)
	_ensure_wav(MUSIC_ENDING_A, _generate_music_ending_a)
	_ensure_wav(MUSIC_ENDING_B, _generate_music_ending_b)
	_ensure_wav(MUSIC_ENDING_C, _generate_music_ending_c)
	_ensure_wav(MUSIC_ENDING_D, _generate_music_ending_d)
	# Tension music layers (5 layers: 3 ambient loops + stinger + silence).
	# Generated on first boot so .tres exist before any caller asks for them.
	_ensure_wav(MUSIC_CALM_DRONE_PATH, _generate_tension_music_calm_drone)
	_ensure_wav(MUSIC_TENSE_HUM_PATH, _generate_tension_music_tense_hum)
	_ensure_wav(MUSIC_PANIC_STRINGS_PATH, _generate_tension_music_panic_strings)
	_ensure_wav(MUSIC_STINGER_SPIKE_PATH, _generate_tension_music_stinger)
	# Ending specials are generated lazily on first call so we don't always
	# pay the disk-write cost at boot. Ensure dirs exist.
	if _can_generate_audio():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ENDING_DIR))
	# Vocal ambient hums — same lazy policy.
	if _can_generate_audio():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(VOCAL_DIR))
	# 10 ambient house layers — generated on first boot so .tres exist before
	# any caller asks for them. Same lazy policy as the stinger set.
	_ensure_wav(AMB_RAIN_ROOF, _generate_amb_rain_roof)
	_ensure_wav(AMB_WIND_CHIMNEY, _generate_amb_wind_chimney)
	_ensure_wav(AMB_CLOCK_PARLOR, _generate_amb_clock_parlor)
	_ensure_wav(AMB_CLOCK_HALL, _generate_amb_clock_hall)
	_ensure_wav(AMB_CLOCK_KITCHEN, _generate_amb_clock_kitchen)
	_ensure_wav(AMB_RAT_SCRATCH, _generate_amb_rat_scratch)
	_ensure_wav(AMB_WOOD_CREAK, _generate_amb_wood_creak)
	_ensure_wav(AMB_DOG_BARK, _generate_amb_dog_bark)
	_ensure_wav(AMB_CAR_STREET, _generate_amb_car_street)
	_ensure_wav(AMB_PIPES_DRIP, _generate_amb_pipes_drip)
	_ensure_wav(AMB_FURNITURE_SETTLE, _generate_amb_furniture_settle)
	_ensure_wav(AMB_WIND_CHIMES, _generate_amb_wind_chimes)
	# 15 additional ambient layers — 5 categories (mechanical, nature, body,
	# indoor, outdoor) x 3 variants each. Generated on first boot so .tres
	# exist before any caller asks for them.
	# --- Mechanical ---
	_ensure_wav(AMB_PIPES_RATTLE, _generate_amb_pipes_rattle)
	_ensure_wav(AMB_GEAR_TURN, _generate_amb_gear_turn)
	_ensure_wav(AMB_ELECTRIC_HUM, _generate_amb_electric_hum)
	# --- Nature ---
	_ensure_wav(AMB_RAIN_WINDOW, _generate_amb_rain_window)
	_ensure_wav(AMB_WIND_TREES, _generate_amb_wind_trees)
	_ensure_wav(AMB_WATER_STREAM, _generate_amb_water_stream)
	# --- Body ---
	_ensure_wav(AMB_BREATH_OWN, _generate_amb_breath_own)
	_ensure_wav(AMB_HEARTBEAT_OWN, _generate_amb_heartbeat_own)
	_ensure_wav(AMB_FOOTSTEP_OWN, _generate_amb_footstep_own)
	# --- Indoor ---
	_ensure_wav(AMB_FAN_HUM, _generate_amb_fan_hum)
	_ensure_wav(AMB_FRIDGE_DRONE, _generate_amb_fridge_drone)
	_ensure_wav(AMB_CLOCK_GRANDMA, _generate_amb_clock_grandma)
	# --- Outdoor ---
	_ensure_wav(AMB_DOG_BARK_FAR, _generate_amb_dog_bark_far)
	_ensure_wav(AMB_CAR_PASS, _generate_amb_car_pass)
	_ensure_wav(AMB_VOICES_DISTANT, _generate_amb_voices_distant)
	# 5 sound categories (15 procedural SFX one-shots). Generated on first boot.
	if _can_generate_audio():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SFX_DIR))
	# Wood creaks
	_ensure_wav(SFX_WOOD_FLOOR, _generate_sfx_wood_floor)
	_ensure_wav(SFX_WOOD_DOOR, _generate_sfx_wood_door)
	_ensure_wav(SFX_WOOD_FURNIT, _generate_sfx_wood_furniture)
	# Glass
	_ensure_wav(SFX_GLASS_CLINK, _generate_sfx_glass_clink)
	_ensure_wav(SFX_GLASS_BREAK, _generate_sfx_glass_break)
	_ensure_wav(SFX_GLASS_RING, _generate_sfx_glass_ring)
	# Fabric
	_ensure_wav(SFX_FABRIC_CLOTH, _generate_sfx_fabric_cloth)
	_ensure_wav(SFX_FABRIC_PAPER, _generate_sfx_fabric_paper)
	_ensure_wav(SFX_FABRIC_BLANKET, _generate_sfx_fabric_blanket)
	# Metal
	_ensure_wav(SFX_METAL_CLANK, _generate_sfx_metal_clank)
	_ensure_wav(SFX_METAL_RING, _generate_sfx_metal_ring)
	_ensure_wav(SFX_METAL_SCRAPE, _generate_sfx_metal_scrape)
	# Water
	_ensure_wav(SFX_WATER_DRIP, _generate_sfx_water_drip)
	_ensure_wav(SFX_WATER_SPLASH, _generate_sfx_water_splash)
	_ensure_wav(SFX_WATER_POUR, _generate_sfx_water_pour)

func _ensure_wav(path: String, gen: Callable) -> void:
	if not _can_generate_audio():
		return
	if not ResourceLoader.exists(path):
		var dir_path := path.get_base_dir()
		if _can_generate_audio():
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
		gen.call(path)
		print("[Audio] Generated " + path)

func _save_wav(path: String, sr: int, data: PackedByteArray, loop_begin: int = 0, loop_end: int = 0, loop_mode: int = AudioStreamWAV.LOOP_DISABLED) -> void:
	if not _can_generate_audio():
		return
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.loop_mode = loop_mode
	a.loop_begin = loop_begin
	a.loop_end = loop_end
	a.data = data
	ResourceSaver.save(a, path)

func _generate_lullaby(path: String) -> void:
	if not _can_generate_audio():
		return
	# 24s lullaby. Each note now has a 4-stage velocity envelope
	# (attack / sustain / decay / release) instead of the previous single
	# triangle, so dynamics breathe instead of feeling flat.
	# Stereo widening: notes alternate very slightly L/R (left_wave only;
	# pan handled by the Music bus stereo enhancer downstream).
	var sr := 22050
	var dur := 24.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var notes: Array = [
		[220.0, 0.0, 1.5], [261.63, 1.5, 1.5], [329.63, 3.0, 1.5],
		[293.66, 4.5, 1.5], [261.63, 6.0, 1.0], [220.0, 7.0, 2.0],
		[196.0, 9.0, 1.5], [220.0, 10.5, 1.5], [261.63, 12.0, 1.5],
		[329.63, 13.5, 1.5], [293.66, 15.0, 1.5], [220.0, 16.5, 3.0],
		[0.0, 19.5, 4.5],
	]
	var note_idx := 0
	for i in range(n):
		var t := float(i) / sr
		var s: float = 0.0
		for note in notes:
			var freq: float = note[0]
			var start: float = note[1]
			var length: float = note[2]
			if t >= start and t < start + length and freq > 0.0:
				var local: float = t - start
				# 4-stage envelope gives dynamic shape: attack 0.05s,
				# sustain held to 50% of length, decay to 30%, release tail.
				var env: float = 1.0
				var att_t := 0.05
				var dec_t := length * 0.30
				var sus_t := length * 0.50
				if local < att_t:
					env = local / att_t
				elif local < att_t + sus_t:
					env = 1.0
				elif local < att_t + sus_t + dec_t:
					env = 1.0 - 0.45 * ((local - att_t - sus_t) / dec_t)
				else:
					env = 0.55 * max(0.0, (length - local) / max(0.001, length - att_t - sus_t - dec_t))
				# Subtle vibrato on held notes for warmth (5Hz, depth 0.5%)
				var vib: float = 1.0 + 0.005 * sin(local * 5.0 * TAU)
				var phase: float = (t - start) * freq * vib * TAU
				s += sin(phase) * 0.45 * env
				s += sin(phase * 2.0) * 0.10 * env
				s += sin(phase * 3.0) * 0.05 * env
		# Master limiter
		s = clampf(s, -0.85, 0.85)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
		note_idx += 1
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)

func _generate_footstep(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var n := int(sr * 0.18)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 25.0)
		var wn: float = (randf() * 2.0 - 1.0) * 0.4 * env
		# 1-pole LP for less hiss on the impact
		prev = prev + 0.25 * (wn - prev)
		var s: float = prev
		# A micro sub-thud at the very start for body
		s += sin(t * 120.0 * TAU) * 0.15 * exp(-t * 80.0)
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

func _generate_footstep_b(path: String) -> void:
	if not _can_generate_audio():
		return
	# Lower / longer-decay variant for surface variety
	var sr := 22050
	var n := int(sr * 0.26)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 14.0)
		var noise: float = (randf() * 2.0 - 1.0) * 0.55 * env
		# 1-pole low-pass for a softer, muddier thud
		var lp: float = prev + 0.18 * (noise - prev)
		prev = lp
		# A short sub-thump in the first 60ms
		var sub: float = sin(t * 90.0 * TAU) * 0.35 * exp(-t * 60.0)
		var s: float = clampf(lp + sub, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

func _generate_stinger_a(path: String) -> void:
	if not _can_generate_audio():
		return
	# Stinger A — now ~0.9s with a sub-frequency tail (the hit + a low rumble)
	var sr := 22050
	var dur := 0.9
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		# Two-layer envelope: hit decays fast, sub tail decays slower.
		var env_hit: float = exp(-t * 6.0)
		var env_sub: float = exp(-t * 2.6)
		var s: float = 0.0
		# Initial impact: 80Hz body + 150Hz harmonic + transient noise burst.
		s += sin(t * 80.0 * TAU) * 0.55 * env_hit
		s += sin(t * 150.0 * TAU) * 0.30 * env_hit
		s += (randf() * 2.0 - 1.0) * 0.45 * exp(-t * 18.0)
		# Sub-frequency tail: 38Hz sine that lingers — gives weight.
		s += sin(t * 38.0 * TAU) * 0.35 * env_sub
		# Sub-octave shimmer: 19Hz barely-perceptible low end.
		s += sin(t * 19.0 * TAU) * 0.20 * env_sub
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

func _generate_stinger_b(path: String) -> void:
	if not _can_generate_audio():
		return
	# High violin-screech — summed harmonics with a fast attack, 0.8s
	var sr := 22050
	var n := int(sr * 0.8)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		# Very fast attack (~8ms), then long decay
		var attack: float = clampf(t / 0.008, 0.0, 1.0)
		var env: float = attack * exp(-t * 2.4)
		# Slight upward pitch glide adds the "screech" feel
		var glide: float = lerp(0.96, 1.08, clampf(t / 0.8, 0.0, 1.0))
		var base: float = 900.0 * glide
		var s: float = 0.0
		s += sin(t * base * TAU) * 0.35 * env
		s += sin(t * base * 1.5 * TAU) * 0.22 * env
		s += sin(t * base * 2.0 * TAU) * 0.15 * env
		s += sin(t * base * 3.0 * TAU) * 0.08 * env
		# Add a hair of noise for harshness
		s += (randf() * 2.0 - 1.0) * 0.08 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

func _generate_stinger_c(path: String) -> void:
	if not _can_generate_audio():
		return
	# Sub-drop — 90Hz sine gliding down to 35Hz over 0.7s
	var sr := 22050
	var n := int(sr * 0.7)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 4.0)
		# Frequency glide from 90Hz -> 35Hz (exponential feel)
		var k: float = clampf(t / 0.7, 0.0, 1.0)
		# Closed-form phase via integral of linear freq interp:
		# f(t) = f0 + (f1-f0)*t/T, integral = f0*t + (f1-f0)*t^2/(2T)
		var f0: float = 90.0
		var f1: float = 35.0
		var T: float = 0.7
		var phase_calc: float = (f0 * t + (f1 - f0) * t * t / (2.0 * T)) * TAU
		var s: float = sin(phase_calc) * 0.85 * env
		# Tiny touch of sub-octave for body
		s += sin(phase_calc * 0.5) * 0.2 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

func _generate_ambient(path: String) -> void:
	if not _can_generate_audio():
		return
	# 20s dark drone: two detuned low sines + filtered brown noise, with a slow
	# LFO. Pushed slightly down in level (-6dB) so downstream bus (low-pass at
	# 400Hz) doesn't clip; the listener feels a muffled, distant room tone.
	var sr := 22050
	var dur := 20.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_brown: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# Slow amplitude LFO (~0.07Hz) baked in
		var lfo: float = 0.65 + 0.35 * (0.5 + 0.5 * sin(t * 0.07 * TAU))
		var s: float = 0.0
		s += sin(t * 55.0 * TAU) * 0.28 * lfo
		s += sin(t * 55.7 * TAU) * 0.26 * lfo
		s += sin(t * 110.0 * TAU) * 0.08 * lfo
		# Brown noise via integrated white noise, then heavy low-pass
		var wn: float = (randf() * 2.0 - 1.0) * 0.06
		prev_brown = clampf(prev_brown + wn, -1.0, 1.0)
		# 1-pole LP at very low cutoff for a muffled room tone
		var lp: float = prev_brown * 0.05
		s += lp * lfo
		# 60Hz mains hum — a low-grade hum that older PSX-era mixes always had
		s += sin(t * 60.0 * TAU) * 0.04 * lfo
		s = clampf(s, -0.85, 0.85)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)

func _generate_wind(path: String) -> void:
	if not _can_generate_audio():
		return
	# 30s wind loop: band-filtered noise with periodic swells (~0.05Hz)
	var sr := 22050
	var dur := 30.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# Slow swell envelope (~0.05Hz -> period 20s, ~1.5 swells in 30s)
		var swell: float = 0.5 + 0.5 * sin(t * 0.05 * TAU + 0.7)
		swell = pow(swell, 1.6)
		var wn: float = (randf() * 2.0 - 1.0)
		# 1-pole LP to band-limit the noise to a windy mid-range
		prev_lp = prev_lp + 0.08 * (wn - prev_lp)
		var s: float = prev_lp * 0.55 * swell
		# Touch of low rumble for body
		s += sin(t * 70.0 * TAU) * 0.04 * swell
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)

func _generate_tv_static(path: String) -> void:
	if not _can_generate_audio():
		return
	# 4s pure white-noise loop
	var sr := 22050
	var dur := 4.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var s: float = (randf() * 2.0 - 1.0) * 0.5
		var v: int = int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)

func _generate_heartbeat(path: String) -> void:
	if not _can_generate_audio():
		return
	# Two low sine pulses ~0.35s total (lub-dub). Now with two variants so
	# callers can pick a "near" vs "far" heartbeat if needed; the default
	# generator stays the same (so the pitch-rise hack below can read it).
	var sr := 22050
	var dur := 0.35
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var s: float = 0.0
		# Lub (0.0 - 0.10s): 70Hz
		if t < 0.10:
			var env1: float = exp(-t * 38.0)
			s += sin(t * 70.0 * TAU) * 0.85 * env1
		# Dub (0.16 - 0.30s): 55Hz, slightly quieter
		if t >= 0.16 and t < 0.30:
			var tt: float = t - 0.16
			var env2: float = exp(-tt * 32.0)
			s += sin(tt * 55.0 * TAU) * 0.7 * env2
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

func _generate_creak(path: String) -> void:
	if not _can_generate_audio():
		return
	# 0.6s creak: 180->240Hz sine with vibrato and slow decay.
	# Now with a brief wooden "creak" transient at t=0 (a click), a 4th
	# harmonic to make it woodier, and a slight downward pitch droop at the
	# tail so the sound feels like a real hinge settling.
	var sr := 22050
	var dur := 0.6
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 3.2)
		# Pitch sweep: 180 -> 240Hz, with a slight droop back to 220Hz at the
		# end so the tail sounds like a hinge settling.
		var sweep: float = clampf(t / 0.5, 0.0, 1.0)
		var freq: float = lerp(180.0, 240.0, sweep)
		if t > 0.5:
			freq = lerp(freq, 220.0, (t - 0.5) / 0.1)
		# Vibrato at 14Hz, depth 6Hz
		var vibrato: float = sin(t * 14.0 * TAU) * 6.0
		var phase: float = float(i) / sr * (freq + vibrato) * TAU
		var s: float = sin(phase) * 0.50 * env
		# 2nd & 3rd harmonics for a woodier timbre
		s += sin(phase * 2.0) * 0.20 * env
		s += sin(phase * 3.0) * 0.10 * env
		# Click transient at the very start (door latch)
		if t < 0.012:
			s += (randf() * 2.0 - 1.0) * 0.4 * (1.0 - t / 0.012)
		# Crackle noise for texture
		s += (randf() * 2.0 - 1.0) * 0.06 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# ---------------------------------------------------------------------------
# Procedural SFX generators -- 5 sound categories, 15 variants total.
# Each generator writes an .tres under res://assets/audio/sfx/ so callers
# can play them by id via play_sfx_by_id() or pick a random variant in a
# category via play_sfx_in_category(). All generators use the shared
# _save_wav() helper and a 22050 Hz / 16-bit PCM sample format.
# ---------------------------------------------------------------------------

# WOOD CREAKS ------------------------------------------------------------
# wood_floor -- 0.7s floorboard groan: low (110Hz) sine with crackle.
func _generate_sfx_wood_floor(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.7
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 2.6)
		var freq: float = lerp(130.0, 95.0, clampf(t / dur, 0.0, 1.0))
		var phase: float = t * freq * TAU
		var s: float = sin(phase) * 0.55 * env
		s += sin(phase * 2.0) * 0.18 * env
		s += sin(phase * 3.0) * 0.08 * env
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.20 * (wn - prev)
		s += prev * 0.22 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# wood_door -- 0.5s hinge creak: mid (260Hz) sine with strong vibrato.
func _generate_sfx_wood_door(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 4.5)
		var sweep: float = clampf(t / dur, 0.0, 1.0)
		var freq: float = lerp(220.0, 320.0, sweep)
		var vib: float = sin(t * 18.0 * TAU) * 14.0
		var phase: float = t * (freq + vib) * TAU
		var s: float = sin(phase) * 0.50 * env
		s += sin(phase * 2.0) * 0.22 * env
		s += sin(phase * 3.0) * 0.10 * env
		if t < 0.010:
			s += (randf() * 2.0 - 1.0) * 0.35 * (1.0 - t / 0.010)
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# wood_furniture -- 0.6s settle wobble: 180Hz with slowly modulating pitch.
func _generate_sfx_wood_furniture(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.6
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 3.0)
		var freq: float = 180.0 + 25.0 * sin(t * 5.0 * TAU)
		var phase: float = t * freq * TAU
		var s: float = sin(phase) * 0.45 * env
		s += sin(phase * 2.0) * 0.20 * env
		s += sin(phase * 4.0) * 0.08 * env
		s += sin(t * 90.0 * TAU) * 0.18 * exp(-t * 35.0)
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# GLASS ------------------------------------------------------------------
# glass_clink -- 0.25s bright tap: high sine + 2nd harmonic, fast decay.
func _generate_sfx_glass_clink(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.25
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 22.0)
		var freq: float = 2800.0
		var phase: float = t * freq * TAU
		var s: float = sin(phase) * 0.55 * env
		s += sin(phase * 2.4) * 0.25 * env
		s += sin(phase * 3.6) * 0.12 * env
		if t < 0.005:
			s += (randf() * 2.0 - 1.0) * 0.30 * (1.0 - t / 0.005)
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# glass_break -- 0.5s shatter: broadband noise burst + descending tinkle.
func _generate_sfx_glass_break(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var burst_env: float = exp(-t * 28.0)
		var tail_env: float = exp(-t * 5.5)
		var wn := (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.15 * (wn - prev_lp)
		var s: float = (wn - prev_lp) * 0.85 * burst_env
		var freq: float = lerp(3200.0, 1100.0, clampf(t / dur, 0.0, 1.0))
		s += sin(t * freq * TAU) * 0.25 * tail_env
		s += sin(t * (freq * 1.7) * TAU) * 0.12 * tail_env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# glass_ring -- 1.2s high-Q ring: 1800Hz sine with very slow decay.
func _generate_sfx_glass_ring(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.2
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 2.4)
		var vib: float = 1.0 + 0.003 * sin(t * 3.0 * TAU)
		var phase: float = t * 1800.0 * vib * TAU
		var s: float = sin(phase) * 0.45 * env
		s += sin(phase * 2.4) * 0.18 * env
		s += sin(phase * 3.8) * 0.08 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# FABRIC -----------------------------------------------------------------
# fabric_cloth -- 0.4s rustle: heavily LP-filtered noise with quick decay.
func _generate_sfx_fabric_cloth(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.4
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 9.0)
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.05 * (wn - prev)
		var s: float = prev * 0.95 * env
		s += sin(t * 120.0 * TAU) * 0.05 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# fabric_paper -- 0.35s scrunch: HP-ish noise with sharp transient.
func _generate_sfx_fabric_paper(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.35
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 11.0)
		var wn := (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.30 * (wn - prev_lp)
		var s: float = (wn - prev_lp) * 0.85 * env
		s += sin(t * 4200.0 * TAU) * 0.06 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# fabric_blanket -- 0.5s soft pull: very-LP noise with slow attack/decay.
func _generate_sfx_fabric_blanket(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var env: float = 0.0
		if t < 0.10:
			env = t / 0.10
		else:
			env = max(0.0, (0.50 - t) / 0.40)
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.025 * (wn - prev)
		var s: float = prev * 0.90 * env
		s += sin(t * 80.0 * TAU) * 0.06 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# METAL ------------------------------------------------------------------
# metal_clank -- 0.3s impact: broadband burst + descending partials.
func _generate_sfx_metal_clank(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.3
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 12.0)
		var wn := (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.30 * (wn - prev_lp)
		var s: float = (wn - prev_lp) * 0.75 * env
		s += sin(t * 850.0 * TAU) * 0.40 * env
		s += sin(t * 1350.0 * TAU) * 0.22 * env
		s += sin(t * 1820.0 * TAU) * 0.12 * env
		var glide: float = lerp(1.0, 0.93, clampf(t / dur, 0.0, 1.0))
		s += sin(t * 850.0 * glide * TAU) * 0.18 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# metal_ring -- 1.0s bell: long-decay inharmonic partials.
func _generate_sfx_metal_ring(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 2.8)
		var s: float = 0.0
		s += sin(t * 520.0 * TAU) * 0.35 * env
		s += sin(t * 825.0 * TAU) * 0.25 * env
		s += sin(t * 1100.0 * TAU) * 0.18 * env
		s += sin(t * 1620.0 * TAU) * 0.10 * env
		if t < 0.008:
			s += (randf() * 2.0 - 1.0) * 0.25 * (1.0 - t / 0.008)
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# metal_scrape -- 0.6s drag: band-pass noise with downward pitch glide.
func _generate_sfx_metal_scrape(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.6
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	var prev_hp: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 3.0)
		var wn := (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.45 * (wn - prev_lp)
		prev_hp = prev_lp - (prev_lp + prev_lp - prev_hp) * 0.5
		var s: float = (prev_lp - prev_hp) * 0.55 * env
		var glide: float = lerp(1.0, 0.5, clampf(t / dur, 0.0, 1.0))
		s += sin(t * 3000.0 * glide * TAU) * 0.20 * env
		s += sin(t * 6000.0 * glide * TAU) * 0.10 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# WATER ------------------------------------------------------------------
# water_drip -- 0.25s plink: short 1500Hz sine w/ sub-thump on landing.
func _generate_sfx_water_drip(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.25
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 18.0)
		var s: float = sin(t * 1500.0 * TAU) * 0.40 * env
		s += sin(t * 3000.0 * TAU) * 0.18 * env
		s += sin(t * 110.0 * TAU) * 0.25 * exp(-t * 60.0)
		if t < 0.004:
			s += (randf() * 2.0 - 1.0) * 0.20 * (1.0 - t / 0.004)
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# water_splash -- 0.5s bigger surface hit: LP noise burst + sub-tones.
func _generate_sfx_water_splash(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 7.0)
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.08 * (wn - prev)
		var s: float = prev * 0.85 * env
		s += sin(t * 220.0 * TAU) * 0.18 * exp(-t * 10.0)
		s += sin(t * 440.0 * TAU) * 0.10 * env
		s += sin(t * 2400.0 * TAU) * 0.08 * exp(-t * 20.0)
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# water_pour -- 0.9s stream: continuous LP noise + abrupt cutoff tail.
func _generate_sfx_water_pour(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.9
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var env: float = 1.0
		if t < 0.05:
			env = t / 0.05
		elif t > 0.80:
			env = max(0.0, (0.90 - t) / 0.10)
		var wn := (randf() * 2.0 - 1.0)
		prev = prev + 0.04 * (wn - prev)
		var s: float = prev * 1.20 * env
		s += sin(t * 180.0 * TAU) * 0.10 * env
		s += sin(t * 360.0 * TAU) * 0.06 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

func _generate_ending_chord(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 4.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	# C major 7: C4 E4 G4 B4
	var freqs := [261.63, 329.63, 392.00, 493.88]
	for i in range(n):
		var t := float(i) / sr
		var env: float = 1.0
		if t < 0.4:
			env = t / 0.4
		elif t > dur - 1.0:
			env = max(0.0, (dur - t) / 1.0)
		var s: float = 0.0
		for f in freqs:
			s += sin(t * f * TAU) * 0.20 * env
		s = clampf(s, -0.95, 0.95)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

func _generate_ending_whisper(path: String) -> void:
	if not _can_generate_audio():
		return
	# 2s breath-like whisper: low-pass filtered noise with slow envelope.
	var sr := 22050
	var dur := 2.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		var env: float = sin(t * TAU / dur)  # 0 -> 1 -> 0 across the duration
		var wn := (randf() * 2.0 - 1.0)
		# Heavy low-pass for breath-like quality
		prev = prev + 0.03 * (wn - prev)
		var s: float = prev * 0.85 * env
		# A faint 200Hz "voice" hint in the centre
		s += sin(t * 200.0 * TAU) * 0.05 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

func _generate_ending_ring(path: String) -> void:
	if not _can_generate_audio():
		return
	# 1.5s telephone ring: dual-tone (350Hz + 440Hz) with amplitude modulation.
	var sr := 22050
	var dur := 1.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		# Two on/off pulses (ring-ring), then fade.
		var ring_env: float = 0.0
		if (fmod(t, 1.0) < 0.4):
			ring_env = 0.7
		var fade: float = clampf((dur - t) / 0.4, 0.0, 1.0)
		var attack: float = clampf(t / 0.02, 0.0, 1.0)
		var s: float = 0.0
		s += sin(t * 350.0 * TAU) * 0.45 * ring_env * attack * fade
		s += sin(t * 440.0 * TAU) * 0.45 * ring_env * attack * fade
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

func _generate_ending_type(path: String) -> void:
	if not _can_generate_audio():
		return
	# 1.0s typewriter click: ~6 short impulses spaced ~0.16s apart.
	var sr := 22050
	var dur := 1.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	var click_times := [0.05, 0.22, 0.40, 0.58, 0.72, 0.88]
	for i in range(n):
		var t := float(i) / sr
		# Each click is a 6ms band-limited noise burst.
		var s: float = 0.0
		for ct in click_times:
			var dt: float = t - ct
			if dt >= 0.0 and dt < 0.012:
				var env: float = (1.0 - dt / 0.012)
				var wn := (randf() * 2.0 - 1.0)
				prev = prev + 0.4 * (wn - prev)
				s += prev * 0.7 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# ------------------------------------------------------------------------------
# Guest ambient vocalization generators (10 variants of the lullaby hum).
# Procedurally written to res://assets/audio/vocal/ on first use.
# ------------------------------------------------------------------------------

## 1) Long low hum — 4-6s gentle sustained note around 110Hz with slow vibrato.
func _generate_long_low_hum(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 5.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		# Slow attack 0.4s, slow release 0.5s, plateau in between.
		var env: float = 1.0
		if t < 0.4:
			env = t / 0.4
		elif t > dur - 0.5:
			env = max(0.0, (dur - t) / 0.5)
		# Long-period vibrato (3Hz, 1Hz depth) for a tired voice.
		var vib: float = 1.0 + 0.01 * sin(t * 3.0 * TAU)
		var f0: float = 110.0 * vib
		var s: float = 0.0
		s += sin(t * f0 * TAU) * 0.32 * env
		s += sin(t * (f0 * 2.0) * TAU) * 0.16 * env
		s += sin(t * (f0 * 3.0) * TAU) * 0.08 * env
		# Sub-octave for chest resonance.
		s += sin(t * (f0 * 0.5) * TAU) * 0.10 * env
		s = clampf(s * 0.78, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## 2) Short stuttering hum — 1-2s broken, falling-apart hum.
func _generate_stutter_hum(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.6
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		# Gating: the hum starts and stops every ~0.18s — sounds like the
		# voice can't quite get a note out.
		var slot: float = fmod(t, 0.18)
		var gate: float = 1.0
		if slot < 0.04:
			gate = slot / 0.04
		elif slot > 0.12:
			gate = max(0.0, (0.18 - slot) / 0.06)
		var env: float = clampf(t / 0.10, 0.0, 1.0)
		env *= clampf((dur - t) / 0.10, 0.0, 1.0)
		var f0: float = 196.0  # G3
		var s: float = 0.0
		s += sin(t * f0 * TAU) * 0.30 * gate * env
		s += sin(t * (f0 * 2.0) * TAU) * 0.14 * gate * env
		s = clampf(s * 0.80, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## 3) Whispered lullaby — repeated soft "shh" with breathy texture.
func _generate_whispered_shh(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 2.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	var prev_lp2: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Two "shh" pulses: 0.3-1.0s and 1.3-2.1s, with a small breath gap.
		var in_pulse: float = 0.0
		if (t > 0.3 and t < 1.0) or (t > 1.3 and t < 2.1):
			in_pulse = 1.0
		# Slow rise/fall envelope inside each pulse so it doesn't click.
		var slot: float = fmod(t, 0.7)
		var local: float = 1.0
		if slot < 0.05:
			local = slot / 0.05
		elif slot > 0.55:
			local = max(0.0, (0.7 - slot) / 0.15)
		var env: float = in_pulse * local * 0.85
		var wn: float = (randf() * 2.0 - 1.0)
		# Heavy LP to keep the noise "breathy", not hissy.
		prev_lp = prev_lp + 0.04 * (wn - prev_lp)
		prev_lp2 = prev_lp2 + 0.02 * (prev_lp - prev_lp2)
		var s: float = prev_lp2 * 0.70 * env
		# Whispered "sh" has a sharp ~3-5kHz component; simulate with a wider
		# band-passed white-noise pulse on top.
		var hp: float = wn - prev_lp
		s += hp * 0.15 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## 4) Inhale-exhale breathing — slow filtered noise, 4 phases.
func _generate_breathing_vocal(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 3.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# 4-phase breathing: pause, inhale, pause, exhale.
		var in_phase: float = 0.0
		var local_env: float = 0.0
		# Inhale 0.5-1.5s; exhale 2.0-3.2s.
		if t > 0.5 and t < 1.5:
			var lt: float = (t - 0.5) / 1.0
			local_env = sin(lt * PI)  # peak at center
			in_phase = 1.0
		elif t > 2.0 and t < 3.2:
			var lt2: float = (t - 2.0) / 1.2
			local_env = sin(lt2 * PI)
			in_phase = 1.0
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.05 * (wn - prev_lp)
		# Exhale slightly louder/lower pitched; inhale thinner.
		var tone: float = 0.0
		if t > 2.0 and t < 3.2:
			tone = sin(t * 90.0 * TAU) * 0.06 * local_env
		var s: float = prev_lp * 0.55 * local_env * in_phase + tone
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## 5) Tapping — finger taps on a wooden surface, 6 taps in 3.5s.
func _generate_tapping(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 3.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	# Tap timestamps.
	var tap_times: Array = [0.10, 0.55, 1.05, 1.55, 2.10, 2.70]
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for tt in tap_times:
			var dt: float = t - tt
			if dt >= 0.0 and dt < 0.08:
				# Wooden tap: short burst, mostly 1.5-3kHz band.
				var env: float = exp(-dt * 55.0)
				var wn := (randf() * 2.0 - 1.0)
				prev = prev + 0.3 * (wn - prev)
				s += prev * 0.7 * env
				s += sin(dt * 1800.0 * TAU) * 0.18 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## 6) Humming while walking — 4 footsteps + a continuous 4s hum underneath.
func _generate_hum_walk(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 4.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	var step_times: Array = [0.20, 1.20, 2.20, 3.20]
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		# Continuous lullaby-ish hum underneath.
		var env_h: float = 1.0
		if t < 0.2:
			env_h = t / 0.2
		elif t > dur - 0.4:
			env_h = max(0.0, (dur - t) / 0.4)
		var f0: float = 196.0  # G3
		s += sin(t * f0 * TAU) * 0.18 * env_h
		s += sin(t * (f0 * 2.0) * TAU) * 0.08 * env_h
		# Steps on top of the hum.
		for st in step_times:
			var dt: float = t - st
			if dt >= 0.0 and dt < 0.16:
				var env: float = exp(-dt * 22.0)
				s += sin(dt * 85.0 * TAU) * 0.55 * env
				var wn: float = (randf() * 2.0 - 1.0) * 0.4 * env
				prev = prev + 0.25 * (wn - prev)
				s += prev * 0.5
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## 7) Deep sigh — 1s, sad, falling pitch.
func _generate_sigh(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Single inhale-exhale shape: peak at 0.35s, slow decay to 1.0s.
		var env: float = sin(clampf(t / dur, 0.0, 1.0) * PI)
		# Falling pitch (200Hz -> 120Hz) — closed-form phase via integral of
		# linear interp: phase = (f0*t + (f1-f0)*t^2/(2T)) * TAU.
		var k: float = clampf(t / dur, 0.0, 1.0)
		var f0: float = lerp(200.0, 120.0, k)
		var phase_calc: float = (200.0 * t + (120.0 - 200.0) * t * t / (2.0 * dur)) * TAU
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.06 * (wn - prev_lp)
		var s: float = prev_lp * 0.70 * env
		# Slight tonal component (sigh is breathy but has a touch of voice).
		s += sin(phase_calc) * 0.10 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## 8) Soft "hello" — three whispered hello syllables.
func _generate_hello_repeat(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	# Three "heh-low" syllables at 0.2, 0.7, 1.2s.
	var syll: Array = [0.20, 0.70, 1.20]
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for sy in syll:
			var dt: float = t - sy
			if dt >= 0.0 and dt < 0.35:
				# He-lo formant: rising then falling pitch inside the syllable.
				var lt: float = dt / 0.35
				var freq: float = lerp(180.0, 260.0, lt) * (1.0 - 0.3 * lt)
				var env: float = sin(lt * PI) * 0.7
				s += sin(t * freq * TAU) * 0.30 * env
				s += sin(t * freq * 2.0 * TAU) * 0.12 * env
				# Breath noise for whisper.
				var wn := (randf() * 2.0 - 1.0)
				prev = prev + 0.10 * (wn - prev)
				s += prev * 0.20 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## 9) Counting — whispered "one, two, three, one, two".
func _generate_counting(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 3.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	# 5 short syllables.
	var counts: Array = [0.15, 0.75, 1.40, 2.05, 2.65]
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for ct in counts:
			var dt: float = t - ct
			if dt >= 0.0 and dt < 0.30:
				var lt: float = dt / 0.30
				var env: float = sin(lt * PI) * 0.7
				var freq: float = 220.0 + 40.0 * sin(lt * PI)
				s += sin(t * freq * TAU) * 0.30 * env
				s += sin(t * freq * 2.0 * TAU) * 0.10 * env
				var wn := (randf() * 2.0 - 1.0)
				prev = prev + 0.10 * (wn - prev)
				s += prev * 0.18 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## 10) Different song — a 4-note minor melody (E4 G4 A4 B4) over 4s, clearly
## not the lullaby.
func _generate_different_song(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 4.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	# E minor ascending phrase.
	var notes: Array = [
		[329.63, 0.0, 1.0],   # E4
		[392.00, 1.0, 1.0],   # G4
		[440.00, 2.0, 1.0],   # A4
		[493.88, 3.0, 1.0],   # B4
	]
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		var env: float = 1.0
		if t < 0.05:
			env = t / 0.05
		elif t > dur - 0.10:
			env = max(0.0, (dur - t) / 0.10)
		for note in notes:
			var freq: float = note[0]
			var start: float = note[1]
			var length: float = note[2]
			if t >= start and t < start + length:
				var local: float = t - start
				var nenv: float = 1.0
				if local < 0.05:
					nenv = local / 0.05
				elif local > length - 0.1:
					nenv = max(0.0, (length - local) / 0.1)
					s += sin(t * freq * TAU) * 0.32 * nenv * env
					s += sin(t * freq * 2.0 * TAU) * 0.10 * nenv * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# ------------------------------------------------------------------------------
# 10 additional Guest expression generators.
# Each procedurally synthesises one short utterance the Guest can fire when
# nearby and not chasing / dormant:
#   hum       — low soft hum, 3s
#   sing      — lullaby snippet, 4s
#   weep      — quiet weeping, 3s
#   mutter    — indistinct mumbling, 2s
#   growl     — low growl, 1.5s
#   gasp      — sudden sharp inhale, 0.5s
#   cough     — dry cough, 1s
#   sigh_long — long exhale, 2s
#   laugh     — soft sad laugh, 1.5s
#   tap       — rhythmic tapping, 3s
# ------------------------------------------------------------------------------

## hum — sustained ~110Hz drone with subtle vibrato; sits under the ambient bed.
## 3s.
func _generate_hum(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 3.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		# Soft fade-in/out so the hum doesn't click.
		var attack: float = clampf(t / 0.10, 0.0, 1.0)
		var release: float = clampf((dur - t) / 0.15, 0.0, 1.0)
		var env: float = attack * release
		# 4Hz vibrato at +/- 1.2Hz depth.
		var vib: float = 1.2 * sin(t * 4.0 * TAU)
		var f: float = 110.0 + vib
		var s: float = 0.0
		s += sin(t * f * TAU) * 0.30 * env
		s += sin(t * (f * 2.0) * TAU) * 0.10 * env
		# A breath of nasal formant so it sounds like an "mmm" not a sine.
		s += sin(t * (f * 3.0) * TAU) * 0.04 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## sing — a 6-note lullaby fragment (C4 E4 G4 A4 G4 E4) over 4s, sung with a
## warmer voice envelope than the hum.
func _generate_sing(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 4.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var notes: Array = [
		[261.63, 0.0, 0.65],   # C4
		[329.63, 0.7, 0.65],   # E4
		[392.00, 1.4, 0.65],   # G4
		[440.00, 2.1, 0.65],   # A4
		[392.00, 2.8, 0.65],   # G4
		[329.63, 3.5, 0.50],   # E4 (trailing)
	]
	var prev: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		# Master fade so the snippet doesn't pop.
		var env_master: float = 1.0
		if t < 0.05:
			env_master = t / 0.05
		elif t > dur - 0.10:
			env_master = max(0.0, (dur - t) / 0.10)
		for note in notes:
			var freq: float = note[0]
			var start: float = note[1]
			var length: float = note[2]
			if t >= start and t < start + length:
				var local: float = t - start
				# 4-stage envelope (attack / sustain / decay / release).
				var env: float = 1.0
				if local < 0.04:
					env = local / 0.04
				elif local < length * 0.50:
					env = 1.0
				elif local < length * 0.80:
					env = 1.0 - 0.4 * ((local - length * 0.50) / (length * 0.30))
				else:
					env = 0.6 * max(0.0, (length - local) / max(0.001, length * 0.20))
				# Tiny 5Hz vibrato so it sounds sung.
				var vib: float = 1.0 + 0.006 * sin(local * 5.0 * TAU)
				s += sin(t * freq * vib * TAU) * 0.32 * env * env_master
				s += sin(t * (freq * 2.0) * TAU) * 0.10 * env * env_master
		# Slight breath noise so the voice has air in it.
		var wn: float = (randf() * 2.0 - 1.0)
		prev = prev + 0.08 * (wn - prev)
		s += prev * 0.10 * env_master
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## weep — three soft crying pulses (220Hz w/ vibrato) over 3s, each with a
## long release tail so the sobs blend together.
func _generate_weep(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 3.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	# 3 sobs at 0.20, 1.10, 2.05s. Each lasts 0.65s with a slow release.
	var sobs: Array = [0.20, 1.10, 2.05]
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for st_time in sobs:
			var dt: float = t - st_time
			if dt >= 0.0 and dt < 0.65:
				# Sob envelope: fast attack, slow release.
				var env: float = 0.0
				if dt < 0.04:
					env = dt / 0.04
				else:
					env = exp(-(dt - 0.04) * 5.0)
				# Vibrato wobble.
				var vib: float = 6.0 * sin(dt * 6.0 * TAU)
				var f: float = 220.0 + vib
				s += sin(t * f * TAU) * 0.35 * env
				s += sin(t * (f * 0.5) * TAU) * 0.10 * env
				# A whisper undercurrent.
				var wn: float = (randf() * 2.0 - 1.0) * 0.08 * env
				s += wn
		# Master fade-in/out.
		if t < 0.10:
			s *= t / 0.10
		elif t > dur - 0.20:
			s *= max(0.0, (dur - t) / 0.20)
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## mutter — 4 indistinct syllables (90Hz fundamental) gated with very short
## envelopes so it sounds like closed-mouth mumbling. 2s.
func _generate_mutter(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 2.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var syllables: Array = [0.10, 0.55, 1.00, 1.45]
	var prev: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for syl_t in syllables:
			var dt: float = t - syl_t
			if dt >= 0.0 and dt < 0.30:
				# Quick rise, slow fall — muffled syllable shape.
				var env: float = sin((dt / 0.30) * PI) * 0.55
				# Pitch wandering so the "words" aren't the same tone.
				var f: float = 90.0 + 18.0 * sin(dt * 7.0 * TAU)
				s += sin(t * f * TAU) * 0.25 * env
				s += sin(t * (f * 2.0) * TAU) * 0.08 * env
				# Heavy filtered noise to muffle (1-pole LP).
				var wn: float = (randf() * 2.0 - 1.0)
				prev = prev + 0.06 * (wn - prev)
				s += prev * 0.20 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## growl — sustained 65Hz fundamental with heavy harmonic saturation so it
## sounds like a chest growl. 1.5s.
func _generate_growl(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		# Fade in fast, hold, fade out.
		var env: float = 1.0
		if t < 0.06:
			env = t / 0.06
		elif t > dur - 0.15:
			env = max(0.0, (dur - t) / 0.15)
		# Wobble pitch slightly for menace.
		var f: float = 65.0 + 5.0 * sin(t * 6.5 * TAU)
		var s: float = 0.0
		s += sin(t * f * TAU) * 0.55 * env
		s += sin(t * (f * 2.0) * TAU) * 0.30 * env
		s += sin(t * (f * 3.0) * TAU) * 0.18 * env
		# Growl noise — filtered white noise that pulses with the wobble.
		var wn: float = (randf() * 2.0 - 1.0) * 0.18
		# Modulate by a slow LFO so the noise "breathes".
		var growl_lfo: float = 0.5 + 0.5 * sin(t * 14.0 * TAU)
		s += wn * growl_lfo * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## gasp — sudden sharp inhale (filtered noise with a fast attack and quick
## release). 0.5s.
func _generate_gasp(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Fast attack (10ms), quick release (~300ms).
		var env: float = 0.0
		if t < 0.01:
			env = t / 0.01
		else:
			env = exp(-(t - 0.01) * 9.0)
		# Filtered noise burst (1-pole LP) — a sharp breathy inhale.
		var wn: float = (randf() * 2.0 - 1.0)
		prev = prev + 0.20 * (wn - prev)
		var s: float = prev * 0.65 * env
		# A tiny sub-thump for the chest catching.
		s += sin(t * 180.0 * TAU) * 0.10 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## cough — two short bursts of filtered noise with low-pitched body, like a
## dry cough. 1.0s total.
func _generate_cough(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	# Two coughs: 0.05 (0.18s long) and 0.40 (0.20s long).
	var cough_starts: Array = [0.05, 0.40]
	var cough_lengths: Array = [0.18, 0.20]
	var prev: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for ci in range(cough_starts.size()):
			var start: float = cough_starts[ci]
			var length: float = cough_lengths[ci]
			var dt: float = t - start
			if dt >= 0.0 and dt < length:
				# Sharp attack, very fast release — characteristic cough shape.
				var env: float = 0.0
				if dt < 0.015:
					env = dt / 0.015
				else:
					env = exp(-(dt - 0.015) * 16.0)
				# Filtered noise (heavier LP than the gasp so it's airier than hiss).
				var wn: float = (randf() * 2.0 - 1.0)
				prev = prev + 0.12 * (wn - prev)
				s += prev * 0.55 * env
				# Low body for chestiness.
				s += sin(t * 120.0 * TAU) * 0.18 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## sigh_long — long slow exhale: filtered noise with a slow attack, hold, and
## 0.7s release. 2s.
func _generate_sigh_long(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 2.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Slow attack, long hold, slow release.
		var env: float = 0.0
		if t < 0.20:
			env = t / 0.20
		elif t < 1.30:
			env = 1.0
		else:
			env = max(0.0, (dur - t) / 0.70)
		# Filtered noise (LP) — a breathy exhale.
		var wn: float = (randf() * 2.0 - 1.0)
		prev = prev + 0.06 * (wn - prev)
		var s: float = prev * 0.55 * env
		# A gentle low tone for the chest resonance of the exhale.
		s += sin(t * 180.0 * TAU) * 0.06 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## laugh — soft sad laugh: 3 short "ha" syllables (180Hz, breathy), descending
## pitch. 1.5s.
func _generate_laugh(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	# 3 "ha"s at 0.10, 0.55, 1.05s; descending pitch 180 -> 150Hz.
	var ha_times: Array = [0.10, 0.55, 1.05]
	var ha_pitches: Array = [180.0, 165.0, 150.0]
	var prev: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for hi in range(ha_times.size()):
			var ht: float = ha_times[hi]
			var hp: float = ha_pitches[hi]
			var dt: float = t - ht
			if dt >= 0.0 and dt < 0.28:
				# Sharp attack, gentle decay — laugh syllable shape.
				var env: float = 0.0
				if dt < 0.02:
					env = dt / 0.02
				else:
					env = exp(-(dt - 0.02) * 9.0)
				# Pitch droops within each "ha" for the sad quality.
				var f: float = hp * (1.0 - 0.05 * dt / 0.28)
				s += sin(t * f * TAU) * 0.28 * env
				# Filtered noise for breath.
				var wn: float = (randf() * 2.0 - 1.0)
				prev = prev + 0.10 * (wn - prev)
				s += prev * 0.22 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## tap — 6 short percussive taps on a hard surface (1.2kHz sine + click), each
## ~60ms, spaced ~0.45s apart for a clear rhythmic pattern. 3s.
func _generate_tap(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 3.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	# 6 taps at 0.20, 0.60, 1.05, 1.50, 1.95, 2.45s.
	var tap_times: Array = [0.20, 0.60, 1.05, 1.50, 1.95, 2.45]
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for tt in tap_times:
			var dt: float = t - tt
			if dt >= 0.0 and dt < 0.06:
				# Click envelope — sharp attack, very fast decay.
				var env: float = exp(-dt * 75.0)
				# High-pitched click tone (1.2kHz) with a click transient.
				s += sin(t * 1200.0 * TAU) * 0.50 * env
				# Tighter "tip of finger" click.
				s += sin(t * 2400.0 * TAU) * 0.20 * env
				# A small filtered noise burst for surface texture.
				var wn: float = (randf() * 2.0 - 1.0)
				s += wn * 0.20 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# ------------------------------------------------------------------------------
# Guest whisper dialogue generators (5 emotional utterances).
# Each is a procedurally voiced whisper that conveys one emotion:
#   whisper_sorry  — "I'm sorry, I didn't mean to scare you"  (apologetic)
#   whisper_miss   — "I miss you, where are you?"             (longing)
#   whisper_angry  — "Why did you leave me alone?"            (angry / accusatory)
#   whisper_fear   — "I heard something, did you?"            (scared, conspiratorial)
#   whisper_joy    — "You came back, you came back"           (relieved, joyful)
# Each generator uses distinct pitch contour + envelope shape so the five
# lines don't sound like the same sample with a different label.
# ------------------------------------------------------------------------------

## 11) Whisper of apology — slow, falling pitch contour, breathy onset so
## the Guest sounds like it just wants the player to know it's sorry.
## Approx 1.6s long; the voice trails off near the end.
func _generate_whisper_sorry(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.6
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Three soft syllables — falls in pitch each one (a slow apology).
		var syll_starts: Array = [0.10, 0.55, 1.00]
		var syll_dur: float = 0.40
		var base_freqs: Array = [200.0, 170.0, 145.0]
		var s: float = 0.0
		for idx in range(3):
			var dt: float = t - syll_starts[idx]
			if dt >= 0.0 and dt < syll_dur:
				var lt: float = dt / syll_dur
				# Falling pitch inside each syllable too.
				var freq: float = base_freqs[idx] * (1.0 - 0.18 * lt)
				var env: float = sin(lt * PI) * 0.55
				s += sin(t * freq * TAU) * 0.22 * env
				s += sin(t * freq * 2.0 * TAU) * 0.08 * env
		# Heavy breath noise — quieter than the tonal, just texture.
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.05 * (wn - prev_lp)
		# Constant whisper bed so even gaps between syllables still sound "voiced".
		var whisper_bed: float = 0.18
		s += prev_lp * whisper_bed
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## 12) Whisper of longing — higher, more breathy, with a rise on the second
## syllable that trails upward (the "where are you?" inflection). 2.0s.
func _generate_whisper_miss(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 2.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Four syllables — "I miss you, where are you?" — second half rises.
		var syll_starts: Array = [0.10, 0.40, 0.85, 1.35]
		var syll_dur: float = 0.40
		# First two low and falling (longing), last two rising (a plea).
		var base_freqs: Array = [180.0, 160.0, 195.0, 230.0]
		var s: float = 0.0
		for idx in range(4):
			var dt: float = t - syll_starts[idx]
			if dt >= 0.0 and dt < syll_dur:
				var lt: float = dt / syll_dur
				# First two syllables fall; last two rise — a one-line emotional arc.
				var dir: float = -0.12 if idx < 2 else 0.18
				var freq: float = base_freqs[idx] * (1.0 + dir * lt)
				var env: float = sin(lt * PI) * 0.55
				s += sin(t * freq * TAU) * 0.22 * env
				s += sin(t * freq * 2.0 * TAU) * 0.08 * env
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.06 * (wn - prev_lp)
		s += prev_lp * 0.16
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## 13) Whisper of anger — clipped, staccato syllables, sharp attack on each
## word. Lower pitch, faster pacing than the other whispers so it reads as
## an accusation, not a question. 1.4s.
func _generate_whisper_angry(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.4
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	# Six hard syllables — clipped, slightly irregular spacing so the anger
	# feels ragged rather than scripted.
	var syll_starts: Array = [0.08, 0.28, 0.46, 0.74, 0.92, 1.18]
	var syll_dur: float = 0.16
	var base_freqs: Array = [150.0, 145.0, 160.0, 140.0, 155.0, 130.0]
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for idx in range(6):
			var dt: float = t - syll_starts[idx]
			if dt >= 0.0 and dt < syll_dur:
				var lt: float = dt / syll_dur
				# Sharp attack: env goes 0->1 in 0.04, then exp decay.
				var env: float = 0.0
				if lt < 0.20:
					env = lt / 0.20
				else:
					env = exp(-(lt - 0.20) * 7.0)
				var freq: float = base_freqs[idx]
				s += sin(t * freq * TAU) * 0.28 * env
				s += sin(t * freq * 2.0 * TAU) * 0.10 * env
				# A punch of breath on each attack — gives the line a hard bite.
				var wn: float = (randf() * 2.0 - 1.0)
				prev = prev + 0.30 * (wn - prev)
				s += prev * 0.35 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## 14) Whisper of fear — very breathy, trembling (vibrato depth > other
## whispers). The line starts nearly inaudible and rises — like the Guest
## is leaning in to share a secret it doesn't want heard. 1.8s.
func _generate_whisper_fear(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.8
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	var prev_lp2: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Three stretched syllables, each with heavy tremolo (6Hz vibrato at
		# 1.5% depth) so the voice visibly shakes.
		var syll_starts: Array = [0.20, 0.75, 1.30]
		var syll_dur: float = 0.45
		var base_freqs: Array = [215.0, 235.0, 195.0]
		# Master envelope: very quiet at the start, peaks in the middle.
		var master: float = sin(clampf(t / dur, 0.0, 1.0) * PI) * 0.85 + 0.05
		var s: float = 0.0
		for idx in range(3):
			var dt: float = t - syll_starts[idx]
			if dt >= 0.0 and dt < syll_dur:
				var lt: float = dt / syll_dur
				# Strong vibrato — visibly scared.
				var vib: float = 1.0 + 0.025 * sin(t * 6.0 * TAU)
				var freq: float = base_freqs[idx] * vib
				var env: float = sin(lt * PI) * 0.55
				s += sin(t * freq * TAU) * 0.20 * env
				s += sin(t * freq * 2.0 * TAU) * 0.07 * env
		# Very heavy breath — two-pole LP keeps it close-mic'd and breathy.
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.04 * (wn - prev_lp)
		prev_lp2 = prev_lp2 + 0.02 * (prev_lp - prev_lp2)
		s += prev_lp2 * 0.30 * master
		s *= master
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## 15) Whisper of joy — bright, rising pitch contour, slightly faster
## pacing so it sounds like the Guest is rushing the words out. The line
## repeats the second phrase so the "you came back, you came back" cadence
## is audible. 1.6s.
func _generate_whisper_joy(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.6
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	# Two phrases, each 4 syllables — second phrase repeats the last two
	# syllables of the first (the "you came back" echo).
	var syll_starts: Array = [0.05, 0.25, 0.45, 0.65, 0.85, 1.05, 1.25]
	var syll_dur: float = 0.18
	# Rising overall arc — each syllable a touch higher than the last.
	var base_freqs: Array = [180.0, 200.0, 220.0, 245.0, 220.0, 245.0, 270.0]
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for idx in range(7):
			var dt: float = t - syll_starts[idx]
			if dt >= 0.0 and dt < syll_dur:
				var lt: float = dt / syll_dur
				# Bright attack, gentle decay — syllables sound eager, not angry.
				var env: float = 0.0
				if lt < 0.25:
					env = lt / 0.25
				else:
					env = exp(-(lt - 0.25) * 5.0)
				var freq: float = base_freqs[idx]
				s += sin(t * freq * TAU) * 0.25 * env
				s += sin(t * freq * 2.0 * TAU) * 0.10 * env
				# A touch of breath on each onset so it still sounds whispered,
				# not sung out loud.
				var wn: float = (randf() * 2.0 - 1.0)
				prev = prev + 0.18 * (wn - prev)
				s += prev * 0.18 * env
		# Overall envelope: very slight rise-and-fall so the line "blooms".
		var master: float = 1.0
		if t < 0.05:
			master = t / 0.05
		elif t > dur - 0.10:
			master = max(0.0, (dur - t) / 0.10)
		s *= master
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

# ------------------------------------------------------------------------------
# Chase / hide / tension stingers (15 procedural variants). Generated at boot
# via _ensure_audio_files; saved to res://assets/audio/stinger_*.tres. Use via
# Audio.play_stinger_by_id("ghost_breath") or Audio.play_stinger(stream).
# ------------------------------------------------------------------------------

## Ghost breath — 0.8s filtered noise with a slow inhale/exhale arc.
func _generate_stinger_ghost_breath(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.8
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Single slow breath: peak around t=0.45s
		var lt: float = clampf(t / dur, 0.0, 1.0)
		var env: float = sin(lt * PI)
		var wn: float = (randf() * 2.0 - 1.0)
		# Heavy low-pass so it sounds like distant breath, not hiss.
		prev_lp = prev_lp + 0.03 * (wn - prev_lp)
		var s: float = prev_lp * 0.85 * env
		# Faint ~120Hz chest tone, sells the "lung" without being tonal.
		s += sin(t * 120.0 * TAU) * 0.06 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## Metal scrape — 0.5s broadband noise swept through a high-mid band.
func _generate_stinger_metal_scrape(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	var prev_hp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var env: float = exp(-t * 3.5)
		var wn: float = (randf() * 2.0 - 1.0)
		# Band-pass-ish: LP into HP subtraction.
		prev_lp = prev_lp + 0.45 * (wn - prev_lp)
		prev_hp = wn - prev_lp
		var s: float = prev_hp * 0.75 * env
		# Subtle 2.6kHz whine on top for the "metal" character.
		s += sin(t * 2600.0 * TAU) * 0.20 * env
		# Tiny downward pitch glide so it feels like a dragging scrape.
		var pitch_glide: float = lerp(1.0, 0.82, clampf(t / dur, 0.0, 1.0))
		s += sin(t * 2600.0 * pitch_glide * TAU) * 0.10 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## Doll laugh — 1.2s rapid high-pitched chirps (~1.2kHz) clustered into "hee"s.
func _generate_stinger_doll_laugh(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.2
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	# Five "hee" pulses, faster at start, slower tail — like a cackle dying.
	var pulse_starts := [0.05, 0.18, 0.33, 0.55, 0.85]
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for idx in range(pulse_starts.size()):
			var ps: float = pulse_starts[idx]
			var dt: float = t - ps
			var plen: float = 0.10 + 0.02 * float(idx)
			if dt >= 0.0 and dt < plen:
				var lt: float = dt / plen
				# Bell envelope (rise 30%, fall 70%).
				var env: float = 0.0
				if lt < 0.3:
					env = lt / 0.3
				else:
					env = max(0.0, (1.0 - lt) / 0.7)
				# Pitch climbs slightly per pulse so it sounds cackly.
				var freq: float = 1100.0 + 80.0 * float(idx)
				s += sin(t * freq * TAU) * 0.45 * env
				s += sin(t * freq * 2.0 * TAU) * 0.18 * env
				# Buzz for "porcelain" timbre.
				var wn: float = (randf() * 2.0 - 1.0)
				s += wn * 0.12 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## Wolf howl — 1.5s low sine gliding 180Hz -> 320Hz -> 220Hz.
func _generate_stinger_wolf_howl(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		# Frequency envelope: 180 -> 320 (peak at 0.6) -> 220 (settle).
		var f: float = 180.0
		if t < 0.6:
			f = lerp(180.0, 320.0, t / 0.6)
		else:
			f = lerp(320.0, 220.0, (t - 0.6) / 0.9)
		# Closed-form phase: f(t) = a + b*t; phase = a*t + b*t^2/2.
		var b: float = 0.0
		if t < 0.6:
			b = (320.0 - 180.0) / 0.6
		else:
			b = (220.0 - 320.0) / 0.9
		var a: float = 180.0
		var phase: float = (a * t + b * t * t * 0.5) * TAU
		# Slow amplitude arc: rise, sustain, fall.
		var env: float = 1.0
		if t < 0.15:
			env = t / 0.15
		elif t > 1.25:
			env = max(0.0, (1.5 - t) / 0.25)
		var s: float = sin(phase) * 0.55 * env
		s += sin(phase * 2.0) * 0.22 * env
		s += sin(phase * 0.5) * 0.18 * env  # sub octave for chest
		# Slight breath noise for realism.
		var wn: float = (randf() * 2.0 - 1.0)
		s += wn * 0.05 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## Drip 2 — 0.3s short water-drop: pitched blip + resonant tail.
func _generate_stinger_drip_2(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.3
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		# Initial click (very short, broadband) + decaying sine "drop" tone.
		var click: float = 0.0
		if t < 0.005:
			click = (1.0 - t / 0.005) * 0.7
		var tone_env: float = exp(-t * 22.0)
		var freq: float = 900.0 + 200.0 * exp(-t * 35.0)
		var tone: float = sin(t * freq * TAU) * 0.6 * tone_env
		# A little LP-filtered noise for the splash body.
		var wn: float = (randf() * 2.0 - 1.0) * 0.25 * exp(-t * 40.0)
		var s: float = click + tone + wn
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## Static burst — 0.2s sharp white-noise transient.
func _generate_stinger_static_burst(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.2
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		# Fast attack (~2ms), then slow decay so it pops.
		var attack: float = clampf(t / 0.002, 0.0, 1.0)
		var env: float = attack * exp(-t * 8.0)
		var s: float = (randf() * 2.0 - 1.0) * 0.95 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## Bone crack — 0.4s sharp snap (transient + brief woody mid-band decay).
func _generate_stinger_bone_crack(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.4
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		# Initial snap: very short noise burst with harsh HP character.
		if t < 0.012:
			var env_snap: float = (1.0 - t / 0.012) * 0.85
			var wn: float = (randf() * 2.0 - 1.0)
			s += wn * env_snap
		# Woody mid resonance decaying over the rest.
		var env_res: float = exp(-t * 14.0)
		s += sin(t * 1400.0 * TAU) * 0.35 * env_res
		s += sin(t * 800.0 * TAU) * 0.25 * env_res
		# Touch of low crackle.
		var wn2: float = (randf() * 2.0 - 1.0)
		prev = prev + 0.2 * (wn2 - prev)
		s += prev * 0.20 * env_res
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## Wind gust (strong) — 1s wide-band noise with a sharp swell + howl tone.
func _generate_stinger_wind_gust_strong(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Sharp swell (attack ~80ms), then slow fall over 1s.
		var attack: float = clampf(t / 0.08, 0.0, 1.0)
		var release: float = clampf((dur - t) / 0.35, 0.0, 1.0)
		var env: float = attack * release
		var wn: float = (randf() * 2.0 - 1.0)
		# 1-pole LP, slightly tighter than ambient wind.
		prev_lp = prev_lp + 0.12 * (wn - prev_lp)
		var s: float = prev_lp * 0.85 * env
		# Low howl tone (~110Hz) so it reads as wind through a crack.
		s += sin(t * 110.0 * TAU) * 0.18 * env
		s += sin(t * 220.0 * TAU) * 0.08 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## Clock chime — 0.6s bell-like ding with inharmonic partials.
func _generate_stinger_clock_chime(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.6
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	# Bell partials (fundamental + inharmonic ratios typical of small bells).
	var partials: Array = [
		[1200.0, 1.0],   # strike tone
		[1820.0, 0.65],  # minor third above
		[2700.0, 0.45],  # hum
		[3450.0, 0.20],  # shimmer
	]
	for i in range(n):
		var t: float = float(i) / sr
		# Sharp attack, longer decay (bell rings on).
		var env: float = exp(-t * 3.5)
		var attack: float = clampf(t / 0.003, 0.0, 1.0)
		env *= attack
		var s: float = 0.0
		for p in partials:
			var f: float = p[0]
			var a: float = p[1]
			s += sin(t * f * TAU) * a * env
		# A micro click at the strike.
		if t < 0.004:
			s += (randf() * 2.0 - 1.0) * 0.3 * (1.0 - t / 0.004)
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## Heart stop — 0.4s single heavy thump with a quick low rumble tail.
func _generate_stinger_heart_stop(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.4
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		# Sharp transient (lub) over ~0.06s then longer sub tail.
		var env_lub: float = exp(-t * 32.0)
		var env_sub: float = exp(-t * 8.0)
		var s: float = 0.0
		s += sin(t * 55.0 * TAU) * 0.85 * env_lub
		s += sin(t * 90.0 * TAU) * 0.30 * env_lub
		s += sin(t * 30.0 * TAU) * 0.50 * env_sub
		s += sin(t * 18.0 * TAU) * 0.25 * env_sub
		# Click transient for the thump body.
		if t < 0.006:
			s += (randf() * 2.0 - 1.0) * 0.4 * (1.0 - t / 0.006)
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## Tape rewind — 1s high-pitched whir that rises in pitch.
func _generate_stinger_tape_rewind(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Pitch climbs from 600Hz to 1400Hz across the duration.
		var k: float = clampf(t / dur, 0.0, 1.0)
		var freq: float = lerp(600.0, 1400.0, k)
		var phase: float = (600.0 * t + (1400.0 - 600.0) * t * t * 0.5 / dur) * TAU
		# Amplitude envelope: ramp up fast, hold, taper off.
		var env: float = 1.0
		if t < 0.05:
			env = t / 0.05
		elif t > 0.85:
			env = max(0.0, (1.0 - t) / 0.15)
		var s: float = sin(phase) * 0.40 * env
		# Add 2nd harmonic for a slight buzz.
		s += sin(phase * 2.0) * 0.15 * env
		# Hiss for the tape texture.
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.25 * (wn - prev_lp)
		s += prev_lp * 0.20 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## Phone ring (loud) — 0.8s old analog twin-tone ring, persistent.
func _generate_stinger_phone_ring_loud(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.8
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		# 25Hz amplitude modulation (the classic US ring cadence).
		var ring_env: float = 0.5 + 0.5 * sin(t * 25.0 * TAU)
		ring_env = pow(ring_env, 1.4)  # sharper pulses
		var attack: float = clampf(t / 0.005, 0.0, 1.0)
		var release: float = clampf((dur - t) / 0.05, 0.0, 1.0)
		var env: float = attack * release
		# Twin-tone like an old desk phone.
		var s: float = 0.0
		s += sin(t * 480.0 * TAU) * 0.55 * ring_env * env
		s += sin(t * 620.0 * TAU) * 0.55 * ring_env * env
		# Tiny noise floor so it doesn't feel synthetic.
		s += (randf() * 2.0 - 1.0) * 0.03 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## Glass shatter — 0.5s initial high crackle + pinging shards tail.
func _generate_stinger_glass_shatter(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	# Pre-roll a few pings (small glass fragments tinkling as they fall).
	var ping_times := [0.04, 0.10, 0.18, 0.27, 0.36]
	var ping_freqs: Array = [3200.0, 2700.0, 4100.0, 3500.0, 2900.0]
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		# Initial shatter: broadband noise burst, ~30ms.
		if t < 0.03:
			var env_s: float = (1.0 - t / 0.03) * 0.85
			var wn: float = (randf() * 2.0 - 1.0)
			prev = prev + 0.4 * (wn - prev)
			s += prev * env_s
			s += wn * env_s * 0.5
		# Tinkling shard pings.
		for idx in range(ping_times.size()):
			var pt: float = ping_times[idx]
			var dt: float = t - pt
			if dt >= 0.0 and dt < 0.10:
				var lt: float = dt / 0.10
				var env_p: float = exp(-lt * 7.0) * (1.0 - lt)
				var f: float = ping_freqs[idx]
				s += sin(t * f * TAU) * 0.40 * env_p
				s += sin(t * f * 1.5 * TAU) * 0.15 * env_p
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## Child scream — 0.7s rising-falling formant, high pitch, fast attack.
func _generate_stinger_child_scream(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.7
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Pitch curve: 700Hz -> 1100Hz (rise) -> 850Hz (fall). Closed-form phase.
		var f: float = 700.0
		if t < 0.30:
			f = lerp(700.0, 1100.0, t / 0.30)
		else:
			f = lerp(1100.0, 850.0, (t - 0.30) / 0.40)
		# Use closed-form phase for smooth frequency interpolation.
		var phase: float
		if t < 0.30:
			var b: float = (1100.0 - 700.0) / 0.30
			phase = (700.0 * t + b * t * t * 0.5) * TAU
		else:
			var t1: float = 0.30
			var phase1: float = (700.0 * t1 + ((1100.0 - 700.0) / 0.30) * t1 * t1 * 0.5) * TAU
			var b2: float = (850.0 - 1100.0) / 0.40
			phase = phase1 + (1100.0 * (t - t1) + b2 * (t - t1) * (t - t1) * 0.5) * TAU
		# Envelope: very fast attack, hold ~0.55s, short release.
		var attack: float = clampf(t / 0.02, 0.0, 1.0)
		var release: float = clampf((dur - t) / 0.10, 0.0, 1.0)
		var env: float = attack * release
		var s: float = sin(phase) * 0.55 * env
		s += sin(phase * 2.0) * 0.20 * env
		# Harsh noise component (distress).
		var wn: float = (randf() * 2.0 - 1.0)
		prev = prev + 0.15 * (wn - prev)
		s += prev * 0.25 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## Deep groan — 1.2s low vocal with sub-harmonic + slow vibrato.
func _generate_stinger_deep_groan(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.2
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Slow vibrato around 75Hz fundamental.
		var vib: float = 1.0 + 0.02 * sin(t * 4.5 * TAU)
		var f0: float = 75.0 * vib
		# Slow amplitude arc: rise, hold, fall (sustained moan).
		var env: float = 1.0
		if t < 0.20:
			env = t / 0.20
		elif t > 1.0:
			env = max(0.0, (1.2 - t) / 0.2)
		var s: float = 0.0
		s += sin(t * f0 * TAU) * 0.45 * env
		s += sin(t * (f0 * 2.0) * TAU) * 0.22 * env
		s += sin(t * (f0 * 3.0) * TAU) * 0.10 * env
		# Sub-octave for chest body.
		s += sin(t * (f0 * 0.5) * TAU) * 0.25 * env
		# Low breath noise (filtered).
		var wn: float = (randf() * 2.0 - 1.0)
		prev = prev + 0.05 * (wn - prev)
		s += prev * 0.18 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)


## Rooster crow — ~1.4s three-syllable "cock-a-doodle-doo". Each syllable
## rises sharply (500Hz -> 1300Hz) with strong 2nd/3rd harmonics so the sound
## reads as "bird" rather than another harsh stinger. Used by
## scary_choreographer.gd for the Act 4 -> Morning beat.
func _generate_stinger_rooster_crow(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.4
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	var syll: Array = [
		{"start": 0.00, "length": 0.25, "f0_start": 500.0, "f0_end": 900.0},
		{"start": 0.30, "length": 0.20, "f0_start": 950.0, "f0_end": 1100.0},
		{"start": 0.55, "length": 0.75, "f0_start": 700.0, "f0_end": 1300.0},
	]
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		var in_syll: bool = false
		for sy in syll:
			var ss: float = sy["start"]
			var ll: float = sy["length"]
			if t >= ss and t < ss + ll:
				in_syll = true
				var local: float = t - ss
				var k: float = clampf(local / ll, 0.0, 1.0)
				var freq: float = float(sy["f0_start"]) + (float(sy["f0_end"]) - float(sy["f0_start"])) * k
				var phase: float = (t - ss) * freq * TAU
				var att: float = clampf(local / 0.02, 0.0, 1.0)
				var rel: float = clampf((ll - local) / 0.08, 0.0, 1.0)
				var env: float = att * rel
				s += sin(phase) * 0.45 * env
				s += sin(phase * 2.0) * 0.20 * env
				s += sin(phase * 3.0) * 0.10 * env
				var wn: float = (randf() * 2.0 - 1.0)
				prev = prev + 0.10 * (wn - prev)
				s += prev * 0.10 * env
				break
		if not in_syll:
			var wn2: float = (randf() * 2.0 - 1.0)
			prev = prev + 0.05 * (wn2 - prev)
			s += prev * 0.02
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)


func _process(delta: float) -> void:
	_tick_note_pause_watchdog()
	if _humming_active and _humming.playing:
		var guest := _audio_guest()
		if guest:
			_humming.global_position = guest.global_position + Vector3(0, 1.6, 0)
	# Humming volume: louder when flashlight OFF; also Guest<->Player distance
	var player: Node3D = _game_player()
	if player and _humming_active:
		var base_db: float = -14.0
		if player.has_method("is_flashlight_on") and not player.is_flashlight_on():
			base_db = -6.0
		# Distance adjustment using Guest position
		var guest2 := _audio_guest()
		if guest2:
			var dist: float = player.global_position.distance_to(guest2.global_position)
			if dist < 5.0:
				base_db += 4.0
			elif dist > 15.0:
				base_db -= 4.0
		_humming.volume_db = base_db

	# Heartbeat when Guest is close. Pitch rises as Guest gets closer so the
	# player's pulse feels like it belongs to them, not just a metronome.
	if player:
		var guest3 := _audio_guest()
		if guest3:
			var d: float = player.global_position.distance_to(guest3.global_position)
			if d < HEARTBEAT_RANGE:
				# Interval grows with distance: clamp 0.35..1.2
				var interval: float = clampf(d / HEARTBEAT_RANGE, 0.35, 1.2)
				_heart_timer += delta
				if _heart_timer >= interval:
					_heart_timer = 0.0
					if ResourceLoader.exists(HEARTBEAT_PATH):
						var hb_stream: AudioStream = _cached_heartbeat_stream()
						# Volume: -20 far, -6 near
						var k: float = clampf(1.0 - (d / HEARTBEAT_RANGE), 0.0, 1.0)
						var vol: float = lerp(-20.0, -6.0, k)
						# Pitch rises as Guest gets closer (1.0 far → 1.25 near).
						var hpitch: float = lerp(1.0, 1.25, k) * _voice_pitch
						_sfx.stream = hb_stream
						_sfx.volume_db = vol
						_sfx.pitch_scale = hpitch
						_sfx.play()
						_heart_playing = true
				else:
					_heart_timer = 0.0
					_heart_playing = false

	# Tick the 10 ambient house layers — decrement each one-shot timer and
	# fire the layer when its timer hits zero. Loop layers (rain / chimney /
	# wind chimes) and the room clocks don't need per-frame attention.
	_tick_ambient_scheduler(delta)

	# Dynamic bass — animate the Music bus low-shelf gain with a 0.15Hz LFO
	# while chase mode is active. No-op when not chasing (early-returns).
	_tick_chase_bass(delta)

	# Tension music crossfader — read current tension (0..1) and route it
	# into the 3 ambient layer volumes. The 4th layer (stinger) is a one-
	# shot triggered by play_tension_stinger() and is not driven here.
	# The 5th layer (silence) is a gate: when _tens_silence_active is true,
	# all 3 ambient layers are forced to -80dB. The stinger bypasses the gate
	# so scares are still heard during quiet moments.
	_update_tension_music_layers(delta)
	# Sound enhancements — dynamic secondary music layers (fade per tension)
	# and audio ducking (music dips while voice plays). Both run per-frame
	# so the response is smooth rather than stepped.
	_tick_dynamic_music_layers(delta)
	_tick_audio_ducking(delta)

	# Proximity-dread mix (low binaural drone + hidden-state ducking).
	_tick_dread_audio(delta)
	# Single writer for the SFX bus: duck plus close boost, set once per frame.
	_apply_sfx_bus()

func _apply_sfx_bus() -> void:
	## P1-09 fix: _tick_audio_ducking (dialogue duck) and _tick_dread_audio (close boost) used to
	## both write the SFX bus each frame, so the later write cancelled the other. Both now only
	## update their state, and this combines them into one bus write.
	var sfx_idx: int = AudioServer.get_bus_index("SFX")
	if sfx_idx < 0:
		return
	var combined_db: float = _sfx_duck_current_db + _sfx_bus_boost_current
	_set_mix_bus(sfx_idx, _a11y_db("SFX", combined_db))

func play_footstep(position: Vector3, stream: AudioStream = null, volume_db: float = 0.0) -> void:
	if stream == null:
		# Cycle randomly between the two footstep variants
		var variants: Array[String] = [FOOTSTEP_PATH, FOOTSTEP_B_PATH]
		var pick: String = variants[randi() % variants.size()]
		if ResourceLoader.exists(pick):
			stream = load(pick)
	# Subtle stereo pan variation so steps don't all sound centred.
	var pan: float = randf_range(-0.15, 0.15)
	for p in _footstep_pool:
		if not p.playing:
			p.global_position = position
			p.stream = stream
			p.volume_db = volume_db
			# AudioStreamPlayer3D pans automatically based on listener position,
			# so set a tiny pitch jitter instead.
			p.pitch_scale = randf_range(0.97, 1.03)
			p.play()
			return
	var oldest := _footstep_pool[0]
	oldest.global_position = position
	oldest.stream = stream
	oldest.volume_db = volume_db
	oldest.pitch_scale = randf_range(0.97, 1.03)
	oldest.play()

# ------------------------------------------------------------------------------
# PROXIMITY DREAD — low-frequency binaural drone + hiding-state mix
#
#   * When Ravi (the "guest") comes within DREAD_RANGE_M of the player, a low
#     stereo drone fades in. The two ears receive two slightly different
#     fundamentals (42 Hz / 46 Hz), producing a ~4 Hz binaural beat — the
#     classic "unease pulse" on headphones; on speakers it still reads as a
#     sub-bass bed with a slow breathing swell.
#   * While the player is hidden (any "hiding_spot" member reports
#     is_player_inside()) AND Ravi is in earshot, the world ducks: the
#     Ambient bus drops and is low-passed to a "heard through wood"
#     cutoff, the player's breath loop rises (pitched down — muffled), and
#     the SFX bus lifts so Ravi's floor creaks arrive first.
#   * Single-writer rule: this section is the ONLY code that moves the
#     Ambient bus volume, its low-pass cutoff, or the SFX bus volume. All
#     values are re-derived from targets every frame with exponential
#     smoothing, so there is no restore-order to get wrong.
#   * The proximity bed is a packaged room-tone recording. Runtime does
#     not synthesize it or write to res://.
# ------------------------------------------------------------------------------
const DREAD_RANGE_M := 6.0            # drone starts fading in at 6 m
const DREAD_FULL_M := 1.6             # drone fully present this close
const DREAD_MAX_DB := -12.0           # drone volume at full proximity
const DREAD_HIDDEN_BOOST_DB := 5.0    # fear accent while hiding
const DREAD_RATE_IN := 0.9            # dread arrives SLOWLY (~3 s settle)
const DREAD_RATE_OUT := 3.0           # relief fades quickly
const AMBIENT_DUCK_DB := -10.0        # world bed drops while hidden
const AMBIENT_MUFFLE_HZ := 900.0      # "inside the wardrobe" cutoff
const SFX_CLOSE_BOOST_DB := 2.5       # creaks/steps get intimate when hiding
const BREATH_HIDE_DB := -12.0         # Arham's breath: present, under speech
const BREATH_HIDE_PITCH := 0.88       # slower = muffled, like through wood

var _dread_player: AudioStreamPlayer = null
var _amb_muffle: AudioEffectLowPassFilter = null
var _dread_db_current: float = -80.0
var _amb_db_current: float = 0.0
var _amb_lpf_current: float = 20000.0
var _sfx_bus_boost_current: float = 0.0
var _breath_loop_active: bool = false
var _breath_db_current: float = -24.0


func _init_dread_audio() -> void:
	## Build the drone player and the Ambient-bus muffle filter.
	_dread_player = AudioStreamPlayer.new()
	_dread_player.bus = "Music"
	_dread_player.volume_db = -80.0
	_dread_player.stream = _build_dread_drone_stream()
	add_child(_dread_player)
	var amb_idx := AudioServer.get_bus_index("Ambient")
	if amb_idx != -1:
		# Find-or-create a single dedicated low-pass so repeated boots don't
		# stack filters.
		for i in AudioServer.get_bus_effect_count(amb_idx):
			var fx: AudioEffect = AudioServer.get_bus_effect(amb_idx, i)
			_amb_muffle = fx as AudioEffectLowPassFilter
			if _amb_muffle != null:
				break
		if _amb_muffle == null:
			_amb_muffle = AudioEffectLowPassFilter.new()
			_amb_muffle.cutoff_hz = 20000.0
			AudioServer.add_bus_effect(amb_idx, _amb_muffle)


func _build_dread_drone_stream() -> AudioStream:
	return RecordedSFX.stream("room_tone_loop")


func _tick_dread_audio(delta: float) -> void:
	## Per-frame dread mix. Runs even while the tree is paused (autoloads keep
	## processing), so the drone holds steady under a note read or pause menu
	## — the world stops, the hum does not.
	var nearness := 0.0
	var hidden := _player_is_hidden()
	var player_var: Node3D = _game_player()
	if player_var != null:
		var guest := _audio_guest()
		if guest is Node3D:
			var d: float = player_var.global_position.distance_to(guest.global_position)
			if d < DREAD_RANGE_M:
				# Inverted-edge smoothstep: 0 at DREAD_RANGE_M, 1 at DREAD_FULL_M.
				nearness = smoothstep(DREAD_RANGE_M, DREAD_FULL_M, d)
	if _dread_player != null and _dread_player.stream != null:
		var target_db := -80.0
		if nearness > 0.0:
			target_db = lerpf(-44.0, DREAD_MAX_DB, nearness)
			if hidden:
				target_db += DREAD_HIDDEN_BOOST_DB * nearness
		var settle_rate := DREAD_RATE_IN if target_db > _dread_db_current else DREAD_RATE_OUT
		_dread_db_current = lerpf(_dread_db_current, target_db, 1.0 - exp(-delta * settle_rate))
		_dread_player.volume_db = _dread_db_current
		if _dread_db_current > -70.0 and not _dread_player.playing:
			_dread_player.play()
		elif _dread_db_current <= -79.5 and _dread_player.playing:
			_dread_player.stop()

	# Hidden-state mix — active while hidden AND Ravi is in earshot.
	var mixing := hidden and nearness > 0.0
	var amb_idx := AudioServer.get_bus_index("Ambient")
	if amb_idx != -1:
		# 1) Room tone ducks away — the house goes quiet.
		var amb_target := AMBIENT_DUCK_DB * nearness if mixing else 0.0
		_amb_db_current = lerpf(_amb_db_current, amb_target, 1.0 - exp(-delta * 2.5))
		_set_mix_bus(amb_idx, _a11y_db("Ambient", _amb_db_current))
		# 2) The remaining world arrives through wood (low-pass).
		if _amb_muffle != null:
			var lpf_target := AMBIENT_MUFFLE_HZ if mixing else 20000.0
			_amb_lpf_current = lerpf(_amb_lpf_current, lpf_target, 1.0 - exp(-delta * 2.5))
			if absf(_amb_muffle.cutoff_hz - _amb_lpf_current) > 2.0:
				_amb_muffle.cutoff_hz = _amb_lpf_current
	# 3) Close sounds lift: Arham's body, Ravi's floor creaks. Only the boost state is
	#    updated here; _apply_sfx_bus() writes the SFX bus once per frame with the duck.
	var sfx_target := SFX_CLOSE_BOOST_DB * nearness if mixing else 0.0
	_sfx_bus_boost_current = lerpf(_sfx_bus_boost_current, sfx_target, 1.0 - exp(-delta * 2.5))
	# 4) Arham's muffled breathing — the ambient breath loop, pitched DOWN so
	#    it reads as heard from inside a wardrobe / beside a bed frame.
	var breath_player: AudioStreamPlayer = _amb_loop_players.get("breath_own")
	if mixing:
		if not _breath_loop_active:
			_breath_loop_active = true
			if breath_player != null and not breath_player.playing:
				var bpath: String = String(AMBIENT_LAYER_REGISTRY.get("breath_own", ""))
				if bpath != "" and ResourceLoader.exists(bpath):
					breath_player.stream = load(bpath)
				breath_player.play()
		if breath_player != null:
			_breath_db_current = lerpf(_breath_db_current, BREATH_HIDE_DB, 1.0 - exp(-delta * 3.0))
			breath_player.pitch_scale = BREATH_HIDE_PITCH
			breath_player.volume_db = _breath_db_current
	elif _breath_loop_active:
		_breath_loop_active = false
		if breath_player != null and breath_player.playing:
			breath_player.pitch_scale = 1.0
			breath_player.volume_db = -24.0
			breath_player.stop()
			_breath_db_current = -24.0


func _player_is_hidden() -> bool:
	## Same probe the game manager uses: any active hide spot volunteers the
	## player's presence via is_player_inside().
	for n in _cached_hiding_spots():
		if is_instance_valid(n) and n.has_method("is_player_inside") and bool(n.call("is_player_inside")):
			return true
	return false


func _tick_note_pause_watchdog() -> void:
	## Safety valve for note.gd's world-pause: if a note initiated the pause
	## (meta flag) but its close-listener was freed before note_closed could
	## fire, release the pause here so the world can never dead-lock.
	var game: Node = _autoload("Game")
	if game == null or not get_tree().paused or not game.has_meta("note_world_pause"):
		return
	if game.has_method("is_note_open") and not game.is_note_open():
		game.remove_meta("note_world_pause")
		get_tree().paused = false


# ------------------------------------------------------------------------------
# 10 ambient house layers
# Public API:
#   play_ambient_layer(id, volume_db) — one-shot play of any layer
#   start_ambient_loop(id)            — start a looping layer (rain / wind)
#   stop_ambient_loop(id)             — stop a looping layer
#   get_ambient_layers()              — return list of all 10 layer ids
# Internal:
#   _amb_initial_delay(id)            — randomised first-fire delay
#   _amb_oneshot_interval(id)         — randomised repeat interval
#   _start_loop_layers()              — auto-start loops on _ready
#   _start_clock_layers()             — auto-start room clocks
# ------------------------------------------------------------------------------

func get_ambient_layers() -> Array:
	## Return all 10 ambient layer ids in registry order.
	return AMBIENT_LAYER_REGISTRY.keys()


func play_ambient_layer(id: String, volume_db: float = -16.0) -> bool:
	## Play a single ambient layer by id. If the layer is a known loop
	## (rain_roof / wind_chimney / wind_chimes) the dedicated loop player
	## is (re)started with the requested volume. Otherwise the sound is
	## dispatched to the shared one-shot pool. Returns true if a stream
	## was loaded and dispatched.
	if not AMBIENT_LAYER_REGISTRY.has(id):
		push_warning("[Audio] Unknown ambient layer id: " + id)
		return false
	var path: String = String(AMBIENT_LAYER_REGISTRY[id])
	if not ResourceLoader.exists(path):
		_generate_ambient_layer_for_id(id, path)
	if not ResourceLoader.exists(path):
		return false
	var stream: AudioStream = load(path)
	if id in AMBIENT_LOOP_IDS:
		var p: AudioStreamPlayer = _amb_loop_players.get(id)
		if p:
			p.stream = stream
			p.volume_db = volume_db
			p.play()
			return true
		return false
	# One-shot — pick a free player from the pool.
	if _amb_oneshot_pool.is_empty():
		return false
	var player: AudioStreamPlayer = null
	for op in _amb_oneshot_pool:
		if not op.playing:
			player = op
			break
	if player == null:
		player = _amb_oneshot_pool[0]
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = randf_range(0.97, 1.03)
	player.play()
	return true


func start_ambient_loop(id: String, volume_db: float = -24.0) -> bool:
	## Start (or restart) a loop layer. Convenience wrapper around
	## play_ambient_layer for callers that want to be explicit about the
	## looping intent.
	return play_ambient_layer(id, volume_db)


func stop_ambient_loop(id: String) -> void:
	## Stop a previously-started loop layer. No-op for one-shot ids.
	if not _amb_loop_players.has(id):
		return
	var p: AudioStreamPlayer = _amb_loop_players[id]
	if p and p.playing:
		p.stop()


func _amb_initial_delay(id: String) -> float:
	## Randomised first-fire delay per layer. Longer layers have longer
	## delays so the house doesn't feel like it's performing a script.
	match id:
		"clock_parlor", "clock_hall", "clock_kitchen":
			return randf_range(0.0, 0.5)
		"rat_scratch":
			return randf_range(8.0, 25.0)
		"wood_creak":
			return randf_range(5.0, 18.0)
		"dog_bark":
			return randf_range(20.0, 60.0)
		"car_street":
			return randf_range(30.0, 90.0)
		"pipes_drip":
			return randf_range(4.0, 12.0)
		"furniture_settle":
			return randf_range(10.0, 30.0)
		"gear_turn":
			return randf_range(6.0, 18.0)
		"footstep_own":
			return randf_range(0.5, 4.0)
		"dog_bark_far":
			return randf_range(25.0, 75.0)
		"car_pass":
			return randf_range(35.0, 110.0)
		_:
			return randf_range(2.0, 10.0)


func _amb_oneshot_interval(id: String) -> float:
	## Time until the next fire of a one-shot layer. Each layer has its
	## own characteristic cadence so the house feels alive but not random.
	match id:
		"clock_parlor", "clock_hall", "clock_kitchen":
			# Clocks are continuous loops, not really "one-shots" — but we
			# still drive them through the timer so they share the
			# scheduler. Interval is large because the actual sound loops
			# for ~6 seconds; we just re-arm a long way out.
			return 6.0
		"rat_scratch":
			return randf_range(15.0, 45.0)
		"wood_creak":
			return randf_range(8.0, 25.0)
		"dog_bark":
			return randf_range(45.0, 180.0)
		"car_street":
			return randf_range(60.0, 240.0)
		"pipes_drip":
			return randf_range(2.5, 9.0)
		"furniture_settle":
			return randf_range(12.0, 40.0)
		"gear_turn":
			return randf_range(8.0, 22.0)
		"footstep_own":
			return randf_range(0.4, 0.9)
		"dog_bark_far":
			return randf_range(50.0, 200.0)
		"car_pass":
			return randf_range(70.0, 260.0)
		_:
			return randf_range(10.0, 30.0)


## 2026-11-11: the synthesized loops and the synthesized one-shot scheduler are retired. Recorded beds now play from
## scripts/audio/ambience_beds.gd (crickets / wind / rain by area). Set true only to compare.
const USE_SYNTH_AMBIENCE := false

func _start_loop_layers() -> void:
	## Auto-start the three loop layers. Volumes are deliberately low so
	## they sit underneath the music / stinger bed.
	if not USE_SYNTH_AMBIENCE:
		return
	if ResourceLoader.exists(AMB_RAIN_ROOF):
		play_ambient_layer("rain_roof", -22.0)
	if ResourceLoader.exists(AMB_WIND_CHIMNEY):
		play_ambient_layer("wind_chimney", -26.0)
	if ResourceLoader.exists(AMB_WIND_CHIMES):
		# Wind chimes get a slow volume LFO so they breathe in and out.
		play_ambient_layer("wind_chimes", -30.0)
		_amb_wind_chimes_tween = create_tween().set_loops()
		_amb_wind_chimes_tween.tween_property(
			_amb_loop_players.get("wind_chimes", _wind),
			"volume_db", -18.0, 6.0)
		_amb_wind_chimes_tween.tween_property(
			_amb_loop_players.get("wind_chimes", _wind),
			"volume_db", -30.0, 6.0)


func _start_clock_layers() -> void:
	## Start the three room clocks. Each has a slightly different tempo so
	## they drift apart over time and feel like real mechanical clocks
	## rather than the same sample replayed three times.
	if ResourceLoader.exists(AMB_CLOCK_PARLOR):
		var p: AudioStreamPlayer = _amb_clock_players.get("clock_parlor")
		if p:
			p.stream = load(AMB_CLOCK_PARLOR)
			p.pitch_scale = 1.0
			p.play()
	if ResourceLoader.exists(AMB_CLOCK_HALL):
		var p2: AudioStreamPlayer = _amb_clock_players.get("clock_hall")
		if p2:
			p2.stream = load(AMB_CLOCK_HALL)
			p2.pitch_scale = 1.04
			p2.play()
	if ResourceLoader.exists(AMB_CLOCK_KITCHEN):
		var p3: AudioStreamPlayer = _amb_clock_players.get("clock_kitchen")
		if p3:
			p3.stream = load(AMB_CLOCK_KITCHEN)
			p3.pitch_scale = 0.97
			p3.play()


func _generate_ambient_layer_for_id(id: String, path: String) -> void:
	if not _can_generate_audio():
		return
	## Lazy fallback for layers that weren't pre-generated at boot.
	if _can_generate_audio():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/audio/"))
	match id:
		"rain_roof": _generate_amb_rain_roof(path)
		"wind_chimney": _generate_amb_wind_chimney(path)
		"clock_parlor": _generate_amb_clock_parlor(path)
		"clock_hall": _generate_amb_clock_hall(path)
		"clock_kitchen": _generate_amb_clock_kitchen(path)
		"rat_scratch": _generate_amb_rat_scratch(path)
		"wood_creak": _generate_amb_wood_creak(path)
		"dog_bark": _generate_amb_dog_bark(path)
		"car_street": _generate_amb_car_street(path)
		"pipes_drip": _generate_amb_pipes_drip(path)
		"furniture_settle": _generate_amb_furniture_settle(path)
		"wind_chimes": _generate_amb_wind_chimes(path)
		# Mechanical
		"pipes_rattle": _generate_amb_pipes_rattle(path)
		"gear_turn": _generate_amb_gear_turn(path)
		"electric_hum": _generate_amb_electric_hum(path)
		# Nature
		"rain_window": _generate_amb_rain_window(path)
		"wind_trees": _generate_amb_wind_trees(path)
		"water_stream": _generate_amb_water_stream(path)
		# Body
		"breath_own": _generate_amb_breath_own(path)
		"heartbeat_own": _generate_amb_heartbeat_own(path)
		"footstep_own": _generate_amb_footstep_own(path)
		# Indoor
		"fan_hum": _generate_amb_fan_hum(path)
		"fridge_drone": _generate_amb_fridge_drone(path)
		"clock_grandma": _generate_amb_clock_grandma(path)
		# Outdoor
		"dog_bark_far": _generate_amb_dog_bark_far(path)
		"car_pass": _generate_amb_car_pass(path)
		"voices_distant": _generate_amb_voices_distant(path)


func _tick_ambient_scheduler(delta: float) -> void:
	## Called from _process. Decrements each one-shot timer; when a
	## timer hits zero, fire that layer and re-arm with a fresh
	## interval.
	if not USE_SYNTH_AMBIENCE:
		return
	for id in AMBIENT_ONESHOT_IDS:
		var remaining: float = float(_amb_oneshot_timers.get(id, 0.0))
		remaining -= delta
		if remaining <= 0.0:
			# Fire (clocks restart their own loop, others are one-shots).
			play_ambient_layer(id, -18.0)
			_amb_oneshot_timers[id] = _amb_oneshot_interval(id)
		else:
			_amb_oneshot_timers[id] = remaining

# ------------------------------------------------------------------------------
# Generators for the 10 ambient house layers.
# All procedural; no external assets. Durations and design notes are
# inline below.
# ------------------------------------------------------------------------------

## 1) Rain on roof — 30s loop. Band-limited white noise with a slow LFO
##    so the rain swells naturally.
func _generate_amb_rain_roof(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 30.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	var prev_hp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Slow swell at ~0.05Hz gives the rain a natural ebb/flow.
		var swell: float = 0.65 + 0.35 * (0.5 + 0.5 * sin(t * 0.05 * TAU))
		var wn: float = (randf() * 2.0 - 1.0)
		# Two-pole LP for the body of the rain on a roof.
		prev_lp = prev_lp + 0.18 * (wn - prev_lp)
		var lp2: float = prev_lp + 0.22 * (prev_lp - prev_hp)
		prev_hp = prev_lp
		# Occasional louder droplet — sharp transient every ~0.4s.
		var drop: float = 0.0
		var slot: float = fmod(t, 0.4)
		if slot < 0.012:
			drop = (1.0 - slot / 0.012) * 0.4
		var s: float = lp2 * 0.55 * swell + drop * (randf() * 0.4 + 0.3)
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)


## 2) Wind in chimney — 30s loop. Lower-frequency band-limited noise with
##    a much slower LFO and a faint 60Hz "moan" so it sounds like air
##    resonating in a flue.
func _generate_amb_wind_chimney(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 30.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Slower than the rain swell (~0.03Hz) so the chimney drone
		# feels like a deeper, longer exhalation.
		var swell: float = 0.5 + 0.5 * sin(t * 0.03 * TAU + 1.2)
		swell = pow(swell, 1.4)
		var wn: float = (randf() * 2.0 - 1.0)
		# Heavy 1-pole LP keeps the noise below ~500Hz — chimney howl.
		prev_lp = prev_lp + 0.05 * (wn - prev_lp)
		var s: float = prev_lp * 0.65 * swell
		# Resonant moan — a low sine that drifts slowly in pitch.
		var moan_pitch: float = 58.0 + 4.0 * sin(t * 0.07 * TAU)
		s += sin(t * moan_pitch * TAU) * 0.10 * swell
		# A breath of high-end air.
		s += wn * 0.04 * swell
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)


## 3a) Parlor clock — 6s tick / tock loop, slightly slower pendulum.
func _generate_amb_clock_parlor(path: String) -> void:
	if not _can_generate_audio():
		return
	_generate_amb_clock(path, 0.62, 1750.0, -0.6)


## 3b) Hall clock — 6s loop, slightly higher pitch.
func _generate_amb_clock_hall(path: String) -> void:
	if not _can_generate_audio():
		return
	_generate_amb_clock(path, 0.55, 1950.0, -0.55)


## 3c) Kitchen clock — 6s loop, lower pitch and a slightly muffled top so
##     it sounds like a kitchen wall clock rather than a precision
##     timepiece.
func _generate_amb_clock_kitchen(path: String) -> void:
	if not _can_generate_audio():
		return
	_generate_amb_clock(path, 0.70, 1450.0, -0.5)


## Clock generator helper. `period` is the time between ticks, `freq` is
## the dominant tick resonance, `body_db` adds a sub-thud beneath.
func _generate_amb_clock(path: String, period: float, freq: float, body_db: float) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := period * 10.0  # 10 ticks per loop
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		# A tick at t=0 and then every `period` seconds.
		var slot: float = fmod(t, period)
		# Sharp transient: 4ms noise burst.
		if slot < 0.004:
			var wn: float = (randf() * 2.0 - 1.0)
			prev = prev + 0.45 * (wn - prev)
			s += prev * 0.55 * (1.0 - slot / 0.004)
		# Tonal tail of the tick — the metal resonance.
		if slot < 0.10:
			var env: float = exp(-slot * 28.0)
			s += sin(t * freq * TAU) * 0.18 * env
			s += sin(t * (freq * 2.0) * TAU) * 0.07 * env
		# Sub-thud for the body of the clock.
		if slot < 0.05:
			s += sin(t * 90.0 * TAU) * 0.10 * (1.0 - slot / 0.05) * (1.0 + body_db)
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)


## 4) Rat / mouse scratching in walls — 3s one-shot. Cluster of very
##    short, rapid noise bursts at high frequency, with sub-burst silences
##    so it sounds like claws on wood.
func _generate_amb_rat_scratch(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 3.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	# Burst pattern: clusters of 4-7 scratches with silences between.
	var burst_start: float = 0.4
	var burst_dur: float = 0.9
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		if t >= burst_start and t < burst_start + burst_dur:
			var lt: float = t - burst_start
			# Scratches every ~0.08s, each ~30ms long.
			var slot: float = fmod(lt, 0.08)
			if slot < 0.030:
				var env: float = (1.0 - slot / 0.030)
				# Filtered noise — wood-panelled, slightly mid-range.
				var wn: float = (randf() * 2.0 - 1.0)
				prev = prev + 0.30 * (wn - prev)
				s += prev * 0.55 * env
				# A small tonal hint — claws drag, not pure noise.
				s += sin(t * 3200.0 * TAU) * 0.06 * env
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)


## 5) Old wood creaking — 1.2s house-settling creak. Lower / slower than
##    the door-creak stinger; emphasises sub-bass and a long decay so it
##    sounds structural rather than mechanical.
func _generate_amb_wood_creak(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.2
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		# Slow exponential decay for the structural feel.
		var env: float = exp(-t * 2.8)
		# Pitch droops from 95Hz to 60Hz over the duration — wood
		# settling under load.
		var k: float = clampf(t / dur, 0.0, 1.0)
		var freq: float = lerp(95.0, 60.0, k)
		var phase: float = (95.0 * t + (60.0 - 95.0) * t * t / (2.0 * dur)) * TAU
		var s: float = sin(phase) * 0.45 * env
		s += sin(phase * 2.0) * 0.18 * env
		s += sin(phase * 3.0) * 0.08 * env
		# Faint wood crackle for texture.
		s += (randf() * 2.0 - 1.0) * 0.05 * env
		s = clampf(s, -0.95, 0.95)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)


## 6) Distant dog barking — 1.6s one-shot. Two muffled barks with a long
##    decay so it sounds miles away. Heavy low-pass to imply distance.
func _generate_amb_dog_bark(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.6
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	var prev_lp2: float = 0.0
	# Two barks at 0.15s and 0.95s.
	var bark_times: Array = [0.15, 0.95]
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for bt in bark_times:
			var dt: float = t - bt
			if dt >= 0.0 and dt < 0.30:
				# Bark envelope: sharp attack, slow decay.
				var env: float = 0.0
				if dt < 0.02:
					env = dt / 0.02
				else:
					env = exp(-(dt - 0.02) * 9.0)
				# Fundamental + 2nd harmonic — a low dog bark.
				s += sin(t * 280.0 * TAU) * 0.40 * env
				s += sin(t * 560.0 * TAU) * 0.20 * env
				# Distant noise — heavy low-pass to imply distance.
				var wn: float = (randf() * 2.0 - 1.0)
				prev_lp = prev_lp + 0.08 * (wn - prev_lp)
				prev_lp2 = prev_lp2 + 0.05 * (prev_lp - prev_lp2)
				s += prev_lp2 * 0.20 * env
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)


## 7) Distant car on the street — 3.5s one-shot. A long, low rumble that
##    swells and fades, with a faint high-frequency tire hiss so it reads
##    as a vehicle rather than just a drone.
func _generate_amb_car_street(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 3.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Pass-by envelope: quiet → loud at t=1.5 → quiet.
		var k: float = clampf(t / dur, 0.0, 1.0)
		var env: float = sin(k * PI)
		# Low rumble: 70Hz with vibrato.
		var f0: float = 70.0 + 6.0 * sin(t * 4.0 * TAU)
		var s: float = sin(t * f0 * TAU) * 0.20 * env
		s += sin(t * (f0 * 1.5) * TAU) * 0.10 * env
		# Tire hiss — heavy low-pass so it stays well below the rumble.
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.04 * (wn - prev_lp)
		s += prev_lp * 0.30 * env
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)


## 8) Pipes dripping — 2.2s one-shot. Three slow, irregular drips with
##    a metallic resonance so it sounds like a tap dripping in a basin.
func _generate_amb_pipes_drip(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 2.2
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	# Drip times chosen to feel irregular (not metronomic).
	var drip_times: Array = [0.20, 0.95, 1.65]
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for dt0 in drip_times:
			var dt: float = t - dt0
			if dt >= 0.0 and dt < 0.45:
				# Initial "plink" — a sharp transient.
				if dt < 0.008:
					var env_p: float = (1.0 - dt / 0.008)
					s += (randf() * 2.0 - 1.0) * 0.5 * env_p
				# Metallic ring that decays.
				var env: float = exp(-dt * 14.0)
				s += sin(t * 1850.0 * TAU) * 0.20 * env
				s += sin(t * 2400.0 * TAU) * 0.10 * env
				# Sub-thud of water hitting the basin.
				if dt < 0.04:
					s += sin(t * 220.0 * TAU) * 0.12 * (1.0 - dt / 0.04)
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)


## 9) Furniture settling — 0.8s one-shot. A small, brief creak with a
##    soft attack so it sounds like a chair / table shifting under its
##    own weight, not a hinge.
func _generate_amb_furniture_settle(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.8
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		# Quick attack, slow decay.
		var env: float = 0.0
		if t < 0.04:
			env = t / 0.04
		else:
			env = exp(-(t - 0.04) * 4.0)
		# Mid-range creak that drifts downward — wood under load.
		var k: float = clampf(t / dur, 0.0, 1.0)
		var freq: float = lerp(260.0, 200.0, k)
		var phase: float = (260.0 * t + (200.0 - 260.0) * t * t / (2.0 * dur)) * TAU
		var s: float = sin(phase) * 0.35 * env
		s += sin(phase * 2.0) * 0.12 * env
		# A small noise click at the very start so it sounds like a
		# joint shifting, not a tone.
		if t < 0.012:
			s += (randf() * 2.0 - 1.0) * 0.30 * (1.0 - t / 0.012)
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)


## 10) Wind chimes — 12s loop on the back porch. 5 high sine tones that
##     ring briefly at semi-random times so the loop doesn't feel
##     mechanical. Slower attack on each so the chimes feel airy.
func _generate_amb_wind_chimes(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 12.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	# Chime pitches (a soft pentatonic — D5 F5 A5 C6 D6).
	var chimes: Array = [
		[587.33, 0.3],
		[698.46, 1.4],
		[880.00, 2.6],
		[1046.50, 4.1],
		[1174.66, 5.8],
		[880.00, 7.2],
		[698.46, 8.7],
		[1046.50, 10.1],
	]
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for chime in chimes:
			var f: float = chime[0]
			var ts: float = chime[1]
			var dt: float = t - ts
			if dt >= 0.0 and dt < 2.5:
				# Slow attack, long ringing decay.
				var env: float = 0.0
				if dt < 0.10:
					env = dt / 0.10
				else:
					env = exp(-(dt - 0.10) * 1.3)
				s += sin(t * f * TAU) * 0.18 * env
				s += sin(t * (f * 2.0) * TAU) * 0.06 * env
				# Faint strike noise at the start of each chime.
				if dt < 0.015:
					s += (randf() * 2.0 - 1.0) * 0.20 * (1.0 - dt / 0.015)
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)

# ---------------------------------------------------------------------------
# 5 additional ambient categories — 15 procedural generators (3 variants
# each). All on the Ambient bus, generated on first boot.
# Categories: mechanical, nature, body, indoor, outdoor.
# ---------------------------------------------------------------------------

# --- Mechanical ----------------------------------------------------------

## M1) Pipes rattling in the basement — 20s loop. Low-mid band-limited
##     noise with periodic short bursts so it feels like water hammer.
func _generate_amb_pipes_rattle(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 20.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var swell: float = 0.55 + 0.45 * (0.5 + 0.5 * sin(t * 0.04 * TAU + 0.5))
		swell = pow(swell, 1.3)
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.12 * (wn - prev_lp)
		var s: float = prev_lp * 0.50 * swell
		var slot: float = fmod(t, 4.2)
		if slot < 0.18:
			var env_c: float = exp(-slot * 12.0)
			s += sin(t * 380.0 * TAU) * 0.30 * env_c
			s += sin(t * 540.0 * TAU) * 0.18 * env_c
		s += sin(t * 60.0 * TAU) * 0.04 * swell
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)


## M2) Gear turning — 0.4s one-shot clockwork click. Three short detuned
##     metallic clicks with a brief harmonic ring.
func _generate_amb_gear_turn(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.4
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	var click_times: Array = [0.02, 0.13, 0.24]
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for ct in click_times:
			var dt: float = t - ct
			if dt >= 0.0 and dt < 0.08:
				var env: float = exp(-dt * 26.0)
				var wn: float = (randf() * 2.0 - 1.0)
				prev = prev + 0.45 * (wn - prev)
				s += prev * 0.55 * env
				s += sin(t * 2200.0 * TAU) * 0.20 * env
				s += sin(t * 3400.0 * TAU) * 0.10 * env
		s = clampf(s, -0.95, 0.95)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)


## M3) Electric hum — 18s loop. Steady 60Hz mains buzz with 120/180Hz
##     harmonics, like a fridge or mains transformer.
func _generate_amb_electric_hum(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 18.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		var lfo: float = 0.85 + 0.15 * sin(t * 0.08 * TAU)
		var s: float = 0.0
		s += sin(t * 60.0 * TAU) * 0.32 * lfo
		s += sin(t * 120.0 * TAU) * 0.16 * lfo
		s += sin(t * 180.0 * TAU) * 0.08 * lfo
		var wn: float = (randf() * 2.0 - 1.0)
		s += wn * 0.02 * lfo
		s = clampf(s, -0.85, 0.85)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)


# --- Nature --------------------------------------------------------------

## N1) Rain on window — 24s loop. Lighter, higher-frequency than the rain
##     on the roof, with individual droplet impulses.
func _generate_amb_rain_window(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 24.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var swell: float = 0.6 + 0.4 * (0.5 + 0.5 * sin(t * 0.06 * TAU + 0.3))
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.32 * (wn - prev_lp)
		var s: float = prev_lp * 0.40 * swell
		var slot: float = fmod(t * 7.3, 1.0)
		if slot < 0.008:
			s += (1.0 - slot / 0.008) * 0.35 * (randf() * 0.4 + 0.3)
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)


## N2) Wind in trees — 22s loop. Mid-band noise with rustling leaves
##     and a slow whoosh.
func _generate_amb_wind_trees(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 22.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var lfo1: float = 0.5 + 0.5 * sin(t * 0.07 * TAU)
		var lfo2: float = 0.5 + 0.5 * sin(t * 0.13 * TAU + 1.7)
		var swell: float = 0.4 + 0.6 * (lfo1 * 0.6 + lfo2 * 0.4)
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.20 * (wn - prev_lp)
		var s: float = prev_lp * 0.50 * swell
		var slot: float = fmod(t * 0.7, 2.0)
		if slot < 0.4:
			var env_l: float = sin(slot / 0.4 * PI)
			s += wn * 0.15 * env_l
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)


## N3) Distant water stream — 20s loop. Higher-frequency babble with a
##     slow gurgle envelope so it sounds like a brook in the woods.
func _generate_amb_water_stream(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 20.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	var prev_lp2: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var gurgle: float = 0.55 + 0.45 * sin(t * 0.09 * TAU + 0.4)
		gurgle = pow(gurgle, 1.5)
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.28 * (wn - prev_lp)
		prev_lp2 = prev_lp2 + 0.22 * (prev_lp - prev_lp2)
		var s: float = prev_lp2 * 0.45 * gurgle
		var slot: float = fmod(t * 2.1, 1.0)
		if slot < 0.05:
			var env_b: float = exp(-slot * 35.0)
			s += sin(t * 800.0 * TAU) * 0.18 * env_b
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)


# --- Body ----------------------------------------------------------------

## B1) Own breathing — 4s loop. Slow inhale-exhale with chest resonance.
func _generate_amb_breath_own(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 4.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var in_phase: bool = t < 1.6
		var lt: float = (t / 1.6) if in_phase else ((t - 1.6) / 2.0)
		var env: float = sin(clampf(lt, 0.0, 1.0) * PI)
		var wn: float = (randf() * 2.0 - 1.0)
		var alpha: float = 0.10 if in_phase else 0.05
		prev_lp = prev_lp + alpha * (wn - prev_lp)
		var s: float = prev_lp * 0.65 * env
		if not in_phase:
			s += sin(t * 95.0 * TAU) * 0.06 * env
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)


## B2) Own heartbeat — 1.0s loop. Lub-dub at 60bpm.
func _generate_amb_heartbeat_own(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		if t >= 0.10 and t < 0.20:
			var tt: float = t - 0.10
			var env1: float = exp(-tt * 35.0)
			s += sin(t * 70.0 * TAU) * 0.55 * env1
			s += sin(t * 140.0 * TAU) * 0.20 * env1
		if t >= 0.30 and t < 0.42:
			var tt2: float = t - 0.30
			var env2: float = exp(-tt2 * 30.0)
			s += sin(t * 55.0 * TAU) * 0.45 * env2
			s += sin(t * 110.0 * TAU) * 0.15 * env2
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)


## B3) Own footstep — 0.18s one-shot. Soft body-impact step.
func _generate_amb_footstep_own(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 0.18
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var env: float = exp(-t * 26.0)
		var wn: float = (randf() * 2.0 - 1.0) * 0.45 * env
		prev = prev + 0.28 * (wn - prev)
		var s: float = prev
		s += sin(t * 110.0 * TAU) * 0.18 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)


# --- Indoor --------------------------------------------------------------

## I1) Ceiling fan hum — 16s loop. Steady whoosh with a periodic thump.
func _generate_amb_fan_hum(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 16.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var thump: float = 0.5 + 0.5 * sin(t * 3.0 * TAU)
		thump = pow(thump, 4.0)
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.18 * (wn - prev_lp)
		var s: float = prev_lp * 0.40
		s += sin(t * 85.0 * TAU) * 0.08 * thump
		s *= 0.85 + 0.15 * sin(t * 3.0 * TAU)
		s = clampf(s, -0.85, 0.85)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)


## I2) Fridge drone — 18s loop. Compressor drone with cycle clicks.
func _generate_amb_fridge_drone(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 18.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.10 * (wn - prev_lp)
		var s: float = prev_lp * 0.45
		s += sin(t * 110.0 * TAU) * 0.12
		s += sin(t * 220.0 * TAU) * 0.05
		var click_times: Array = [4.0, 12.0]
		for ct in click_times:
			var dt: float = t - ct
			if dt >= 0.0 and dt < 0.18:
				var env: float = exp(-dt * 14.0)
				s += sin(t * 320.0 * TAU) * 0.18 * env
				var wn2: float = (randf() * 2.0 - 1.0)
				s += wn2 * 0.12 * env
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)


## I3) Grandma's mantel clock — 5s loop. Deep tick/tock, stately pace.
func _generate_amb_clock_grandma(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 5.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	var tick_times: Array = [0.0, 2.4]
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		for idx in range(tick_times.size()):
			var ts: float = tick_times[idx]
			var dt: float = t - ts
			if dt >= 0.0 and dt < 0.5:
				if dt < 0.006:
					var wn: float = (randf() * 2.0 - 1.0)
					prev = prev + 0.45 * (wn - prev)
					s += prev * 0.50 * (1.0 - dt / 0.006)
				var env: float = exp(-dt * 18.0)
				var base_f: float = 1100.0 if idx == 0 else 950.0
				s += sin(t * base_f * TAU) * 0.22 * env
				s += sin(t * (base_f * 2.0) * TAU) * 0.10 * env
				if dt < 0.06:
					s += sin(t * 75.0 * TAU) * 0.18 * (1.0 - dt / 0.06)
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)


# --- Outdoor -------------------------------------------------------------

## O1) Distant dog bark — 1.4s one-shot. Muffled single bark.
func _generate_amb_dog_bark_far(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 1.4
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	var prev_lp2: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		var dt: float = t - 0.20
		if dt >= 0.0 and dt < 0.45:
			var env: float = 0.0
			if dt < 0.025:
				env = dt / 0.025
			else:
				env = exp(-(dt - 0.025) * 7.0)
			s += sin(t * 200.0 * TAU) * 0.35 * env
			s += sin(t * 400.0 * TAU) * 0.15 * env
			var wn: float = (randf() * 2.0 - 1.0)
			prev_lp = prev_lp + 0.06 * (wn - prev_lp)
			prev_lp2 = prev_lp2 + 0.04 * (prev_lp - prev_lp2)
			s += prev_lp2 * 0.22 * env
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)


## O2) Car pass — 3.0s one-shot. Doppler-style pass-by.
func _generate_amb_car_pass(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 3.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var k: float = clampf(t / dur, 0.0, 1.0)
		var env: float = sin(k * PI)
		var freq: float = 0.0
		if t < 1.5:
			freq = lerp(140.0, 95.0, t / 1.5)
		else:
			freq = lerp(95.0, 150.0, (t - 1.5) / 1.5)
		var s: float = sin(t * freq * TAU) * 0.20 * env
		s += sin(t * (freq * 1.5) * TAU) * 0.10 * env
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.05 * (wn - prev_lp)
		s += prev_lp * 0.28 * env
		s = clampf(s, -0.9, 0.9)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)


## O3) Distant voices — 12s loop. Filtered vowel-like sounds.
func _generate_amb_voices_distant(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr := 22050
	var dur := 12.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var swell: float = 0.5 + 0.5 * sin(t * 0.05 * TAU)
		swell = pow(swell, 1.4)
		var vib1: float = 1.0 + 0.02 * sin(t * 4.5 * TAU)
		var vib2: float = 1.0 + 0.025 * sin(t * 3.2 * TAU + 1.0)
		var s: float = 0.0
		s += sin(t * 180.0 * vib1 * TAU) * 0.18 * swell
		s += sin(t * 240.0 * vib1 * TAU) * 0.10 * swell
		s += sin(t * 220.0 * vib2 * TAU) * 0.15 * swell
		s += sin(t * 280.0 * vib2 * TAU) * 0.08 * swell
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.05 * (wn - prev_lp)
		s += prev_lp * 0.12 * swell
		s = clampf(s, -0.85, 0.85)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)


# ---------------------------------------------------------------------------
# Audio reflection variants — public wrappers so callers (gameplay code,
# AI routines) can play a positional sound + its wall echo with one call.
# Each one keeps the original positional behaviour (3D pool, volume, pitch
# jitter) and adds the room echo on top.
# ---------------------------------------------------------------------------

func play_footstep_with_reflection(position: Vector3, stream: AudioStream = null, volume_db: float = 0.0) -> void:
	## Play a footstep with a wall-reflected echo. Echoes arrive 0.3-0.6s
	## later, at ~30% volume, through a low-pass — so the house feels larger.
	if stream == null:
		var variants: Array[String] = [FOOTSTEP_PATH, FOOTSTEP_B_PATH]
		var pick: String = variants[randi() % variants.size()]
		if ResourceLoader.exists(pick):
			stream = load(pick)
	if stream == null:
		return
	var ps: float = randf_range(0.97, 1.03)
	play_sound_with_reflection(stream, position, volume_db, ps, "footstep")


func play_voice_with_reflection(id: String, position: Vector3, volume_db: float = 0.0) -> void:
	## Play a voice line at `position` with a faint echo that bounces off the
	## far wall — makes line-of-sight dialogue feel like it's travelling
	## through the room rather than emitting from a single point.
	var stream := _get_voice_stream(id)
	if stream == null:
		return
	play_sound_with_reflection(stream, position, volume_db, _voice_pitch, "voice")


func play_creak_with_reflection(position: Vector3, pitch_jitter: float = 1.0) -> void:
	## Play a creak at `position` plus its room echo — door hinges are the
	## sound that most benefits from reflection since they already imply
	## architecture.
	var stream: AudioStream = null
	if ResourceLoader.exists(CREAK_PATH):
		stream = load(CREAK_PATH)
	if stream == null:
		return
	var ps := clampf(pitch_jitter, 0.85, 1.15)
	play_sound_with_reflection(stream, position, 0.0, ps, "creak")


func play_stinger_with_reflection(volume_db: float = 3.0) -> void:
	if _story_owns_scares():
		return
	## Play a random stinger with a faint echo on the opposite side of the
	## listener. Low impact for the player — the echo just registers as
	## "something happened somewhere" without doubling the scare.
	var variants: Array[String] = [STINGER_A_PATH, STINGER_B_PATH, STINGER_C_PATH]
	var pick: String = variants[randi() % variants.size()]
	var stream: AudioStream = null
	if ResourceLoader.exists(pick):
		stream = load(pick)
	if stream == null:
		return
	# Place the stinger reflection at the player so the echo still feels
	# "in the room" rather than from a random external location.
	var pos: Vector3 = Vector3.ZERO
	var stinger_player: Node3D = _game_player()
	if stinger_player:
		pos = stinger_player.global_position
	play_sound_with_reflection(stream, pos, volume_db, 1.0, "stinger")


func play_heartbeat_with_reflection(position: Vector3, volume_db: float = -10.0, pitch_scale: float = 1.0) -> void:
	## Play a heartbeat at `position` with a wall echo. The doubled thump is
	## unsettling (the player's pulse felt through two walls) without being
	## loud enough to break tension immersion.
	var stream: AudioStream = null
	if ResourceLoader.exists(HEARTBEAT_PATH):
		stream = load(HEARTBEAT_PATH)
	if stream == null:
		return
	play_sound_with_reflection(stream, position, volume_db, pitch_scale, "heartbeat")

# ---------------------------------------------------------------------------
# AUDIO LEVELS — 5 features added for the AUDIO LEVELS LEAD pass:
#   1. Master limiter         (AudioEffectLimiter on Master — prevents clipping)
#   2. Master compressor      (AudioEffectCompressor on Master — evens out loud/quiet)
#   3. Sub-bass boost         (AudioEffectLowShelfFilter on Master — toggled by headphones)
#   4. Vocal clarity          (AudioEffectEQ6 on Voice — mid presence boost)
#   5. Dynamic bass           (low-shelf LFO on Music — swells during chase)
# ---------------------------------------------------------------------------

func _init_level_effects() -> void:
	## Install the 5 audio-level effects on the relevant buses. Idempotent —
	## any pre-existing effect of the same class is removed first so we don't
	## double-insert when this is called more than once.
	var master_idx := AudioServer.get_bus_index("Master")
	var voice_idx := AudioServer.get_bus_index("Voice")
	var music_idx := AudioServer.get_bus_index("Music")

	# 1) Master limiter — caps absolute peak. Added last in the Master chain
	#    so it catches anything that survived the compressor below.
	if master_idx >= 0:
		_remove_effect_of_type(master_idx, "AudioEffectLimiter")
		_master_limiter = AudioEffectLimiter.new()
		_master_limiter.ceiling_db = MASTER_LIMITER_CEILING_DB
		_master_limiter.threshold_db = MASTER_LIMITER_THRESHOLD_DB
		_master_limiter.soft_clip_db = MASTER_LIMITER_SOFT_CLIP_DB
		AudioServer.add_bus_effect(master_idx, _master_limiter)
		AudioServer.set_bus_effect_enabled(
			master_idx, AudioServer.get_bus_effect_count(master_idx) - 1, true)

	# 2) Master compressor — before the limiter. Even-out loud vs quiet so a
	#    quiet room stays a quiet room and a stinger doesn't blow ears.
	if master_idx >= 0:
		_remove_effect_of_type(master_idx, "AudioEffectCompressor")
		_master_compressor = AudioEffectCompressor.new()
		_master_compressor.threshold = MASTER_COMPRESSOR_THRESHOLD_DB
		_master_compressor.ratio = MASTER_COMPRESSOR_RATIO
		_master_compressor.attack_us = MASTER_COMPRESSOR_ATTACK_US
		_master_compressor.release_ms = MASTER_COMPRESSOR_RELEASE_MS
		_master_compressor.gain = MASTER_COMPRESSOR_GAIN_DB
		AudioServer.add_bus_effect(master_idx, _master_compressor)
		AudioServer.set_bus_effect_enabled(
			master_idx, AudioServer.get_bus_effect_count(master_idx) - 1, false)   # off: the limiter alone guards peaks

	# 3) Sub-bass boost — low shelf on Master. Always installed, gain is
	#    toggled at runtime by set_headphones() so speakers (0dB) and
	#    headphones (+5dB at 80Hz) get different bottom-end weight.
	if master_idx >= 0:
		_remove_effect_of_type(master_idx, "AudioEffectLowShelfFilter")
		_sub_bass_eq = AudioEffectLowShelfFilter.new()
		_sub_bass_eq.cutoff_hz = SUB_BASS_FREQ_HZ
		_sub_bass_eq.gain = db_to_linear(SUB_BASS_GAIN_DB_OFF)   # Godot filter gain is LINEAR: 0.0 deleted all bass
		AudioServer.add_bus_effect(master_idx, _sub_bass_eq)
		AudioServer.set_bus_effect_enabled(
			master_idx, AudioServer.get_bus_effect_count(master_idx) - 1, true)

	# 4) Vocal clarity EQ — 6-band on Voice bus. Band 4 (~3.2kHz) gets a
	#    +3dB presence boost so whispered voice lines cut through the
	#    ambient drone. Band 2 (~320Hz) gets a -1.5dB dip to reduce mud.
	if voice_idx >= 0:
		_remove_effect_of_type(voice_idx, "AudioEffectEQ6")
		_voice_clarity_eq = AudioEffectEQ6.new()
		_voice_clarity_eq.set_band_gain_db(4, VOCAL_CLARITY_GAIN_DB)
		_voice_clarity_eq.set_band_gain_db(2, VOCAL_MUD_GAIN_DB)
		AudioServer.add_bus_effect(voice_idx, _voice_clarity_eq)
		AudioServer.set_bus_effect_enabled(
			voice_idx, AudioServer.get_bus_effect_count(voice_idx) - 1, true)

	# 5) Dynamic bass — low shelf on Music bus. Gain is animated by
	#    _process when chase mode is on. Default flat (0dB) so the music
	#    plays unchanged when not chasing.
	if music_idx >= 0:
		# Only remove the *first* low-shelf we added (the dynamic one).
		# The Music bus stereo widener setup is unaffected.
		for k in range(AudioServer.get_bus_effect_count(music_idx) - 1, -1, -1):
			var fx: AudioEffect = AudioServer.get_bus_effect(music_idx, k)
			if fx != null and fx.get_class() == "AudioEffectLowShelfFilter" and fx == _chase_bass_eq:
				AudioServer.remove_bus_effect(music_idx, k)
		_chase_bass_eq = AudioEffectLowShelfFilter.new()
		_chase_bass_eq.cutoff_hz = CHASE_BASS_SHELF_HZ
		_chase_bass_eq.gain = CHASE_BASS_SHELF_GAIN_OFF
		AudioServer.add_bus_effect(music_idx, _chase_bass_eq)
		AudioServer.set_bus_effect_enabled(
			music_idx, AudioServer.get_bus_effect_count(music_idx) - 1, true)


# ----- Public API: feature 1 — master limiter --------------------------------

func set_master_limiter_enabled(enabled: bool) -> void:
	## Toggle the master limiter. When disabled the master compressor still
	## runs, but the absolute peak cap is removed.
	if _master_limiter == null:
		return
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx < 0:
		return
	for k in range(AudioServer.get_bus_effect_count(master_idx)):
		if AudioServer.get_bus_effect(master_idx, k) == _master_limiter:
			AudioServer.set_bus_effect_enabled(master_idx, k, enabled)
			return


func is_master_limiter_enabled() -> bool:
	if _master_limiter == null:
		return false
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx < 0:
		return false
	for k in range(AudioServer.get_bus_effect_count(master_idx)):
		if AudioServer.get_bus_effect(master_idx, k) == _master_limiter:
			return AudioServer.is_bus_effect_enabled(master_idx, k)
	return false


# ----- Public API: feature 2 — master compressor -----------------------------

func set_master_compressor_enabled(enabled: bool) -> void:
	## Toggle the master compressor. When disabled, loud-vs-quiet dynamics
	## return to their natural range.
	if _master_compressor == null:
		return
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx < 0:
		return
	for k in range(AudioServer.get_bus_effect_count(master_idx)):
		if AudioServer.get_bus_effect(master_idx, k) == _master_compressor:
			AudioServer.set_bus_effect_enabled(master_idx, k, enabled)
			return


func is_master_compressor_enabled() -> bool:
	if _master_compressor == null:
		return false
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx < 0:
		return false
	for k in range(AudioServer.get_bus_effect_count(master_idx)):
		if AudioServer.get_bus_effect(master_idx, k) == _master_compressor:
			return AudioServer.is_bus_effect_enabled(master_idx, k)
	return false


# ----- Public API: feature 3 — sub-bass boost (headphones) ------------------

func set_headphones(active: bool) -> void:
	## Toggle the sub-bass low-shelf boost. When headphones are active the
	## shelf gain is raised to +5dB at 80Hz so the listener feels the weight
	## of sub-frequency stinger tails and the heartbeat. Speakers get a flat
	## 0dB shelf so the mix isn't muddy.
	_headphones_active = active
	if _sub_bass_eq == null:
		return
	_sub_bass_eq.gain = db_to_linear(
		SUB_BASS_GAIN_DB_HEADPHONES if active else SUB_BASS_GAIN_DB_OFF)


func is_headphones_active() -> bool:
	return _headphones_active


# ----- Public API: feature 4 — vocal clarity ---------------------------------

func set_vocal_clarity_enabled(enabled: bool) -> void:
	## Toggle the Voice bus 6-band EQ. When disabled, voice lines lose the
	## +3dB presence boost at 3.2kHz and the -1.5dB dip at 320Hz, returning
	## to a flat response.
	if _voice_clarity_eq == null:
		return
	var voice_idx := AudioServer.get_bus_index("Voice")
	if voice_idx < 0:
		return
	for k in range(AudioServer.get_bus_effect_count(voice_idx)):
		if AudioServer.get_bus_effect(voice_idx, k) == _voice_clarity_eq:
			AudioServer.set_bus_effect_enabled(voice_idx, k, enabled)
			return


func is_vocal_clarity_enabled() -> bool:
	if _voice_clarity_eq == null:
		return false
	var voice_idx := AudioServer.get_bus_index("Voice")
	if voice_idx < 0:
		return false
	for k in range(AudioServer.get_bus_effect_count(voice_idx)):
		if AudioServer.get_bus_effect(voice_idx, k) == _voice_clarity_eq:
			return AudioServer.is_bus_effect_enabled(voice_idx, k)
	return false


# ----- Public API: feature 5 — dynamic bass (chase) -------------------------

func set_chase(active: bool) -> void:
	## Enter or leave chase mode. While chasing, the Music bus low-shelf gain
	## swells at 0.15Hz with +/-3dB so the bass feels like it's breathing —
	## the room pulses in time with the pursuit. When the chase ends the
	## shelf returns to flat 0dB.
	_chase_active = active
	if _chase_bass_eq == null:
		return
	if not active:
		# Snap back to flat immediately so the music doesn't keep pulsing.
		_chase_bass_eq.gain = CHASE_BASS_SHELF_GAIN_OFF
		_chase_phase = 0.0
		# Cancel any in-flight transition tween (e.g. on chase->safe flips).
		if _chase_tween != null and _chase_tween.is_valid():
			_chase_tween.kill()
		_chase_tween = null
	# else: hand off to _process — _tick_chase_bass() runs the LFO per frame.


func is_chase_active() -> bool:
	return _chase_active


func _tick_chase_bass(delta: float) -> void:
	## Called from _process. Advances the LFO phase and writes the current
	## shelf gain to the dynamic-bass effect.
	if not _chase_active or _chase_bass_eq == null:
		return
	_chase_phase += delta * CHASE_BASS_LFO_HZ * TAU
	# LFO output: sin gives -1..+1. Scale to -SWELL..+SWELL around base.
	var lfo: float = sin(_chase_phase)
	var gain_db: float = CHASE_BASS_SHELF_GAIN_ON + lfo * CHASE_BASS_SWELL_DB
	_chase_bass_eq.gain = gain_db

# ------------------------------------------------------------------------------
# MUSIC THEME GENERATORS (10 procedural tracks).
# All use 3-4 layered sine/drone voices + filtered noise for warmth.
# Fade-in / fade-out baked into each track so callers can play without clicks.
# ------------------------------------------------------------------------------

# Smoothstep helper used by ending_c for the sparkle ramp.
func smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Build a layered ambient music buffer. voices is an array of dicts:
##   { f0, type, amp, harmonics, harmonic_amp, lfo_hz, lfo_depth,
##     pulse_hz, noise_lp, phase_off }
func _build_music_track(sr: int, dur: float, voices: Array, fade_in: float = 1.5, fade_out: float = 2.5) -> PackedByteArray:
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var noise_lp_state: Array = []
	for v_idx in range(voices.size()):
		noise_lp_state.append(0.0)
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		var master: float = 1.0
		if t < fade_in:
			master = t / fade_in
		elif t > dur - fade_out:
			master = maxf(0.0, (dur - t) / fade_out)
		for v_idx in range(voices.size()):
			var v: Dictionary = voices[v_idx]
			var f0: float = float(v.get("f0", 220.0))
			var amp: float = float(v.get("amp", 0.20))
			var lfo_hz: float = float(v.get("lfo_hz", 0.0))
			var lfo_depth: float = float(v.get("lfo_depth", 0.0))
			var vib: float = 1.0
			if lfo_hz > 0.0:
				vib = 1.0 + lfo_depth * sin(t * lfo_hz * TAU)
			var harmonics: Array = v.get("harmonics", [1.0])
			var harm_amp: Array = v.get("harmonic_amp", [1.0])
			var vtype: String = String(v.get("type", "sine"))
			var phase_off: float = float(v.get("phase_off", 0.0))
			if vtype == "sine" or vtype == "sine_pulse":
				var pulse_hz: float = float(v.get("pulse_hz", 0.0))
				var local_env: float = 1.0
				if vtype == "sine_pulse" and pulse_hz > 0.0:
					var k: float = fmod(t * pulse_hz, 1.0)
					local_env = 0.5 + 0.5 * sin(k * TAU - PI * 0.5)
					local_env = pow(local_env, 1.5)
				var idx_max: int = min(harmonics.size(), harm_amp.size())
				for h_idx in range(idx_max):
					var f_hz: float = f0 * float(harmonics[h_idx]) * vib
					s += sin((t + phase_off) * f_hz * TAU) * amp * float(harm_amp[h_idx]) * local_env
			elif vtype == "sub":
				s += sin(t * f0 * 0.5 * TAU) * amp
			elif vtype == "noise":
				var wn: float = (randf() * 2.0 - 1.0)
				var lp_coef: float = float(v.get("noise_lp", 0.05))
				var prev: float = noise_lp_state[v_idx]
				prev = prev + lp_coef * (wn - prev)
				noise_lp_state[v_idx] = prev
				s += prev * amp
		s = clampf(s * master * 0.85, -1.0, 1.0)
		var v_int: int = int(s * 32767.0)
		data[i * 2] = v_int & 0xFF
		data[i * 2 + 1] = (v_int >> 8) & 0xFF
	return data


# 1) menu_theme - 30s warm synth pad. C major triad drone with soft pulse.
func _generate_music_menu(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 30.0
	var voices: Array = [
		{"f0": 130.81, "type": "sub", "amp": 0.18},
		{"f0": 261.63, "type": "sine_pulse", "pulse_hz": 0.25, "amp": 0.18,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.25],
			"lfo_hz": 0.15, "lfo_depth": 0.004},
		{"f0": 329.63, "type": "sine", "amp": 0.14,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.20],
			"lfo_hz": 0.18, "lfo_depth": 0.003},
		{"f0": 392.00, "type": "sine", "amp": 0.10,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.18],
			"lfo_hz": 0.21, "lfo_depth": 0.003, "phase_off": 0.013},
		{"f0": 0.0, "type": "noise", "amp": 0.04, "noise_lp": 0.05},
	]
	var data := _build_music_track(sr, dur, voices, 2.0, 3.0)
	_save_wav(path, sr, data, 0, data.size() / 2, AudioStreamWAV.LOOP_FORWARD)


# 2) intro_theme - 45s sad piano. Sine + harmonics + decay envelope. A minor.
func _generate_music_intro(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 45.0
	var voices: Array = [
		{"f0": 55.0, "type": "sub", "amp": 0.14},
		{"f0": 220.0, "type": "sine", "amp": 0.14,
			"harmonics": [1.0, 2.0, 3.0], "harmonic_amp": [1.0, 0.30, 0.10],
			"lfo_hz": 3.5, "lfo_depth": 0.004},
		{"f0": 261.63, "type": "sine", "amp": 0.10,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.18],
			"lfo_hz": 3.0, "lfo_depth": 0.005, "phase_off": 0.011},
		{"f0": 329.63, "type": "sine_pulse", "pulse_hz": 0.30, "amp": 0.08,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.20],
			"lfo_hz": 4.0, "lfo_depth": 0.005},
	]
	var data: PackedByteArray = _build_music_track(sr, dur, voices, 3.0, 4.0)
	var notes: Array = [
		[220.0, 1.0, 3.0], [261.63, 4.5, 2.5], [220.0, 8.0, 4.0],
		[196.0, 13.0, 3.0], [174.61, 17.0, 4.0], [220.0, 22.0, 3.0],
		[261.63, 26.0, 2.5], [220.0, 29.5, 4.0], [196.0, 34.5, 5.0],
		[220.0, 40.0, 4.0],
	]
	var n: int = data.size() / 2
	for i in range(n):
		var t: float = float(i) / sr
		var note_layer: float = 0.0
		for note in notes:
			var freq: float = note[0]
			var start: float = note[1]
			var length: float = note[2]
			if t >= start and t < start + length:
				var local: float = t - start
				var env: float = 1.0
				var att_t: float = 0.04
				var dec_t: float = length * 0.6
				if local < att_t:
					env = local / att_t
				elif local < att_t + dec_t:
					env = 1.0 - 0.6 * ((local - att_t) / dec_t)
				else:
					env = 0.4 * max(0.0, (length - local) / max(0.001, length - att_t - dec_t))
				note_layer += sin(t * freq * TAU) * 0.18 * env
				note_layer += sin(t * freq * 2.0 * TAU) * 0.05 * env
		var sample_v: int = (data[i * 2 + 1] << 8) | data[i * 2]
		var sample: float = float(sample_v) / 32767.0
		var mix: float = clampf(sample + note_layer * 0.7, -1.0, 1.0)
		var v_int: int = int(mix * 32767.0)
		data[i * 2] = v_int & 0xFF
		data[i * 2 + 1] = (v_int >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)


# 3) act1_theme - 60s lonely: single sustained drone + sparse higher shimmer.
func _generate_music_act1(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 60.0
	var voices: Array = [
		{"f0": 55.0, "type": "sub", "amp": 0.22},
		{"f0": 110.0, "type": "sine", "amp": 0.18,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.22],
			"lfo_hz": 0.10, "lfo_depth": 0.003},
		{"f0": 164.81, "type": "sine_pulse", "pulse_hz": 0.12, "amp": 0.10,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.20],
			"lfo_hz": 0.13, "lfo_depth": 0.003, "phase_off": 0.021},
		{"f0": 440.0, "type": "sine", "amp": 0.04,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.10],
			"lfo_hz": 0.07, "lfo_depth": 0.006},
	]
	var data := _build_music_track(sr, dur, voices, 3.0, 5.0)
	_save_wav(path, sr, data, 0, data.size() / 2, AudioStreamWAV.LOOP_FORWARD)


# 4) act2_theme - 60s increasing dread: starts sparse, adds dissonant tones.
func _generate_music_act2(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 60.0
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		var tension: float = clampf(t / (dur - 5.0), 0.0, 1.0)
		var master: float = 1.0
		if t < 3.0:
			master = t / 3.0
		elif t > dur - 5.0:
			master = maxf(0.0, (dur - t) / 5.0)
		var s: float = 0.0
		s += sin(t * 50.0 * TAU) * (0.18 + 0.10 * tension)
		s += sin(t * 75.0 * TAU) * (0.12 + 0.08 * tension)
		var pulse_hz: float = lerp(0.6, 1.8, tension)
		var pulse_env: float = 0.5 + 0.5 * sin(t * pulse_hz * TAU - PI * 0.5)
		pulse_env = pow(pulse_env, 2.0)
		s += sin(t * 50.0 * TAU) * 0.10 * pulse_env * tension
		var disson: float = 0.0
		if t > 20.0:
			var k: float = clampf((t - 20.0) / (dur - 25.0), 0.0, 1.0)
			disson = k * 0.05
		s += sin(t * 311.0 * TAU) * disson
		s += sin(t * 277.0 * TAU) * disson * 0.7
		var wn: float = (randf() * 2.0 - 1.0)
		s += wn * 0.02 * (0.4 + 0.6 * tension)
		s = clampf(s * master * 0.85, -1.0, 1.0)
		var v_int: int = int(s * 32767.0)
		data[i * 2] = v_int & 0xFF
		data[i * 2 + 1] = (v_int >> 8) & 0xFF
	_save_wav(path, sr, data, 0, n, AudioStreamWAV.LOOP_FORWARD)


# ===========================================================================
# AUDIO POLISH LEAD — 5 features
#   1. Doppler effect            — pitch shifts with relative motion
#   2. Random pitch              — each replay slightly detunes
#   3. Headphone crossfeed       — simulated stereo-to-binaural
#   4. Reverb send               — global reverb bus on every sound
#   5. 3-band EQ                 — bass / mid / treble trim
# ===========================================================================

# ---- Feature 1 — Doppler effect -------------------------------------------
# AudioStreamPlayer3D already supports a `doppler_tracking` flag plus a
# `pitch_scale`. We do *not* want the engine's built-in doppler alone because
# the camera is what moves through the world (first-person), and the engine's
# doppler only fires on source-vs-listener radial velocity. We compute the
# relative velocity between the *source position* and the *player listener*
# each frame and apply a smooth pitch offset to every active 3D source.
# Positive velocity (source moving toward us) -> pitch up; receding -> pitch
# down. The magnitude is scaled by DOPPLER_FACTOR so a sprint doesn't make
# the Guest voice sound like a chipmunk.
const DOPPLER_FACTOR := 0.018            # 1.0 = full real-world doppler
const DOPPLER_MAX_SHIFT := 0.18          # cap at ±18% pitch (~3 semitones)
const DOPPLER_SMOOTH := 8.0              # higher = snappier pitch response
var _listener_prev_pos: Vector3 = Vector3.ZERO
var _listener_velocity: Vector3 = Vector3.ZERO
# Per-source velocity cache so 3D players that are themselves moving (a
# walking Guest humming) can also contribute to the doppler. Keyed by
# AudioStreamPlayer3D instance id.
var _doppler_source_prev: Dictionary = {}  # instance_id -> Vector3
var _doppler_source_vel: Dictionary = {}   # instance_id -> Vector3

# ---- Feature 2 — Random pitch ---------------------------------------------
# Each play picks a fresh seed from the OS clock. The seed biases the
# per-play pitch jitter so every replay has its own subtle detune profile
# (footsteps never sound exactly the same twice in a row across runs, but
# within a single session the variation stays consistent). The "global
# multiplier" applies a small ±2% offset to every sound; a separate
# "session_bonus" is a single +5% to +7% that you can flag from a difficulty
# or NG+ hook for slightly brighter mixes.
var _playthrough_seed: int = 0
var _playthrough_global_pitch: float = 1.0
var _playthrough_session_bonus: float = 1.0
const PITCH_JITTER_MIN := 0.96
const PITCH_JITTER_MAX := 1.04
const PITCH_GLOBAL_MIN := 0.98
const PITCH_GLOBAL_MAX := 1.02

# ---- Feature 3 — Headphone crossfeed --------------------------------------
# A simulated stereo-to-binaural crossfeed. Real headphones feed each ear
# only its own channel, which makes the stereo image collapse inside the
# head ("super-stereo fatigue"). A real crossfeed bleeds a small, slightly
# delayed copy of the right channel into the left ear (and vice-versa) so
# the perceived stage lives in front of the listener again.
# Godot has no native crossfeed effect, so we build one from a band-pass
# filter (shapes the bleed around vocal frequencies so it's audible, not
# muddy) plus a stereo-enhancer that pulls the image wider / narrower. The
# whole effect is a single AudioEffectStereoEnhance on Master, and a
# band-pass that we enable only when intensity > 0 so speaker listeners
# hear no colouration at all.
const CROSSFEED_DEFAULT := 0.45
const CROSSFEED_BLEED_HZ := 700.0
const CROSSFEED_DELAY_MS := 0.30          # ear arrival delay (ITD hint)
var _crossfeed_intensity: float = 0.0
var _crossfeed_bleed: AudioEffectBandPassFilter = null
var _crossfeed_enhance: AudioEffectStereoEnhance = null

# ---- Feature 4 — Reverb send ----------------------------------------------
# A dedicated "ReverbSend" aux bus that hosts a flat medium-room reverb.
# Default send level is -10dB (a soft 30% wet overlay). The aux returns
# straight to Master. Caller can dial the wet mix via set_reverb_send_level
# (used by zone FX to deepen a basement or dry a bathroom).
const REVERB_SEND_BUS := "ReverbSend"
const REVERB_SEND_DEFAULT_DB := -10.0   # -10dB send level = ~30% wet
const REVERB_SEND_ROOM_SIZE := 0.50
const REVERB_SEND_DAMPING := 0.55
const REVERB_SEND_SPREAD := 0.80
const REVERB_SEND_DRY := 0.0            # aux returns wet only
const REVERB_SEND_WET := 1.0
var _reverb_send_effect: AudioEffectReverb = null
var _reverb_send_level_db: float = REVERB_SEND_DEFAULT_DB

# ---- Feature 5 — 3-band EQ ------------------------------------------------
# Public trim for bass / mid / treble on the SFX bus. Stacks with the
# 6-band preset EQ: the 3-band trim is added on top of whatever preset the
# player has selected. We use a fresh AudioEffectEQ10 (we only touch bands
# 0/4/8 — bass, mid, treble). Range is ±6dB per band; default 0dB flat.
const POLARIS_BASS_BAND := 0
const POLARIS_MID_BAND := 4
const POLARIS_TREBLE_BAND := 8
var _polaris_eq: AudioEffectEQ10 = null
var _polaris_bass_db: float = 0.0
var _polaris_mid_db: float = 0.0
var _polaris_treble_db: float = 0.0


func _ensure_reverb_send_bus() -> void:
	# Idempotent. If a ReverbSend bus already exists (eg. authored in the
	# bus layout .tres) we re-use it. Otherwise we create it programmatically.
	var send_idx: int = AudioServer.get_bus_index(REVERB_SEND_BUS)
	if send_idx < 0:
		send_idx = AudioServer.bus_count
		AudioServer.add_bus(send_idx)
		AudioServer.set_bus_name(send_idx, REVERB_SEND_BUS)
		AudioServer.set_bus_volume_db(send_idx, _reverb_send_level_db)
		AudioServer.set_bus_send(send_idx, "Master")
		# Reverb effect on the aux.
		_reverb_send_effect = AudioEffectReverb.new()
		_reverb_send_effect.room_size = REVERB_SEND_ROOM_SIZE
		_reverb_send_effect.damping = REVERB_SEND_DAMPING
		_reverb_send_effect.spread = REVERB_SEND_SPREAD
		_reverb_send_effect.dry = REVERB_SEND_DRY
		_reverb_send_effect.wet = REVERB_SEND_WET
		_reverb_send_effect.predelay_msec = 22.0
		AudioServer.add_bus_effect(send_idx, _reverb_send_effect)
	else:
		# Already there — locate the reverb effect.
		for k in AudioServer.get_bus_effect_count(send_idx):
			var fx: AudioEffect = AudioServer.get_bus_effect(send_idx, k)
			if fx is AudioEffectReverb:
				_reverb_send_effect = fx
				break


func set_reverb_send_level(db: float) -> void:
	## Public — change the global reverb send level. -80..0dB.
	_reverb_send_level_db = clampf(db, -80.0, 0.0)
	var send_idx: int = AudioServer.get_bus_index(REVERB_SEND_BUS)
	if send_idx >= 0:
		AudioServer.set_bus_volume_db(send_idx, _reverb_send_level_db)


func get_reverb_send_level() -> float:
	return _reverb_send_level_db


func _ensure_polaris_eq() -> void:
	# 3-band trim on SFX. Stacked with the existing 6-band preset EQ. We
	# insert a fresh AudioEffectEQ10 *after* the preset EQ. Idempotent: if
	# one is already on the bus we re-use it.
	var sfx_idx: int = AudioServer.get_bus_index("SFX")
	if sfx_idx < 0:
		return
	for k in AudioServer.get_bus_effect_count(sfx_idx):
		var fx: AudioEffect = AudioServer.get_bus_effect(sfx_idx, k)
		if fx != null and fx.get_class() == "AudioEffectEQ10":
			_polaris_eq = fx
			break
	if _polaris_eq == null:
		_polaris_eq = AudioEffectEQ10.new()
		AudioServer.add_bus_effect(sfx_idx, _polaris_eq)
		AudioServer.set_bus_effect_enabled(sfx_idx, AudioServer.get_bus_effect_count(sfx_idx) - 1, false)   # colouring EQ off
	_apply_polaris_eq()


func _apply_polaris_eq() -> void:
	if _polaris_eq == null:
		return
	# Flatten all 10 bands first so a non-default band can be set to 0dB
	# without the engine's default curve sneaking in.
	for i in 10:
		_polaris_eq.set_band_gain_db(i, 0.0)
	_polaris_eq.set_band_gain_db(POLARIS_BASS_BAND, _polaris_bass_db)
	_polaris_eq.set_band_gain_db(POLARIS_MID_BAND, _polaris_mid_db)
	_polaris_eq.set_band_gain_db(POLARIS_TREBLE_BAND, _polaris_treble_db)


# ---------------------------------------------------------------------------
# Public API: feature 1 - Doppler effect
# ---------------------------------------------------------------------------

func update_doppler(delta: float, listener_pos: Vector3) -> void:
	## Call once per frame from gameplay (e.g. the player movement code) with
	## the current listener (camera) world position. Internally we keep a
	## smoothed velocity and apply pitch_scale to every active 3D source so
	## the world sounds like it shifts when the player sprints past it.
	if delta <= 0.0:
		_listener_prev_pos = listener_pos
		return
	# Smooth the listener velocity so single-frame jitter doesn't cause
	# audio pitch wobble.
	var inst: Vector3 = (listener_pos - _listener_prev_pos) / delta
	_listener_velocity = _listener_velocity.lerp(inst, clampf(delta * DOPPLER_SMOOTH, 0.0, 1.0))
	_listener_prev_pos = listener_pos
	# Walk every known 3D pool and apply the doppler offset.
	_apply_doppler_to_pool(_footstep_pool, listener_pos)
	_apply_doppler_to_pool(_creak_pool, listener_pos)
	_apply_doppler_to_pool(_vocal_pool, listener_pos)
	for key in _reflection_pool:
		_apply_doppler_to_pool(_reflection_pool[key], listener_pos)
	# The humming source is one player that we also doppler-shift.
	if _humming:
		_apply_doppler_to_player(_humming, listener_pos, delta)


func _apply_doppler_to_pool(pool: Array, listener_pos: Vector3) -> void:
	for p in pool:
		if p == null:
			continue
		_apply_doppler_to_player(p, listener_pos, 0.0)


func _apply_doppler_to_player(p: AudioStreamPlayer3D, listener_pos: Vector3, delta: float) -> void:
	## Internal - compute the relative radial velocity between listener and
	## the 3D source, then shift `pitch_scale` by a clamped factor. The base
	## pitch is whatever the caller asked for; we multiply on top.
	if not p.playing:
		# Track its last position so when it does play, the first frame
		# has a meaningful velocity.
		_doppler_source_prev[p.get_instance_id()] = p.global_position
		return
	var inst_id: int = p.get_instance_id()
	var prev_pos: Vector3 = _doppler_source_prev.get(inst_id, p.global_position)
	var src_vel: Vector3 = _doppler_source_vel.get(inst_id, Vector3.ZERO)
	if delta > 0.0:
		var v: Vector3 = (p.global_position - prev_pos) / delta
		src_vel = src_vel.lerp(v, clampf(delta * DOPPLER_SMOOTH, 0.0, 1.0))
		_doppler_source_vel[inst_id] = src_vel
	_doppler_source_prev[inst_id] = p.global_position
	# Radial component along the source->listener direction. Positive means
	# the gap is closing (approaching) -> pitch up.
	var to_listener: Vector3 = listener_pos - p.global_position
	var dist: float = to_listener.length()
	if dist < 0.001:
		return
	var n: Vector3 = to_listener / dist
	var rel_vel: float = (src_vel - _listener_velocity).dot(n)
	# rel_vel > 0 -> closing -> higher pitch. rel_vel < 0 -> receding -> lower.
	var shift: float = clampf(rel_vel * DOPPLER_FACTOR, -DOPPLER_MAX_SHIFT, DOPPLER_MAX_SHIFT)
	# `p.pitch_scale` was the caller-requested pitch; we add the doppler on
	# top. We remember the base so we can stack (rather than overwrite).
	var base: float = p.get_meta("polaris_base_pitch", 1.0)
	p.pitch_scale = clampf(base * (1.0 + shift), 0.25, 4.0)


func set_base_pitch(player: AudioStreamPlayer3D, base: float) -> void:
	## Helper - record the caller's intended base pitch so doppler shifts
	## stack on top instead of overwriting.
	if player == null:
		return
	var clamped: float = clampf(base, 0.25, 4.0)
	player.set_meta("polaris_base_pitch", clamped)
	player.pitch_scale = clamped


# ---------------------------------------------------------------------------
# Public API: feature 2 - Random pitch (per-playthrough variation)
# ---------------------------------------------------------------------------

func randomise_playthrough_pitch() -> void:
	## Pick a fresh seed (uses OS time) and bias the global pitch slightly
	## off-centre so every replay has its own subtle detune. Call once at
	## boot (after _ready) or whenever a new run starts.
	_playthrough_seed = int(Time.get_ticks_usec()) ^ int(randi() * 0x9E3779B1)
	# Map the seed deterministically to a small +/-2% global offset.
	var t: float = float(_playthrough_seed & 0xFFFF) / 65535.0
	_playthrough_global_pitch = lerp(PITCH_GLOBAL_MIN, PITCH_GLOBAL_MAX, t)
	# Session bonus is reset to 1.0 - opt-in via set_session_bonus.
	_playthrough_session_bonus = 1.0


func set_session_bonus(pitch: float) -> void:
	## Optional: layer a single pitch offset on top of the per-playthrough
	## global (used by difficulty or NG+ hooks for a brighter / darker mix).
	_playthrough_session_bonus = clampf(pitch, 0.9, 1.1)


func get_playthrough_pitch_jitter() -> float:
	## Random per-call pitch multiplier. Use this from any play_sfx_3d /
	## play_voice / play_stinger / play_footstep caller to inject the
	## playthrough variation. Result = global x per-call jitter x bonus.
	var jitter: float = randf_range(PITCH_JITTER_MIN, PITCH_JITTER_MAX)
	return _playthrough_global_pitch * jitter * _playthrough_session_bonus


func get_playthrough_seed() -> int:
	return _playthrough_seed


# ---------------------------------------------------------------------------
# Public API: feature 3 - Headphone crossfeed
# ---------------------------------------------------------------------------

func set_headphone_crossfeed(intensity: float) -> void:
	## 0..1. 0 = dry stereo (use speakers). 1 = full binaural bleed (heavy
	## headphones). Default 0.45 - a comfortable "in front of me" image.
	_crossfeed_intensity = clampf(intensity, 0.0, 1.0)
	_apply_crossfeed()


func get_headphone_crossfeed() -> float:
	return _crossfeed_intensity


func _apply_crossfeed() -> void:
	# 2026-11-11: retired. This used to put a 700 Hz band-pass IN SERIES on the Master bus (whenever intensity > 0,
	# default 0.45), which filtered the whole mix down to a telephone band and cost ~25 dB, plus a StereoEnhance that
	# narrowed the image to a quarter. Godot cannot build a real crossfeed from series effects, so both are removed;
	# the intensity value is kept so old settings files still load.
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx < 0:
		return
	for k in range(AudioServer.get_bus_effect_count(master_idx) - 1, -1, -1):
		var fx: AudioEffect = AudioServer.get_bus_effect(master_idx, k)
		if fx != null and (fx.get_class() == "AudioEffectBandPassFilter" or fx.get_class() == "AudioEffectStereoEnhance"):
			AudioServer.remove_bus_effect(master_idx, k)
	_crossfeed_bleed = null
	_crossfeed_enhance = null


# ---------------------------------------------------------------------------
# Public API: feature 4 - Reverb send
# ---------------------------------------------------------------------------

func enable_reverb_send() -> void:
	## Turn the global reverb send on. The aux bus is already created in
	## _ensure_reverb_send_bus; we just lift its return volume above silence.
	set_reverb_send_level(REVERB_SEND_DEFAULT_DB)


func disable_reverb_send() -> void:
	set_reverb_send_level(-80.0)


# ---------------------------------------------------------------------------
# Public API: feature 5 - 3-band EQ
# ---------------------------------------------------------------------------

func set_polaris_bass(db: float) -> void:
	_polaris_bass_db = clampf(db, -6.0, 6.0)
	_apply_polaris_eq()


func set_polaris_mid(db: float) -> void:
	_polaris_mid_db = clampf(db, -6.0, 6.0)
	_apply_polaris_eq()


func set_polaris_treble(db: float) -> void:
	_polaris_treble_db = clampf(db, -6.0, 6.0)
	_apply_polaris_eq()


func get_polaris_bass() -> float:
	return _polaris_bass_db


func get_polaris_mid() -> float:
	return _polaris_mid_db


func get_polaris_treble() -> float:
	return _polaris_treble_db


# ---------------------------------------------------------------------------
# Wire the polish features so they activate at boot.
# ---------------------------------------------------------------------------

func _init_audio_polish() -> void:
	# 1) Pick a per-run pitch seed so every replay sounds subtly different.
	randomise_playthrough_pitch()
	# 2) Default crossfeed - comfortable for headphones.
	set_headphone_crossfeed(CROSSFEED_DEFAULT)
	# 3) Liven the global reverb send (the bus is already wired).
	enable_reverb_send()
	# 4) 3-band EQ flat at boot - gameplay code can drive it from settings.
	set_polaris_bass(0.0)
	set_polaris_mid(0.0)
	set_polaris_treble(0.0)


# 5) act3_theme - 60s chase-like: faster pulse, detuned sines, urgency.
func _generate_music_act3(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 60.0
	var voices: Array = [
		{"f0": 65.0, "type": "sub", "amp": 0.20},
		{"f0": 130.0, "type": "sine_pulse", "pulse_hz": 2.4, "amp": 0.18,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.25],
			"lfo_hz": 5.0, "lfo_depth": 0.005},
		{"f0": 196.0, "type": "sine", "amp": 0.12,
			"harmonics": [1.0, 2.0, 3.0], "harmonic_amp": [1.0, 0.20, 0.08],
			"lfo_hz": 6.0, "lfo_depth": 0.007},
		{"f0": 233.0, "type": "sine", "amp": 0.10,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.18],
			"lfo_hz": 4.5, "lfo_depth": 0.008, "phase_off": 0.017},
		{"f0": 0.0, "type": "noise", "amp": 0.05, "noise_lp": 0.10},
	]
	var data := _build_music_track(sr, dur, voices, 1.5, 4.0)
	_save_wav(path, sr, data, 0, data.size() / 2, AudioStreamWAV.LOOP_FORWARD)


# 6) act4_theme - 60s climactic: louder, wider, multiple pulse layers.
func _generate_music_act4(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 60.0
	var voices: Array = [
		{"f0": 49.0, "type": "sub", "amp": 0.24},
		{"f0": 98.0, "type": "sine", "amp": 0.16,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.30],
			"lfo_hz": 4.0, "lfo_depth": 0.004},
		{"f0": 146.83, "type": "sine_pulse", "pulse_hz": 2.0, "amp": 0.14,
			"harmonics": [1.0, 2.0, 3.0], "harmonic_amp": [1.0, 0.25, 0.10],
			"lfo_hz": 5.0, "lfo_depth": 0.006},
		{"f0": 196.0, "type": "sine", "amp": 0.10,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.22],
			"lfo_hz": 6.0, "lfo_depth": 0.007},
		{"f0": 293.66, "type": "sine", "amp": 0.08,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.18],
			"lfo_hz": 7.0, "lfo_depth": 0.008, "phase_off": 0.023},
		{"f0": 0.0, "type": "noise", "amp": 0.04, "noise_lp": 0.12},
	]
	var data := _build_music_track(sr, dur, voices, 1.0, 5.0)
	_save_wav(path, sr, data, 0, data.size() / 2, AudioStreamWAV.LOOP_FORWARD)


# 7) ending_a_theme - 30s sunrise: warm major triad with gentle bell-like pulse.
func _generate_music_ending_a(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 30.0
	var voices: Array = [
		{"f0": 130.81, "type": "sub", "amp": 0.16},
		{"f0": 261.63, "type": "sine_pulse", "pulse_hz": 0.4, "amp": 0.16,
			"harmonics": [1.0, 2.0, 3.0], "harmonic_amp": [1.0, 0.30, 0.10],
			"lfo_hz": 0.20, "lfo_depth": 0.004},
		{"f0": 329.63, "type": "sine", "amp": 0.14,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.20],
			"lfo_hz": 0.18, "lfo_depth": 0.003},
		{"f0": 392.00, "type": "sine", "amp": 0.12,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.18],
			"lfo_hz": 0.22, "lfo_depth": 0.003, "phase_off": 0.019},
		{"f0": 523.25, "type": "sine", "amp": 0.06,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.10],
			"lfo_hz": 0.30, "lfo_depth": 0.004},
	]
	var data := _build_music_track(sr, dur, voices, 2.0, 3.5)
	_save_wav(path, sr, data, 0, data.size() / 2, AudioStreamWAV.LOOP_FORWARD)


# ------------------------------------------------------------------------------
# TENSION MUSIC LAYER GENERATORS (4 procedural files: 3 loops + 1 stinger).
# All use the same layered-sine + filtered-noise approach as the main music
# themes. They are generated on first boot via _ensure_audio_files; on-demand
# generation goes through _generate_tension_music_for_id() above.
# ------------------------------------------------------------------------------

## Calm drone — 30s low ambient hum at tension < 0.3.
## Two detuned low sines (55Hz + 55.7Hz), a soft 110Hz body, gentle brown
## noise and a slow 0.07Hz LFO so the room tone "breathes" without ever
## feeling like a metronome. Matches the existing AMBIENT_PATH aesthetic so
## the calm layer slots in next to it without sounding foreign.
func _generate_tension_music_calm_drone(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 30.0
	var voices: Array = [
		{"f0": 55.0, "type": "sine", "amp": 0.28,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.20],
			"lfo_hz": 0.07, "lfo_depth": 0.004},
		{"f0": 55.7, "type": "sine", "amp": 0.26,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.18],
			"lfo_hz": 0.05, "lfo_depth": 0.004, "phase_off": 0.012},
		{"f0": 110.0, "type": "sine", "amp": 0.10,
			"harmonics": [1.0], "harmonic_amp": [1.0],
			"lfo_hz": 0.06, "lfo_depth": 0.003},
		{"f0": 0.0, "type": "noise", "amp": 0.06, "noise_lp": 0.05},
	]
	var data := _build_music_track(sr, dur, voices, 2.0, 3.0)
	_save_wav(path, sr, data, 0, data.size() / 2, AudioStreamWAV.LOOP_FORWARD)


## Tense hum — 30s higher hum at tension 0.3..0.7.
## 110Hz fundamental with a 220Hz 2nd harmonic and a 1.2Hz pulse so the
## hum feels like a held breath, not a static drone. Slight 4.5Hz vibrato
## adds the "nervous" character. A narrow band of filtered noise under it
## gives the layer presence without filling the spectrum.
func _generate_tension_music_tense_hum(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 30.0
	var voices: Array = [
		{"f0": 110.0, "type": "sine_pulse", "pulse_hz": 1.2, "amp": 0.22,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.30],
			"lfo_hz": 4.5, "lfo_depth": 0.006},
		{"f0": 220.0, "type": "sine", "amp": 0.14,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.22],
			"lfo_hz": 5.0, "lfo_depth": 0.007, "phase_off": 0.018},
		{"f0": 165.0, "type": "sine", "amp": 0.10,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.18],
			"lfo_hz": 3.5, "lfo_depth": 0.005, "phase_off": 0.024},
		{"f0": 0.0, "type": "noise", "amp": 0.05, "noise_lp": 0.12},
	]
	var data := _build_music_track(sr, dur, voices, 1.8, 3.0)
	_save_wav(path, sr, data, 0, data.size() / 2, AudioStreamWAV.LOOP_FORWARD)


## Panic strings — 30s violin-like texture at tension > 0.7.
## Two high sines (440Hz A4 + 466.16Hz A#4) with strong 5.5Hz vibrato and
## a downward pitch glide that re-asserts every ~7s. Multiple harmonics on
## each voice make it sound like a bowed string rather than a clean sine.
## A small 880Hz harmonic layer gives the "violin body" resonance.
func _generate_tension_music_panic_strings(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 30.0
	var voices: Array = [
		{"f0": 440.0, "type": "sine", "amp": 0.16,
			"harmonics": [1.0, 2.0, 3.0, 4.0],
			"harmonic_amp": [1.0, 0.45, 0.22, 0.10],
			"lfo_hz": 5.5, "lfo_depth": 0.012},
		{"f0": 466.16, "type": "sine", "amp": 0.14,
			"harmonics": [1.0, 2.0, 3.0, 4.0],
			"harmonic_amp": [1.0, 0.40, 0.20, 0.08],
			"lfo_hz": 5.2, "lfo_depth": 0.012, "phase_off": 0.020},
		{"f0": 880.0, "type": "sine", "amp": 0.08,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.18],
			"lfo_hz": 6.0, "lfo_depth": 0.008, "phase_off": 0.030},
		{"f0": 220.0, "type": "sine", "amp": 0.10,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.25],
			"lfo_hz": 4.0, "lfo_depth": 0.010, "phase_off": 0.015},
		{"f0": 0.0, "type": "noise", "amp": 0.04, "noise_lp": 0.18},
	]
	var data := _build_music_track(sr, dur, voices, 1.5, 3.0)
	_save_wav(path, sr, data, 0, data.size() / 2, AudioStreamWAV.LOOP_FORWARD)


## Stinger music — ~1.0s one-shot music spike on scares.
## Sharp upward swell (80ms attack) on a 220Hz fundamental + 2nd & 3rd
## harmonics, then a sub-bass dive (60Hz -> 30Hz) over the rest. Loud
## (TENSION_STINGER_DB = -2dB) so the spike punches through the ambient
## loops and the silence gate. Single-shot — not looped.
func _generate_tension_music_stinger(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 1.0
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		# Sharp attack (~80ms), then a slow fall over 1s.
		var attack: float = clampf(t / 0.08, 0.0, 1.0)
		var release: float = clampf((dur - t) / 0.30, 0.0, 1.0)
		var env: float = attack * release
		# Main voice: 220Hz + harmonics with slight upward glide.
		var glide: float = lerp(1.0, 1.15, clampf(t / 0.4, 0.0, 1.0))
		var s: float = 0.0
		s += sin(t * 220.0 * glide * TAU) * 0.40 * env
		s += sin(t * 440.0 * glide * TAU) * 0.20 * env
		s += sin(t * 660.0 * glide * TAU) * 0.12 * env
		# Sub dive: 60Hz -> 30Hz over the duration.
		var sub_phase: float = (60.0 * t + (30.0 - 60.0) * t * t * 0.5 / dur) * TAU
		s += sin(sub_phase) * 0.30 * env
		# Touch of brightness for the spike attack.
		var wn: float = (randf() * 2.0 - 1.0)
		s += wn * 0.10 * env * attack
		s = clampf(s, -0.95, 0.95)
		var v_int: int = int(s * 32767.0)
		data[i * 2] = v_int & 0xFF
		data[i * 2 + 1] = (v_int >> 8) & 0xFF
	_save_wav(path, sr, data)


# ===========================================================================
# SOUND ENHANCEMENT LEAD — 5 features added for the SOUND ENHANCEMENT LEAD
# pass:
#   1. Dynamic music layers      — 3 NEW tension-driven fading layers (pulse,
#                                  drone, choir) complementing the existing
#                                  calm/tense/panic stack.
#   2. Footstep material variants — 3 NEW files for wood / carpet / tile so
#                                  each surface has a distinct step timbre.
#   3. Voice line pitch variation — per-voice session-stable pitch jitter so
#                                  repeated playbacks of the same line sound
#                                  subtly different.
#   4. Audio ducking             — when a voice line plays, the Music bus
#                                  dips by DUCK_AMOUNT_DB so dialogue cuts
#                                  through the bed.
#   5. Heart sound (procedural)  — additional procedurally-generated heart
#                                  variants (resting / anxious / frantic) for
#                                  tension-driven cadence.
# ===========================================================================

# ---- 1) Dynamic music layers (3 NEW tension-driven fading layers) ---------
# Adds 3 extra looping players on the Music bus that crossfade based on
# Tension.get_tension() — pulse_pad, breath_drone, glass_choir. Each has its
# own target volume band so the music texture shifts smoothly as the house
# closes in. The original 3-layer (calm/tense/panic) stack is unchanged.
const DYN_MUSIC_DIR := "res://assets/audio/real/music/"
const DYN_MUSIC_PULSE_PAD_PATH := DYN_MUSIC_DIR + "dyn_pulse_pad.ogg"      # 30s loop (CC0 #700512)
const DYN_MUSIC_BREATH_DRONE_PATH := DYN_MUSIC_DIR + "dyn_breath_drone.ogg" # 16.1s loop (CC0 #685680)
const DYN_MUSIC_GLASS_CHOIR_PATH := DYN_MUSIC_DIR + "dyn_glass_choir.ogg"   # 32s loop (CC0 #437475)
const DYN_MUSIC_REGISTRY := {
	"pulse_pad": DYN_MUSIC_PULSE_PAD_PATH,
	"breath_drone": DYN_MUSIC_BREATH_DRONE_PATH,
	"glass_choir": DYN_MUSIC_GLASS_CHOIR_PATH,
}
const DYN_MUSIC_TARGET_DB := {
	"pulse_pad": -16.0,    # mid-tension presence
	"breath_drone": -20.0, # low-tension underlay
	"glass_choir": -14.0,  # high-tension shimmer
}
const DYN_MUSIC_SILENCE_DB := -80.0
# Tension ranges where each layer is dominant (linear crossfade between).
const DYN_PULSE_RAMP_IN := 0.20
const DYN_PULSE_RAMP_OUT := 0.65
const DYN_BREATH_RAMP_OUT := 0.35
const DYN_CHOIR_RAMP_IN := 0.55
const DYN_CROSSFADE_SECONDS := 2.0
# Per-layer players and cached streams.
var _dyn_music_players: Dictionary = {}        # id -> AudioStreamPlayer
var _dyn_music_loaded: Dictionary = {}         # id -> AudioStream
var _dyn_music_vols: Dictionary = {}           # id -> current dB
var _dyn_music_tween: Tween = null             # not used; lerp per frame


# ---- 2) Footstep material variants (wood / carpet / tile) -----------------
# Three NEW footstep .tres files for surface-specific timbre. The default
# play_footstep() picks one of the original two; new play_footstep_material()
# picks from these three. Each generator bakes a different frequency profile:
#   wood  — mid-band thud + sharp transient (hard floor)
#   carpet— soft, muffled, longer decay (absorbent floor)
#   tile  — bright, ringing transient (hard reflective surface)
const FOOTSTEP_WOOD_PATH := "res://assets/audio/footstep_wood.tres"
const FOOTSTEP_CARPET_PATH := "res://assets/audio/footstep_carpet.tres"
const FOOTSTEP_TILE_PATH := "res://assets/audio/footstep_tile.tres"
const FOOTSTEP_MATERIAL_REGISTRY := {
	"wood": FOOTSTEP_WOOD_PATH,
	"carpet": FOOTSTEP_CARPET_PATH,
	"tile": FOOTSTEP_TILE_PATH,
}
const FOOTSTEP_MATERIAL_IDS := ["wood", "carpet", "tile"]


# ---- 3) Voice line pitch variation (per-voice session-stable jitter) -------
# A small +/-3% pitch offset is assigned to each voice id at session start,
# derived from the playthrough seed. The offset stays stable for the run so
# the voice identity is consistent, but each line still sounds slightly
# different across playbacks.
const VOICE_PITCH_JITTER_RANGE := 0.0       # locked vocal identity (no random per-run pitch warp)
var _voice_pitch_offsets: Dictionary = {}   # id -> float


# ---- 4) Audio ducking (music dips while voice plays) ----------------------
# When a voice line plays, the Music bus volume drops by DUCK_AMOUNT_DB so
# dialogue cuts through the music bed. Fades in/out over DUCK_FADE_SECONDS
# so transitions feel smooth. Reverts to 0dB offset when no voice plays.
const DUCK_AMOUNT_DB := -8.0                # music dips by 8dB during voice
const TEXT_MODE_DUCK_DB := -3.0             # captions do not need the full voice slot
const DUCK_FADE_SECONDS := 0.30             # fade in/out window
const DUCK_HOLD_AFTER_END := 0.20           # brief hold after voice ends
const SFX_DUCK_DB := -4.0                   # P1-09: SFX bus dips 4 dB under dialogue (GuestSFX is exempt)
var _duck_target_db: float = 0.0            # target offset (0 = no duck)
var _duck_current_db: float = 0.0           # current applied offset
var _sfx_duck_current_db: float = 0.0       # current applied SFX dip
var _duck_time_remaining: float = 0.0       # remaining time voice is still playing


# ---- 5) Heart sound (procedural variants) ---------------------------------
# Three NEW procedural heart variants beyond the single default heartbeat.
# Each is generated on first boot via _ensure_audio_files so callers can
# pick by id. Cadence / character per variant:
#   heart_rest     — slow, soft (60bpm, 50Hz lub / 40Hz dub)
#   heart_anxious  — faster, harder (90bpm, 70Hz lub / 55Hz dub)
#   heart_frantic  — very fast, thready (140bpm, 85Hz lub / 65Hz dub)
const HEART_REST_PATH := "res://assets/audio/heart_rest.tres"
const HEART_ANXIOUS_PATH := "res://assets/audio/heart_anxious.tres"
const HEART_FRANTIC_PATH := "res://assets/audio/heart_frantic.tres"
const HEART_VARIANT_REGISTRY := {
	"rest": HEART_REST_PATH,
	"anxious": HEART_ANXIOUS_PATH,
	"frantic": HEART_FRANTIC_PATH,
}


# ---------------------------------------------------------------------------
# _init_sound_enhancements — called from _ensure_buses() at boot.
# Wires up the 3 dynamic music players, initialises per-voice pitch offsets,
# and ensures the 3 heart variants + 3 footstep materials are generated.
# ---------------------------------------------------------------------------
func _init_sound_enhancements() -> void:
	# 1) Dynamic music layer players + streams.
	for id in DYN_MUSIC_REGISTRY.keys():
		var path: String = String(DYN_MUSIC_REGISTRY[id])
		if not ResourceLoader.exists(path):
			_generate_dynamic_music_for_id(id, path)
		if ResourceLoader.exists(path):
			var dyn_stream: AudioStream = load(path) as AudioStream
			if dyn_stream is AudioStreamOggVorbis:
				(dyn_stream as AudioStreamOggVorbis).loop = true
			_dyn_music_loaded[id] = dyn_stream
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = DYN_MUSIC_SILENCE_DB
		add_child(p)
		if _dyn_music_loaded.has(id):
			p.stream = _dyn_music_loaded[id]
			p.autoplay = false
			p.play()
		_dyn_music_players[id] = p
		_dyn_music_vols[id] = DYN_MUSIC_SILENCE_DB
	# 2) Per-voice pitch jitter — derive a session-stable offset per voice id
	#    from _playthrough_seed (or Time-based seed if it's not yet set).
	var seed_basis: int = _playthrough_seed
	if seed_basis == 0:
		seed_basis = int(Time.get_ticks_usec()) ^ int(randi() * 0x9E3779B1)
	var voice_ids: Array = VOICE_LINE_PITCH.keys()
	for i in voice_ids.size():
		var vid: String = voice_ids[i]
		var hash: int = (seed_basis ^ (i + 1) * 0x85EBCA6B) & 0xFFFFFFFF
		var t: float = float(hash & 0xFFFF) / 65535.0
		# Map [0..1] -> [1.0-RANGE .. 1.0+RANGE]
		_voice_pitch_offsets[vid] = 1.0 + (t * 2.0 - 1.0) * VOICE_PITCH_JITTER_RANGE
	# 3) Ensure heart variants are generated at boot.
	if _can_generate_audio():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/audio/"))
	_ensure_wav(HEART_REST_PATH, _generate_heart_rest)
	_ensure_wav(HEART_ANXIOUS_PATH, _generate_heart_anxious)
	_ensure_wav(HEART_FRANTIC_PATH, _generate_heart_frantic)
	# 4) Ensure footstep material variants are generated at boot.
	_ensure_wav(FOOTSTEP_WOOD_PATH, _generate_footstep_wood)
	_ensure_wav(FOOTSTEP_CARPET_PATH, _generate_footstep_carpet)
	_ensure_wav(FOOTSTEP_TILE_PATH, _generate_footstep_tile)


# ---------------------------------------------------------------------------
# Public API — Dynamic music layers (feature 1)
# ---------------------------------------------------------------------------
func get_dynamic_music_layer(id: String) -> float:
	## Return the current volume (dB) of one of the 3 dynamic layers.
	## Useful for debug HUDs and audio settings screens.
	if not _dyn_music_vols.has(id):
		return 0.0
	return float(_dyn_music_vols[id])


func update_dynamic_music_layers(delta: float) -> void:
	## Public alias for the per-frame tick (auto-called from _process).
	_tick_dynamic_music_layers(delta)


func _tick_dynamic_music_layers(delta: float) -> void:
	## Per-frame — read Tension.get_tension() and route it into the 3 NEW
	## layer target volumes. Each layer has its own ramp-in/ramp-out band;
	## crossfades are time-based (DYN_CROSSFADE_SECONDS) so transitions feel
	## smooth rather than stepped.
	var tension: float = 0.0
	tension = _live_tension()
	# pulse_pad — dominant in the mid-tension range (0.20..0.65)
	var target_pulse: float = DYN_MUSIC_SILENCE_DB
	if tension >= DYN_PULSE_RAMP_IN and tension <= DYN_PULSE_RAMP_OUT:
		# Plateau; full volume.
		target_pulse = float(DYN_MUSIC_TARGET_DB["pulse_pad"])
	elif tension < DYN_PULSE_RAMP_IN:
		var k: float = tension / DYN_PULSE_RAMP_IN
		target_pulse = lerp(float(DYN_MUSIC_SILENCE_DB), float(DYN_MUSIC_TARGET_DB["pulse_pad"]), k)
	else:
		var k2: float = clampf((1.0 - tension) / (1.0 - DYN_PULSE_RAMP_OUT), 0.0, 1.0)
		target_pulse = lerp(float(DYN_MUSIC_SILENCE_DB), float(DYN_MUSIC_TARGET_DB["pulse_pad"]), k2)
	# breath_drone — fades out by 0.35 (low-tension underlay)
	var target_breath: float = float(DYN_MUSIC_TARGET_DB["breath_drone"])
	if tension >= DYN_BREATH_RAMP_OUT:
		var k3: float = clampf(1.0 - ((tension - DYN_BREATH_RAMP_OUT) / (1.0 - DYN_BREATH_RAMP_OUT)), 0.0, 1.0)
		target_breath = lerp(float(DYN_MUSIC_SILENCE_DB), float(DYN_MUSIC_TARGET_DB["breath_drone"]), k3)
	# glass_choir — fades in from 0.55 (high-tension shimmer)
	var target_choir: float = DYN_MUSIC_SILENCE_DB
	if tension >= DYN_CHOIR_RAMP_IN:
		var k4: float = clampf((tension - DYN_CHOIR_RAMP_IN) / (1.0 - DYN_CHOIR_RAMP_IN), 0.0, 1.0)
		target_choir = lerp(float(DYN_MUSIC_SILENCE_DB), float(DYN_MUSIC_TARGET_DB["glass_choir"]), k4)
	# Lerp current volumes toward targets at a frame-rate-independent rate.
	var story := _cached_story_director()
	if story != null:
		var guest := story.get("guest_stalker") as Node3D
		var player := story.get("player") as Node3D
		var enemy_state := int(guest.get("state")) if is_instance_valid(guest) else -1
		var distance := guest.global_position.distance_to(player.global_position) if is_instance_valid(guest) and is_instance_valid(player) else 1000.0
		var levels: Dictionary = _story_score.update(int(story.get("current_stage")), enemy_state, distance, delta)
		target_pulse = float(levels.pulse_pad)
		target_breath = float(levels.breath_drone)
		target_choir = float(levels.glass_choir)
		# one score at a time: Hydrogen's matched adaptive stems (AudioDirector) replace these three when enabled
		if bool((load("res://scripts/audio/audio_mix.gd") as GDScript).call("flag", "adaptive_music.enabled", true)):
			target_pulse = DYN_MUSIC_SILENCE_DB
			target_breath = DYN_MUSIC_SILENCE_DB
			target_choir = DYN_MUSIC_SILENCE_DB
	var step: float = clampf(delta / maxf(0.001, DYN_CROSSFADE_SECONDS), 0.0, 1.0)
	for id in DYN_MUSIC_REGISTRY.keys():
		var cur: float = float(_dyn_music_vols.get(id, DYN_MUSIC_SILENCE_DB))
		var target_d: float = DYN_MUSIC_SILENCE_DB
		match id:
			"pulse_pad": target_d = target_pulse
			"breath_drone": target_d = target_breath
			"glass_choir": target_d = target_choir
		var next_v: float = lerp(cur, target_d, step)
		_dyn_music_vols[id] = next_v
		var p: AudioStreamPlayer = _dyn_music_players.get(id)
		if p:
			p.volume_db = next_v
			# A layer at -80 dB is still decoded every frame: pause it while inaudible (phones: 3 fewer Vorbis
			# decoders most of the night). It resumes where it stopped, so the loop never restarts audibly.
			var silent := next_v < -70.0 and target_d < -70.0
			if p.stream_paused != silent:
				p.stream_paused = silent


# ---------------------------------------------------------------------------
# Public API — Footstep material variants (feature 2)
# ---------------------------------------------------------------------------
func play_footstep_material(material: String, position: Vector3, volume_db: float = 0.0) -> void:
	## Play a footstep whose timbre matches the floor material. Materials:
	## "wood", "carpet", "tile". Unknown ids fall back to the existing
	## random footstep variant so callers don't need to null-check.
	var path: String = ""
	if FOOTSTEP_MATERIAL_REGISTRY.has(material):
		path = String(FOOTSTEP_MATERIAL_REGISTRY[material])
	if path == "" or not ResourceLoader.exists(path):
		# Unknown / missing — fall back to default.
		play_footstep(position, null, volume_db)
		return
	var stream: AudioStream = RecordedSFX.footstep(material)
	if stream == null:
		return
	# Per-material pitch jitter so repeated steps on the same material don't
	# feel mechanical. Tile steps tend to be a touch brighter; carpet a touch
	# duller.
	var ps: float = 1.0
	match material:
		"wood": ps = randf_range(0.96, 1.04)
		"carpet": ps = randf_range(0.94, 1.00)
		"tile": ps = randf_range(1.00, 1.06)
	for fp in _footstep_pool:
		if not fp.playing:
			fp.global_position = position
			fp.stream = stream
			fp.volume_db = volume_db
			fp.pitch_scale = ps
			fp.play()
			return
	var oldest: AudioStreamPlayer3D = _footstep_pool[0]
	oldest.global_position = position
	oldest.stream = stream
	oldest.volume_db = volume_db
	oldest.pitch_scale = ps
	oldest.play()


func get_footstep_materials() -> Array:
	## Return the list of available footstep material ids.
	return FOOTSTEP_MATERIAL_IDS


# ---------------------------------------------------------------------------
# Public API — Voice line pitch variation (feature 3)
# ---------------------------------------------------------------------------
func _get_voice_pitch_jitter(id: String) -> float:
	## Internal: returns the session-stable pitch multiplier for the given
	## voice id. 1.0 for unknown ids so callers don't need to null-check.
	if not _voice_pitch_offsets.has(id):
		return 1.0
	return float(_voice_pitch_offsets[id])


func get_voice_pitch_offsets() -> Dictionary:
	## Return the per-voice pitch offset dictionary (useful for debug HUDs).
	return _voice_pitch_offsets.duplicate()


# ---------------------------------------------------------------------------
# Public API — Audio ducking (feature 4)
# ---------------------------------------------------------------------------
## Engineered silence (reference rule: dread = near-silence before a reveal, then a burst). Drops the Ambient and Music buses to
## near-silence for `hold` seconds (fade in `fade`, slow return) using an Amplify effect on each bus, so it never fights the
## zone/volume logic. Voice and SFX stay untouched. Safe to call repeatedly.
var _silence_fx: Dictionary = {}
var _silence_tween: Tween = null

func silence_window(hold: float = 3.0, depth_db: float = -42.0, fade: float = 0.6) -> void:
	for bus_name in ["Ambient", "Music"]:
		var idx: int = AudioServer.get_bus_index(bus_name)
		if idx < 0:
			continue
		if not _silence_fx.has(bus_name) or not is_instance_valid(_silence_fx[bus_name]):
			var fx := AudioEffectAmplify.new()
			fx.volume_db = 0.0
			AudioServer.add_bus_effect(idx, fx)
			_silence_fx[bus_name] = fx
	if _silence_tween != null and _silence_tween.is_valid():
		_silence_tween.kill()
	_silence_tween = create_tween().set_parallel(false)
	for bus_name in _silence_fx.keys():
		var fx2: AudioEffectAmplify = _silence_fx[bus_name]
		_silence_tween.parallel().tween_property(fx2, "volume_db", depth_db, fade)
	_silence_tween.tween_interval(maxf(hold, 0.0))
	for bus_name in _silence_fx.keys():
		var fx3: AudioEffectAmplify = _silence_fx[bus_name]
		_silence_tween.parallel().tween_property(fx3, "volume_db", 0.0, fade * 2.5)


func _begin_voice_duck(duration: float) -> void:
	## Internal — called from play_voice() / play_character_voice() to start
	## the music duck. `duration` is the length of the voice stream.
	_duck_target_db = DUCK_AMOUNT_DB if I18N.voices_on() else TEXT_MODE_DUCK_DB
	_duck_time_remaining = maxf(duration + DUCK_HOLD_AFTER_END, _duck_time_remaining)


func is_music_ducked() -> bool:
	## Public — true while the music bus is currently ducked (voice playing
	## or hold window active).
	return _duck_target_db < -0.1


func get_duck_amount_db() -> float:
	## Public — current applied duck offset in dB (negative when ducked).
	return _duck_current_db


func _tick_audio_ducking(delta: float) -> void:
	## Per-frame — lerp the Music bus volume offset toward the target. When
	## the voice finishes the target returns to 0dB; the fade is fast enough
	## that the player hears the dip but never notices the recovery.
	if _duck_time_remaining > 0.0:
		_duck_time_remaining = maxf(0.0, _duck_time_remaining - delta)
		if _duck_time_remaining <= 0.0:
			_duck_target_db = 0.0
	# Frame-rate-independent lerp toward target.
	var step: float = clampf(delta / maxf(0.001, DUCK_FADE_SECONDS), 0.0, 1.0)
	_duck_current_db = lerp(_duck_current_db, _duck_target_db, step)
	var music_idx: int = AudioServer.get_bus_index("Music")
	if music_idx >= 0:
		_set_mix_bus(music_idx, _a11y_db("Music", _duck_current_db))
	# P1-09: the SFX bus dips SFX_DUCK_DB under dialogue. Only the duck state is updated here;
	# _apply_sfx_bus() writes the SFX bus once per frame. Guest steps sit on GuestSFX, which is
	# never ducked but still follows the player's SFX slider.
	var sfx_target: float = SFX_DUCK_DB if _duck_target_db < -0.1 else 0.0
	_sfx_duck_current_db = lerp(_sfx_duck_current_db, sfx_target, step)
	var guest_idx: int = AudioServer.get_bus_index("GuestSFX")
	if guest_idx >= 0:
		_set_mix_bus(guest_idx, _a11y_db("SFX", 0.0))


func drop_voice_cache() -> int:
	## Frees the cached voice-line streams. The next play reloads them from disk.
	## Call after a language or voice-set switch, or under memory pressure.
	## Returns how many entries were dropped (game_manager logs it).
	var n := _voice_loaded.size()
	_voice_loaded.clear()
	return n


func _set_mix_bus(index: int, db: float) -> void:
	# Avoid issuing an audio-thread mutation every idle frame.
	if absf(AudioServer.get_bus_volume_db(index) - db) > 0.02:
		AudioServer.set_bus_volume_db(index, db)


# ---------------------------------------------------------------------------
# Public API — Heart sound (feature 5)
# ---------------------------------------------------------------------------
func play_heart_variant(variant: String, position: Vector3 = Vector3.ZERO, volume_db: float = -6.0) -> void:
	## Play a procedural heart variant by id. Variants:
	##   "rest" — slow, soft (calm moments)
	##   "anxious" — faster, harder (medium tension)
	##   "frantic" — very fast, thready (high tension / chase)
	## Falls back to the default heartbeat for unknown ids.
	var path: String = ""
	if HEART_VARIANT_REGISTRY.has(variant):
		path = String(HEART_VARIANT_REGISTRY[variant])
	if path == "" or not ResourceLoader.exists(path):
		path = HEARTBEAT_PATH
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	if stream == null:
		return
	play_sfx_3d(stream, position, volume_db, 1.0)


func get_heart_variants() -> Array:
	## Return the list of available heart variant ids.
	return HEART_VARIANT_REGISTRY.keys()


# ---------------------------------------------------------------------------
# Generators for the new sound enhancement assets.
# All procedural; no external assets. Durations and design notes are inline.
# ---------------------------------------------------------------------------

## Helper for dynamic music generators — same shape as _build_music_track
## but with the loop point written correctly. Defined inline below as a
## wrapper to keep this section self-contained.

## pulse_pad — 30s mid-tension pulse: a steady 0.8Hz low-frequency pulse on
## 65Hz + 130Hz harmonics so the layer feels like a slow heartbeat-rhythm
## pad. Filtered noise underneath to give the "room" body.
func _generate_dynamic_music_for_id(id: String, path: String) -> void:
	if not _can_generate_audio():
		return
	if _can_generate_audio():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DYN_MUSIC_DIR))
	match id:
		"pulse_pad": _generate_dyn_music_pulse_pad(path)
		"breath_drone": _generate_dyn_music_breath_drone(path)
		"glass_choir": _generate_dyn_music_glass_choir(path)


func _generate_dyn_music_pulse_pad(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 30.0
	var voices: Array = [
		{"f0": 65.0, "type": "sine", "amp": 0.20,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.30],
			"lfo_hz": 0.8, "lfo_depth": 0.010},
		{"f0": 130.0, "type": "sine", "amp": 0.10,
			"harmonics": [1.0], "harmonic_amp": [1.0],
			"lfo_hz": 0.8, "lfo_depth": 0.008, "phase_off": 0.020},
		{"f0": 0.0, "type": "noise", "amp": 0.04, "noise_lp": 0.10},
	]
	var data := _build_music_track(sr, dur, voices, 2.0, 3.0)
	_save_wav(path, sr, data, 0, data.size() / 2, AudioStreamWAV.LOOP_FORWARD)


func _generate_dyn_music_breath_drone(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 30.0
	var voices: Array = [
		{"f0": 82.41, "type": "sine", "amp": 0.18,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.18],
			"lfo_hz": 0.25, "lfo_depth": 0.008},
		{"f0": 110.0, "type": "sine", "amp": 0.10,
			"harmonics": [1.0], "harmonic_amp": [1.0],
			"lfo_hz": 0.20, "lfo_depth": 0.006, "phase_off": 0.014},
		{"f0": 0.0, "type": "noise", "amp": 0.05, "noise_lp": 0.06},
	]
	var data := _build_music_track(sr, dur, voices, 2.5, 3.5)
	_save_wav(path, sr, data, 0, data.size() / 2, AudioStreamWAV.LOOP_FORWARD)


func _generate_dyn_music_glass_choir(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 30.0
	var voices: Array = [
		{"f0": 523.25, "type": "sine", "amp": 0.10,
			"harmonics": [1.0, 2.0, 3.0], "harmonic_amp": [1.0, 0.40, 0.18],
			"lfo_hz": 4.5, "lfo_depth": 0.010},
		{"f0": 659.25, "type": "sine", "amp": 0.08,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.30],
			"lfo_hz": 4.8, "lfo_depth": 0.010, "phase_off": 0.022},
		{"f0": 783.99, "type": "sine", "amp": 0.06,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.22],
			"lfo_hz": 5.0, "lfo_depth": 0.008, "phase_off": 0.040},
		{"f0": 0.0, "type": "noise", "amp": 0.03, "noise_lp": 0.20},
	]
	var data := _build_music_track(sr, dur, voices, 1.8, 3.0)
	_save_wav(path, sr, data, 0, data.size() / 2, AudioStreamWAV.LOOP_FORWARD)


## Footstep material variants. Each is a short (~0.2-0.3s) impact with a
## material-specific frequency profile + noise colour.

## Wood — sharp transient + 110Hz thud, ~0.2s. Mid-band-heavy, dry.
func _generate_footstep_wood(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 0.20
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var env: float = exp(-t * 28.0)
		var s: float = 0.0
		# Mid-band thud (110Hz) — characteristic of a hard wood surface.
		s += sin(t * 110.0 * TAU) * 0.55 * env
		s += sin(t * 220.0 * TAU) * 0.22 * env
		# Sharp transient noise — the "click" of a heel strike.
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.30 * (wn - prev_lp)
		s += prev_lp * 0.40 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)


## Carpet — soft, muffled, longer decay ~0.30s. Heavy LP + low amplitude.
func _generate_footstep_carpet(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 0.30
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	var prev_lp2: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var env: float = exp(-t * 14.0)
		var s: float = 0.0
		# Low-frequency body (~70Hz) — carpet absorbs highs, so the floor
		# tone lives down here.
		s += sin(t * 70.0 * TAU) * 0.45 * env
		s += sin(t * 140.0 * TAU) * 0.15 * env
		# Heavy LP noise — muffled rustle.
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.10 * (wn - prev_lp)
		prev_lp2 = prev_lp2 + 0.05 * (prev_lp - prev_lp2)
		s += prev_lp2 * 0.30 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)


## Tile — bright, ringing transient ~0.18s. High-frequency content + sharp
## tonal click so the surface reads as hard and reflective.
func _generate_footstep_tile(path: String) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 0.18
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var env: float = exp(-t * 30.0)
		var s: float = 0.0
		# Hard tonal click (~850Hz) — tile ping.
		s += sin(t * 850.0 * TAU) * 0.35 * env
		s += sin(t * 1700.0 * TAU) * 0.18 * env
		# Sub-thud for body (~95Hz).
		s += sin(t * 95.0 * TAU) * 0.30 * exp(-t * 50.0)
		# Bright noise burst — sharp strike transient.
		var wn: float = (randf() * 2.0 - 1.0)
		prev_lp = prev_lp + 0.45 * (wn - prev_lp)
		s += prev_lp * 0.55 * env
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)


## Heart variants — three procedural heartbeat timbres. Each is a single
## lub-dub (~0.45s) at a different fundamental pair, mimicking slower resting
    ## vs faster anxious vs frantic thready heartbeats.

## Shared heartbeat builder. `lub_hz` / `dub_hz` set the lub & dub pitches;
## `bpm` sets the cadence baked into the second-cycle spacing.
func _generate_heart_variant(path: String, lub_hz: float, dub_hz: float, gap: float) -> void:
	if not _can_generate_audio():
		return
	var sr: int = 22050
	var dur: float = 0.30 + gap + 0.15
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / sr
		var s: float = 0.0
		# Lub (first 0.10s).
		if t < 0.10:
			var env1: float = exp(-t * 38.0)
			s += sin(t * lub_hz * TAU) * 0.85 * env1
			s += sin(t * (lub_hz * 1.5) * TAU) * 0.18 * env1
		# Dub (after gap, ~0.15s).
		var dub_start: float = 0.10 + gap
		var dub_end: float = dub_start + 0.14
		if t >= dub_start and t < dub_end:
			var tt: float = t - dub_start
			var env2: float = exp(-tt * 32.0)
			s += sin(tt * dub_hz * TAU) * 0.70 * env2
			s += sin(tt * (dub_hz * 1.5) * TAU) * 0.15 * env2
		s = clampf(s, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)


func _generate_heart_rest(path: String) -> void:
	if not _can_generate_audio():
		return
	# Slow, soft (60bpm cadence — ~1.0s between beats).
	_generate_heart_variant(path, 50.0, 40.0, 0.18)


func _generate_heart_anxious(path: String) -> void:
	if not _can_generate_audio():
		return
	# Faster, harder (90bpm — ~0.66s between beats).
	_generate_heart_variant(path, 70.0, 55.0, 0.12)


func _generate_heart_frantic(path: String) -> void:
	if not _can_generate_audio():
		return
	# Very fast, thready (140bpm — ~0.43s between beats).
	_generate_heart_variant(path, 85.0, 65.0, 0.08)


# ------------------------------------------------------------------------------
# CHARACTER VOICE STUBS (5 procedural files).
# Each produces a short procedural clip at a per-character fundamental so the
# voice line registry always has a valid AudioStreamWAV to load. Generation is
# handled in-line using the same PCM-16 pipeline as _generate_voice_stream()
# above; pitches are taken from VOICE_LINE_PITCH where available, with a
# sensible default if the id is missing from that table.
# ------------------------------------------------------------------------------

func _generate_voice_mother(path: String) -> void:
	if not _can_generate_audio():
		return
	# Warm maternal voice — ~190Hz fundamental, gentle vibrato.
	var pitch: float = float(VOICE_LINE_PITCH.get("voice_mother", 190.0))
	_generate_voice_clip(path, pitch, 0.9)


func _generate_voice_grandmother(path: String) -> void:
	if not _can_generate_audio():
		return
	# Older voice, slightly lower and softer — ~155Hz.
	var pitch: float = float(VOICE_LINE_PITCH.get("voice_grandmother", 155.0))
	_generate_voice_clip(path, pitch, 1.0)


func _generate_voice_aarav(path: String) -> void:
	if not _can_generate_audio():
		return
	# Arham is the child — higher pitch, slightly faster cadence — ~245Hz.
	var pitch: float = float(VOICE_LINE_PITCH.get("voice_aarav", 245.0))
	_generate_voice_clip(path, pitch, 0.7)


func _generate_voice_stranger(path: String) -> void:
	if not _can_generate_audio():
		return
	# Stranger — neutral adult pitch but with more vibrato/tension — ~130Hz.
	var pitch: float = float(VOICE_LINE_PITCH.get("voice_stranger", 130.0))
	_generate_voice_clip(path, pitch, 1.1)


func _generate_voice_house(path: String) -> void:
	if not _can_generate_audio():
		return
	# "Voice" of the house — deep, slightly dissonant, slow — ~90Hz.
	var pitch: float = float(VOICE_LINE_PITCH.get("voice_house", 90.0))
	_generate_voice_clip(path, pitch, 1.3)


func _generate_voice_clip(path: String, pitch: float, dur: float) -> void:
	if not _can_generate_audio():
		return
	# Shared in-line writer for the 5 character voice stubs. Builds a short
	# mono 16-bit PCM WAV with fundamental + 2nd/3rd harmonics, a slow pitch
	# wobble, a chest-resonance sub-octave and a tiny breath-noise component,
	# then wraps it in an AudioStreamWAV and saves via ResourceSaver.
	var sr: int = 22050
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		var wobble: float = 1.0 + 0.04 * sin(t * 4.0 * TAU)
		var f0: float = pitch * wobble
		var attack: float = clampf(t / 0.05, 0.0, 1.0)
		var release: float = clampf((dur - t) / 0.10, 0.0, 1.0)
		var env: float = attack * release
		var s: float = 0.0
		s += sin(t * f0 * TAU) * 0.28
		s += sin(t * (f0 * 2.0) * TAU) * 0.16
		s += sin(t * (f0 * 3.0) * TAU) * 0.09
		s += sin(t * (f0 * 0.5) * TAU) * 0.10
		var wn: float = (randf() * 2.0 - 1.0)
		prev = prev + 0.06 * (wn - prev)
		s += prev * 0.18
		s = clampf(s * env * 0.78, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var a: AudioStreamWAV = AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.loop_mode = AudioStreamWAV.LOOP_DISABLED
	a.loop_begin = 0
	a.loop_end = 0
	a.data = data
	ResourceSaver.save(a, path)


# ------------------------------------------------------------------------------
# ADDITIONAL ENDING MUSIC DRONES (B / C / D).
# Each is a 5s forward-loopable drone built via _build_music_track so it can
# crossfade with _generate_music_ending_a at the very end of the game.
#   ending_b — dark drone  (60-90Hz, low body, brown-noise undertone)
#   ending_c — warm drone  (180-220Hz, gentle 5th, slow LFO)
#   ending_d — bright drone (440-660Hz, open fifth, higher harmonics)
# ------------------------------------------------------------------------------

func _generate_music_ending_b(path: String) -> void:
	if not _can_generate_audio():
		return
	# Dark drone — 60Hz fundamental + 90Hz sub + low brown noise. Sets a
	# heavy, ominous tone for the bad ending.
	var sr: int = 22050
	var dur: float = 5.0
	var voices: Array = [
		{"f0": 60.0, "type": "sine", "amp": 0.32,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.18],
			"lfo_hz": 0.18, "lfo_depth": 0.003},
		{"f0": 90.0, "type": "sine", "amp": 0.22,
			"harmonics": [1.0], "harmonic_amp": [1.0],
			"lfo_hz": 0.14, "lfo_depth": 0.003, "phase_off": 0.017},
		{"f0": 0.0, "type": "noise", "amp": 0.08, "noise_lp": 0.04},
	]
	var data := _build_music_track(sr, dur, voices, 0.8, 1.2)
	_save_wav(path, sr, data, 0, data.size() / 2, AudioStreamWAV.LOOP_FORWARD)


func _generate_music_ending_c(path: String) -> void:
	if not _can_generate_audio():
		return
	# Warm drone — 180Hz fundamental + 220Hz minor-third overtone + soft
	# filtered noise. Comforting closure for the bittersweet route.
	var sr: int = 22050
	var dur: float = 5.0
	var voices: Array = [
		{"f0": 180.0, "type": "sine", "amp": 0.24,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.22],
			"lfo_hz": 0.20, "lfo_depth": 0.004},
		{"f0": 220.0, "type": "sine", "amp": 0.20,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.18],
			"lfo_hz": 0.16, "lfo_depth": 0.004, "phase_off": 0.013},
		{"f0": 0.0, "type": "noise", "amp": 0.05, "noise_lp": 0.06},
	]
	var data := _build_music_track(sr, dur, voices, 0.8, 1.2)
	_save_wav(path, sr, data, 0, data.size() / 2, AudioStreamWAV.LOOP_FORWARD)


func _generate_music_ending_d(path: String) -> void:
	if not _can_generate_audio():
		return
	# Bright drone — 440Hz fundamental + 660Hz fifth + a quiet 1320Hz octave
	# sparkle. Uplifting, hopeful tone for the best ending.
	var sr: int = 22050
	var dur: float = 5.0
	var voices: Array = [
		{"f0": 440.0, "type": "sine", "amp": 0.20,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.20],
			"lfo_hz": 0.24, "lfo_depth": 0.004},
		{"f0": 660.0, "type": "sine", "amp": 0.16,
			"harmonics": [1.0, 2.0], "harmonic_amp": [1.0, 0.18],
			"lfo_hz": 0.20, "lfo_depth": 0.004, "phase_off": 0.011},
		{"f0": 1320.0, "type": "sine", "amp": 0.06,
			"harmonics": [1.0], "harmonic_amp": [1.0],
			"lfo_hz": 0.30, "lfo_depth": 0.003},
	]
	var data := _build_music_track(sr, dur, voices, 0.8, 1.2)
	_save_wav(path, sr, data, 0, data.size() / 2, AudioStreamWAV.LOOP_FORWARD)


var _audio_guest_cache: Node3D = null
var _audio_guest_at: int = -1000
var _story_director_cache: Node = null
var _story_director_at: int = -1000
var _hiding_spots_cache: Array[Node] = []
var _hiding_spots_at: int = -5000
var _heartbeat_cache: AudioStream = null

func _audio_guest() -> Node3D:
	if Time.get_ticks_msec() - _audio_guest_at >= 500:
		_audio_guest_at = Time.get_ticks_msec()
		_audio_guest_cache = get_tree().get_first_node_in_group("guest") as Node3D
	return _audio_guest_cache if is_instance_valid(_audio_guest_cache) else null

func _cached_story_director() -> Node:
	if not is_inside_tree():
		return null
	var now_ms := Time.get_ticks_msec()
	if (_story_director_cache == null or not is_instance_valid(_story_director_cache)) or now_ms - _story_director_at >= 500:
		_story_director_at = now_ms
		_story_director_cache = get_tree().get_first_node_in_group("story_director")
	return _story_director_cache if is_instance_valid(_story_director_cache) else null

func _cached_hiding_spots() -> Array[Node]:
	if not is_inside_tree():
		return []
	var now_ms := Time.get_ticks_msec()
	if _hiding_spots_cache.is_empty() or now_ms - _hiding_spots_at >= 2000:
		_hiding_spots_at = now_ms
		_hiding_spots_cache = get_tree().get_nodes_in_group("hiding_spot")
	return _hiding_spots_cache

func _cached_heartbeat_stream() -> AudioStream:
	if _heartbeat_cache == null and ResourceLoader.exists(HEARTBEAT_PATH):
		_heartbeat_cache = load(HEARTBEAT_PATH) as AudioStream
	return _heartbeat_cache
