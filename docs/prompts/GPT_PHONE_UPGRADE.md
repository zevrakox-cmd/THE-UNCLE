# Task for GPT-6.1 Sol (extra-high thinking): upgrade the in-game phone

Project: THE UNCLE, a Godot 4.7.2 (GL Compatibility, GDScript) PSX horror game for Android + PC, at
`G:\Games For Playstore\the-uncle`. Reply in English. Work ONLY in these files:
- `scripts/ui/phone_ui.gd` (the phone; ~1390 lines, already working - read it fully first)
- `data/phone_strings_ur.json` (Urdu for every new UI / message string; the phone falls back to it)
- NEW optional: `data/phone_replies.json`
Do NOT edit any other file (another agent is working on the game in parallel). Do NOT run the Godot editor
GUI. You MAY run a parse check: `C:\Users\error\godot_bin\Godot_v4.7.2-stable_win64_console.exe --headless --path . --check-only --script res://scripts/ui/phone_ui.gd`
(only if no other Godot process is running - check the task list first; one Godot at a time). Do NOT commit.

The phone's public API is used by `scripts/cinematics/station_opening.gd` and `scripts/cinematics/intro_launcher.gd`:
keep every existing method / signal / var working exactly as now (setup, available, clock_text, signal_bars,
battery_pct, push_message, set_route, set_tracker, add_note, open_app, close_phone, is_open, signals opened /
closed / thread_read). Only ADD.

## 1. Replies (pre-written choices, like a real chat)
- A thread can offer reply choices: `func offer_replies(thread_id: String, choices_en: Array[String]) -> void`.
  When the player opens that thread, 2-3 reply buttons appear above the bottom bar (big enough for touch,
  >= 48 dp). Tapping one adds it as an OUTGOING bubble (right side, darker red/brown, "Delivered" under it),
  removes the choices, and emits a new `signal replied(thread_id: String, choice_index: int, text_en: String)`.
- A short "typing..." indicator (three dots) can then appear for the other person:
  `func show_typing(thread_id: String, seconds: float) -> void` - after it, the next push_message to that
  thread replaces it.
- Outgoing messages must persist in the thread history like incoming ones and be scrollable.
- Built-in default reply sets so the game works even before the director offers any (load from
  `data/phone_replies.json` if present): thread "ammi": ["Reached the petrol pump. Almost there.",
  "Don't worry Ammi, I'll call you.", "Ok"], thread "chacha": ["On my way, Chacha.", "Thank you Chacha, see you soon."].
  The game director decides when to offer them; don't auto-offer.
- Urdu for all of it in data/phone_strings_ur.json; right-to-left layout in Urdu (bubbles swap sides).

## 2. Map you can explore yourself
- Drag (mouse or one finger) pans the map; mouse wheel and two-finger pinch zoom (0.5x - 6x around the
  pointer / pinch centre); a "re-centre" button (crosshair icon) returns to auto-follow (fit route + follow the
  tracker). While the player has panned/zoomed, the view stays where they left it (no auto-fit fighting them).
- Show a scale bar that updates with zoom (already exists - keep it correct), a north arrow, the player arrow,
  the destination pin + label, and the route. Optional labels for named places:
  `func add_map_label(world_pos: Vector3, text_en: String) -> void` (the director will add "Al-Noor Filling
  Station", "Gulshan Enclave", "Forest road").
- Touch: the map must consume drags (not scroll anything else) and must not trigger the game's camera look.

## 3. Better phone icon (top-right HUD button)
- Today it is a plain rounded-rectangle outline. Make it a clear, good-looking small phone glyph drawn with
  draw calls (body, screen, speaker slit, home dot), subtle dark backing circle, 1 px light outline, a soft pulse +
  small shake when a new message arrives, the red unread badge with the count (99+ max), and a pressed state.
  Minimum touch size 56 dp; keep it inside safe-area margins (notch). Hidden when `available` is false or the
  game is paused / another UI is open (already implemented - keep that).

## Quality bar
Typed GDScript, no `:=` on Variant-returning calls, no shadowing builtins (name, position, basis, size...),
no errors at load (a parse error breaks the whole game). Works on 1280x720 and 2400x1080 (stretch canvas_items,
aspect expand) and with touch on Android. Keep the existing dark PSX look. When done, list: new API, files
changed, how to test, and anything the game director must call.
