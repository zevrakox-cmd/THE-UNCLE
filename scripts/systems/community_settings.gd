extends Node
## THE UNCLE — Community Settings
##
## Persistent community-layer settings: Discord webhook URL, analytics
## opt-in flag, and the per-install anonymous player id.
##
## Lives at `user://community.cfg` so it is kept separate from the
## accessibility / gameplay settings (`user://settings.cfg`) — players
## who tweak one set shouldn't accidentally trigger a write of the other.
##
## Not an autoload: Game owns one instance and parents it to itself, just
## like Challenge and Leaderboard. Access from elsewhere via
## `Game.get_community_settings()`.

const SAVE_PATH := "user://community.cfg"
const ID_PATH := "user://analytics_id.cfg"

# --- Public state ----------------------------------------------------------
## Empty string = webhook not configured. The Export-to-Discord menu item
## hides itself when this is empty.
var discord_webhook_url: String = ""
## Master switch for any outbound analytics call. Default true so we don't
## surprise anyone who later sets the webhook — but we only ever POST if
## the webhook is configured.
var analytics_enabled: bool = true
## Per-install anonymous id. Generated once and persisted.
var player_id: String = ""

signal settings_changed

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	_ensure_player_id()

func load_settings() -> void:
	var cf := ConfigFile.new()
	var err := cf.load(SAVE_PATH)
	if err != OK:
		return
	discord_webhook_url = String(cf.get_value("community", "discord_webhook_url", ""))
	analytics_enabled = bool(cf.get_value("community", "analytics_enabled", true))

func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("community", "discord_webhook_url", discord_webhook_url)
	cf.set_value("community", "analytics_enabled", analytics_enabled)
	var err := cf.save(SAVE_PATH)
	if err != OK:
		push_warning("[CommunitySettings] save failed: %s" % err)
	settings_changed.emit()

## True when a POST should be attempted. Both the master switch AND a
## configured URL are required.
func can_post_to_discord() -> bool:
	return analytics_enabled and discord_webhook_url.strip_edges() != ""

## Set the webhook URL. Empty string clears it. Triggers a save.
func set_discord_webhook_url(url: String) -> void:
	discord_webhook_url = url.strip_edges()
	save_settings()

## Generate (or load) a per-install anonymous UUID. Never contains anything
## identifying the player; it's just a stable correlation key across runs.
func _ensure_player_id() -> void:
	if player_id != "":
		return
	# Try to load the existing one first so reinstalls keep the same id.
	var cf := ConfigFile.new()
	if cf.load(ID_PATH) == OK:
		var existing: String = String(cf.get_value("id", "value", ""))
		if existing != "":
			player_id = existing
			return
	# Fresh install — generate one.
	player_id = "anon-%s" % _random_token()
	cf.set_value("id", "value", player_id)
	cf.save(ID_PATH)

## 16 hex chars. Not cryptographically secure — we don't need it to be.
func _random_token() -> String:
	var hex := "0123456789abcdef"
	var out := ""
	for i in range(16):
		out += hex[randi() % hex.length()]
	return out