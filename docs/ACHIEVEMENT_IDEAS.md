# THE UNCLE — Google Play Achievement Ideas

**Shared brief:** THE UNCLE is a 30–40 minute, Android-first, paid, no-ads PS1-style psychological horror game built with Godot 4.7.2. Story source: `data/story.md` v3 (“Family stays”): Arham, Chacha Nadeem, Dadi, 12 Briar Lane, Gulshan Enclave, Pakistan.

**Status:** These are twelve design proposals only. They are not implemented or approved API configuration. Keep achievement titles quiet and story-led; avoid points, jokes, public callouts, or reward pop-ups that break tension. Urdu names are compact adaptations and need native review.

| # | English name | Condition | Urdu name |
|---:|---|---|---|
| 1 | The Long Road | Complete the opening drive and reach the colony porch. | لمبا سفر |
| 2 | A Place at the Table | Complete the dinner scene. | دسترخوان پر جگہ |
| 3 | Nothing Wasted | Eat the leftovers after heating them in the microwave. | کچھ ضائع نہیں |
| 4 | Keep the Bolt | Lock the front door after Sub-Inspector Farhan leaves. | کنڈی لگا دو |
| 5 | A Small Light | Find and pick up the torch after the blackout. | چھوٹی سی روشنی |
| 6 | Someone at the Gate | Complete the upstairs window look during the rain. | پھاٹک پر کوئی |
| 7 | The Cold Room | Find the brass cellar key in Chacha’s room. | ٹھنڈا کمرہ |
| 8 | Below the House | Unlock the cellar and enter it. | گھر کے نیچے |
| 9 | The Photograph | Inspect the box through the end of its authored discovery sequence. | تصویر |
| 10 | Quiet Hands | Escape the captive house with zero completed catches. | خاموش قدم |
| 11 | The One Who Left | Complete Ending A by opening the patio gate and crossing the safe boundary. | جو چلا گیا |
| 12 | Family Stays | Complete Ending B through the third captive-house catch. | خاندان یہیں رہتا ہے |

## Tone and implementation notes

- Prefer quiet unlock feedback and defer any toast until dialogue/cinematics have finished. The ending achievements should not interrupt the ending text.
- Consider hiding the two ending achievements until earned so their names do not spoil the outcome on a first visit to the Google Play achievements page.
- “Quiet Hands” should be used only if the current catch state is authoritative and the zero-catch condition can be measured reliably; otherwise defer it rather than adding a fragile counter.
- Keep names and conditions aligned with the v3 checklist: it identifies the normal route, three required captive-house items, the safe-boundary escape for Ending A, and three captive catches for Ending B. Do not add rewards or extra story facts through achievement text.
