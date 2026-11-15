# Phone director handoff

The phone in the shared checkout keeps the existing setup/status/message/map/note/open/close API and `opened`, `closed`, `thread_read` signals. Its added interfaces are:

```gdscript
signal replied(thread_id: String, choice_index: int, text_en: String)
func offer_replies(thread_id: String, choices_en: Array[String]) -> void
func offer_default_replies(thread_id: String) -> void
func show_typing(thread_id: String, seconds: float) -> void
func add_map_label(world_pos: Vector3, text_en: String) -> void
```

The director explicitly offers choices at the intended story beat. `offer_default_replies("chacha")` loads the built-in/data defaults; `offer_replies(thread, [])` dismisses choices. Nothing is automatically sent. On `replied`, the director may call `show_typing`, then schedule its next `push_message`. The phone never invents a response. Map labels use world X/Z coordinates.

Keep the internal thread ID `chacha`; its player-facing name is **Chachu / چاچو**. Player identity is **Noor-ul-Arafat Lashary Baloch**, everyday **Noor / نور**. Internal audio stems and thread IDs remain compatible.

Files: `scripts/ui/phone_ui.gd`, `data/phone_strings_ur.json`, `data/phone_replies.json`. The main Urdu dictionary also contains the current names and note signature. Existing `phone_story.gd` is the director integration; its offers are explicit story actions.

Test by opening a conversation with an offered choice, sending once, switching apps/reopening the thread, and checking the outgoing history/Delivered label. Repeat with Urdu. Pan/zoom the map, let the tracker move, then use re-centre. Test at 1280×720 and a wide phone shape. Physical Android testing is still needed to certify touch targets, safe-area/notch placement, pinch gestures and camera-input isolation on device.

The station harness exercises phone opening, messages, map and a director-provided reply. This does not establish every physical touch interaction. Audio/visual validation and remaining issues are in `VOICE_HORROR_WORK_REPORT.md` and `VISUAL_QUALITY_PASS.md`.
