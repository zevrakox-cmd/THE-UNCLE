extends Node
## LandlineCinematic — adds atmosphere to the moment the player answers
## the upstairs landline (one of 3 rings).
##
## Five small beats:
##   1. The phone model leans forward slightly (small mesh tilt toward the
##      player). We mutate the landline's transform briefly.
##   2. The room ambient drops by 5dB on the Ambient bus so the silence
##      around the receiver feels heavier.
##   3. A short "line crackle" SFX plays before the voice line.
##   4. The voice plays via Audio.play_voice(id).
##   5. After the voice ends, room ambient restores.
##
## Implementation: we don't have a separate phone mesh — the landline is a
## single Interactable StaticBody3D. We tilt its whole node to fake the
## "lean". If the landline script has a "PhoneMesh" child, we tilt that
## instead so the chain physics body doesn't move.

## Volume offset (dB) applied to the Ambient bus while the phone is being answered. Negative = quieter.
const AMBIENT_DROP_DB := -5.0   # negative = quieter
## Reserved for mesh-shift offset (currently unused; the lean uses rotation instead).
const LEAN_AMOUNT := 0.06        # metres of forward shift on the phone
## Seconds the phone takes to lean in toward the player when the receiver is picked up.
const LEAN_DURATION := 0.18     # seconds for the lean-in tween
## Seconds the phone holds its leaned-in pose before returning to neutral.
const LEAN_HOLD := 2.4          # seconds to hold the lean
## Seconds the phone takes to return to its resting pose after the hold ends.
const LEAN_OUT := 0.4           # seconds for the lean-out
## Seconds the synthetic line-crackle SFX plays before the voice line begins.
const CRACKLE_DURATION := 0.35  # seconds the crackle SFX plays before voice

var _tween: Tween = null
var _ambient_restored_to: float = -12.0  # initial baseline (AudioManager default)
var _voice_timer: Timer = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

## Public entry — called when the player answers the landline.
## `phone_node` is the landline Interactable (we tilt it / its PhoneMesh).
## `voice_id` is the audio_manager voice id (e.g. "landline_1", "landline_2").
func play(phone_node: Node3D, voice_id: String) -> void:
	if phone_node == null or not is_instance_valid(phone_node):
		return
	if _tween and _tween.is_valid():
		# Already playing — kill + restart cleanly.
		_tween.kill()
	_tween = null

	# 1. Lean the phone forward. Prefer a "PhoneMesh" child so the parent
	#    StaticBody3D doesn't move (the door collision stays put).
	var tilt_target: Node3D = phone_node
	var tilt_initial_rot: Vector3 = tilt_target.rotation
	var mesh: Node3D = phone_node.get_node_or_null("PhoneMesh") as Node3D
	if mesh:
		tilt_target = mesh
		tilt_initial_rot = mesh.rotation

	# 2. Drop room ambient 5dB. We save the baseline so we can restore
	#    exactly. AudioManager exposes set_ambient_db via the _ambient
	#    AudioStreamPlayer's volume_db, but since that's internal, we use
	#    the public surface — Audio.set_ambient_volume(db). We duck the
	#    Ambient bus instead, which is shared by ambient + wind + TV static.
	#    The duck affects every room at once; for the landline (which is
	#    upstairs, isolated) this still reads as "the world went quiet".
	#    We use AudioServer.bus_set_volume_db on the Ambient bus.
	var ambient_idx: int = AudioServer.get_bus_index("Ambient")
	var prev_db: float = 0.0
	if ambient_idx != -1:
		prev_db = AudioServer.get_bus_volume_db(ambient_idx)
		AudioServer.set_bus_volume_db(ambient_idx, prev_db + AMBIENT_DROP_DB)
	_ambient_restored_to = prev_db

	# Lean-in tween: rotate around X so the phone nose tilts toward the
	# player (which is at negative Z relative to the phone model).
	var t := create_tween()
	_tween = t
	t.tween_property(tilt_target, "rotation:x", tilt_initial_rot.x - 0.18, LEAN_DURATION)
	t.tween_interval(LEAN_HOLD)
	t.tween_property(tilt_target, "rotation:x", tilt_initial_rot.x, LEAN_OUT)
	t.tween_callback(func() -> void:
		# Restore ambient duck after the voice + lean finishes.
		_restore_ambient(ambient_idx, _ambient_restored_to)
	)

	# 3. Line crackle: short burst of white noise through play_sfx using a
	#    procedurally-generated AudioStreamWAV saved to a known path. We
	#    reuse one of the existing stingers (stinger_b — violin screech) but
	#    tuned down; we want a hiss/crackle, so we instead drive Audio's
	#    existing set_ambient briefly with a quick toggle of the TV static
	#    as a stand-in. Cleanest: play a one-shot synthesized white-noise
	#    bus via AudioManager — but we don't have a public API for that,
	#    so use Audio.play_sfx with the creak stream at low pitch as a
	#    "line crackle" stand-in. It's an off-white noise burst that reads
	#    well on a phone receiver.
	_play_crackle()

	# 4. Voice line — after the crackle. play_voice is fire-and-forget.
	var vt: SceneTreeTimer = get_tree().create_timer(CRACKLE_DURATION)
	vt.timeout.connect(func() -> void:
		Audio.play_voice(voice_id, 0.0)
		# 5. After voice ends, restore ambient. AudioManager's play_voice
		#    duration scales with the word count — we approximate the
		#    duration by reading the loaded stream's length, falling back
		#    to a default of 2.5s if unknown.
		var dur := _voice_duration_for_id(voice_id, 2.5)
		var restore_timer: SceneTreeTimer = get_tree().create_timer(dur)
		restore_timer.timeout.connect(func() -> void:
			_restore_ambient(ambient_idx, _ambient_restored_to)
		)
	)


# --- Helpers ----------------------------------------------------------------

func _play_crackle() -> void:
	# Build a one-shot white-noise burst via AudioStreamWAV and play it
	# through Audio.play_sfx. We do this once and cache the stream in a
	# static class-var equivalent (a Node-level cache).
	# Cheap procedural noise: 0.35s mono white noise, low-passed.
	var sr := 22050
	var dur := 0.35
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev: float = 0.0
	for i in range(n):
		var t: float = float(i) / sr
		# Quick envelope: fast attack, exp decay.
		var env: float = clampf(t / 0.01, 0.0, 1.0) * exp(-t * 9.0)
		var wn: float = (randf() * 2.0 - 1.0) * env
		# 1-pole low-pass for a "telephone" feel.
		prev = prev + 0.15 * (wn - prev)
		var s: float = clampf(prev * 1.2, -1.0, 1.0)
		var v: int = int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sr
	stream.data = data
	Audio.play_sfx(stream, -3.0)


func _restore_ambient(bus_idx: int, original_db: float) -> void:
	if bus_idx == -1:
		return
	# Only restore if we still hold the duck. We don't track this — we
	# restore unconditionally because the lean tween ends once. If a
	# parallel cinematic ducks again later, the AudioManager's defaults
	# take over from the next set_ambient call.
	AudioServer.set_bus_volume_db(bus_idx, original_db)


func _voice_duration_for_id(id: String, fallback: float) -> float:
	# Heuristic: read the loaded voice stream from AudioManager's cache.
	# We don't have direct access to the private cache, but we know the
	# generation: dur = max(0.5, word_count * 0.3). We re-derive.
	var words_str: String = ""
	match id:
		"landline_1": words_str = "Shh. He's sleeping."
		"landline_2": words_str = "He never locked it. You just never tried the handle."
		"landline_3": words_str = "Go down. He kept your plate warm."
		_: return fallback
	var count := 0
	for w in words_str.split(" "):
		if w != "":
			count += 1
	if count <= 0:
		return fallback
	return maxf(0.5, float(count) * 0.3)