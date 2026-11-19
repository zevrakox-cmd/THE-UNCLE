# Mobile HUD Reference (landscape, escape-the-house horror)

Scope note: sources were thin. Only Apple HIG, Smashing Magazine and one itch.io kit were readable. No verified button-position data was found for Granny, Evil Nun, Ice Scream, Death Park, Mr. Meat, Eyes or Hello Neighbor mobile. Those rows say "not verified" rather than guessing.

## 1. Game table

| Game | Joystick (side, size % of H) | Look area | Action buttons (which, where, size) | Inventory/item slot | Pause/menu | Other HUD (crouch, hide, run, drop, use) |
|---|---|---|---|---|---|---|
| Granny 1/2/3 | Left, floating/fixed (not verified) | Right drag (assumed) | Crouch/stand icon, drop-item button (wiki text, positions not verified) | Hidden by default; players report they cannot find it (user review) | Not verified | Crouch and drop confirmed; run and hide not verified |
| Evil Nun | Not verified | Not verified | Not verified | Not verified | Not verified | Not verified |
| Ice Scream | Left; players call it hard to use, asked for larger size and fixed mode (itch.io comments) | Not verified | Several unlabelled buttons; tap-to-use on doors/items (comments) | Not verified | Not verified | Not verified |
| Death Park | Not verified | Not verified | Not verified | Not verified | Not verified | Not verified |
| Mr. Meat | Not verified | Not verified | Not verified | Not verified | Not verified | Not verified |
| Eyes: The Horror Game | Not verified | Not verified | Mobile control kit (MasProxy) adds pause, interact, sprint, flashlight, analog move zone (devlog, no sizes) | Not verified | Top (pause) | Interact, sprint, flashlight confirmed |
| Hello Neighbor mobile | Optional joystick, possibly invisible (PocketGamer snippet, unconfirmed) | Swipe | Three main buttons: throw/drop, jump/crouch/walk, pick up/use (unconfirmed) | Bottom strip (unconfirmed) | Not verified | Crouch and drop reported, unconfirmed |

## 2. Common pattern and rules for a 20:9 landscape phone

Measurements: a landscape phone is about 360-412 dp tall, so 13% of height is roughly 47-54 dp.

1. Movement lives in the left 0-40% of width, with a floating base that appears where the thumb lands. Apple HIG recommends this exact pattern.
2. Camera look is the right 45-100% of width. Any touch that does not start on a button drags the view.
3. Every tappable control is at least 13% of screen height (about 48 dp). Apple's 44 pt and Android's 48 dp are the floor; Smashing's thumb-sized target is about 2.5 cm.
4. Keep at least 3% of screen height between button edges to avoid mis-taps.
5. Inset every control 3% of width from left/right edges and respect the notch and gesture bar. Nothing sits in the cutout.
6. Secondary controls (pause, bag) live on the top row, 4-5% from the top. Apple: "Place secondary controls, like menus, at the top of the screen."
7. Frequent actions sit in the bottom-right thumb cluster. Rarely used actions sit at the top. Smashing: frequent links go in the easy zone, infrequent in the hard zone.
8. Idle controls are 40-50% opacity. Pressed controls go to about 90% with a glow, plus haptic.
9. Context buttons (use, hide, drop) appear only when the action is valid, fade in over about 150 ms, and always occupy the same anchor slot. Apple: hide controls "when an action isn't available or relevant."
10. Subtitles and objective text are non-interactive and never overlap the joystick zone or the thumb cluster.

## 3. Recommended layout for our game

Coordinates are fractions of screen width (W) and height (H), measured from the top-left corner. "Center" means the button center point. "Size" is the diameter or square edge as a fraction of H.

| Control | Anchor (center x, y) | Size | Behavior |
|---|---|---|---|
| Move joystick | rest at (0.14W, 0.70H); floating within x 0-0.40W, y 0.30-1.00H | base 0.26H, knob 0.11H | Always on; dead zone 10%; opacity 40% idle |
| Look | drag anywhere x 0.42-1.00W not on a button | n/a | Sensitivity slider in settings |
| Interact/use (context only) | (0.88W, 0.58H) | 0.15H | Shows only when a usable object is in reach |
| Hide (context only) | (0.72W, 0.58H) | 0.14H | Shows only when a hiding spot is in reach; tap to enter/exit |
| Crouch (toggle) | (0.72W, 0.82H) | 0.13H | Toggle, not hold; reduces fiddly panic presses |
| Run (hold) | (0.88W, 0.82H) | 0.13H | Hold to run; drains stamina |
| Flashlight | (0.88W, 0.30H) | 0.13H | Always on; tap to toggle |
| Bag/inventory | (0.05W, 0.07H) | 0.13H | Opens item grid; always visible |
| Held-item slot (context only) | (0.05W, 0.24H) | 0.13H each | Shows only while holding an item; tap = use, hold = drop |
| Pause | (0.95W, 0.07H) | 0.13H | Top-right; always visible |
| Objective line | center (0.50W, 0.06H) | text 0.045H | Non-interactive; 85% opacity; max width 0.60W |
| Subtitles | center (0.50W, 0.89H) | text 0.045H | Non-interactive; max width 0.36W; 50% black plate |

Context-only buttons: interact/use, hide, held-item use and drop. Always-visible: move, look, crouch, run, flashlight, bag, pause, objective, subtitles.

Recommended design check: each thumb cluster stays out of the joystick zone (left 0-0.40W) and out of the look area's dead zones, so the two thumbs never collide.

## Sources

- Apple HIG, Game controls: https://developer.apple.com/design/human-interface-guidelines/game-controls.md (fetched)
- Smashing Magazine, The Thumb Zone: https://www.smashingmagazine.com/2016/09/the-thumb-zone-designing-for-mobile-users (fetched)
- Smashing Magazine, Finger-Friendly Design: https://www.smashingmagazine.com/2012/02/finger-friendly-design-ideal-mobile-touchscreen-target-sizes/ (fetched)
- MasProxy, Mobile control buttons for horror game devlog: https://masproxy.itch.io/mobile-control-buttons-for-horror-game/devlog (fetched, no sizes)
- Granny wiki, mobile controls: https://granny.fandom.com/wiki/File:GrannyControl30.png (search result only; the Mobile page returned HTTP 402)
- itch.io comments on Ice Scream and Granny controls: https://itch.io/post/8851262, https://itch.io/post/2041665 (search results only)
- PocketGamer, Hello Neighbor mobile: https://www.pocketgamer.com/articles/077463/r/ (search snippet only)
