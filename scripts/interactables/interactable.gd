class_name Interactable
extends StaticBody3D

## Base class for anything the player can interact with (doors, pickups, switches).
## The player's camera raycast finds this node and calls interact().

## Physics layer used by all Interactables. Must stay in sync with the player's
# interact raycast (which queries mask = 1 << INTERACTABLE_LAYER).
const INTERACTABLE_LAYER := 3  # 1 << 3 = 8
## WORLD-SOLIDITY PASS — a dedicated physics bit for interactables that must
## physically block the PLAYER (closed doors, big furniture). Deliberately NOT
## layer 1 or 8: layer 1 is world geometry (the guest's nav-mesh bake, ray
## occlusion and tool checks all read it) and layer 8 is the interact layer.
## Player and hunter bodies, sight, interaction occlusion and weapon rays
## opt into this bit. Opening a door releases it. Bit is free repo-wide (the
## only other `1 << 4` is guest_ai's EncounterType flags, an unrelated space).
const SOLID_BLOCK_LAYER := 1 << 4  # 16

## English source string. Pickup detection ("Pick up …") and the touch verb
## matcher read it verbatim, so localise at display time only (Game.set_prompt).
@export var prompt: String = "Interact"
@export var enabled: bool = true
## WORLD-SOLIDITY PASS: set true on interactables that should block the
## player's body (big furniture). door.gd toggles the bit at runtime instead,
## so both paths funnel through _ready() / set_block_solid() below.
@export var solid: bool = false

func _ready() -> void:
	# Interactables live on physics layer 4 ("Interactables") so the player's
	# interact raycast targets them specifically.
	collision_layer = 1 << INTERACTABLE_LAYER
	if solid:
		collision_layer |= SOLID_BLOCK_LAYER
	collision_mask = 0

## Subclasses toggle this as their physical state changes (door.gd on
## open/close swings). Raising/lowering SOLID_BLOCK_LAYER only affects bodies
## whose mask includes it; layer 8 keeps the door itself interactable.
func set_block_solid(active: bool) -> void:
	if active:
		collision_layer |= SOLID_BLOCK_LAYER
	else:
		collision_layer &= ~SOLID_BLOCK_LAYER

func is_blocking_player() -> bool:
	return (collision_layer & SOLID_BLOCK_LAYER) != 0

func get_prompt() -> String:
	return prompt

func can_interact() -> bool:
	return enabled

## Override in child scripts.
func interact() -> void:
	pass
