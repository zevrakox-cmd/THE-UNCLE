extends Node
## THE UNCLE — Analytics Export to Discord webhook
##
## Reads the locally-persisted analytics produced by `analytics.gd`, wraps
## it in the v1 community schema (see docs/COMMUNITY.md), and POSTs it to
## the player's configured Discord webhook URL.
##
## We do *not* spawn our own bot — the player owns the webhook. This script
## only assembles the JSON payload and POSTs it via HTTPRequest.
##
## Privacy:
##   - No real names, IPs, telemetry beyond the documented schema.
##   - Per-install anonymous id only (see community_settings.gd).
##   - Disabled entirely if the master switch is off OR the webhook URL
##     is empty.

const SCHEMA := "the-uncle/analytics/1"

# Refs (assigned on attach).
var _community: Node = null
var _analytics: Node = null
var _http: HTTPRequest = null

# Rate-limit bookkeeping (one POST every 5 minutes).
var _last_export_ms: int = 0
const RATE_LIMIT_MS := 5 * 60 * 1000

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http = HTTPRequest.new()
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)

## Attach the community-settings + analytics nodes. Called from
## Game._ready() after both have been parented to Game.
func attach(community: Node, analytics: Node) -> void:
	_community = community
	_analytics = analytics

## Returns true if the export button should be visible in the menu.
func is_export_available() -> bool:
	if _community == null or _analytics == null:
		return false
	if not _community.can_post_to_discord():
		return false
	if not _analytics.has_method("has_recent_data"):
		return false
	return _analytics.has_recent_data()

## Build the JSON payload and POST it to the configured webhook.
## Returns false if rate-limited, the webhook is missing, no data is
## available, or the request failed to start.
func export_now() -> bool:
	if not is_export_available():
		return false
	var now_ms := Time.get_ticks_msec()
	if _last_export_ms > 0 and (now_ms - _last_export_ms) < RATE_LIMIT_MS:
		push_warning("[AnalyticsExport] rate-limited (last export %d ms ago)" % (now_ms - _last_export_ms))
		return false
	var payload := build_payload()
	var body := JSON.stringify(payload, "  ")
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"User-Agent: TheUncle/1.0 (+community-export)",
	])
	var err := _http.request(_community.discord_webhook_url, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		push_warning("[AnalyticsExport] HTTPRequest failed to start: %s" % err)
		return false
	_last_export_ms = now_ms
	return true

## Build the analytics dict. Wraps the existing analytics.gd's
## export_to_dict() output under the v1 community schema.
func build_payload() -> Dictionary:
	var inner: Dictionary = {}
	if _analytics and _analytics.has_method("export_to_dict"):
		inner = _analytics.export_to_dict()
	var payload := {
		"schema": SCHEMA,
		"version": _get_game_version(),
		"build": _get_build_tag(),
		"player_id": _get_player_id(),
		"opted_in": _opted_in(),
		"sessions": inner.get("sessions", []),
		"settings": _build_settings(),
	}
	return payload

func _on_request_completed(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		push_warning("[AnalyticsExport] transport failed: result=%d" % result)
		return
	if code < 200 or code >= 300:
		push_warning("[AnalyticsExport] webhook responded %d" % code)
		return
	print("[AnalyticsExport] delivered (%d)" % code)

# --- Field builders -------------------------------------------------------
func _get_game_version() -> String:
	var vp := "res://version.txt"
	if FileAccess.file_exists(vp):
		var f := FileAccess.open(vp, FileAccess.READ)
		if f != null:
			var v := f.get_as_text().strip_edges()
			f.close()
			if v != "":
				return v
	return "1.0.0"

func _get_build_tag() -> String:
	if Engine.is_editor_hint():
		return "dev"
	return "release"

func _get_player_id() -> String:
	if _community == null:
		return "anon-unknown"
	return _community.player_id

func _opted_in() -> bool:
	if _analytics and _analytics.has_method("is_opted_in"):
		return _analytics.is_opted_in()
	return false

func _build_settings() -> Dictionary:
	var s := {
		"locale": "en",
		"accessibility_flags": [],
	}
	if A11y:
		s.locale = A11y.locale if "locale" in A11y else "en"
		var flags: Array = []
		if "reduce_motion" in A11y and A11y.reduce_motion:
			flags.append("reduce_motion")
		if "high_contrast_prompts" in A11y and A11y.high_contrast_prompts:
			flags.append("high_contrast_prompts")
		if "color_blind_mode" in A11y and A11y.color_blind_mode != 0:
			flags.append("color_blind_mode")
		s.accessibility_flags = flags
	return s