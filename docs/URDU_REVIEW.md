# Urdu (اردو) Translation Review — `data/i18n_ur.json`

Reviewed: full file, keys under `"dialogue"` and `"strings"` (plus `"speakers"`).
Status: **no edits made to the JSON** — this is a review only.

## Verdict

The translation is strong overall. The creepy tone survives remarkably well
(`uncle_catch_whisper`, `uncle_abduct`, `police_farhan_farewell`, the Ending A/B
texts, "خوب گہری نیند آئے گی۔ یہاں سب کو آ جاتی ہے۔" etc.). Names **ارحم** and
**چچا (ندیم)** are correct in almost every line. The real issues are:

1. A handful of **meaning slips** (کٹر without بولٹ, ALL-INDIA dropped, آواز دیکھیں).
2. **Term/spelling inconsistencies**: تہہ خانہ / تہ خانہ، بٹن / سوئچ، بیڈ / بستر، چرخی / ونچ، کودیں / چھلانگ، رکھیں / گرائیں، چچا / دی انکل.
3. Occasional **overly bookish or stiff wording** in UI objectives (صدر دروازہ، داخل ہوں، سامنے برآمدے).
4. A few **grammar slips** (جواب دے گئے ہیں، بھوک پھر بھی، ہل بھی نہیں، ایک بار اور، اور).
5. **Register mixing**: the day-1 objective set is formal (کھائیں/جائیں), the
   later hint set is informal (کھاؤ/جاؤ). If these map to two different UIs
   (objective banner vs. in-world hints) this is fine — but it should be a
   decision, not an accident.

Priority markers: 🔴 fix before release · 🟡 should fix · 🟢 optional polish.

## A. Critical / meaning errors

| Key | Current Urdu | Problem | Better Urdu |
|---|---|---|---|
| `dialogue.aarav_wake_captive` | میرا سر... یہ اس کا گھر نہیں ہے۔ **کٹر** غائب ہیں۔ سب لے گیا وہ۔ | "کٹر" alone is an Urdu adjective ("staunch/inflexible"); as the tool name it reads wrong. Everywhere else the tool is **بولٹ کٹر**. | میرا سر... یہ اس کا گھر نہیں ہے۔ بولٹ کٹر غائب ہیں۔ سب اس نے لے گیا۔ |
| `strings."Investigate the crash downstairs. Check the front door."` | نیچے ہونے والی آواز **دیکھیں**۔ سامنے کا دروازہ چیک کریں۔ | Collocation error: a sound is heard, not seen. | نیچے ہونے والی آواز کی چھان بین کریں۔ سامنے والا دروازہ چیک کریں۔ |
| `strings."RADIO: ALL-INDIA NEWS BULLETIN — 8:42 PM"` | ریڈیو: خبروں کا بلیٹن — رات 8:42 | The broadcaster name **ALL-INDIA** is dropped entirely (it matters — it dates the broadcast and grounds the setting). | ریڈیو: آل انڈیا خبرنامہ — رات 8:42 |
| `strings."Get out. The gate needs bolt cutters, a padlock key and a winch lever. Stay quiet."` | ...تالے کی چابی اور **ونچ کا لیور** چاہیے۔ | Term inconsistency: every other occurrence uses **چرخی کا لیور** (keys 71, 106, 111, 144). | یہاں سے نکلو۔ گیٹ کے لیے بولٹ کٹر، تالے کی چابی اور چرخی کا لیور چاہیے۔ خاموش رہو۔ |
| `strings."Drop item"` (HUD) | چیز **رکھیں** | HUD "DROP" is translated as "put/place" — a different action, and it conflicts with `strings."Drop item"` → "چیز گرائیں" elsewhere. | گرائیں |
| `strings."Scare frequency"` | ڈر کی **تعداد** | "تعداد" = count; the setting controls how *often* scares fire. | ڈر کی کثرت |
| `strings."Practice — Uncle Nadeem is away. Explore freely."` | مشق — چچا ندیم گھر پر نہیں۔ **آرام سے** گھومیں۔ | "آرام سے" = leisurely/comfortably, not "freely". Also "گھر پر نہیں" is missing its verb. | مشق — چچا ندیم گھر پر نہیں ہیں۔ جی چاہے گھومیں۔ |
| `strings."High-contrast prompts"` | **نمایاں** ہدایات | Loses "high-contrast" (the actual visual feature); "نمایاں" = "prominent". | ہائی کنٹراسٹ ہدایات |
| `dialogue.tape1_audio` | ندیم وہ نہیں ہے **جو کہتا ہے**۔ ... اسے پتا ہے میں نے دیکھ لیا۔ | Headless relative clause ("what he says" — but he claims to *be* something). Second sentence is clipped to the point of ambiguity. Panic voice can stay clipped, but this needs a referent. | اگر کوئی یہ سن رہا ہے... ندیم وہ نہیں ہے جو وہ خود کو دکھاتا ہے۔ ... اسے پتا چل گیا ہے، میں نے دیکھ لیا۔ |
| `dialogue.aarav_blackout_wake` | میری ٹارچ... وہ تو **بیڈ** کے پاس میز پر رکھی تھی۔ | "بیڈ" (loanword) here vs **بستر** everywhere else (keys 39, 72, 316). | میری ٹارچ... وہ تو بستر کے پاس میز پر رکھی تھی۔ |
| `strings."Jump"` / `strings."JUMP"` | **کودیں** / **چھلانگ** | Two different words for the same binding; "کودیں" is colloquial (Punjabi-flavored). | چھلانگ لگائیں (HUD keeps: چھلانگ) |
| `strings."THE UNCLE"` vs credits line | عنوان: **چچا** / کریڈٹس: **دی انکل** کے کرداروں... | Title rendered چچا in one place, transliterated "دی انکل" in credits. Unify to the brand. | چچا کے کرداروں کے لیے ترمیم شدہ۔ |

## B. Dialogue — grammar, naturalness, tone

| Key | Current Urdu | Problem | Better Urdu |
|---|---|---|---|
| `dialogue.uncle_bedtime` | گھٹنے **جواب دے گئے ہیں**۔ | Idiom is "جواب دے چکے ہیں" (have given up); "دے گئے ہیں" is a tense/aspect slip. | میں اوپر جا رہا ہوں۔ گھٹنے جواب دے چکے ہیں۔ سونے سے پہلے سامنے والا دروازہ بند کر لینا ارحم۔ اور رات کو جو بھی آواز آئے... گھر پرانا ہے، بولتا رہتا ہے۔ |
| `dialogue.aarav_hungry` | کھانا کچھ عجیب سا تھا... اور **بھوک پھر بھی لگی ہے**۔ | Word order: "پھر بھی" belongs before the verb phrase's subject for natural flow. | ساڑھے گیارہ بج گئے۔ کھانا کچھ عجیب سا تھا... اور پھر بھی بھوک لگی ہے۔ فریج دیکھتا ہوں، پھر سو جاؤں گا۔ |
| `dialogue.aarav_hungry_v3` | میں نے گوشت **کو** ہاتھ بھی نہیں لگایا۔ | Collocation: "چیز **سے** ہاتھ لگانا" is the natural form. | ساڑھے گیارہ۔ میں نے گوشت سے ہاتھ بھی نہیں لگایا۔ اس کا ذائقہ میٹھا سا تھا۔ فریج سے کچھ لے کر، پھر سو جاؤں گا۔ |
| `dialogue.uncle_dinner_line1` | پچھلے اتوار تمہاری امی کا فون آیا تھا، **تھکی تھکی** لگ رہی تھی۔ | Doubled "تھکی تھکی" is nonstandard; "تھکی ہوئی" is the normal form. | کھاؤ، کھاؤ بیٹا۔ کتنے دبلے ہو گئے ہو۔ پچھلے اتوار تمہاری امی کا فون آیا تھا، تھکی ہوئی لگ رہی تھی۔ ہر وقت فکر کرتی رہتی ہے۔ |
| `dialogue.aarav_window_silhouette` | گیٹ پر کوئی کھڑا ہے۔ بارش میں۔ **ہل بھی نہیں رہا**۔ | "ہل" as a bare progressive stem is nonstandard; "ہلتا" is the form. | گیٹ پر کوئی کھڑا ہے۔ بارش میں۔ ہلتا بھی نہیں۔ بس گھر کو دیکھ رہا ہے۔ |
| `dialogue.aarav_front_door_chained` | زنجیر لگی ہے۔ باہر سے۔ چچا نے مجھے **بند کر دیا**... | Where he locked *whom* is unclear; "اندر" sharpens both meaning and the creep. | زنجیر لگی ہے۔ باہر سے۔ چچا نے مجھے اندر بند کر دیا ہے... |
| `dialogue.aarav_escape_success` | کھل گیا۔ **بھاگو۔** پیچھے مڑ کر **مت دیکھنا**۔ بس بھاگو۔ | Arham is commanding *himself*; the plural imperative (بھاگو/دیکھنا) sounds like he is addressing someone else. | کھل گیا۔ بھاگ۔ پیچھے مڑ کر مت دیکھ۔ بس بھاگ۔ |
| `dialogue.aarav_shotgun_found` | دو کارتوس۔ بس اتنا ہی **چھوڑا ہے اس نے یہاں**۔ | Inverted word order strains the sentence (though it half-works as panic). | اس کی بندوق۔ دو کارتوس۔ اس نے یہاں بس اتنا ہی چھوڑا ہے۔ یہ اسے مارے گی نہیں... مگر شاید روک ضرور دے۔ |
| `strings."Once more and he will not let you go."` | **ایک بار اور، اور** وہ تمہیں جانے نہیں دیں گے۔ | Double "اور" reads as a stutter the English does not have. | ایک بار پھر پکڑے گئے تو وہ تمہیں جانے نہیں دیں گے۔ |
| `dialogue.police_farhan_greet` | میں سب انسپکٹر فرحان علی ہوں، کالونی پیٹرول سے۔ اس وقت **زحمت دینے کی** معذرت۔ | Slightly stilted; the idiomatic form is "زحمت کے لیے معذرت". (Polite register is right for a cop.) | السلام علیکم۔ میں سب انسپکٹر فرحان علی ہوں، کالونی پیٹرول سے۔ اس وقت زحمت کے لیے معذرت۔ |
| `dialogue.aarav_door_reply` | آپ کا گھر ڈھونڈنے میں بھی مشکل **ہوئی**۔ | "مشکل ہو گئی" is the natural colloquial form. | معاف کیجیے گا چچا، دیر ہو گئی۔ اندھیرے میں ساری گلیاں ایک جیسی لگتی ہیں۔ آپ کا گھر ڈھونڈنے میں بھی مشکل ہو گئی۔ |
| `dialogue.uncle_knock_response` | آ رہا ہوں بیٹا... **ایک منٹ رکو**۔ کہیں جانا نہیں۔ | Curt for an old man at his own door; a soft connector makes the warmth (and the oddness) land better. | آ رہا ہوں بیٹا... ایک منٹ، رک جاؤ۔ کہیں جانا نہیں۔ |
| `strings."He found me... Need to be more careful."` | اس نے مجھے ڈھونڈ لیا... مجھے **اور** محتاط رہنا ہوگا۔ | "اور" without "زیادہ/مزید" reads clipped; "اب" anchors the panic thought. | اس نے مجھے ڈھونڈ لیا... اب زیادہ محتاط رہنا ہوگا۔ |
| `dialogue.aarav_police_reply` | میں تو آج رات ہی آیا ہوں۔ اپنے چچا سے ملنے۔ **ندیم صاحب** سے۔ | Name switch: he says چچا everywhere else. May be deliberate distance in front of the police — if so, keep; if not, unify. | نہیں آفیسر۔ میں تو آج رات ہی آیا ہوں۔ اپنے چچا سے ملنے۔ چچا ندیم سے۔ |

## C. Strings / UI — bookish wording, register, consistency

| Key | Current Urdu | Problem | Better Urdu |
|---|---|---|---|
| `strings."Enter House"` · `"Enter the house and follow Uncle Nadeem to the dining room."` | گھر میں **داخل ہوں**... | "داخل ہوں" is the polite imperative but standalone it reads like first person "I enter". | گھر میں داخل ہو جائیں۔ |
| `strings."Walk up to the front porch and knock on Uncle Nadeem's door."` | **سامنے برآمدے** تک جائیں... | Clipped; needs "سامنے والے". | سامنے والے برآمدے تک جائیں اور چچا ندیم کے دروازے پر دستک دیں۔ |
| `strings."Downstairs. The front door."` | نیچے۔ **صدر دروازہ**۔ | Bookish next to the informal register of this hint set; "سامنے والا دروازہ" is used everywhere else. | نیچے۔ سامنے والا دروازہ۔ |
| `strings."Check the bedroom light switch..."` · `"Flip Light Switch"` | کمرے کا **بٹن** چیک کریں · **بٹن** دبائیں | "بٹن" reads as a generic (doorbell/shirt) button; the switch is "سوئچ" in `"Try the light switch."` → "بتی کا سوئچ دبا کر دیکھو". | کمرے کا سوئچ چیک کریں، پھر باہر جھانکیں۔ / سوئچ دبائیں |
| `strings."Hard — Heightened senses. Faster footstep alert."` | مشکل — تیز حواس۔ قدموں کی آہٹ پر **جلدی چوکنا**۔ | Dangling infinitive; the actor is unclear. | مشکل — تیز حواس۔ قدموں کی آہٹ پر جلد چوک لیتا ہے۔ |
| `strings."Go down the cellar stairs and search the workshop..."` | تہہ خانے کی سیڑھیاں اتریں اور **وہاں ورکشاپ میں**... | "وہاں" + "میں" is redundant. | تہہ خانے کی سیڑھیاں اتریں اور ورکشاپ میں فرار کے لیے کوئی اوزار ڈھونڈیں۔ |
| `strings."Reset to defaults"` (`"RESET TO DEFAULTS"`) | **اصل ترتیب** بحال کریں | Singular "ترتیب"; also "اصل" is vague. | پہلے جیسی ترتیبات بحال کریں۔ |
| `strings."Follow the trail into the garden."` | **نشان کے پیچھے** باغ میں جاؤ۔ | "کے پیچھے" = *behind* the mark; following a trail is "پر چلتے ہوئے". | خون کے نشان پر چلتے ہوئے باغ میں جاؤ۔ |
| `strings."\"Is he with you right now?\" ...Why would he ask that?"` | **«**کیا وہ اس وقت آپ کے ساتھ ہیں؟**»** ...اس نے یہ کیوں پوچھا؟ | Guillemets «» here; every other quoted line uses straight quotes ("..."). | "کیا وہ اس وقت آپ کے ساتھ ہیں؟" ...اس نے یہ کیوں پوچھا؟ |
| `strings."Heat it in the microwave."` | اسے **مائیکروویو** میں گرم کرو۔ | Every related key uses the **اوون** ("Place Food in Oven", oven timer dial). Either the scene really has a microwave (then fine) or the source line itself drifted — verify in-game. If it is the oven: | اسے اوون میں گرم کرو۔ |
| `dialogue.aarav_wake_captive_v3` | ...وہ مجھے کہیں اور **لے آئے ہیں**۔ | Same scene as `aarav_wake_captive` ("سب لے گیا وہ" — disrespectful). Post-revelation Arham elsewhere uses اس/وہ (disrespectful); the narrator screens (CAUGHT, Ending B) correctly keep respectful ان. Alternate takes should not disagree on honorifics. | میرا سر... یہ چچا کا گھر نہیں ہے۔ کھڑکیوں پر تختے۔ گرد۔ وہ مجھے کہیں اور لے گیا ہے۔ |
| `strings."This game contains horror themes..."` | اس گیم میں **ڈراؤنے مناظر**... | "Themes" narrowed to "scenes" — minor, and arguably scarier; listed only for completeness. | اس گیم میں ڈر کے موضوعات، اچانک تیز آوازیں، چمکتی روشنیاں اور خون شامل ہیں۔ |

## D. Consistency rules (global, not per-key)

| Term | Where | Recommendation |
|---|---|---|
| تہہ خانہ / تہ خانہ | تہہ خانہ in most keys; **تہ خانہ** in `"The cellar. In the garden..."`, `"Look around the cellar."`, `"Unlock the Cellar Door"`, Ending A text | Standard spelling is **تہہ خانہ** — unify all to it. |
| بٹن / سوئچ | "بٹن" for the light switch in 2 keys; "سوئچ" in `"Try the light switch."` | Use **سوئچ** for the wall switch; reserve بٹن for [E]-style buttons. |
| بیڈ / بستر | "بیڈ" once (`aarav_blackout_wake`); "بستر" elsewhere | Unify to **بستر**. |
| چرخی کا لیور / ونچ کا لیور | "ونچ" only in the "Get out" objective | Unify to **چرخی کا لیور**. |
| کودیں / چھلانگ | `Jump` vs `JUMP` binding labels | Unify to **چھلانگ**. |
| رکھیں / گرائیں | HUD `DROP` vs `Drop item` | DROP should be **گرائیں**. |
| چچا / دی انکل / ندیم صاحب | Title "چچا" ✓, credits "دی انکل", Arham's police reply "ندیم صاحب" | Title/credits → **چچا** everywhere (or keep Latin "THE UNCLE" as brand in both). "ندیم صاحب" in the police scene is defensible as deliberate distancing — a translator decision to make consciously. |
| Honorifics for the Uncle | Arham uses آپ/ان before the reveal, اس/وہ after (good characterization!); but `aarav_wake_captive` (v1) and `aaraw_wake_captive_v3` disagree | Keep the pre-reveal/post-reveal contrast, but make the two captive takes agree. |
| Register of objectives | Day-1 objectives formal (دروازے پر دستک دیں), night hints informal (کھٹکھٹاؤ، سو جاؤ) | Acceptable if the two sets render in different UIs (banner vs subtitle hints). Otherwise unify; formal is the safer default for objectives. |

## E. Checked and approved (no changes needed)

- Name spellings: **ارحم** and **چچا ندیم** are correct and consistent in every occurrence checked.
- Tone works: `uncle_catch_whisper`, `uncle_abduct` ("گھر والے گھر میں ہی رہتے ہیں۔"),
  `police_farhan_farewell` ("کنڈی لگا لو بیٹا۔ ابھی۔"), `uncle_dinner_finish`,
  `uncle_hallway_reply` ("جب اسے بھوک لگتی ہے۔"), `aarav_box_1/2/3`,
  Ending A/B strings, and `police_farhan_warn` ("اپنے چچا کو نہیں۔ ہمیں۔") all
  keep — or improve on — the English creepiness.
- Locale terms: فریج، گیٹ، کالونی پیٹرول، گلشن انکلیو، برائر لین، کارتوس، ٹارچ — consistent throughout.
- Placeholder keys (`%d`, `%s`, `[E]`, `[2]`) all survive intact in the Urdu values.

## F. Suggested fix order

1. 🔴 Section A (11 rows) — meaning errors and broken term consistency.
2. 🔴 تہہ خانہ spelling unification (4 keys, one pass).
3. 🟡 Section B grammar/naturalness rows.
4. 🟡 Section C + remaining consistency decisions (microwave vs oven — verify in-game first).
5. 🟢 Optional polish; keep the day/night register split only if it maps to different UI surfaces.
