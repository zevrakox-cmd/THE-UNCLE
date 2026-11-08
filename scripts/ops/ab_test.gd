extends Node

## A/B Test Config (live ops feature 2/5)
##
## Randomizes which *ending* the player is steered toward for "close-call"
## runs — the ones that would naturally end on Ending A (survivor) but could
## plausibly end on Ending B (loop) or Ending C (true ending). A live-ops
## bucket decides which path the player is *encouraged* to discover.
##
## Why split A/B off from ending_sequences.gd:
##   - ending_sequences is a *cinematic system*. A/B is a *live ops system*
##     that biases *player-facing probabilities* (loot drop, scare density,
##     the heuristic that promotes a near-miss run to a true ending). It
##     doesn't own any world-state.
##   - The buckets are sticky per install, persisted to disk, and readable
##     by the analytics export. This is exactly the kind of decision the
##     analytics team needs to slice.
##
## Three buckets for now ("A", "B", "C" — matching the three "soft" ending
## letters). Future ops can add more without touching gameplay code: just
## register a new bucket key and update POOL_BUCKETS.
##
## Access:
##   Game.get_ops_ab().get_bucket()            -> "A" | "B" | "C"
##   Game.get_ops_ab().get_ending_for(bucket)  -> ending letter
##   Game.get_ops_ab().roll_ending_hint(seed)  -> ending letter for a run

# --- Bucket definitions ----------------------------------------------------
## Each bucket maps a marketing decision to the ending letter it favours.
## The labels are what we ship to analytics. The letter is what the engine
## uses when queueing a "soft" run.
const POOL_BUCKETS := [
	{"bucket": "A", "ending": "A", "label": "control",     "weight": 1},
	{"bucket": "B", "ending": "B", "label": "loop_bias",   "weight": 1},
	{"bucket": "C", "ending": "C", "label": "true_bias",   "weight": 1},
]

## Where we persist the player's install-time bucket. Survives reboots.
const BUCKET_PATH := "user://ab_bucket.tres"

# --- Runtime state ----------------------------------------------------------
var _bucket: String = ""
var _assigned: bool = false

signal bucket_assigned(bucket: String, ending: String, label: String)

func _ready() -> void:
	# Assign on boot so subsequent calls don't re-roll.
	ensure_assigned()

## True if the player has been bucketed this install. False until
## ensure_assigned() runs (i.e. before _ready).
func is_assigned() -> bool:
	return _assigned

## Returns the player's current bucket ("A" / "B" / "C"). If not yet
## assigned, this forces an assignment first.
func get_bucket() -> String:
	ensure_assigned()
	return _bucket

## Returns the ending letter this bucket favours. A run that has to
## "soft-pick" an ending (no unambiguous gameplay trigger) will lean
## toward this letter.
func get_ending_for(bucket: String) -> String:
	for b in POOL_BUCKETS:
		if String(b.get("bucket", "")) == bucket:
			return String(b.get("ending", "A"))
	return "A"

## Sugar: bucket -> ending in one call.
func get_preferred_ending() -> String:
	return get_ending_for(get_bucket())

## Given a per-run seed (e.g. daily_seed or a fresh random int), pick an
## ending letter. The bucket biases but does not override unambiguous
## gameplay decisions — callers should only invoke this for the "soft
## pick" case (close-call survivor runs, daily mode completions).
##
## Algorithm: the bucket picks the default; the per-run seed has a 30%
## chance to flip to a non-default letter so the player still gets
## variety if they replay.
func roll_ending_hint(seed_val: int) -> String:
	ensure_assigned()
	var preferred := get_preferred_ending()
	# 70% bucket / 30% variance. Flip = pick a different letter.
	var flip: bool = (int(seed_val) % 100) < 30
	if not flip:
		return preferred
	for b in POOL_BUCKETS:
		if String(b.get("ending", "")) != preferred:
			return String(b.get("ending", "A"))
	return preferred

## Force a re-roll. Mostly useful for the "reset A/B cohort" button in the
## analytics debug panel — not normally called from gameplay.
func reassign() -> String:
	_assigned = false
	_bucket = ""
	_persist_bucket("")
	return ensure_assigned()

# --- Internals --------------------------------------------------------------
## Make sure the player has a bucket. Idempotent — calling on an
## already-assigned install is a no-op. Returns the bucket.
func ensure_assigned() -> String:
	if _assigned and _bucket != "":
		return _bucket
	var stored := _read_persisted_bucket()
	if stored != "" and _is_known_bucket(stored):
		_bucket = stored
		_assigned = true
		_emit_assigned(stored)
		return _bucket
	# Fresh install — pick uniformly at random across POOL_BUCKETS.
	var total_weight := 0
	for b in POOL_BUCKETS:
		total_weight += int(b.get("weight", 1))
	var pick := randi() % maxi(1, total_weight)
	var acc := 0
	for b in POOL_BUCKETS:
		acc += int(b.get("weight", 1))
		if pick < acc:
			_bucket = String(b.get("bucket", "A"))
			break
	if _bucket == "":
		_bucket = "A"
	_assigned = true
	_persist_bucket(_bucket)
	_emit_assigned(_bucket)
	return _bucket

func _is_known_bucket(b: String) -> bool:
	for entry in POOL_BUCKETS:
		if String(entry.get("bucket", "")) == b:
			return true
	return false

func _emit_assigned(b: String) -> void:
	for entry in POOL_BUCKETS:
		if String(entry.get("bucket", "")) == b:
			bucket_assigned.emit(b, String(entry.get("ending", "A")), String(entry.get("label", "")))
			return

func _read_persisted_bucket() -> String:
	if not ResourceLoader.exists(BUCKET_PATH):
		return ""
	var f := FileAccess.open(BUCKET_PATH, FileAccess.READ)
	if f == null:
		return ""
	var raw := f.get_as_text().strip_edges()
	f.close()
	return raw

func _persist_bucket(b: String) -> String:
	if b == "":
		return ""
	var f := FileAccess.open(BUCKET_PATH, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(b)
	f.close()
	return b
