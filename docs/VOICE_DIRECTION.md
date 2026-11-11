# THE UNCLE — Voice Direction Notes

**Shared brief:** THE UNCLE is a 30–40 minute, Android-first, paid, no-ads PS1-style psychological horror game built with Godot 4.7.2. Story source: `data/story.md` v3 (“Family stays”): Arham, Chacha Nadeem, Dadi, 12 Briar Lane, Gulshan Enclave, Pakistan. Keep the horror quiet and human. These are actor direction notes for the currently coded lines, not replacement dialogue or canon edits.

**Source scope:** every direct `_say()` / `_play_voice_line()` call in `scripts/systems/story_quest_director.gd` and `scripts/systems/captive_chapter.gd` was reviewed. There are 45 call sites and 43 unique spoken lines; the blackout line and abduction line each appear at two alternate call sites and should use one consistent performance. “What is hidden” is performance subtext, not permission to add new plot facts. Directions are supplied in English and Urdu; have a native Urdu director review phrasing before recording.

## Story Quest Director — arrival and porch

### Porch response — `story_quest_director.gd:608`, `uncle_knock_response.wav`
**Line:** Chacha: “Coming... one moment, beta. Don't go away.”

- **EN:** Warm and ordinary through the door; unhurried, medium-soft. Let the pause feel like someone finishing a household task. Hide how closely he was listening for Arham.
- **اردو:** دروازے کے پیچھے سے مانوس، روزمرہ اور نرم آواز؛ رفتار دھیمی، لہجہ ہلکا۔ وقفہ ایسے ہو جیسے وہ گھر کا کام چھوڑ کر آ رہا ہو۔ یہ نہ کھلے کہ وہ ارہم کے انتظار میں ہر آواز سن رہا تھا۔

### Door greeting — `story_quest_director.gd:616`, `uncle_door_greeting_n2.wav`
**Line:** Chacha: “Arham. You came. You look so much like your father. Come in, come in. Leave the bag by the door.”

- **EN:** Genuine affection, a little too relieved on “You came”; conversational pace, close and low. Hide the possessive weight beneath a practical welcome; do not sound threatening.
- **اردو:** سچی اپنائیت؛ “تم آ گئے” پر ذرا زیادہ راحت۔ بات چیت کی قدرتی رفتار اور قریب، نرم آواز۔ عملی خوش آمدید کے نیچے اپنا پن اور قابو رکھنے کی خواہش چھپی رہے؛ دھمکی نہ لگے۔

### Arham’s door reply — `story_quest_director.gd:617`, `aarav_door_reply.wav`
**Line:** Arham: “Sorry I'm late, Chacha. Every street here looks the same in the dark. Even your house was hard to find.”

- **EN:** Polite, mildly tired, with a small self-conscious apology; natural pace and low volume. Hide his unease at being back in a place he barely knows.
- **اردو:** مؤدب اور ہلکا تھکا ہوا؛ معذرت میں معمولی جھجک، رفتار فطری اور آواز دھیمی۔ واپسی کی بےچینی کو شائستگی کے پیچھے رکھے۔

### Dinner invitation — `story_quest_director.gd:625`, `uncle_dinner_ready.wav`
**Line:** Chacha: “Shoes by the mat. The table is set. I cooked for two... I always cook for two.”

- **EN:** Matter-of-fact hospitality; steady pace, medium-soft. Give “I always cook for two” a slight private tenderness, not a dramatic pause. Hide how much he wants this visit to feel permanent.
- **اردو:** سادہ مہمان نوازی؛ ٹھہری ہوئی رفتار، درمیانی مگر نرم آواز۔ “میں ہمیشہ دو کے لیے پکاتا ہوں” میں ہلکی ذاتی نرمی ہو، ڈرامائی توقف نہیں۔ اس خواہش کو چھپائے کہ یہ ملاقات ہمیشہ کے لیے ہو جائے۔

## Story Quest Director — dinner

### Food and mother — `story_quest_director.gd:920`, `uncle_dinner_line1.wav`
**Line:** Chacha: “Eat. Eat, beta. You're thin. Your mother called last Sunday. She sounded tired. She worries too much.”

- **EN:** Caring, gently insistent; moderate pace, intimate table volume. The second “Eat” is affectionate correction. Hide that he is steering Arham away from concern about his mother.
- **اردو:** خیال رکھنے والا اور نرمی سے اصرار؛ رفتار درمیانی، دسترخوان کی قریب آواز۔ دوسرا “کھاؤ” پیار بھری تاکید ہو۔ ماں کے بارے میں ارہم کی فکر کو دوسری طرف موڑنے کی کوشش چھپی رہے۔

### Arham answers — `story_quest_director.gd:921`, `aarav_dinner_line1.wav`
**Line:** Arham: “She's fine, Chacha. Just busy. She sends her love.”

- **EN:** Reassuring by habit, a little too quick; soft volume. Hide uncertainty about whether he should ask more.
- **اردو:** عادتاً تسلی دیتا ہوا، ذرا جلدی میں؛ نرم آواز۔ یہ شک چھپائے کہ اسے مزید پوچھنا چاہیے یا نہیں۔

### Dadi’s recipe — `story_quest_director.gd:924`, `uncle_dinner_line2.wav`
**Line:** Chacha: “Good. Good. The mutton is from the cold room. Dadi's recipe. Nothing is wasted in this house.”

- **EN:** Pleasant approval, then practical pride; unforced pace and table-level volume. Hide the unease in “cold room” and the rule-like edge of “nothing is wasted.” Never telegraph a secret.
- **اردو:** خوش دلی سے تائید، پھر گھر کے کھانے پر فخر؛ فطری رفتار اور نرم آواز۔ “ٹھنڈے کمرے” پر بےچینی اور “کچھ ضائع نہیں ہوتا” کی حکم جیسی سختی چھپی رہے۔ راز کا اشارہ نمایاں نہ ہو۔

### Briar Lane and belonging — `story_quest_director.gd:926`, `uncle_dinner_line3.wav`
**Line:** Chacha: “It is quiet on Briar Lane. Nobody asks questions here. I like that. People should stay where they belong.”

- **EN:** Calm, almost reflective; slow slightly on “I like that.” Keep volume low and even. Hide his belief that staying is a duty; the line should still pass as an opinion about a quiet street.
- **اردو:** پُرسکون، جیسے سوچتے ہوئے بات کر رہا ہو؛ “مجھے یہ اچھا لگتا ہے” پر رفتار ذرا کم۔ آواز دھیمی اور یکساں۔ یہ یقین چھپا رہے کہ لوگوں کو اپنی جگہ رہنا چاہیے؛ بات بظاہر محلے کی خاموشی پر رائے لگے۔

### Dinner ends — `story_quest_director.gd:927`, `uncle_dinner_finish.wav`
**Line:** Chacha: “Take your time. When you are done, stand up. Your room is ready upstairs. You will sleep well. Everyone sleeps well here.”

- **EN:** Patient, gently directive; medium-slow and soft. “Everyone sleeps well here” should sound reassuring on the surface. Hide his need to manage what happens next; no overt menace.
- **اردو:** صابر اور نرمی سے ہدایت دیتا ہوا؛ درمیانی سے دھیمی رفتار، نرم آواز۔ “یہاں سب اچھی نیند سوتے ہیں” اوپر سے تسلی لگے۔ آگے کیا ہوگا اسے قابو میں رکھنے کی خواہش چھپی رہے؛ کھلی دھمکی نہ ہو۔

## Story Quest Director — television and bedtime

### Sit for TV — `story_quest_director.gd:1248`, `uncle_tv_line1.wav`
**Line:** Chacha: “Sit. Let's see if the world has ended yet.”

- **EN:** Dry, familiar humor without a joke-reading voice; relaxed pace, medium-low. Hide that he is testing whether Arham will follow simple instructions.
- **اردو:** خشک مگر مانوس مزاح، لطیفہ سنانے کا انداز نہیں؛ آرام دہ رفتار، درمیانی سے دھیمی آواز۔ یہ بات چھپی رہے کہ وہ دیکھ رہا ہے ارہم اس کی ہدایت مانتا ہے یا نہیں۔

### TV bulletin — `story_quest_director.gd:1249`, `tv_news_bulletin_n2.wav`
**Line:** TV Anchor: “City Police advise residents of Gulshan Enclave to lock all doors after dark. Two residents have been missing since Tuesday. A third report was filed this evening. Anyone with information is asked to come forward.”

- **EN:** Neutral local broadcast delivery; clear diction, measured pace, consistent studio volume. Do not add horror or implication. The anchor hides nothing; the factual tone lets the information itself create unease.
- **اردو:** مقامی نشریاتی انداز میں غیر جانبدار، صاف ادائیگی، نپی تلی رفتار اور یکساں نشریاتی آواز۔ خوف یا اشارہ شامل نہ کریں۔ اینکر کچھ نہیں چھپا رہا؛ حقائق کی سادگی سے بےچینی پیدا ہو۔

### Chacha reacts to news — `story_quest_director.gd:1250`, `uncle_tv_react.wav`
**Line:** Chacha: “Missing. People go missing everywhere. They wander off. They always come back... or they don't.”

- **EN:** Dismissive but not angry; conversational rhythm, quiet volume. Let the final clause fall flat rather than ominously. Hide that the subject is too close to home.
- **اردو:** بات ٹالنے والا مگر غصے کے بغیر؛ عام گفتگو کی رفتار، دھیمی آواز۔ آخری فقرہ بےتاثر سا گرے، پراسرار انداز نہ ہو۔ موضوع سے اس کی قربت چھپی رہے۔

### Chacha goes upstairs — `story_quest_director.gd:1251`, `uncle_bedtime_n2.wav`
**Line:** Chacha: “I'm going up. My knees. Lock the front door before you sleep, Arham. And whatever you hear tonight... the house is old. It talks.”

- **EN:** Familiar physical complaint, then caring instruction; even pace and ordinary household volume. Make “the house is old” a casual explanation, not a warning. Hide his awareness that the sounds may frighten Arham.
- **اردو:** گھٹنوں کی مانوس شکایت، پھر خیال رکھنے والی ہدایت؛ معمول کی گھریلو آواز اور یکساں رفتار۔ “گھر پرانا ہے” کو عام وضاحت رکھیں، تنبیہ نہیں۔ یہ آگاہی چھپی رہے کہ رات کی آوازیں ارہم کو ڈرا سکتی ہیں۔

## Story Quest Director — kitchen and police visit

### Hunger thought — `story_quest_director.gd:1424`, `aarav_hungry_v3.wav`
**Line:** Arham: “Half past eleven. I barely touched the meat. It tasted sweet. Something from the fridge, then sleep.”

- **EN:** Quiet late-night self-talk; tired pace with a small pause after “sweet.” Keep volume close and inward. Hide a flicker of doubt by immediately moving to a practical plan.
- **اردو:** رات گئے خود سے دھیمی بات؛ تھکی رفتار، “میٹھا” کے بعد مختصر وقفہ۔ آواز اندرونی اور قریب رہے۔ معمولی شک کو فوراً عملی سوچ کی طرف جا کر چھپائے۔

### Officer greeting — `story_quest_director.gd:1686`, `police_farhan_greet.wav`
**Line:** Farhan: “Good evening. Sub-Inspector Farhan Ali, Colony Patrol. Sorry for the hour.”

- **EN:** Professional and courteous; clear, moderate pace, outside-door volume. Hide fatigue, not suspicion; avoid sounding like an interrogator.
- **اردو:** پیشہ ورانہ اور مؤدب؛ صاف، درمیانی رفتار، دروازے کے باہر سے مناسب بلند آواز۔ تھکن چھپ سکتی ہے، شک نہیں؛ تفتیشی سختی نہ ہو۔

### Officer asks — `story_quest_director.gd:1687`, `police_farhan_ask.wav`
**Line:** Farhan: “We are going house to house on Briar Lane. Have you seen or heard anything strange tonight? Anything at all?”

- **EN:** Routine question with careful attention; measured pace, firm but not loud. Hide that he is listening for a specific reaction to “anything at all.”
- **اردو:** معمول کا سوال مگر پوری توجہ کے ساتھ؛ نپی تلی رفتار، مضبوط مگر بلند نہیں۔ “کچھ بھی” کے جواب پر خاص دھیان چھپا رہے۔

### Arham answers officer — `story_quest_director.gd:1688`, `aarav_police_reply.wav`
**Line:** Arham: “No, officer. I only arrived tonight. I'm here to see my uncle. Nadeem.”

- **EN:** Respectful, slightly guarded; even pace, low-to-medium volume. Hide confusion about why the officer asks and reluctance to make trouble for family.
- **اردو:** احترام کے ساتھ، ذرا محتاط؛ یکساں رفتار، دھیمی سے درمیانی آواز۔ افسر کے سوال پر الجھن اور خاندان کے لیے مسئلہ نہ بنانے کی خواہش چھپی رہے۔

### Officer’s warning — `story_quest_director.gd:1689`, `police_farhan_warn.wav`
**Line:** Farhan: “Nadeem. Yes. Is he with you right now? ... Never mind. Keep the doors deadbolted. If something feels wrong, you call the precinct. Not your uncle. Us.”

- **EN:** A brief hesitation on the name, then controlled urgency; slower on “Not your uncle. Us.” Keep volume professional. Hide the reason he recognizes Nadeem; do not imply knowledge beyond the line.
- **اردو:** نام پر مختصر توقف، پھر قابو میں فوری سنجیدگی؛ “چچا کو نہیں، ہمیں” پر رفتار کم۔ آواز پیشہ ورانہ رہے۔ ندیم کو پہچاننے کی وجہ چھپی رہے؛ لکھی ہوئی بات سے زیادہ علم ظاہر نہ ہو۔

### Arham thanks him — `story_quest_director.gd:1690`, `aarav_police_thanks.wav`
**Line:** Arham: “Okay. Thank you, officer.”

- **EN:** Polite and automatic, with a small exhale; soft, brief delivery. Hide the unease behind good manners.
- **اردو:** مؤدب اور قدرے بےساختہ، آخر میں ہلکی سانس؛ نرم اور مختصر۔ شائستگی کے پیچھے بےچینی چھپی رہے۔

### Officer leaves — `story_quest_director.gd:1691`, `police_farhan_farewell.wav`
**Line:** Farhan: “Lock it, son. Right now.”

- **EN:** Quietly firm, no bark; compact pace, clear outside-door volume. Hide concern without turning it into a threat.
- **اردو:** دھیمی مگر پُرعزم آواز، ڈانٹ نہیں؛ مختصر ادائیگی، دروازے کے باہر سے صاف آواز۔ تشویش رہے مگر دھمکی نہ بنے۔

## Story Quest Director — upstairs and blackout

### Hallway startle — `story_quest_director.gd:1782`, `aarav_hallway_startle_v3.wav`
**Line:** Arham: “Chacha? You scared me. I thought you were asleep.”

- **EN:** A genuine small startle, then embarrassed recovery; quick first phrase, softer second phrase. Hide fear by making it sound like mild surprise.
- **اردو:** اچانک مگر مختصر چونک، پھر سنبھلتی ہوئی جھجک؛ پہلا فقرہ تیز، دوسرا نرم۔ خوف کو معمولی حیرت بنا کر چھپائے۔

### Chacha replies — `story_quest_director.gd:1785`, `uncle_hallway_reply_n2.wav`
**Line:** Chacha: “I don't sleep much. The house makes sounds when the weather turns. When it is hungry. Go to bed, Arham. Don't wander in the dark.”

- **EN:** Mild, tired, almost amused; low volume, unhurried pace. Keep “when it is hungry” matter-of-fact. Hide his control of Arham’s movement inside ordinary concern.
- **اردو:** ہلکی تھکن اور معمولی مسکراہٹ؛ دھیمی آواز، بےجلدی رفتار۔ “جب اسے بھوک لگتی ہے” کو سادہ حقیقت کی طرح کہیں۔ ارہم کی نقل و حرکت قابو میں رکھنے کی خواہش عام فکر کے پیچھے چھپے۔

### Blackout wake — `story_quest_director.gd:1918` and `:1927`, `aarav_blackout_wake.wav`
**Line:** Arham: “The power is out. Totally black. My flashlight... it was on the bedside table.”

- **EN:** Disoriented whisper becoming practical; slow first words, then a little quicker on locating the torch. Keep volume very low. Hide panic by narrating the next useful step.
- **اردو:** نیند اور اندھیرے کی الجھن سے عملی سوچ کی طرف؛ ابتدا دھیمی، ٹارچ کا ذکر کرتے ہوئے ذرا تیز۔ آواز بہت نرم۔ اگلا کام سوچ کر گھبراہٹ چھپائے۔

**Continuity note:** the same cue appears at two code branches; use one performance and one subtitle treatment.

### Torch found — `story_quest_director.gd:1954`, `aarav_flashlight_found.wav`
**Line:** Arham: “Got it. Okay. Okay.”

- **EN:** Relief held in check; two short, breathy confirmations, close whisper. Hide how badly he needed the light.
- **اردو:** دبی ہوئی راحت؛ دو مختصر، سانس کے ساتھ نکلتے ہوئے “ٹھیک ہے”، قریب سرگوشی۔ روشنی کی ضرورت کتنی تھی، یہ نہ کھلے۔

### Dead switch — `story_quest_director.gd:2034`, `aarav_light_switch_dead.wav`
**Line:** Arham: “Dead. The whole colony must be out.”

- **EN:** Testing the switch, then reaching a practical conclusion; clipped first word, quiet matter-of-fact tone. Hide the fear of being alone in the dark.
- **اردو:** سوئچ آزمانے کے بعد عملی نتیجہ؛ پہلا لفظ مختصر، پھر سادہ دھیمی آواز۔ اندھیرے میں تنہا ہونے کا خوف چھپا رہے۔

### Figure at the gate — `story_quest_director.gd:2066`, `aarav_window_silhouette.wav`
**Line:** Arham: “There is someone standing at the gate. In the rain. Not moving. Just looking at the house.”

- **EN:** Careful observation, each short clause quieter; restrained pace, near-whisper. Hide the impulse to dismiss what he saw; do not sound certain who it is.
- **اردو:** احتیاط سے مشاہدہ؛ ہر مختصر فقرہ قدرے دھیمی آواز میں، رفتار ٹھہری ہوئی، تقریباً سرگوشی۔ دیکھی ہوئی چیز کو جھٹلانے کی خواہش چھپی رہے؛ یہ یقین نہ ہو کہ وہ کون ہے۔

## Story Quest Director — empty room, exit and cellar

### Chacha’s empty room — `story_quest_director.gd:2122`, `aarav_uncle_room_empty.wav`
**Line:** Arham: “Chacha? The bed is empty... and cold. Like nobody has slept here in years.”

- **EN:** Calls softly first, then notices the cold; slow down on “in years.” Keep volume low. Hide the alarming implication from himself for a beat.
- **اردو:** پہلے دھیمی آواز میں پکارتا ہے، پھر ٹھنڈ محسوس کرتا ہے؛ “برسوں سے” پر رفتار کم۔ آواز نرم۔ ایک لمحے کے لیے خطرناک مطلب خود سے چھپائے۔

### Downstairs crash — `story_quest_director.gd:2143`, `aarav_crash_react.wav`
**Line:** Arham: “Something just broke downstairs. Something heavy.”

- **EN:** Startled but trying to assess; quick first sentence, short pause, quieter second sentence. Hide the urge to run by focusing on what happened.
- **اردو:** چونکا ہوا مگر سمجھنے کی کوشش میں؛ پہلا جملہ جلدی، مختصر وقفہ، دوسرا دھیمی آواز میں۔ بھاگنے کی خواہش کو واقعے کی شناخت پر توجہ دے کر چھپائے۔

### Chained front door — `story_quest_director.gd:2158`, `aarav_front_door_chained.wav`
**Line:** Arham: “Chained. From the outside. Chacha locked me in...”

- **EN:** Realization in fragments; low voice, pauses between each phrase. Hide the first edge of panic, not the fact he understands the danger.
- **اردو:** ٹوٹے ہوئے فقرے، ہر فقرے کے بیچ توقف؛ آواز دھیمی۔ گھبراہٹ کی ابتدا چھپانے کی کوشش ہو، خطرہ سمجھنے کی بات نہیں۔

### Kitchen window — `story_quest_director.gd:2173`, `aarav_kitchen_window.wav`
**Line:** Arham: “The latch is loose. I can fit through. Quietly. Don't make a sound.”

- **EN:** Quiet problem-solving; steady whisper, a little quicker once he finds an exit. Hide fear behind careful instructions to himself.
- **اردو:** خاموشی سے مسئلہ حل کرتا ہوا؛ یکساں سرگوشی، راستہ ملنے پر قدرے تیز۔ احتیاطی خودکلامی کے پیچھے خوف چھپا رہے۔

### Blood trail — `story_quest_director.gd:2291`, `aarav_blood_trail.wav`
**Line:** Arham: “That is blood. Someone was dragged through here. Toward the garden.”

- **EN:** Factual and hushed; short pauses between observations, no melodrama. Hide revulsion while trying to make the trail useful information.
- **اردو:** حقیقت بیان کرتا ہوا، دبی آواز؛ مشاہدات کے درمیان چھوٹے وقفے، ڈرامائی انداز نہیں۔ راستہ سمجھنے کی کوشش میں کراہت چھپائے۔

### Chacha catches Arham — `story_quest_director.gd:2351`, `uncle_catch_whisper.wav`
**Line:** Chacha: “There you are, beta. Where would you go? This is your family's house. Stay.”

- **EN:** Near, quiet and almost affectionate; slow, soft breath, never snarling. Hide the coercion inside the language of home and family.
- **اردو:** قریب، دھیمی اور تقریباً پیار بھری آواز؛ آہستہ نرم سانس، غرانا نہیں۔ گھر اور خاندان کے لفظوں میں جبر چھپا رہے۔

### Cellar key — `story_quest_director.gd:2444`, `aarav_cellar_key_v3.wav`
**Line:** Arham: “A brass key. The tag says Cellar.”

- **EN:** Focused, matter-of-fact discovery; quiet, short delivery. Hide anticipation; he has found a useful object, not solved the mystery.
- **اردو:** توجہ سے، سادہ انداز میں دریافت؛ دھیمی اور مختصر ادائیگی۔ تجسس کو قابو میں رکھے؛ اسے ایک کام کی چیز ملی ہے، راز حل نہیں ہوا۔

### Cellar door opens — `story_quest_director.gd:2463`, `aarav_cellar_open.wav`
**Line:** Arham: “The key turns. The air down here is cold... and it smells of iron.”

- **EN:** Quiet sensory report; let the breath catch slightly after “cold.” Moderate-slow, close voice. Hide the fear by naming what he senses.
- **اردو:** حواس پر مبنی دھیمی بات؛ “ٹھنڈی” کے بعد سانس ذرا اٹکے۔ رفتار درمیانی سے دھیمی، قریب آواز۔ محسوس ہونے والی چیزیں گن کر خوف چھپائے۔

### Box contents, first observation — `story_quest_director.gd:2496`, `aarav_box_1_v3.wav`
**Line:** Arham: “Shoes. A school ID card. A boy... fourteen.”

- **EN:** Inventory-like at first, then a small break on the age; slow, quiet. Hide the realization that this is connected to real people.
- **اردو:** ابتدا میں چیزیں گنتا ہوا، عمر پر معمولی ٹوٹن؛ دھیمی اور آہستہ آواز۔ یہ احساس چھپائے کہ یہ کسی حقیقی خاندان سے جڑا ہے۔

### Box contents, second observation — `story_quest_director.gd:2497`, `aarav_box_2_n2.wav`
**Line:** Arham: “A woman's bangle. A bus pass. Gulshan Enclave. All of them.”

- **EN:** Each object lands separately; leave a beat before “All of them.” Low volume, increasingly unsettled but controlled. Hide the pattern he is beginning to see.
- **اردو:** ہر چیز الگ محسوس ہو؛ “یہ سب” سے پہلے ایک وقفہ۔ آواز دھیمی، بےچینی بڑھتی ہو مگر قابو میں۔ بنتا ہوا تعلق ابھی چھپا رہے۔

### Box contents, photograph — `story_quest_director.gd:2498`, `aarav_box_3.wav`
**Line:** Arham: “And under them... a photo of me. From Mum's album.”

- **EN:** Quiet recognition; pause after “under them,” then speak “me” softly and clearly. Hide the immediate fear beneath stunned attention.
- **اردو:** خاموش شناخت؛ “ان کے نیچے” کے بعد وقفہ، پھر “میری” دھیمی مگر صاف آواز میں۔ ساکت حیرت کے پیچھے فوری خوف چھپا رہے۔

### Shotgun found — `story_quest_director.gd:2535`, `aarav_shotgun_found.wav`
**Line:** Arham: “His shotgun. Two shells. That is all he left down here. It will not kill him... but it might stop him.”

- **EN:** Practical assessment under stress; clipped list, then slower caution. Keep voice low. Hide the moral discomfort of considering the weapon; no action-hero confidence.
- **اردو:** دباؤ میں عملی اندازہ؛ ابتدا مختصر، پھر احتیاط سے آہستہ۔ آواز دھیمی۔ ہتھیار استعمال کرنے کے خیال کی اخلاقی بےآرامی چھپی رہے؛ ہیرو جیسا اعتماد نہ ہو۔

### Bolt cutters found — `story_quest_director.gd:2549`, `aarav_cutters_found.wav`
**Line:** Arham: “Bolt cutters. Heavy. The gate chain... I can break it.”

- **EN:** Relief contained by caution; pause after “Heavy,” then a firmer finish. Quiet voice. Hide how exposed he feels carrying a tool that may make noise.
- **اردو:** احتیاط میں دبی راحت؛ “بھاری ہیں” کے بعد وقفہ، آخر میں قدرے پختگی۔ دھیمی آواز۔ شور کرنے والا اوزار اٹھانے کی بےچینی چھپی رہے۔

### Gate opens — `story_quest_director.gd:2580`, `aarav_escape_success.wav`
**Line:** Arham: “It's open. Run. Don't look back. Just run.”

- **EN:** Urgent self-command, not triumph; short breaths, quick pace, raised only enough to cut through the chase. Hide hope by focusing on immediate movement.
- **اردو:** خود کو فوری حکم دیتا ہوا، فتح کا اعلان نہیں؛ چھوٹی سانسیں، تیز رفتار، تعاقب سے سنائی دینے جتنی بلند آواز۔ امید کو اگلے قدم پر توجہ دے کر چھپائے۔

## Captive Chapter — abduction and other house

### Abduction — `captive_chapter.gd:130` and `:250`, `uncle_abduct.wav`
**Line:** Chacha: “Shh. Sleep now, beta. Family stays.”

- **EN:** Close and low, with a calming hush; slow and gentle. “Family stays” is certain, not theatrical. Hide the violence behind a caretaker’s soothing manner.
- **اردو:** قریب اور دھیمی، چپ کرانے والی تسلی؛ آہستہ اور نرم۔ “خاندان ساتھ رہتا ہے” میں یقین ہو، ڈراما نہیں۔ نگہداشت کے انداز کے پیچھے تشدد چھپا رہے۔

**Continuity note:** this same line is invoked from two code paths; one consistent take is intended.

### Waking captive — `captive_chapter.gd:328`, `aarav_wake_captive_v3.wav`
**Line:** Arham: “My head... This isn't Chacha's house. Boarded windows. Dust. He brought me somewhere else.”

- **EN:** Groggy breath, then focused recognition; slow at first, with separated observations. Keep volume low. Hide panic by making a mental inventory of surroundings.
- **اردو:** نیند اور درد کی بھاری سانس، پھر پہچان؛ ابتدا آہستہ، مشاہدات الگ الگ۔ آواز دھیمی۔ اردگرد کی چیزیں گن کر گھبراہٹ چھپائے۔

### Gate escape in captive house — `captive_chapter.gd:527`, `aarav_escape_success.wav`
**Line:** Arham: “It's open. Run. Don't look back. Just run.”

- **EN:** Same intention as the other gate escape cue: urgent self-command without victory; clipped breaths and fast pacing, clearly audible over pursuit. Hide hope behind immediate action.
- **اردو:** دوسرے گیٹ والے فقرے جیسا ارادہ: فتح نہیں، خود کو فوری حکم؛ تیز سانسیں اور جلد رفتار، تعاقب میں صاف سنائی دے۔ امید کو فوراً عمل کرنے کے پیچھے چھپائے۔

## Recording and continuity notes

- Keep Chacha’s lines recognizably kind; do not make him hiss, growl, or announce villain intent. His danger comes from ordinary tenderness paired with control.
- Keep Arham’s inner speech private and observant. Avoid exaggerated panic, quips, or explaining the mystery to himself.
- The same named speaker must retain one voice identity across English and Urdu options. Urdu is an adapted performance direction, not an accent stereotype; consult a native Urdu voice director for pronunciation and natural phrasing.
- The source uses current speaker labels “Arham,” “Uncle Nadeem,” “TV Anchor,” and “Sub-Inspector Farhan Ali.” Preserve those labels in recording manifests; this document does not rename code assets or rewrite the script.

