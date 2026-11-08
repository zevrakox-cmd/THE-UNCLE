extends Node
## ClipUpload — uploads a player-authored clip to a fake "social media".
##
## The upload is staged locally first (the game has no real network calls —
## privacy + certification rules forbid silently phoning home). The
## "platform" is purely a deterministic local mock so the player still gets
## the dopamine of "posted to TheUncleBook" while we stay offline.
##
## Each upload generates a unique post id (FNV-1a of timestamp + caption),
## stores a record under user://uploads/posts.json, and creates a per-post
## directory with a sidecar metadata file the REPLAY viewer can later
## re-open. Posts have a fake like-count that ramps up over the first
## hour so it feels alive.
##
## Public API:
##   upload(caption: String, clip_kind: String, source_path: String = "",
##          duration_s: float = 30.0) -> Dictionary
##       Returns the post descriptor:
##       {
##         "post_id": String,
##         "caption": String,
##         "clip_kind": String,           # "highlight" / "scare" / "ending"
##         "source_path": String,         # user:// path of source file
##         "duration_s": float,
##         "posted_at": String,             # ISO timestamp
##         "posted_at_unix": int,
##         "likes": int,                   # initial like count
##         "comments": Array[Dictionary],  # canned replies
##         "url": String                   # fake deep-link "uncle://post/<id>"
##       }
##   list_posts() -> Array[Dictionary]
##       Returns all posts on the fake social, newest first.
##   refresh_likes() -> void
##       Recomputes like counts so the visible count keeps ticking up
##       during the first hour after posting.
##
## Signals:
##   upload_started(post_id: String)
##   upload_completed(post: Dictionary)
##   upload_failed(post_id: String, reason: String)

const ReplayLog = preload("res://scripts/systems/replay_log.gd")

const UPLOAD_DIR: String = "user://uploads"
const POSTS_FILE: String = "user://uploads/posts.json"
const MAX_CAPTION_LENGTH: int = 240
const MAX_COMMENT_LENGTH: int = 140
const CANNED_COMMENTERS: PackedStringArray = [
	"scared_yet",
	"lurker_23",
	"dinner_set_for_two",
	"front_door_chain",
	"watch_the_slats",
	"typewriter_ghost",
	"tape_collector",
	"closet_stalker",
	"midnight_visitor",
	"foyer_fan",
]
const CANNED_REPLIES: PackedStringArray = [
	"NOOOOPE",
	"I lasted 12 minutes",
	"the chair AGAIN?",
	"how did you get Tape 5",
	"this house needs an exorcism",
	"playtest note: door creak at 0:18",
	"gorgeous VHS grain",
	"f in chat",
	"share the seed",
	"sleep with the lights on",
]

signal upload_started(post_id: String)
signal upload_completed(post: Dictionary)
signal upload_failed(post_id: String, reason: String)

func _ready() -> void:
	_ensure_upload_dir()

func _ensure_upload_dir() -> void:
	var abs_path := ProjectSettings.globalize_path(UPLOAD_DIR)
	if not DirAccess.dir_exists_absolute(abs_path):
		DirAccess.make_dir_recursive_absolute(abs_path)

# -----------------------------------------------------------------------------
# Upload
# -----------------------------------------------------------------------------

## Stage a new post. Validates inputs, generates a post id, persists the
## post record to disk, and emits upload_completed on success.
func upload(caption: String, clip_kind: String, source_path: String = "", duration_s: float = 30.0) -> Dictionary:
	upload_started.emit("")
	var safe_caption := caption.strip_edges()
	if safe_caption.length() > MAX_CAPTION_LENGTH:
		safe_caption = safe_caption.substr(0, MAX_CAPTION_LENGTH)
	var safe_kind := clip_kind.strip_edges().to_lower()
	if safe_kind == "":
		safe_kind = "highlight"
	var post_id := _generate_post_id(safe_caption, safe_kind, source_path)
	upload_started.emit(post_id)
	var abs_source := ProjectSettings.globalize_path(source_path) if source_path != "" else ""
	if source_path != "" and not FileAccess.file_exists(abs_source):
		var reason := "source file missing: %s" % source_path
		upload_failed.emit(post_id, reason)
		return {"post_id": post_id, "error": reason}
	var now_unix := int(Time.get_unix_time_from_system())
	var post := {
		"post_id": post_id,
		"caption": safe_caption,
		"clip_kind": safe_kind,
		"source_path": source_path,
		"duration_s": maxf(0.0, duration_s),
		"posted_at": Time.get_datetime_string_from_system(true),
		"posted_at_unix": now_unix,
		"likes": _initial_likes(now_unix, post_id),
		"comments": _build_canned_comments(post_id, now_unix),
		"url": "uncle://post/%s" % post_id,
	}
	_persist_post(post)
	_write_sidecar(post)
	upload_completed.emit(post)
	return post

## Returns all posts currently stored in the fake social, newest first.
func list_posts() -> Array:
	if not FileAccess.file_exists(ProjectSettings.globalize_path(POSTS_FILE)):
		return []
	var f := FileAccess.open(ProjectSettings.globalize_path(POSTS_FILE), FileAccess.READ)
	if f == null:
		return []
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_ARRAY:
		return []
	var out: Array = []
	for entry in parsed:
		if typeof(entry) == TYPE_DICTIONARY:
			out.append(entry)
	out.sort_custom(func(a, b) -> bool:
		var au := int((a as Dictionary).get("posted_at_unix", 0))
		var bu := int((b as Dictionary).get("posted_at_unix", 0))
		return au > bu)
	return out

## Re-walks all stored posts and updates the like counts based on the
## current time so the front of the social stays visually alive.
func refresh_likes() -> void:
	if not FileAccess.file_exists(ProjectSettings.globalize_path(POSTS_FILE)):
		return
	var posts := list_posts()
	var now_unix := int(Time.get_unix_time_from_system())
	var changed := false
	for p in posts:
		var post: Dictionary = p
		var computed := _likes_at(post, now_unix)
		if int(post.get("likes", 0)) != computed:
			post["likes"] = computed
			changed = true
	if changed:
		_persist_all(posts)

# -----------------------------------------------------------------------------
# Helpers
# -----------------------------------------------------------------------------

func _persist_post(post: Dictionary) -> void:
	var all_posts := list_posts()
	all_posts.append(post)
	_persist_all(all_posts)

func _persist_all(posts: Array) -> void:
	_ensure_upload_dir()
	var f := FileAccess.open(ProjectSettings.globalize_path(POSTS_FILE), FileAccess.WRITE)
	if f == null:
		push_warning("[ClipUpload] cannot write posts file")
		return
	f.store_string(JSON.stringify(posts, "\t"))
	f.close()

func _write_sidecar(post: Dictionary) -> void:
	var post_id: String = String(post.get("post_id", ""))
	if post_id == "":
		return
	var dir := "%s/%s" % [UPLOAD_DIR, post_id]
	var abs_dir := ProjectSettings.globalize_path(dir)
	if not DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.make_dir_recursive_absolute(abs_dir)
	var sidecar := "%s/meta.json" % dir
	var f := FileAccess.open(ProjectSettings.globalize_path(sidecar), FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(post, "  "))
	f.close()

## FNV-1a hash of the concatenated input. Deterministic so the same
## caption + clip_kind + source path always produces the same post id.
func _generate_post_id(caption: String, clip_kind: String, source_path: String) -> String:
	var key := "%s|%s|%s|%d" % [caption, clip_kind, source_path, Time.get_ticks_msec()]
	var hash := 0x811C9DC5
	for i in range(key.length()):
		var c := key.unicode_at(i)
		hash = (hash ^ c) & 0xFFFFFFFF
		hash = (hash * 0x01000193) & 0xFFFFFFFF
	return "post_%08x" % hash

## Initial like count: deterministic from post_id + posted_at_unix, then
## ramps up over the first hour via _likes_at() based on the current
## wall clock time.
func _initial_likes(posted_at_unix: int, post_id: String) -> int:
	return _likes_at({"posted_at_unix": posted_at_unix, "post_id": post_id}, posted_at_unix)

## Like count = base (8..64, hashed from post_id) + ramp
## (0..64 over the first hour after posting). Caps at 256.
func _likes_at(post: Dictionary, now_unix: int) -> int:
	var post_id: String = String(post.get("post_id", ""))
	var posted_unix := int(post.get("posted_at_unix", now_unix))
	var hash := 0
	for i in range(post_id.length()):
		hash = (hash ^ post_id.unicode_at(i)) & 0xFF
	var base := 8 + (hash % 57)
	var elapsed: int = maxi(0, now_unix - posted_unix)
	var ramp: float = 0.0
	if elapsed < 3600:
		ramp = float(elapsed) / 3600.0 * 64.0
	return mini(256, base + int(ramp))

## Builds the canned comments shown under a post. Picks 2..4 commenters
## from CANNED_COMMENTERS, pairs each with a reply drawn from
## CANNED_REPLIES. Order is deterministic for the same post_id.
func _build_canned_comments(post_id: String, posted_at_unix: int) -> Array:
	var seed := 0
	for i in range(post_id.length()):
		seed = (seed ^ post_id.unicode_at(i)) & 0xFFFF
	var count := 2 + (seed % 3)
	var out: Array = []
	var seen: Dictionary = {}
	for i in range(count):
		var c_idx := (seed + i * 7) % CANNED_COMMENTERS.size()
		var commenter: String = CANNED_COMMENTERS[c_idx]
		if seen.has(commenter):
			continue
		seen[commenter] = true
		var r_idx := (seed * 13 + i * 5) % CANNED_REPLIES.size()
		var reply: String = CANNED_REPLIES[r_idx]
		if reply.length() > MAX_COMMENT_LENGTH:
			reply = reply.substr(0, MAX_COMMENT_LENGTH)
		var c_unix := posted_at_unix + (i + 1) * 60
		out.append({
			"commenter": commenter,
			"reply": reply,
			"posted_at_unix": c_unix,
		})
	return out