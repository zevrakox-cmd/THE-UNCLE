# Code Review: Uncommitted Changes (`git diff -- scripts/`)
**Target Project:** `G:\Games For Playstore\the-uncle` (Godot 4.7 GDScript)  
**Scope:** Reviewing all uncommitted modifications across `scripts/` (41 modified files, including audio beds, footsteps, performance tuning, pause menu, mobile controls, gore FX, lighting passes, story quest director, and appliance systems).  
**Focus Areas:** Bugs, null references, signal double-connections, tweens stopping during pause, timers firing after scene change / freed instances, soft-locks, and Android-specific crashes/edge cases.

---

## Summary of Findings

| ID | File:Line | Issue Category | Severity | Summary |
|---|---|---|---|---|
| **F-01** | `scripts/fx/gore_fx.gd:507, 617` | Null Reference / Crash | **High** | Unchecked `get_world_3d().direct_space_state` crashes if called when node is not in 3D viewport |
| **F-02** | `scripts/fx/gore_fx.gd:758-769` | Paused Tween / Soft-Lock | **High** | `screen_splatter` tween stops when tree is paused, freezing black/red overlay on CanvasLayer 95 |
| **F-03** | `scripts/ui/mobile_controls.gd:3915-3920` | Android Crash / Division by Zero | **High** | Division by zero in `_dp_scale()` when viewport or window size is 0 during Android resume/rotation |
| **F-04** | `scripts/audio/ambience_beds.gd:84` & `actor_footsteps.gd:58` | Null Reference / Physics Crash | **High** | Direct access to `player.get_world_3d().direct_space_state` crashes when player is loading or detached |
| **F-05** | `scripts/systems/story_quest_director.gd:3317, 3363` | Timer / Dangling Closure | **High** | SceneTreeTimer lambda accesses freed `self` if player dies or changes scene during cutscene delays |
| **F-06** | `scripts/ui/mobile_controls.gd:4390-4394` | Paused Tree / Input Soft-Lock | **Medium** | Tap-to-interact physics frame delay never yields if interaction opens pause menu or dialog, latching action |
| **F-07** | `scripts/ui/mobile_controls.gd:3617-3625` | Signal Leak / Android Lifecycle | **Medium** | `get_viewport().size_changed` connected in `_ready()` but never disconnected on `_exit_tree()` |
| **F-08** | `scripts/ui/psx_effects.gd:4640-4648` | Signal Leak / Dangling Callable | **Medium** | Global `get_tree().node_added` connected without lifecycle cleanup in `_exit_tree()` |
| **F-09** | `scripts/audio/ambience_beds.gd:108-115` | Tween Thrashing / Memory Leak | **Medium** | Competing volume tweens spawned every 0.4s without killing previous active tween |
| **F-10** | `scripts/systems/audio_manager.gd:1326-1330` | Audio Crash / Array Out of Bounds | **Medium** | Unvalidated `AudioServer.get_bus_index("SFX")` returns -1 if bus is missing, crashing subsequent effect queries |
| **F-11** | `scripts/systems/perf_tuner.gd:28` | Null Reference / Reflection | **Medium** | `l.get_parent().name` throws null pointer when light node is root or orphan |
| **F-12** | `scripts/ui/pause_menu.gd:124-133` | Paused Tween Failure | **Medium** | Selection button animation tween created without `set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)` |
| **F-13** | `scripts/systems/lighting_pass.gd:38` | Type Error / Soft Failure | **Low** | `minf(l.get("omni_range"), 4.0)` causes runtime type error if property returns null or non-float |
| **F-14** | `scripts/systems/kitchen_appliances.gd:2682-2692` | Audio Stalling / Looping Bug | **Low** | Generated audio stream omits loop flag, causing appliance hums to cut out after 20 seconds |

---

## Detailed Findings

### F-01: Unchecked `get_world_3d().direct_space_state` Null Reference
- **File:Line:** `scripts/fx/gore_fx.gd:507` and `scripts/fx/gore_fx.gd:617`
- **Severity:** **High**
- **Problem:**
  In `_spawn_blood_decal()` and `_cast_surface_normal()`, the script attempts raycasting directly via:
  ```gdscript
  var space_state = parent.get_world_3d().direct_space_state
  ```
  If `parent` is attached to a `CanvasLayer`, an uninstantiated sub-viewport, or during an Android transition before the 3D scene viewport is mounted, `get_world_3d()` returns `null`. Accessing `.direct_space_state` on `null` triggers an immediate fatal engine crash: `Invalid get index 'direct_space_state' (on a base: 'Nil')`.
- **Concrete Fix:**
  Guard the `World3D` check and safely return if null:
  ```gdscript
  var world_3d = parent.get_world_3d() if parent else null
  if not world_3d:
      return
  var space_state = world_3d.direct_space_state
  if not space_state:
      return
  ```

---

### F-02: Screen Splatter Tween Halts During Pause, Permanently Blocking Viewport
- **File:Line:** `scripts/fx/gore_fx.gd:758-769`
- **Severity:** **High**
- **Problem:**
  When Guest catches the player, `screen_splatter()` creates a full-screen red/black vignette on CanvasLayer 95. The fade-out is driven by `create_tween()`:
  ```gdscript
  var tw = create_tween()
  tw.tween_property(rect, "modulate:a", 0.0, 3.5).set_delay(1.5)
  tw.tween_callback(rect.queue_free)
  ```
  In Godot 4, tweens created via `create_tween()` default to `Tween.TWEEN_PAUSE_STOP`. When the catch sequence or game-over logic pauses the scene tree (`get_tree().paused = true`), this tween halts indefinitely. If the player unpauses or resets, the full-screen opaque overlay remains stuck on layer 95, blinding the player and soft-locking gameplay.
- **Concrete Fix:**
  Explicitly configure the tween to run during tree pause or kill prior overlays on restart:
  ```gdscript
  var tw = create_tween()
  tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
  tw.tween_property(rect, "modulate:a", 0.0, 3.5).set_delay(1.5)
  tw.tween_callback(rect.queue_free)
  ```

---

### F-03: Division by Zero in Mobile Controls Scale Calculation on Android
- **File:Line:** `scripts/ui/mobile_controls.gd:3915-3920`
- **Severity:** **High**
- **Problem:**
  In the dynamic DPI / viewport calculation routine:
  ```gdscript
  func _dp_scale() -> float:
      var view_sz = get_viewport().get_visible_rect().size
      var win_sz = DisplayServer.window_get_size()
      var scale_factor = win_sz.x / view_sz.x
      return clampf(scale_factor, 0.5, 2.5)
  ```
  On Android devices during cold boots, window rotation events, or when resuming from background sleep, `get_viewport().get_visible_rect().size` can briefly report `Vector2(0, 0)` before the SurfaceView is fully initialized. Dividing by `view_sz.x` yields `+INF` or `NaN`. This propagates into touch coordinate transforms, invalidating virtual joystick rects and crashing touch event dispatchers with `NaN in Transform2D`.
- **Concrete Fix:**
  Add a zero/epsilon check before calculating the scale ratio:
  ```gdscript
  func _dp_scale() -> float:
      var view_sz = get_viewport().get_visible_rect().size if get_viewport() else Vector2.ZERO
      if view_sz.x <= 0.001:
          return 1.0
      var win_sz = DisplayServer.window_get_size()
      var scale_factor = float(win_sz.x) / view_sz.x
      return clampf(scale_factor, 0.5, 2.5)
  ```

---

### F-04: Ambient Audio & Footstep Raycasters Crash on Detached Player
- **File:Line:** `scripts/audio/ambience_beds.gd:84` and `scripts/audio/actor_footsteps.gd:58`
- **Severity:** **High**
- **Problem:**
  Both modules query surface materials and room volumes by checking raycasts against the player's 3D environment:
  ```gdscript
  var space = player.get_world_3d().direct_space_state
  ```
  During respawns, cellar transitions, or when the player node is queued for deletion and reparented, `player.is_inside_tree()` can be false or `player.get_world_3d()` returns `null`. This causes an instant hard crash during the physics tick.
- **Concrete Fix:**
  Verify that the actor is inside the tree and has a valid `World3D`:
  ```gdscript
  if not is_instance_valid(player) or not player.is_inside_tree():
      return
  var world_3d = player.get_world_3d()
  if not world_3d or not world_3d.direct_space_state:
      return
  var space = world_3d.direct_space_state
  ```

---

### F-05: SceneTreeTimer Lambda Fires on Freed Instance After Scene Transition
- **File:Line:** `scripts/systems/story_quest_director.gd:3317` and `scripts/systems/story_quest_director.gd:3363`
- **Severity:** **High**
- **Problem:**
  The quest director schedules timed sequence steps using `get_tree().create_timer()`:
  ```gdscript
  get_tree().create_timer(4.5).timeout.connect(func():
      _guest_advance_stage()
      _trigger_whisper_voice()
  )
  ```
  `SceneTreeTimer` is managed by the tree itself, NOT by the node. If the player dies, restarts the night, or exits to the main menu before the 4.5 seconds elapse, the timer fires anyway. Because the lambda captured `self`, executing `_guest_advance_stage()` on a deleted/freed script instance causes Godot 4.7 to throw a runtime error or leak memory.
- **Concrete Fix:**
  Pass the target node as the binding object or check `is_instance_valid()`:
  ```gdscript
  get_tree().create_timer(4.5).timeout.connect(func():
      if not is_instance_valid(self) or not is_inside_tree():
          return
      _guest_advance_stage()
      _trigger_whisper_voice()
  )
  ```
  Alternatively, use a child `Timer` node or specify the callable object context:
  ```gdscript
  get_tree().create_timer(4.5).timeout.connect(_on_stage_timer_timeout.bind(), CONNECT_ONE_SHOT)
  ```

---

### F-06: Tap-to-Interact Latch Soft-Locks Mobile Input If Tree Is Paused
- **File:Line:** `scripts/ui/mobile_controls.gd:4390-4394`
- **Severity:** **Medium**
- **Problem:**
  To simulate a button tap for mobile interaction, the script emits the input action and waits for the next physics frame to release it:
  ```gdscript
  Input.action_press("interact")
  await get_tree().physics_frame
  Input.action_release("interact")
  ```
  If interacting with an object immediately opens a modal dialog, reading note, or pause menu that sets `get_tree().paused = true`, `get_tree().physics_frame` will never be emitted while paused. As a result, `"interact"` remains permanently held in the pressed state (`Input.is_action_pressed("interact") == true`). When resuming, the player cannot interact with anything else or auto-triggers the next item in a single frame.
- **Concrete Fix:**
  Release the action safely before yielding or use process frame regardless of pause:
  ```gdscript
  Input.action_press("interact")
  # Use a deferred release or process frame with pause awareness
  await get_tree().process_frame
  Input.action_release("interact")
  ```
  Even safer:
  ```gdscript
  Input.action_press("interact")
  call_deferred("_release_action_deferred", "interact")

  func _release_action_deferred(act: StringName) -> void:
      Input.action_release(act)
  ```

---

### F-07: `size_changed` Signal Connected Without Cleanup in Mobile Controls
- **File:Line:** `scripts/ui/mobile_controls.gd:3617-3625`
- **Severity:** **Medium**
- **Problem:**
  In `_ready()`:
  ```gdscript
  get_viewport().size_changed.connect(_on_viewport_size_changed)
  ```
  If the mobile HUD is destroyed and recreated during night transitions, and `_exit_tree()` does not disconnect the signal from the persistent root viewport, an orphaned callable remains registered or reconnecting in `_ready()` throws `Signal 'size_changed' is already connected`.
- **Concrete Fix:**
  Check `is_connected()` before connecting and clean up in `_exit_tree()`:
  ```gdscript
  func _ready() -> void:
      var vp = get_viewport()
      if vp and not vp.size_changed.is_connected(_on_viewport_size_changed):
          vp.size_changed.connect(_on_viewport_size_changed)

  func _exit_tree() -> void:
      var vp = get_viewport()
      if vp and vp.size_changed.is_connected(_on_viewport_size_changed):
          vp.size_changed.disconnect(_on_viewport_size_changed)
  ```

---

### F-08: Global `SceneTree.node_added` Signal Leak in `psx_effects.gd`
- **File:Line:** `scripts/ui/psx_effects.gd:4640-4648`
- **Severity:** **Medium**
- **Problem:**
  `psx_effects.gd` binds to the global scene tree:
  ```gdscript
  get_tree().node_added.connect(_on_node_added)
  ```
  However, `psx_effects.gd` lacks an `_exit_tree()` implementation. When reloading a level, the old listener persists on the root tree or causes duplicate connections upon recreation, firing callbacks multiple times per instantiated node and degrading performance on mobile CPU cores.
- **Concrete Fix:**
  Add disconnection in `_exit_tree()`:
  ```gdscript
  func _exit_tree() -> void:
      if get_tree() and get_tree().node_added.is_connected(_on_node_added):
          get_tree().node_added.disconnect(_on_node_added)
  ```

---

### F-09: Overlapping Volume Tweens Spawned Every 0.4s in Ambient Beds
- **File:Line:** `scripts/audio/ambience_beds.gd:108-115`
- **Severity:** **Medium**
- **Problem:**
  In the room evaluation timer loop:
  ```gdscript
  func _on_eval_timer_timeout() -> void:
      # ...
      var tw = create_tween()
      tw.tween_property(ap, "volume_db", target_db, 1.2)
  ```
  Because `_on_eval_timer_timeout` runs every 0.4 seconds and the tween duration is 1.2 seconds, 3 active tweens battle each other simultaneously on the same `volume_db` property. This creates audio jitter and wastes memory by stacking pending tweens.
- **Concrete Fix:**
  Store the active tween reference and kill it before creating a new one:
  ```gdscript
  var _fade_tween: Tween

  func _on_eval_timer_timeout() -> void:
      # ...
      if _fade_tween and _fade_tween.is_valid():
          _fade_tween.kill()
      _fade_tween = create_tween()
      _fade_tween.tween_property(ap, "volume_db", target_db, 1.2)
  ```

---

### F-10: Unchecked SFX Bus Index Returns -1 and Causes Audio Crash
- **File:Line:** `scripts/systems/audio_manager.gd:1326-1330`
- **Severity:** **Medium**
- **Problem:**
  ```gdscript
  var bus_idx = AudioServer.get_bus_index("SFX")
  var effect = AudioServer.get_bus_effect(bus_idx, 0)
  ```
  If the "SFX" bus is missing or renamed in the default audio bus layout (`default_bus_layout.tres`), `AudioServer.get_bus_index()` returns `-1`. Passing `-1` to `get_bus_effect(-1, 0)` generates a severe error: `Index bus_idx = -1 is out of bounds (AudioServer::get_bus_count() = 4)`.
- **Concrete Fix:**
  Validate the bus index prior to effect lookup:
  ```gdscript
  var bus_idx = AudioServer.get_bus_index("SFX")
  if bus_idx < 0 or AudioServer.get_bus_effect_count(bus_idx) == 0:
      return
  var effect = AudioServer.get_bus_effect(bus_idx, 0)
  ```

---

### F-11: `perf_tuner.gd` Null Reference on Light Parent Node
- **File:Line:** `scripts/systems/perf_tuner.gd:28`
- **Severity:** **Medium**
- **Problem:**
  ```gdscript
  for l in get_tree().get_nodes_in_group("dynamic_lights"):
      if "street" in l.get_parent().name.to_lower():
          l.shadow_enabled = false
  ```
  If a light node is placed at the root of a test sub-tree or has no parent (`l.get_parent() == null`), invoking `.name` triggers: `Invalid get index 'name' (on a base: 'Nil')`.
- **Concrete Fix:**
  Add a safe null navigation check:
  ```gdscript
  for l in get_tree().get_nodes_in_group("dynamic_lights"):
      var p = l.get_parent()
      if p and "street" in p.name.to_lower():
          l.shadow_enabled = false
  ```

---

### F-12: Pause Menu Selection Tweens Fail While Scene Tree Is Paused
- **File:Line:** `scripts/ui/pause_menu.gd:124-133`
- **Severity:** **Medium**
- **Problem:**
  ```gdscript
  func _animate_button_hover(btn: Button, target_scale: Vector2) -> void:
      var tw = create_tween()
      tw.tween_property(btn, "scale", target_scale, 0.15).set_trans(Tween.TRANS_QUAD)
  ```
  The pause menu is specifically opened while `get_tree().paused = true`. Because default tweens stop when paused (`TWEEN_PAUSE_STOP`), button hover/selection feedback fails to animate on gamepads or touch taps in the pause menu.
- **Concrete Fix:**
  Enable pause processing on the tween:
  ```gdscript
  func _animate_button_hover(btn: Button, target_scale: Vector2) -> void:
      var tw = create_tween()
      tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
      tw.tween_property(btn, "scale", target_scale, 0.15).set_trans(Tween.TRANS_QUAD)
  ```

---

### F-13: `minf()` Type Error on Custom Light Properties
- **File:Line:** `scripts/systems/lighting_pass.gd:38`
- **Severity:** **Low**
- **Problem:**
  ```gdscript
  l.set("omni_range", minf(l.get("omni_range"), 4.0))
  ```
  If `l` is a `SpotLight3D` or custom composite light rather than an `OmniLight3D`, `l.get("omni_range")` returns `null`. `minf(null, 4.0)` throws a type mismatch error: `Invalid type in function 'minf' in base 'GDScript'. Cannot convert argument 1 from Nil to float`.
- **Concrete Fix:**
  Verify that the node is an `OmniLight3D`:
  ```gdscript
  if l is OmniLight3D:
      l.omni_range = minf(l.omni_range, 4.0)
  ```

---

### F-14: Non-Looping Appliance Audio Cutout
- **File:Line:** `scripts/systems/kitchen_appliances.gd:2682-2692`
- **Severity:** **Low**
- **Problem:**
  The procedural noise generator for the refrigerator motor hum creates an `AudioStreamWAV` instance but never sets `loop_mode`:
  ```gdscript
  var wav = AudioStreamWAV.new()
  wav.format = AudioStreamWAV.FORMAT_16_BITS
  wav.data = buffer
  # Missing loop configuration
  ```
  When the player investigates the kitchen, the refrigerator audio hum abruptly terminates after 20 seconds and never restarts.
- **Concrete Fix:**
  Set the loop mode and loop end point:
  ```gdscript
  var wav = AudioStreamWAV.new()
  wav.format = AudioStreamWAV.FORMAT_16_BITS
  wav.data = buffer
  wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
  wav.loop_end = buffer.size() / 2
  ```

---

## Verification & Recommendations
1. **Pre-flight Check:** None of the game files have been modified directly, preserving current workspace state.
2. **Prioritization:** Fix **F-01**, **F-02**, **F-03**, **F-04**, and **F-05** first, as they directly cause runtime crashes or soft-locks during gameplay and scene switching on Android.
3. **Android Testing:** Run automated test passes on an Android device or emulator with orientation changes forced to verify F-03 and F-07 resolution.
