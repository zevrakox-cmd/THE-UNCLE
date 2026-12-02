extends Node

## GuestVocalizer — non-speech sounds the Guest makes while patrolling.
##
## Everything here is procedural (we generate WAVs into res://assets/audio/ if
## they're not on disk). No TTS. The 3 spoken lines are owned by guest_ai.gd
## and the dialogue system — this file is strictly for non-verbal audio.
##
## Sound list:
##   - Breathing: filtered noise burst 0.2s, when player is within 6m
##   - Footstep thump: 80Hz sine with quick decay, every 1-2s while moving
##   - Weeping: 220Hz sine w/ vibrato, 1s, when dormant and player within 4m
##   - Door test: 3 short metallic clicks, when Guest tries a closed door
##   - Recognition: 180Hz sine, 0.4s gentle attack, after 30s+ LOS gap
##   - Ambient vocalizations: 25 procedural hum variations played at random
##     while Guest is within 10m and not in CHASE / DORMANT (cooldown 5-10s)
##
## All sounds are queued via Audio.play_sfx or Audio.play_stinger with a
## pre-built AudioStream — they respect the AudioManager's volume.

class_name GuestVocalizer

const RecordedSFX := preload("res://scripts/audio/recorded_sfx.gd")

# --- Asset paths (procedural, generated on first use) ---------------------------

const BREATH_PATH := "res://assets/audio/guest_breath.tres"
const THUMP_PATH := "res://assets/audio/guest_thump.tres"
const ActorFootstepsScript := preload("res://scripts/audio/actor_footsteps.gd")
const WEEP_PATH  := "res://assets/audio/guest_weep.tres"
const DOOR_JIGGLE_PATH := "res://assets/audio/guest_door_jiggle.tres"
const RECOGNIZE_PATH := "res://assets/audio/guest_recognize.tres"

# --- Tuning --------------------------------------------------------------------

@export var breath_distance: float = 6.0
@export var weep_distance: float = 4.0
@export var breath_min_interval: float = 3.0
@export var breath_max_interval: float = 7.0
@export var thump_min_interval: float = 1.0
@export var thump_max_interval: float = 2.0
@export var weep_min_interval: float = 8.0
@export var weep_max_interval: float = 16.0
@export var recognize_los_gap: float = 30.0

# Ambient vocalization tuning. The Guest picks one of 25 hum variants at
# random when nearby and not chasing / dormant.
@export var vocal_distance: float = 10.0
@export var vocal_min_interval: float = 5.0
@export var vocal_max_interval: float = 10.0
@export var vocal_min_volume_db: float = -22.0
@export var vocal_max_volume_db: float = -8.0

# --- Internal state ------------------------------------------------------------

var _body: Node3D = null
var _breath_timer: float = 0.0
var _breath_next: float = 5.0
var _thump_timer: float = 0.0
var _thump_next: float = 1.5
var _weep_timer: float = 0.0
var _weep_next: float = 12.0
var _last_recognize_time: float = -10000.0
var _prev_state: String = ""
var _monster_player: AudioStreamPlayer3D = null
var _cue_last_ms: Dictionary = {}

# Ambient vocalization timer — fire one of 25 hum variants at random.
var _vocal_timer: float = 0.0
var _vocal_next: float = 7.0

# The 25 procedural vocalization ids. Must match the constants in
# audio_manager.gd (VOCAL_IDS).
const VOCAL_IDS: Array[String] = [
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
	# gasp / cough / sigh_long / laugh / tap). Short, distinct utterances
	# the Guest can fire when nearby and not in CHASE / DORMANT.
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

# Cached streams (lazy-loaded after generation)
var _breath_stream: AudioStream = null
var _thump_stream: AudioStream = null
var _weep_stream: AudioStream = null
var _door_jiggle_stream: AudioStream = null
var _recognize_stream: AudioStream = null

# Variant-pinned vocalization id. When non-empty, _play_ambient_vocalization
# uses this id instead of rolling a random one. Set by guest_ai.gd when the
# WATCHER / HIDER / CRAWLER variant is assigned.
var _pinned_vocal_id: String = ""

func _init(body: Node3D) -> void:
	_body = body

func _ready() -> void:
	# Generate + load the procedural streams. Doing this in _ready (vs
	# _init) keeps the file IO off the constructor path.
	_ensure_generated()
	_setup_guest_steps()
	_breath_stream = load(BREATH_PATH) if ResourceLoader.exists(BREATH_PATH) else null
	_thump_stream = load(THUMP_PATH) if ResourceLoader.exists(THUMP_PATH) else null
	_weep_stream = load(WEEP_PATH) if ResourceLoader.exists(WEEP_PATH) else null
	_door_jiggle_stream = load(DOOR_JIGGLE_PATH) if ResourceLoader.exists(DOOR_JIGGLE_PATH) else null
	_recognize_stream = load(RECOGNIZE_PATH) if ResourceLoader.exists(RECOGNIZE_PATH) else null

## Per-frame tick — called by guest_ai._physics_process.
## Plays RecordedSFX 3D monster cues rate-limited so never two play at once.
func tick(delta: float, is_moving: bool, state_name: String) -> void:
	var player := Game.player
	if player == null or _body == null or not is_instance_valid(_body):
		return
	var dist: float = _body.global_position.distance_to(player.global_position)

	# State-transition cues: chase start & losing sight
	if state_name != _prev_state:
		if state_name == "CHASE":
			_play_monster_cue("monster_chase_scream", 10.0, -4.0, true)
		elif _prev_state == "CHASE" and (state_name == "SEARCH" or state_name == "PATROL"):
			_play_monster_cue("monster_lose_hiss", 7.0, -7.0, true)
		_prev_state = state_name

	# Breathing / search cues (strictly non-overlapping + per-cue cooldown)
	_breath_timer += delta
	if _breath_timer >= _breath_next and state_name != "CHASE" and state_name != "ENCOUNTER":
		_breath_timer = 0.0
		_breath_next = randf_range(breath_min_interval, breath_max_interval)
		if state_name == "SEARCH":
			if dist <= 9.0:
				var k_cb: float = clampf(1.0 - (dist / 9.0), 0.0, 1.0)
				_play_monster_cue("monster_click_breath", 5.0, lerpf(-20.0, -7.0, k_cb))
			elif dist <= 16.0:
				var k_sg: float = clampf(1.0 - (dist / 16.0), 0.0, 1.0)
				_play_monster_cue("monster_search_growl", 8.0, lerpf(-22.0, -9.0, k_sg))
		elif dist <= breath_distance:
			var k_ib: float = clampf(1.0 - (dist / breath_distance), 0.0, 1.0)
			_play_monster_cue("monster_idle_breath", 6.5, lerpf(-22.0, -8.0, k_ib))

	# Footsteps are stride-based (ActorFootsteps child on the guest body, see _setup_guest_steps).

	# DORMANT nearby search growl/weep replacement
	_weep_timer += delta
	if state_name == "DORMANT" and dist <= weep_distance and _weep_timer >= _weep_next:
		_weep_timer = 0.0
		_weep_next = randf_range(weep_min_interval, weep_max_interval)
		_play_weep(dist)

	# Search growl / ambient monster presence when searching further away
	_vocal_timer += delta
	if _vocal_timer >= _vocal_next and dist <= vocal_distance \
			and state_name != "CHASE" and state_name != "DORMANT" \
			and state_name != "ENCOUNTER":
		_vocal_timer = 0.0
		_vocal_next = randf_range(vocal_min_interval, vocal_max_interval)
		if state_name == "SEARCH":
			var k_vg: float = clampf(1.0 - (dist / vocal_distance), 0.0, 1.0)
			_play_monster_cue("monster_search_growl", 8.0, lerpf(vocal_min_volume_db, vocal_max_volume_db, k_vg))
		elif not _is_monster_playing():
			_play_ambient_vocalization(dist)

# --- Public triggers (called from guest_ai at meaningful moments) ---------------

## The Guest just spotted the player; plays monster_spot rate-limited.
func try_recognize() -> void:
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	if (now - _last_recognize_time) < recognize_los_gap:
		return
	_last_recognize_time = now
	_play_monster_cue("monster_spot", 8.0, -3.0, true)

## Guest is trying a closed door. Fires recorded handle rattle.
func play_door_jiggle(door_position: Vector3) -> void:
	var sfx: AudioStream = RecordedSFX.stream("handle_rattle")
	if sfx != null:
		Audio.play_sfx_3d(sfx, door_position, -6.0, randf_range(0.95, 1.05))
	elif _door_jiggle_stream != null:
		Audio.play_sfx(_door_jiggle_stream, -6.0)
	Audio.play_creak(door_position)

## Public reset for new run.
func reset_run() -> void:
	_breath_timer = 0.0
	_thump_timer = 0.0
	_weep_timer = 0.0
	_vocal_timer = 0.0
	_vocal_next = randf_range(vocal_min_interval, vocal_max_interval)
	_last_recognize_time = -10000.0
	_prev_state = ""
	_cue_last_ms.clear()
	if is_instance_valid(_monster_player):
		_monster_player.stop()
	_monster_player = null

## Pin a specific ambient vocalization id (used by Guest variant assignment).
## Empty string clears the pin and falls back to random selection.
func set_vocal_id(id: String) -> void:
	_pinned_vocal_id = id

## Read the currently pinned vocalization id (for save / debug).
func get_vocal_id() -> String:
	return _pinned_vocal_id

# --- Internal playback --------------------------------------------------------

func _is_monster_playing() -> bool:
	return _monster_player != null and is_instance_valid(_monster_player) and _monster_player.playing

func _play_monster_cue(cue_id: String, min_gap_s: float, db: float, interrupt: bool = false) -> void:
	if _body == null or not is_instance_valid(_body) or not _body.is_inside_tree():
		return
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_cue_last_ms.get(cue_id, -1000000))
	if (now_ms - prev_ms) < int(min_gap_s * 1000.0):
		return
	if _is_monster_playing():
		if not interrupt:
			return
		_monster_player.stop()
	_cue_last_ms[cue_id] = now_ms
	# Guest barks sit on GuestSFX: the -4 dB dialogue SFX duck never touches them.
	_monster_player = RecordedSFX.play_at(_body, cue_id, db, "GuestSFX")
	if _monster_player != null and OS.is_debug_build():
		print("[MonsterSFX] cue=%s db=%.1f state=%s" % [cue_id, db, _prev_state])

func _play_breath(dist: float) -> void:
	var k: float = clampf(1.0 - (dist / breath_distance), 0.0, 1.0)
	_play_monster_cue("monster_idle_breath", 6.5, lerpf(-22.0, -8.0, k))

## Stride-based Guest steps (P1-09): a separate ActorFootsteps player on the GuestSFX bus,
## so they are never drawn from the player's footstep pool and skip the dialogue SFX duck.
func _setup_guest_steps() -> void:
	if _body == null or not is_instance_valid(_body):
		return
	if _body.get_node_or_null("GuestFootsteps") != null:
		return
	_add_guest_steps.call_deferred()  # deferred: _ready may run while the body is still setting up

## Runs deferred, so it re-checks the body: captive_chapter / story_quest_director may have attached a plain
## ActorFootsteps in the meantime. Adopt that player onto GuestSFX rather than adding a second one (double steps).
func _add_guest_steps() -> void:
	if _body == null or not is_instance_valid(_body):
		return
	if _body.get_node_or_null("GuestFootsteps") != null:
		return
	var existing = _body.get_node_or_null("ActorFootsteps")
	if existing != null and existing.has_method("configure_guest"):
		existing.configure_guest(&"GuestSFX", 0.9, -10.0)
		return
	var steps = ActorFootstepsScript.new()  # untyped: guest_mode/bus_name/stride/volume_db are ActorFootsteps members
	steps.name = "GuestFootsteps"
	steps.guest_mode = true
	steps.bus_name = &"GuestSFX"
	steps.stride = 0.9
	steps.volume_db = -10.0
	_body.add_child(steps)

func _play_weep(dist: float) -> void:
	var k: float = clampf(1.0 - (dist / weep_distance), 0.0, 1.0)
	_play_monster_cue("monster_idle_breath", 8.0, lerpf(-24.0, -14.0, k))

## Pick one of the 25 procedural hum variants at random and play it at the
## Guest's current position. Volume scales with distance.
func _play_ambient_vocalization(dist: float) -> void:
	if VOCAL_IDS.is_empty():
		return
	# Variant-pinned id wins (set by Guest variant assignment).
	var id: String = _pinned_vocal_id if _pinned_vocal_id != "" else VOCAL_IDS[randi() % VOCAL_IDS.size()]
	var k: float = clampf(1.0 - (dist / vocal_distance), 0.0, 1.0)
	var vol: float = lerpf(vocal_min_volume_db, vocal_max_volume_db, k)
	Audio.play_guest_vocalization(id, _body.global_position, vol)

# ------------------------------------------------------------------------------
# Procedural WAV generation (one-time, on disk in res://assets/audio/)
# ------------------------------------------------------------------------------

func _ensure_generated() -> void:
	# All five aliases are packaged recordings.
	return


func _ensure_wav(path: String, gen: Callable) -> void:
	if not (OS.has_feature("editor") and Engine.is_editor_hint()):
		return
	if not ResourceLoader.exists(path):
		var dir_path := path.get_base_dir()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
		gen.call(path)

func _save_wav(path: String, sr: int, data: PackedByteArray) -> void:
	if not (OS.has_feature("editor") and Engine.is_editor_hint()):
		return
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = sr
	a.data = data
	ResourceSaver.save(a, path)

## Filtered noise burst 0.2s — breathing
func _gen_breath(path: String) -> void:
	if not (OS.has_feature("editor") and Engine.is_editor_hint()):
		return
	var sr := 22050
	var dur := 0.2
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev_lp: float = 0.0
	for i in range(n):
		var t := float(i) / sr
		# Attack 20ms, decay 180ms
		var env: float = (t / 0.02) if t < 0.02 else exp(-(t - 0.02) * 8.0)
		var wn: float = randf() * 2.0 - 1.0
		# 1-pole LP to take the edge off (breath, not hiss)
		prev_lp = prev_lp + 0.08 * (wn - prev_lp)
		var s: float = prev_lp * 0.45 * env
		# Tiny low-frequency breath rumble
		s += sin(t * 130.0 * TAU) * 0.08 * env
		var v: int = int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## Low sine 80Hz with quick decay — footstep thump
func _gen_thump(path: String) -> void:
	if not (OS.has_feature("editor") and Engine.is_editor_hint()):
		return
	var sr := 22050
	var dur := 0.18
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		var env: float = exp(-t * 22.0)
		var s: float = sin(t * 80.0 * TAU) * 0.7 * env
		# Touch of noise for "weight"
		s += (randf() * 2.0 - 1.0) * 0.15 * env
		var v: int = int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## 220Hz sine + vibrato, 1s — muffled weeping
func _gen_weep(path: String) -> void:
	if not (OS.has_feature("editor") and Engine.is_editor_hint()):
		return
	var sr := 22050
	var dur := 1.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		# Three little "breaths" inside the weep to feel human
		var breath_lfo: float = 0.5 + 0.5 * sin(t * 2.5 * TAU)
		var env: float = exp(-t * 1.4) * (0.4 + 0.6 * breath_lfo)
		var vibrato: float = sin(t * 5.5 * TAU) * 8.0
		var freq: float = 220.0 + vibrato
		var phase: float = t * freq * TAU
		var s: float = sin(phase) * 0.4 * env
		# Octave-down sob
		s += sin(phase * 0.5) * 0.12 * env
		var v: int = int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## Three short metallic clicks 0.05s apart — doorknob jiggle
func _gen_door_jiggle(path: String) -> void:
	if not (OS.has_feature("editor") and Engine.is_editor_hint()):
		return
	var sr := 22050
	var dur := 0.5
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	# Click offsets: 0.05, 0.13, 0.21
	var click_offsets: Array = [0.05, 0.13, 0.21]
	for i in range(n):
		var t := float(i) / sr
		var s: float = 0.0
		for off in click_offsets:
			var dt: float = t - off
			if dt >= 0.0 and dt < 0.04:
				# Sharp metallic click — 2.4kHz sine with very fast decay
				var cenv: float = exp(-dt * 80.0)
				s += sin(dt * 2400.0 * TAU) * 0.5 * cenv
				s += (randf() * 2.0 - 1.0) * 0.15 * cenv
		var v: int = int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)

## 180Hz sine, 0.4s gentle attack — recognition "oh"
func _gen_recognize(path: String) -> void:
	if not (OS.has_feature("editor") and Engine.is_editor_hint()):
		return
	var sr := 22050
	var dur := 0.4
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / sr
		# Slow attack ~80ms, gentle decay
		var attack: float = clampf(t / 0.08, 0.0, 1.0)
		var env: float = attack * exp(-t * 3.0)
		var s: float = sin(t * 180.0 * TAU) * 0.5 * env
		# A breath of vibrato so it feels like a real "oh"
		s += sin(t * 360.0 * TAU) * 0.12 * env
		var v: int = int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	_save_wav(path, sr, data)
