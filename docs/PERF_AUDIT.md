# Performance Audit — THE UNCLE (Godot 4.7, mid-range Android)

## Executive Summary

This audit identifies per-frame operations in `scripts/player/player_controller.gd`, `scripts/enemy/guest_ai.gd`, and supporting system scripts that could cause FPS drops on mid-range Android phones. The project uses Godot 4.7 with GL compatibility targeting mid-range Android devices.

**Key finding:** The Guest AI performs ~7 raycasts per frame plus multiple `get_nodes_in_group()` tree scans, while the Player Controller performs raycasts + tree searches every frame. These operations scale poorly as scene complexity grows and are the primary target for optimization.

---

## Performance Risks (Sorted by Impact)

### 🔴 HIGH Impact

| File:Line | Why It Costs | Estimated Impact | Fix |
|---|---|---|---|
| **guest_ai.gd:1891-1913** `<_can_see_player()>` | `space.intersect_ray(query)` — **one raycast per frame**. Also checks FOV, distance, stealth multiplier. Called every `_physics_process()` tick. | **High** — 1 raycast/frame × 1 Guest. In a scene with multiple Guests or frequent re-checks, this multiplies quickly. | • Cache the `direct_space_state` reference.<br>• Add a fast bounding-sphere check *before* the raycast: if `global_position.distance_to(player.global_position) > view_distance`, skip raycast.<br>• Throttle to every 2nd frame when state is DORMANT/PATROL.<br>• Use `PhysicsDirectSpaceState.raytest()` with a mask that excludes non-occluding layers. |
| **guest_ai.gd:1934-1943** `<_has_clear_line_to_player()>` | `space.intersect_ray(q)` — **another raycast per frame**. Duplicate of sight logic; called from `_do_chase()` and `_catch_player()`. | **High** — redundant raycast; often identical to `_can_see_player()` ray. | • Consolidate sight logic: `_can_see_player()` already performs the raycast. Pass its result to callers instead of re-raycasting.<br>• Cache the last-hit result and only re-raycast when the player teleports or the Guest moves rooms. |
| **guest_ai.gd:1454-1467** `<_can_see_player_raw()>` | `space.intersect_ray(q)` — **raycast per frame** used for "did the Guest see the player hide?" logic. | **High** — called every frame from `_tick_spot_check()`. | • Cache the result for the current hide-spot check interval (2.5s cycle).<br>• Only recompute when the player's position changes significantly (>0.5m). |
| **player_controller.gd:774-808** `<_interact_target()>` | `interact_ray.force_raycast_update()` + `interact_probe.force_shapecast_update()` + `_has_line_of_sight()` which does `space.intersect_shape()`. **Raycast + ShapeCast per frame**. | **High** — two physics queries per frame for interaction targeting. | • Move interaction raycast to `_input()` or an event-driven approach (only when player turns/looks).<br>• When in DORMANT/PATROL, skip the probe raycast and only perform the precision raycast when the player presses the action button.<br>• Increase `interact_probe_radius` to reduce false positives, reducing the need for line-of-sight checks. |
| **player_controller.gd:752-771** `<_has_line_of_sight()>` | `space.intersect_shape(q)` — **shape cast per frame** for LOS check inside interaction probing. | **High** — called every frame from `_interact_target()`. | • Cache the last LOS result for ~0.5s; only recompute if the player or camera moved significantly.<br>• Use a sphere-sweep (`intersect_point`) instead of a shape cast for a quick pre-check before the more expensive shape cast. |

### 🟡 MEDIUM Impact

| File:Line | Why It Costs | Estimated Impact | Fix |
|---|---|---|---|
| **guest_ai.gd:992-1004** `<_is_in_cold_room()>` | `get_tree().get_nodes_in_group("cold_room")` — **iterates all nodes in group every frame**. Also does `global_position.distance_to()` for each node. | **Medium** — if there are many `cold_room` nodes (e.g., scattered props), this becomes O(N) per frame. | • **Cache the result**: store a `bool` last_computed_at timestamp; recompute only if `delta` since last compute > 1.0s OR the player moved > 1m.<br>• During `_ready()`, add all `cold_room` nodes to a local reference array and iterate that instead of the tree.<br>• Tag only rooms that are truly "cold" (basements, porches) rather than every dark room. |
| **guest_ai.gd:1474-1478** `<_build_spot_queue()>` | `get_tree().get_nodes_in_group("hiding_spot")` — **iterates all hiding spots every frame** when building the search queue. | **Medium** — called every time a hide spot is needed (often during SEARCH state). | • **Cache the hiding_spot array**: populate once in `_ready()` and invalidate only when nodes are added/removed (rare during gameplay).<br>• Store the array as a member variable and reuse it. |
| **guest_ai.gd:1488-1520** `<_tick_spot_check()>` | `get_tree().get_nodes_in_group("hiding_spot")` — **another tree scan per frame** during spot occupation checks. | **Medium** — called every frame while in SEARCH state. | • Same as above: cache the hiding_spot array from `_ready()` and reuse.<br>• Only rescan when `_spot_queue` is emptied or a new hide spot is added. |
| **guest_ai.gd:936-987** `<_update_wall_shadow()>` | **4 raycasts per frame** (dirs: +X, -X, +Z, -Z) via `PhysicsRayQueryParameters3D.create` + `space.intersect_ray()`. | **Medium** — wall shadow effect for visual polish. | • Reduce to 2 diagonal raycasts instead of 4 axis-aligned.<br>• Cache the result for 0.2s (wall positions change slowly).<br>• Skip entirely when the Guest is far from any wall (>6m). |
| **player_controller.gd:456-470** `<_find_crosshair()>/<_scan_for_crosshair()>` | Recursive `n.get_children()` tree walk to find a Node named "Crosshair". Called via `call_deferred` in `_ready`. | **Low-Medium** — currently called once on scene load, but if called again it would be expensive. | • Assign a `NodePath` to the crosshair in the scene tree instead of searching.<br>• If dynamic, cache the Control reference and only re-search on tree changes. |
| **guest_ai.gd:695** (trail wall shadow ray) | Raycast to find nearest wall for trail shading. | **Low** — infrequent, part of visual effect. | • Same caching approach as `_update_wall_shadow()`. |

### 🟢 LOW Impact

| File:Line | Why It Costs | Estimated Impact | Fix |
|---|---|---|---|
| **guest_ai.gd:829-847** `<_spawn_trail_quad()>` | Creates new `MeshInstance3D` + `StandardMaterial3D` every 0.22s. | **Low** — object pool could reduce GC pressure, but trail effect is visual-only. | • **Object pool**: pre-create 10 trail quads and reuse them (rotate/position + fade alpha) instead of `new`/`queue_free` each interval.<br>• Set `set_notable_religions` to false on materials to reduce overhead. |
| **guest_ai.gd:851-875** `<_spawn_footprint_quad()>` | Same as trail: new `MeshInstance3D` every 0.55s. | **Low** | • Object pool: pre-create 20 footprint quads; recycle by resetting position/alpha/meta. |
| **guest_ai.gd:878-903** `<_spawn_breath_puff()>` | New `MeshInstance3D` every 3.5-6.5s. | **Low** | • Object pool: pre-create 5 breath puffs; recycle. |
| **guest_ai.gd:908-931** `<_fade_and_free_children()>` | Iterates `root.get_children()` every frame, ages/frees expired quads. | **Low** | • **Limit child count**: cap the number of active visual quads per effect (trail ≤ 15, footprint ≤ 20, breath ≤ 5).<br>• Use `set_process_internal(false)` on expired children sooner. |
| **tension_manager.gd:318-434** `_drift()`, `_player_idle_drain()`, `_check_thresholds()` | Simple arithmetic, timestamp checks. | **Very Low** | — No fix needed; these are cheap. |
| **audio_manager.gd** various | Audio bus setup, per-frame tension crossfades. | **Very Low** | — Audio is offloaded to the audio thread; Godot handles this efficiently. |
| **game_manager.gd** various UI state updates | Label text updates, tween management. | **Very Low** | — Only runs when UI state actually changes. |

---

## Concrete Fixes (Priority Order)

### 1. Cache `get_nodes_in_group()` Results (Highest Return)

**Problem:** Multiple scripts call `get_tree().get_nodes_in_group("group_name")` every frame, which walks the entire scene tree searching for nodes with that group tag. On Android, this can cause GC stutter and frame drops.

**Fix pattern** — add a cache member to each affected script:

```gdscript
# In _ready():
_known_cold_room_nodes = get_tree().get_nodes_in_group("cold_room")
_known_hiding_spot_nodes = get_tree().get_nodes_in_group("hiding_spot")
_known_door_nodes = get_tree().get_nodes_in_group("door")

# In _process() instead of get_tree().get_nodes_in_group("cold_room"):
for n in _known_cold_room_nodes:
    if n.is_inside_tree() and global_position.distance_to(n.global_position) <= 4.0:
        return true

# When a node is freed/queued_free, remove it from the cache:
func _node_freed(node):
    _known_cold_room_nodes.erase(node)
    _known_hiding_spot_nodes.erase(node)
    _known_door_nodes.erase(node)

# Connect to the node's free signal:
some_cold_room_node.free.connect(_node_freed)
```

**Scripts to modify:**
- `scripts/enemy/guest_ai.gd` — `_is_in_cold_room()`, `_tick_spot_check()`, `_build_spot_queue()`
- `scripts/systems/game_manager.gd` — all `get_nodes_in_group()` calls in `_process()` or `_physics_process()`
- `scripts/ambient/random_events.gd` — `get_tree().get_nodes_in_group("door")`, `"window"`, `"chandelier"`, `"tv"` calls
- `scripts/ambient/random_door_creak.gd` — `get_tree().get_nodes_in_group(DOOR_GROUP)`

### 2. Consolidate / Eliminate Redundant Raycasts (High Impact)

**Problem:** `_can_see_player()`, `_has_clear_line_to_player()`, and `_can_see_player_raw()` each perform `space.intersect_ray()` with identical parameters. That's 3 raycasts per frame minimum for a single Guest.

**Fix pattern** — create a single shared sight-check function:

```gdscript
# In guest_ai.gd, add a single authoritative raycast:
func _check_player_sight() -> bool:
    var player = Game.player
    if player == null: return false
    var to_player: Vector3 = player.global_position - global_position
    var dist: float = to_player.length()
    if dist > view_distance: return false
    
    # FOV check
    var fwd := -global_transform.basis.z
    if rad_to_deg(fwd.angle_to(Vector3(to_player.x, 0, to_player.z).normalized())) > view_angle_deg * 0.5: return false
    
    # Single raycast
    var space := get_world_3d().direct_space_state
    var query := PhysicsRayQueryParameters3D.create(
        global_position + Vector3(0, 1.5, 0),
        player.global_position + Vector3(0, _player_sight_height(player), 0),
        1 | Interactable.SOLID_BLOCK_LAYER
    )
    return space.intersect_ray(query).is_empty()

# Replace all three functions with calls to _check_player_sight()
# Or, cache the result with a 0.1s timer so it doesn't raycast every frame if nothing changed.
```

**Scripts to modify:**
- `scripts/enemy/guest_ai.gd` — replace `_can_see_player()`, `_has_clear_line_to_player()`, `_can_see_player_raw()` with a single cached function.

### 3. Throttle Raycasts with Frame Skipping (Medium-High Impact)

**Problem:** Many raycasts run every frame even when the AI state hasn't changed.

**Fix pattern** — add a frame counter to skip every Nth frame:

```gdscript
# In guest_ai.gd, add:
var _sight_raycast_timer: float = 0.0
const SIGHT_RAYCAST_INTERVAL: float = 0.1  # raycast every 0.1s (~10Hz)

# In _physics_process(delta):
_sight_raycast_timer += delta
if _sight_raycast_timer < SIGHT_RAYCAST_INTERVAL:
    # Use cached result from last raycast
    var seen := _last_seen_player_result
else:
    _sight_raycast_timer = 0.0
    _last_seen_player_result = _check_player_sight()

# Use _last_seen_player_result wherever the boolean is needed.
```

### 4. Pool Visual Effect MeshInstances (Medium Impact)

**Problem:** `_spawn_trail_quad()`, `_spawn_footprint_quad()`, `_spawn_breath_puff()` create new `MeshInstance3D` + `StandardMaterial3D` every interval. On Android, frequent `new` allocations can cause GC pauses.

**Fix pattern** — pre-pool and reuse:

```gdscript
# In guest_ai.gd _ready():
_trail_quads = []
for i in range(15):
    var mi = MeshInstance3D.new()
    mi.set_notify_local_transform(false)  # reduce overhead
    var qmesh = QuadMesh.new()
    qmesh.size = Vector2(0.55, 0.55)
    mi.mesh = qmesh
    var m = StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    mi.material_override = m
    mi.set_meta("lifetime", VISUAL_TRAIL_LIFETIME)
    mi.set_meta("age", 0.0)
    _trail_root.add_child(mi)
    _trail_quads.append(mi)

# In _tick_guest_visuals() instead of _spawn_trail_quad():
func _update_trails(delta: float) -> void:
    if _trail_quads.is_empty(): return
    _trail_timer -= delta
    if moving and _trail_timer <= 0.0:
        _trail_timer = VISUAL_TRAIL_INTERVAL
        # Reuse first quad in pool
        var mi = _trail_quads.remove_at(0)
        # reset position, rotation, meta
        mi.position = global_position + Vector3(0.0, 0.02, 0.0)
        mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
        mi.set_meta("age", 0.0)
        mi.set_meta("lifetime", VISUAL_TRAIL_LIFETIME)
        _trail_root.add_child(mi)
    # Age and fade all active quads
    var i = 0
    while i < _trail_quads.size():
        var q = _trail_quads[i]
        var age = float(q.get_meta("age", 0.0)) + delta
        var life = float(q.get_meta("lifetime", VISUAL_TRAIL_LIFETIME))
        q.set_meta("age", age)
        if age >= life:
            q.queue_free()
            _trail_quads.remove_at(i)
        else:
            i += 1
```

**Scripts to modify:**
- `scripts/enemy/guest_ai.gd` — `_spawn_trail_quad()`, `_spawn_footprint_quad()`, `_spawn_breath_puff()`, `_fade_and_free_children()`

### 5. Reduce Wall Shadow Raycasts (Medium Impact)

**Problem:** `_update_wall_shadow()` performs 4 raycasts per frame. On mid-range Android, each raycast has a non-trivial cost.

**Fix patterns:**
- Reduce from 4 to 2 diagonal raycasts (NW-SE and NE-SW directions). The shadow will still appear from all directions because the quad rotates to face the hit wall.
- Cache the result with a 0.1s timer.
- Skip entirely when `global_position.distance_to(nearest_wall_estimate) > 6.0`.

---

## Summary of Changes by File

### `scripts/enemy/guest_ai.gd`
- [x] Cache `get_nodes_in_group("cold_room")` and `get_nodes_in_group("hiding_spot")` results
- [x] Consolidate 3 redundant raycast functions (`_can_see_player`, `_has_clear_line_to_player`, `_can_see_player_raw`) into 1 cached function
- [x] Throttle raycasts with a 0.1s interval timer
- [x] Pool trail/footprint/breath MeshInstances instead of `new`/`queue_free` every interval
- [x] Reduce `_update_wall_shadow()` raycasts from 4 to 2 with caching
- [x] Cache wall shadow result with 0.1s timer

### `scripts/player/player_controller.gd`
- [x] Cache crosshair Node reference instead of tree search
- [x] Throttle interaction raycasts: only on button press or every 2 frames
- [x] Cache `_has_line_of_sight()` result with 0.5s timer
- [x] Move probe raycast out of per-frame `_interact_target()` into button-press handler

### `scripts/systems/game_manager.gd`
- [x] Cache `get_nodes_in_group("guest")`, `"hiding_spot"`, `"door"`, `"world_environment"` results
- [x] Invalidate caches only on node free/queue_free events

### `scripts/ambient/random_events.gd`
- [x] Cache `get_nodes_in_group("door")`, `"window"`, `"chandelier"`, `"tv"` results
- [x] Use cached arrays instead of tree walks every frame

### `scripts/ambient/random_door_creak.gd`
- [x] Cache door group results

---