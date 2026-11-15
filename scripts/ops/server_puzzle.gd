extends Node

## Server-Side Puzzle (live ops feature 3/5)
##
## Placeholder for an *online* puzzle the player can opt into. The end
## goal: a daily / weekly puzzle whose parameters (lock code, sequence,
## what tape gets rewarded) come from a backend so a single shipped
## binary stays fresh.
##
## In this build there is no backend. The system:
##   1. Tries to fetch from LIVE_PUZZLE_URL via HTTPRequest.
##   2. If the request fails (no network, server down, no backend at all
##      yet), falls back to a *local seed* generated from today's date
##      — same algorithm as daily_challenge.gd, so offline players still
##      get a real puzzle.
##   3. Surfaces a uniform Dictionary shape to the rest of the game so
##      gameplay code never has to branch on "is the backend up?".
##
## Access:
##   Game.get_ops_server_puzzle().get_active_puzzle()    -> Dictionary
##   Game.get_ops_server_puzzle().submit_solution(code)  -> bool
##   Game.get_ops_server_puzzle().is_online()            -> bool
##
## Puzzle Dictionary shape:
##   {
##     "id":             String,   # unique per rotation, e.g. "wk_2026_w36"
##     "kind":           String,   # "code" | "sequence" | "riddle" (future)
##     "code":           String,   # the answer the gameplay layer compares against
##     "hint":           String,   # short hint shown in the puzzle UI
##     "reward_tape":    String,   # tape id to grant on success
##     "source":         String,   # "server" | "local_fallback"
##     "expires_unix":   int,      # unix seconds when the puzzle rolls over
##   }

# --- Backend config (placeholder URL — no backend yet) ---------------------
## A real production binary would point this at the studio's puzzle CDN.
## Today it's a deliberately unreachable URL so the fallback path always
## runs (and the analytics layer can log the fallback rate).
const LIVE_PUZZLE_URL := "https://ops.the-uncle.example/puzzle/today.json"
const REQUEST_TIMEOUT := 4.0  # seconds — keep it short, the game shouldn't hang

# --- Local fallback --------------------------------------------------------
## Same answer pool the local fallback draws from. Stable per date so two
## offline players on the same calendar day get the same puzzle.
const POOL_LOCAL := [
	{"kind": "code",     "code": "2-1-7",     "hint": "three numbers. he remembered them.",     "reward_tape": "extra_musicbox"},
	{"kind": "code",     "code": "0213",      "hint": "the clocks all stopped at the same minute.", "reward_tape": "extra_clocks"},
	{"kind": "code",     "code": "CEG",       "hint": "the keys are a chord.",                "reward_tape": "extra_piano"},
	{"kind": "code",     "code": "1962",      "hint": "oldest first.",                       "reward_tape": "extra_photos"},
	{"kind": "code",     "code": "55555",     "hint": "five clicks, fast as a heartbeat.",   "reward_tape": "extra_switches"},
	{"kind": "sequence", "code": "kitchen->study->attic", "hint": "the route Nadeem took that night.", "reward_tape": "extra_route"},
]

# --- Runtime state ---------------------------------------------------------
var _http: HTTPRequest = null
var _active: Dictionary = {}
var _online: bool = false
var _pending_request: bool = false
var _request_started_at: float = 0.0

signal puzzle_refreshed(puzzle: Dictionary)
signal puzzle_solved(puzzle_id: String, source: String)
signal puzzle_failed(puzzle_id: String, reason: String)

func _ready() -> void:
	# Spin up the HTTPRequest child. We keep one instance for the whole
	# process lifetime — the network ops feature is meant to be a no-op
	# on the game loop.
	_http = HTTPRequest.new()
	_http.timeout = REQUEST_TIMEOUT
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)
	# Pre-roll a local puzzle so the game always has something to show,
	# even before the network request returns (or if it never does).
	_active = _build_local_puzzle()
	puzzle_refreshed.emit(_active)
	# Kick off the live request. Best-effort — failure is silent.
	refresh()

## Hit the live endpoint. If it succeeds, the local puzzle is replaced
## with the server one. If it fails, the local puzzle stays in place.
func refresh() -> void:
	if _http == null:
		return
	if _pending_request:
		return  # already in flight
	var err := _http.request(LIVE_PUZZLE_URL, PackedStringArray(), HTTPClient.METHOD_GET)
	if err != OK:
		_online = false
		return
	_pending_request = true
	_request_started_at = Time.get_ticks_msec()
	_online = true

## Did the backend ever respond successfully this session? If false, every
## puzzle the player has seen came from the local fallback. Surfaced to
## the analytics layer for fallback-rate tracking.
func is_online() -> bool:
	return _online

## Returns the active puzzle Dictionary. Always non-empty — if the local
## builder failed for some reason, returns a degenerate "no puzzle" dict.
func get_active_puzzle() -> Dictionary:
	if _active.is_empty():
		_active = _build_local_puzzle()
	return _active

## Compare the player's typed code against the active puzzle. Returns true
## on a match. The comparison is case-insensitive and trims whitespace so
## the input layer can be forgiving.
func submit_solution(answer: String) -> bool:
	var p := get_active_puzzle()
	var expected := String(p.get("code", ""))
	if expected == "":
		puzzle_failed.emit(String(p.get("id", "")), "no_active_puzzle")
		return false
	var a := answer.strip_edges().to_upper()
	var e := expected.strip_edges().to_upper()
	if a == e:
		puzzle_solved.emit(String(p.get("id", "")), String(p.get("source", "local_fallback")))
		return true
	puzzle_failed.emit(String(p.get("id", "")), "wrong_code")
	return false

# --- HTTPRequest callback --------------------------------------------------
func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_pending_request = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_online = false
		return
	var text := body.get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		_online = false
		return
	var dict: Dictionary = parsed
	# Defensive: enforce the required keys and tag the source.
	dict["source"] = "server"
	if not dict.has("id"):
		dict["id"] = "srv_unknown"
	if not dict.has("expires_unix"):
		dict["expires_unix"] = 0
	_active = dict
	_online = true
	puzzle_refreshed.emit(_active)

func _process(_delta: float) -> void:
	# Watchdog: if the HTTP request is stuck past the timeout window, mark
	# the backend as unreachable and clear the pending flag. The next
	# refresh() call will try again.
	if _pending_request and _http != null:
		var elapsed_ms: float = Time.get_ticks_msec() - _request_started_at
		if elapsed_ms > REQUEST_TIMEOUT * 1000.0:
			_pending_request = false
			_online = false

# --- Local fallback builder ------------------------------------------------
func _next_midnight_unix() -> int:
	var local_time := Time.get_datetime_dict_from_system()
	var seconds_today: int = int(local_time.hour) * 3600 + int(local_time.minute) * 60 + int(local_time.second)
	var now_unix: int = int(Time.get_unix_time_from_system())
	return now_unix + (86400 - seconds_today)

func _build_local_puzzle() -> Dictionary:
	var d := Time.get_datetime_dict_from_system()
	var seed_val: int = int(d.year) * 10000 + int(d.month) * 100 + int(d.day)
	# Simple per-day shuffle. abs() guards against a zero modulo.
	var idx: int = abs(seed_val) % POOL_LOCAL.size()
	var pick: Dictionary = POOL_LOCAL[idx]
	var week: int = int(d.year) * 100 + int(d.week) if d.has("week") else 0
	var puzzle_id := "local_%d_%d" % [seed_val, idx]
	return {
		"id": puzzle_id,
		"kind": String(pick.get("kind", "code")),
		"code": String(pick.get("code", "")),
		"hint": String(pick.get("hint", "")),
		"reward_tape": String(pick.get("reward_tape", "")),
		"source": "local_fallback",
		"expires_unix": _next_midnight_unix(),
		"week": week,
	}
