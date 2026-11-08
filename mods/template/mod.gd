extends Node
## THE UNCLE — Sample Mod
##
## This is the entry point for a mod. The mod loader (see
## scripts/systems/mod_loader.gd) instantiates this script and adds the
## resulting node as a child of root with PROCESS_MODE_ALWAYS so it survives
## pauses and survives the main-menu ↔ house transition.
##
## Lifecycle:
##   1. The loader reads mod_config.cfg in this folder.
##   2. It loads this script and calls _mod_init() (override as needed).
##   3. The loader adds the node to root; standard _ready() runs.
##   4. The loader calls _mod_ready() (override as needed).
##
## Hooking into the game:
##   All Game signals are exposed on the `Game` autoload. Just connect
##   to whatever you care about:
##
##       Game.tape_found.connect(_on_tape_found)
##       Game.player_caught.connect(_on_caught)
##       Game.night_phase_changed.connect(_on_phase)
##
## Registering content:
##   The loader auto-discovers JSON resources in tapes/, items/ and
##   scare_events/. You usually don't need to do anything beyond dropping
##   files in those folders.
##
## Calling back into the game:
##   Game.show_message(text, duration)  — show a bottom-of-screen message
##   Game.open_note(title, body)        — open the fullscreen note UI
##   Game.jumpscare(image, sound)       — fire a jumpscare
##   Game.add_tape(id)                  — add a tape by id

# --- Mod metadata (mirrors mod_config.cfg) -----------------------------------
const MOD_ID := "template"
const MOD_NAME := "Template Mod"
const MOD_VERSION := "0.1.0"

# Called by the mod loader *before* the node is added to the tree.
# Use this for one-time setup that doesn't need the scene tree.
func _mod_init() -> void:
	print("[%s] v%s loaded by %s" % [MOD_ID, MOD_VERSION, "mod_loader"])

# Standard Godot lifecycle. Safe to use _ready() the usual way.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Example hook: react to every tape pickup. Replace or remove this for
	# your own mod's behaviour.
	if Game and Game.has_signal("tape_found"):
		Game.tape_found.connect(_on_tape_found)

# Called by the mod loader *after* _ready(). Use this if you need to wait
# for the rest of the Game tree to be set up.
func _mod_ready() -> void:
	pass

# --- Example signal handler --------------------------------------------------
func _on_tape_found(tape_id: String) -> void:
	# We don't actually do anything in the template — this is just here to
	# show the signature. Replace the body with your mod's logic.
	print("[%s] saw tape: %s" % [MOD_ID, tape_id])

# --- Helper: show a tiny bottom-of-screen message ---------------------------
func say(text: String, duration: float = 2.0) -> void:
	if Game and Game.has_method("show_message"):
		Game.show_message(text, duration)