import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[1]
dm = json.loads((ROOT / "data/dialogue_master.json").read_text(encoding="utf-8"))
master_by_id = {e["id"]: e for e in dm["lines"]}

# Hand-crafted rewrites keyed by id (covering all 190 dialogue_master.json lines + extra in-game lines)
# Tuple: (en, ur, ur_roman, direction, whisper, timing_critical, why)
REWRITES = {
    # --- ACT 1: ARRIVAL DRIVE & PHONE ---
    "aarav_arrive_1": (
        "Ten years. Haven't seen Chachu since Abbu's funeral.",
        "دس سال ہو گئے... ابو کے جنازے کے بعد سے چاچو سے ملا ہی نہیں۔",
        "Das saal ho gaye... Abbu ke janazay ke baad se Chachu se mila hi nahi.",
        "Quiet, reflective, tired from driving, understated.",
        False, True, "Replaced 'Abu's' with consistent 'Abbu's' Pakistani English spelling."
    ),
    "aarav_arrive_2": (
        "Then out of nowhere he calls. 'Come stay the night, beta.'",
        "پھر پچھلے ہفتے خود ہی فون کر دیا... 'گھر آ جاؤ، بیٹا۔'",
        "Phir pichlay haftay khud hi phone kar diya... 'Ghar aa jao, beta.'",
        "Quiet, slightly puzzled, casual inner thought while driving.",
        False, True, "Made English sound less stiff and kept tight for drive timing."
    ),
    "aarav_arrive_3": (
        "Reserve light's on... There's a pump before the forest. Better tank up there.",
        "پٹرول کی لائٹ آن ہو گئی... جنگل سے پہلے پمپ ہے، وہیں سے ڈلوا لوں گا۔",
        "Petrol ki light on ho gayi... jangal se pehlay pump hai, wahin se dalwa loon ga.",
        "Matter-of-fact, tired, muttering to himself on a dark road.",
        False, True, "Used natural Pakistani driving idiom ('reserve light' / 'pump' / 'tank up')."
    ),
    "aarav_comforting": (
        "Great. Just what I needed.",
        "واہ، بڑی تسلی ہوئی۔",
        "Wah, bari tasalli hui.",
        "Dry, quiet, slightly sarcastic sigh under his breath after radio news.",
        False, True, "More natural tired sarcasm than 'That's comforting.'"
    ),
    "radio_bulletin": (
        "City FM news. The Met Office is forecasting heavy rain through the night—expect waterlogging on low-lying roads. Meanwhile, police say the search is still underway for two residents reported missing near Gulshan Enclave. Commuters are advised to avoid unlit roads after dark.",
        "سٹی ایف ایم نیوز۔ محکمہ موسمیات نے رات بھر تیز بارش کی پیش گوئی کی ہے؛ نشیبی علاقوں میں پانی جمع ہو سکتا ہے۔ ادھر گلشن انکلیو کے قریب سے لاپتہ ہونے والے دو شہریوں کی تلاش تاحال جاری ہے۔ شہریوں کو ہدایت کی جاتی ہے کہ رات گئے سنسان سڑکوں پر سفر سے گریز کریں۔",
        "City FM News. Mahkama-e-Mausamiyat ne raat bhar tez barish ki peshgoi ki hai; nasheebi ilaqon mein pani jama ho sakta hai. Idhar Gulshan Enclave ke qareeb se lapata honay walay do shehriyon ki talash ta-haal jari hai. Shehriyon ko hidayat ki jati hai ke raat gaye sunsaan sarkon par safar se gurez karein.",
        "Pakistani FM newsreader; crisp, measured broadcast cadence, slightly compressed radio feel.",
        False, True, "Removed clunky 'warning' loanword in formal Urdu news; authentic Pakistani FM broadcast phrasing."
    ),
    "line_3f0694517b": (
        "At the petrol pump now. Almost there.",
        "پٹرول پمپ پر ہوں۔ بس پہنچنے والا ہوں۔",
        "Petrol pump par hoon. Bas pohnchnay wala hoon.",
        "Phone text message.",
        False, False, "Tighter, natural SMS cadence."
    ),
    "line_f62a6b4601": (
        "Don't worry, Ammi. I'll call once I get in.",
        "امی فکر نہ کریں، پہنچ کر کال کرتا ہوں۔",
        "Ammi fikar na karein, pohnch kar call karta hoon.",
        "Phone text message.",
        False, False, "More natural Urdu SMS ('pohnch kar call karta hoon')."
    ),
    "line_8957f47c05": (
        "Just leaving the pump, Chachu. Be there soon.",
        "پمپ سے نکل رہا ہوں چاچو، بس آ رہا ہوں۔",
        "Pump se nikal raha hoon Chachu, bas aa raha hoon.",
        "Phone text message.",
        False, False, "Natural Pakistani nephew text to uncle."
    ),
    "line_d19cfcd1a0": (
        "Thanks, Chachu. See you in a bit.",
        "شکریہ چاچو، بس ابھی ملتے ہیں۔",
        "Shukriya Chachu, bas abhi miltay hain.",
        "Phone text message.",
        False, False, "Natural casual warmth ('jald' -> 'bas abhi')."
    ),

    # --- ACT 1: PETROL PUMP ---
    "aarav_station_fill": (
        "Almost there. Chachu's house is just past the forest.",
        "بس پہنچنے والا ہوں۔ چاچو کا گھر جنگل کے اس پار ہی ہے۔",
        "Bas pohnchnay wala hoon. Chachu ka ghar jangal ke us paar hi hai.",
        "Tired, relieved to stop driving for a minute, calm.",
        False, True, "Replaced awkward 'بالکل پار' with natural 'جنگل کے اس پار'."
    ),
    "aarav_station_phone": (
        "Ammi worries way too much.",
        "امی بھی خواہ مخواہ اتنی فکر کرتی ہیں۔",
        "Ammi bhi khwah-makhwah itni fikar karti hain.",
        "Fond, half-smiling sigh while looking at his phone.",
        False, True, "Kept natural Urdu phrasing, smoothed English."
    ),
    "station_attendant_1": (
        "Forty litres? ...Heading out far at this hour, beta?",
        "چالیس لیٹر؟ ...اتنی رات گئے کدھر جا رہے ہو، بیٹا؟",
        "Chalis litre? ...Itni raat gaye kidhar ja rahay ho, beta?",
        "Tired night-shift pump attendant, polite, casual, slightly curious.",
        False, True, "Replaced 'اتنی رات کو' with more idiomatic 'اتنی رات گئے'."
    ),
    "aarav_station_reply": (
        "Gulshan Enclave. My Chachu lives there—Nadeem.",
        "گلشن انکلیو۔ اپنے چاچو کے گھر جا رہا ہوں... ندیم نام ہے ان کا۔",
        "Gulshan Enclave. Apnay Chachu ke ghar ja raha hoon... Nadeem naam hai un ka.",
        "Tired, polite, answering casually while stretching.",
        False, True, "Fixed ambiguous Urdu 'ندیم صاحب' which sounded like addressing the attendant."
    ),
    "station_attendant_2": (
        "Nadeem sahib... Oh. So you're the nephew. He told me you'd be coming tonight.",
        "ندیم صاحب... اچھا، تو تم ہو ان کے بھتیجے۔ وہ کہہ رہے تھے تم آج رات آ رہے ہو۔",
        "Nadeem sahab... Acha, to tum ho un ke bhatijay. Woh keh rahay thay tum aaj raat aa rahay ho.",
        "Slight pause on hearing the name, voice drops slightly, guarded recognition.",
        False, True, "Authentic Pakistani Urdu cadence ('آ رہے ہو')."
    ),
    "station_attendant_3": (
        "Every Thursday, he stops by for fuel. Always grabs two cold drinks. Says they're for the family.",
        "ہر جمعرات یہیں آتے ہیں پٹرول ڈلوانے۔ ہمیشہ دو ٹھنڈی بوتلیں لیتے ہیں... کہتے ہیں گھر والوں کے لیے۔",
        "Har Jumerat yahin aatay hain petrol dalwanay. Hamesha do thandi botlein letay hain... kehtay hain ghar walon ke liye.",
        "Unsettled, remembering something odd he never thought twice about before.",
        False, True, "Smoothed English and Urdu ('grabbed' -> 'grabs two cold drinks', 'ہر جمعرات یہیں آتے ہیں')."
    ),
    "station_attendant_4": (
        "He lives alone, beta. ...Leave the cash, it's settled. He paid for your petrol this morning. Head straight there—don't stop anywhere in the forest.",
        "مگر وہ تو اکیلے رہتے ہیں، بیٹا۔ ...ارے، پیسے رہنے دو۔ تمہارے پٹرول کے پیسے وہ صبح ہی دے گئے تھے۔ سیدھا گھر جانا... جنگل میں کہیں رکنا مت۔",
        "Magar woh to akelay rehtay hain, beta. ...Aray, paisay rehnay do. Tumharay petrol ke paisay woh subah hi de gaye thay. Seedha ghar jana... jangal mein kahin rukna mat.",
        "Quieter, leaning in slightly, genuine quiet warning before walking back.",
        False, True, "More natural exchange when Noor reaches to pay ('پیسے رہنے دو', 'your petrol' Pakistani English)."
    ),
    "aarav_station_after": (
        "Paid this morning? How did he even know I'd stop here?",
        "صبح ہی پیسے دے دیے؟ انہیں کیسے پتا تھا میں اسی پمپ پر رکوں گا؟",
        "Subah hi paisay de diye? Unhein kaisay pata tha main isi pump par rukoon ga?",
        "Uneasy, frowning to himself as he walks back to the car.",
        False, True, "Clarified logic ('اسی پمپ پر رکوں گا' - why THIS pump specifically?)."
    ),

    # --- ACT 1: PORCH & ARRIVAL AT BRIAR LANE ---
    "v2_porch_noor_knock": (
        "Chachu? It's me, Noor.",
        "چاچو؟ ...میں ہوں، نور۔",
        "Chachu? ...Main hoon, Noor.",
        "Polite, tired, knocking on the door in the rain.",
        False, True, "Natural spoken call through a closed front door."
    ),
    "uncle_knock_response": (
        "Coming... just a second, beta. Don't stand out there.",
        "آ رہا ہوں بیٹا... بس ایک منٹ۔ باہر مت کھڑے رہو۔",
        "Aa raha hoon beta... bas aik minute. Bahar mat kharay raho.",
        "Warm older voice muffled from behind the door, unhurried.",
        False, True, "Removed stiff 'Don't go away' ('کہیں جانا نہیں' -> natural 'باہر مت کھڑے رہو')."
    ),
    "uncle_stairs_coming": (
        "Coming, coming... these stairs are older than you, beta.",
        "آ رہا ہوں، آ رہا ہوں... یہ سیڑھیاں تم سے بھی زیادہ پرانی ہیں، بیٹا۔",
        "Aa raha hoon, aa raha hoon... yeh seerhiyan tum se bhi zyada purani hain, beta.",
        "Slightly winded, warm chuckling elder descending wooden stairs.",
        False, True, "Kept natural rhythm, polished Urdu ('تم سے بھی زیادہ پرانی')."
    ),
    "uncle_door_greeting_n2": (
        "Noor! Look at you... just like your father. Come inside, get out of the rain.",
        "نور، آ گئے؟ ماشاءاللہ، بالکل اپنے ابو پر گئے ہو۔ اندر آؤ بیٹا، باہر بارش میں مت بھیگو۔",
        "Noor, aa gaye? Mashallah, bilkul apnay Abbu par gaye ho. Andar aao beta, bahar barish mein mat bheego.",
        "Warm, affectionate, slightly emotional uncle opening the door; genuine smile in voice.",
        False, True, "FIXED MISMATCH between story_quest_director.gd:654 and voice_v2_script.json! Unified both lines and added natural 'Mashallah'."
    ),
    "aarav_door_reply": (
        "Sorry I'm so late, Chachu. The roads were flooded, and every street in this rain looks the same.",
        "سوری چاچو، کافی دیر ہو گئی۔ بارش سے سڑکوں پہ پانی کھڑا ہے، اور اندھیرے میں ساری گلیاں ایک جیسی لگتی ہیں۔",
        "Sorry Chachu, kafi der ho gayi. Barish se sarkon pe pani khara hai, aur andheray mein sari galiyan aik jaisi lagti hain.",
        "Polite, apologetic, shivering slightly from the rain.",
        False, True, "Replaced poetic 'بارش نے سڑکیں دریا بنا دی ہیں' and stiff 'معاف کیجیے گا' with real Karachi speech ('سوری چاچو')."
    ),
    "uncle_dinner_ready": (
        "Leave your shoes by the mat, beta. Food's on the table. Cooked for two... I always cook for two.",
        "جوتے چٹائی پہ اتار دو، بیٹا۔ کھانا لگ گیا ہے۔ دو لوگوں کا بنایا ہے... میں ہمیشہ دو کا ہی بناتا ہوں۔",
        "Jootay chatai pe utaar do, beta. Khana lag gaya hai. Do logon ka banaya hai... main hamesha do ka hi banata hoon.",
        "Gentle, hospitable, dropping the last phrase calmly without theatrical spookiness.",
        False, True, "Smoothed spoken contractions ('چٹائی پہ', 'دو لوگوں کا')."
    ),
    "voice_welcome": (
        "Welcome home, Noor.",
        "گھر آ گئے، نور۔ خوش آمدید۔",
        "Ghar aa gaye, Noor. Khush aamdeed.",
        "Warm fatherly tone, calm, slightly lingering.",
        False, False, "Fixed awkward literal 'گھر آنے پر خوش آمدید' -> natural Pakistani welcome."
    ),

    # --- ACT 1: DINNER ---
    "uncle_dinner_line1": (
        "Eat, beta, eat. Look how thin you've gotten. Your mother called on Sunday—sounded worn out. She worries too much.",
        "کھاؤ، کھاؤ بیٹا۔ دیکھو کتنے کمزور ہو گئے ہو۔ اتوار کو تمہاری امی کا فون آیا تھا... آواز سے کافی تھکی ہوئی لگ رہی تھیں۔ ہر وقت فکر کرتی رہتی ہیں۔",
        "Khao, khao beta. Dekho kitnay kamzor ho gaye ho. Itwar ko tumhari Ammi ka phone aaya tha... aawaz se kafi thaki hui lag rahi theen. Har waqt fikar karti rehti hain.",
        "Warm, caring uncle leaning across the table; genuinely concerned tone.",
        False, True, "Fixed disrespectful singular 'لگ رہی تھی' for Noor's mother -> respectful plural 'لگ رہی تھیں'; 'دبلے' -> natural 'کمزور'."
    ),
    "aarav_dinner_line1": (
        "She's okay, Chachu. Just busy with everything at home. Sends her salam.",
        "ٹھیک ہیں چاچو، بس گھر کے کاموں میں لگی رہتی ہیں۔ آپ کو سلام کہہ رہی تھیں۔",
        "Theek hain Chachu, bas ghar ke kaamon mein lagi rehti hain. Aap ko salam keh rahi theen.",
        "Polite, chewing lightly, trying to be reassuring.",
        False, True, "Replaced 'مصروف رہتی ہیں' (formal) and 'sends her love' (Western) with natural Pakistani 'سلام کہہ رہی تھیں'."
    ),
    "uncle_dinner_line2": (
        "Good, good. The mutton's from downstairs, the cold room. Dadi's recipe. Nothing goes to waste in this house.",
        "اچھا، اچھا۔ یہ سالن نیچے کولڈ روم کے گوشت کا ہے۔ دادی کی ترکیب ہے۔ اس گھر میں کوئی چیز ضائع نہیں ہوتی۔",
        "Acha, acha. Yeh salan neechay cold room ke gosht ka hai. Dadi ki tarkeeb hai. Is ghar mein koi cheez zaya nahi hoti.",
        "Warm pride, slightly slower on 'nothing goes to waste'.",
        False, True, "Matched in-game mutton salan prop ('یہ سالن'), natural Urdu ('ضائع نہیں ہوتی'), kept 'cold room' clue."
    ),
    "uncle_dinner_line3": (
        "It's peaceful on Briar Lane. Nobody pokes around, nobody asks questions. People belong where they stay.",
        "برائر لین میں بڑا سکون رہتا ہے۔ کوئی کسی کے معاملے میں دخل نہیں دیتا، کوئی سوال نہیں پوچھتا۔ بندے کو وہیں رہنا چاہیے جہاں اس کا گھر ہو۔",
        "Briar Lane mein bara sukoon rehta hai. Koi kisi ke maamlay mein dakhal nahi deta, koi sawal nahi poochta. Banday ko wahin rehna chahiye jahan us ka ghar ho.",
        "Calm, philosophical, firm certainty under a soft grandfatherly smile.",
        False, True, "Made the sinister philosophy feel genuinely Pakistani and conversational."
    ),
    "uncle_dinner_finish": (
        "Take your time. Go on up whenever you're done—your room's ready. You'll sleep deep tonight. Everyone does here.",
        "آرام سے کھاؤ، کوئی جلدی نہیں۔ فارغ ہو کر اوپر چلے جانا، تمہارا کمرہ تیار ہے۔ آج بڑی گہری نیند آئے گی... اس گھر میں سب کو آ جاتی ہے۔",
        "Aaram se khao, koi jaldi nahi. Farigh ho kar oopar chalay jana, tumhara kamra tayyar hai. Aaj bari gehri neend aaye gi... is ghar mein sab ko aa jati hai.",
        "Gentle, unhurried, quiet satisfaction.",
        False, True, "Natural Urdu host phrasing ('کوئی جلدی نہیں', 'فارغ ہو کر اوپر چلے جانا')."
    ),

    # --- ACT 1: LIVING ROOM & TV ---
    "uncle_sofa_pat": (
        "Come, beta. Sit here beside me. News is starting.",
        "آؤ بیٹا، ادھر میرے پاس بیٹھو۔ خبریں شروع ہو رہی ہیں۔",
        "Aao beta, idhar meray paas baitho. Khabrein shuru ho rahi hain.",
        "Warm, patting the sofa cushion beside him, relaxed.",
        False, True, "Smoothed word order ('ادھر میرے پاس بیٹھو')."
    ),
    "v2_chachu_sit_with_me": (
        "Noor. Come sit with me.",
        "نور۔ آ کر میرے پاس بیٹھو۔",
        "Noor. Aa kar meray paas baitho.",
        "Warm host mask hardening just slightly—quietly expectant.",
        False, False, "Natural urgent call from the sofa."
    ),
    "uncle_tv_line1": (
        "Sit down. Let's see what chaos the world's in today.",
        "بیٹھو۔ دیکھتے ہیں آج دنیا میں کیا ہنگامہ چل رہا ہے۔",
        "Baitho. Dekhtay hain aaj duniya mein kya hangama chal raha hai.",
        "Dry, weary old-man humour watching evening news.",
        False, True, "Replaced stiff 'دنیا ابھی ختم ہوئی یا نہیں' with authentic Pakistani uncle TV remark."
    ),
    "tv_news_bulletin_n2": (
        "City Police are advising Gulshan Enclave residents to keep doors bolted after dark. Two people have been missing since Tuesday, and a third report was filed this evening. Anyone with information is urged to contact the nearest police station.",
        "سٹی پولیس نے گلشن انکلیو کے مکینوں کو ہدایت کی ہے کہ رات گئے تمام دروازے اندر سے بند رکھیں۔ منگل سے دو افراد لاپتہ ہیں، اور آج شام گمشدگی کی تیسری رپورٹ بھی درج ہو گئی ہے۔ کسی بھی اطلاع کی صورت میں قریبی تھانے سے فوری رابطہ کریں۔",
        "City Police ne Gulshan Enclave ke makeenon ko hidayat ki hai ke raat gaye tamam darwazay andar se band rakhein. Mangal se do afraad lapata hain, aur aaj shaam gumshudgi ki teesri report bhi darj ho gayi hai. Kisi bhi itla ki soorat mein qareebi thanay se fauri rabta karein.",
        "Authentic Pakistani TV news anchor (Geo/PTV style); neutral authority, measured pace.",
        False, True, "Polished Pakistani TV broadcast diction ('رات گئے', 'گمشدگی کی تیسری رپورٹ', 'قریبی تھانے')."
    ),
    "uncle_tv_react": (
        "Missing. People vanish everywhere. Wander off without a word. They turn up... or they don't.",
        "لاپتہ... لوگ تو کہیں بھی غائب ہو جاتے ہیں۔ بنا بتائے نکل جاتے ہیں۔ پھر لوٹ آتے ہیں... یا نہیں آتے۔",
        "Lapata... log to kahin bhi ghayab ho jatay hain. Bina bataye nikal jatay hain. Phir laut aatay hain... ya nahi aatay.",
        "Matter-of-fact dismissal, turning slightly toward Noor with flat calm.",
        False, True, "Replaced repetitive 'بھٹک جاتے ہیں' with chillingly casual 'بنا بتائے نکل جاتے ہیں'; kept within 6.2s slot."
    ),
    "uncle_bedtime_n2": (
        "I'm turning in. These knees... Bolt the front door before bed, Noor. Hear anything tonight? It's an old house. Wood settles.",
        "میں سونے جا رہا ہوں، بیٹا۔ یہ گھٹنے... سونے سے پہلے مین دروازے کی کنڈی لگا لینا۔ رات کو کوئی آواز آئے تو... پرانا گھر ہے، لکڑی بولتی ہے۔",
        "Main sonay ja raha hoon, beta. Yeh ghutnay... sonay se pehlay main darwazay ki kundi laga lena. Raat ko koi aawaz aaye to... purana ghar hai, lakri bolti hai.",
        "Slow, tired, pausing quietly before the warning about the house.",
        False, True, "Natural elder phrasing ('مین دروازے کی کنڈی', 'لکڑی بولتی ہے'); tightened to fit 7.2s cut."
    ),

    # --- ACT 2: LATE NIGHT, POLICE KNOCK, HALLWAY ---
    "aarav_hungry_v3": (
        "Half past eleven. Barely touched that meat—it had this weird sweet taste. I'll grab something from the fridge and crash.",
        "ساڑھے گیارہ ہو گئے۔ وہ گوشت تو مجھ سے کھایا ہی نہیں گیا، عجیب سا میٹھا ذائقہ تھا۔ فریج سے کچھ دیکھتا ہوں، پھر سو جاؤں گا۔",
        "Sarhay gyarah ho gaye. Woh gosht to mujh se khaya hi nahi gaya, ajeeb sa meetha zaiqa tha. Fridge se kuch dekhta hoon, phir so jaoon ga.",
        "Quiet, drowsy, rubbing his eyes, talking lightly to himself.",
        False, True, "Natural casual Urdu ('مجھ سے کھایا ہی نہیں گیا', 'فریج سے کچھ دیکھتا ہوں')."
    ),
    "police_farhan_greet": (
        "Assalam-o-Alaikum. Sub-Inspector Farhan Ali, Colony Patrol. Sorry to bother you this late.",
        "السلام علیکم۔ سب انسپکٹر فرحان علی، کالونی گشت سے۔ معذرت، اتنی رات کو آپ کو زحمت دی۔",
        "Assalam-o-Alaikum. Sub-Inspector Farhan Ali, Colony Gasht se. Maazrat, itni raat ko aap ko zehmat di.",
        "Formal yet tired Pakistani police officer on rain patrol; steady, respectful.",
        False, True, "CRITICAL FIX: Replaced absurd poetic 'آپ کی دہلیز گیلی کرنے پر معذرت' and 'Evening' with 'Assalam-o-Alaikum' & realistic patrol phrasing!"
    ),
    "police_farhan_ask": (
        "We're doing door-to-door checks on Briar Lane. Seen or heard anything strange out here tonight? Anything at all?",
        "ہم برائر لین کے ہر گھر میں چیک کر رہے ہیں۔ آج رات آپ نے باہر کوئی عجیب بات دیکھی یا سنی؟ کوئی بھی مشکوک حرکت؟",
        "Hum Briar Lane ke har ghar mein check kar rahay hain. Aaj raat aap ne bahar koi ajeeb baat dekhi ya suni? Koi bhi mashkook harkat?",
        "Measured, observant, glancing past Noor into the hallway.",
        False, True, "Added realistic Pakistani police term 'مشکوک حرکت' / 'چیک کر رہے ہیں'."
    ),
    "aarav_police_reply": (
        "No, sir. Just got in tonight. Staying with my Chachu... Nadeem.",
        "نہیں سر، میں تو آج رات ہی پہنچا ہوں... اپنے چاچو کے ہاں آیا ہوں، ندیم صاحب کے گھر۔",
        "Nahi sir, main to aaj raat hi pohncha hoon... apnay Chachu ke haan aaya hoon, Nadeem sahab ke ghar.",
        "Respectful, slightly sleepy, caught off guard by police at the door.",
        False, True, "In Pakistan people address police as 'Sir', not 'Officer'."
    ),
    "police_farhan_warn": (
        "Nadeem. Right. Is he inside with you right now? ...Never mind. Keep every door deadbolted. If anything feels off, call the police station directly. Not your uncle. Call us.",
        "ندیم... اچھا۔ وہ ابھی گھر میں آپ کے ساتھ ہیں؟ ...خیر۔ تمام دروازے اندر سے لاک رکھیں۔ ذرا بھی کچھ گڑبڑ لگے تو سیدھا تھانے کال کیجیے گا۔ اپنے چاچو کو نہیں... ہمیں۔",
        "Nadeem... acha. Woh abhi ghar mein aap ke saath hain? ...Khair. Tamam darwazay andar se lock rakhein. Zara bhi kuch garbar lagay to seedha thanay call kijiye ga. Apnay Chachu ko nahi... humein.",
        "Sharp shift on hearing the name—hesitates, drops his voice slightly, dead serious.",
        False, True, "CRITICAL FIX: Replaced American 'precinct' with 'police station', smoothed 'کال کیجیے گا' / 'ذرا بھی کچھ گڑبڑ لگے'."
    ),
    "aarav_police_thanks": (
        "Okay... thank you, sir.",
        "جی... شکریہ سر۔",
        "Jee... shukriya sir.",
        "Quiet, unsettled, watching the patrolman step back.",
        False, True, "Replaced 'officer' with 'sir', natural Pakistani 'جی... شکریہ سر'."
    ),
    "police_farhan_farewell": (
        "Bolt the door, son. Now.",
        "کنڈی لگا لو بیٹا۔ ابھی۔",
        "Kundi laga lo beta. Abhi.",
        "Firm, low, not looking back as he turns down the steps.",
        False, True, "Kept crisp urgency."
    ),
    "aarav_hallway_startle_v3": (
        "Chachu?! God, you scared me. Thought you were asleep.",
        "چاچو؟! اف، ڈرا دیا... میں سمجھا آپ سو گئے۔",
        "Chachu?! Uff, dara diya... main samjha aap so gaye.",
        "Sharp gasp of shock, then trying to laugh it off nervously.",
        False, True, "Added natural Urdu startled gasp 'اف'; tightened to fit 3.6s gap before Chachu replies."
    ),
    "uncle_hallway_reply_n2": (
        "I don't sleep much. The house creaks when the rain comes in... when it's hungry. Go to bed, Noor. Stop wandering around in the dark.",
        "مجھے نیند کم آتی ہے۔ موسم بدلے تو گھر آوازیں دیتا ہے... جب اسے بھوک لگتی ہے۔ جاؤ سو جاؤ، نور۔ اندھیرے میں یوں مت گھومو۔",
        "Mujhe neend kam aati hai. Mausam badlay to ghar aawazein deta hai... jab usay bhook lagti hai. Jao so jao, Noor. Andheray mein yun mat ghoomo.",
        "Standing still in the dark corridor, quiet, completely flat.",
        False, True, "Natural Urdu cadence ('آوازیں دیتا ہے', 'یوں مت گھومو')."
    ),

    # --- ACT 3: BLACKOUT, WINDOW, EMPTY ROOM, KEY, KITCHEN WINDOW, GARDEN ---
    "aarav_blackout_wake": (
        "Power's out. Pitch black... My torch—I left it on the bedside table.",
        "لائٹ چلی گئی۔ بالکل گھپ اندھیرا ہے... میری ٹارچ... بیڈ کے پاس سائیڈ ٹیبل پر رکھی تھی۔",
        "Light chali gayi. Bilkul ghup andhera hai... meri torch... bed ke paas side table par rakhi thi.",
        "Groggy waking up in pitch dark, patting near the bed, slightly tense.",
        False, True, "Pakistani English uses 'torch' / 'light chali gayi' (not American 'flashlight' / 'بجلی' which sounds more formal)."
    ),
    "aarav_flashlight_found": (
        "Got it. Okay... okay.",
        "مل گئی۔ چلو... شکر ہے۔",
        "Mil gayi. Chalo... shukar hai.",
        "Small exhale of relief finding the torch in the dark.",
        False, True, "Replaced repetitive 'ٹھیک ہے' with natural Pakistani relief 'چلو... شکر ہے۔'."
    ),
    "aarav_light_switch_dead": (
        "Nothing. Whole colony must be out.",
        "کچھ نہیں۔ پوری کالونی کی لائٹ گئی ہوگی۔",
        "Kuch nahi. Poori colony ki light gayi hogi.",
        "Quiet click of dead switch, faint resignation.",
        False, True, "Pakistani households say 'لائٹ گئی ہوگی'."
    ),
    "aarav_window_silhouette": (
        "Wait—someone's at the gate. In the rain. Just standing there... staring at the house.",
        "رکو... گیٹ پہ کوئی کھڑا ہے۔ بارش میں۔ بالکل ساکت... بس گھر کی طرف دیکھ رہا ہے۔",
        "Ruko... gate pe koi khara hai. Barish mein. Bilkul saakit... bas ghar ki taraf dekh raha hai.",
        "Low, stunned whisper pressing close to the glass.",
        True, True, "Added subtle whisper delivery while peeking out at night."
    ),
    "aarav_window_look": (
        "Someone's at the gate. In the rain. Just standing there... staring at the house.",
        "رکو... گیٹ پہ کوئی کھڑا ہے۔ بارش میں۔ بالکل ساکت... بس گھر کی طرف دیکھ رہا ہے۔",
        "Ruko... gate pe koi khara hai. Barish mein. Bilkul saakit... bas ghar ki taraf dekh raha hai.",
        "Low, stunned whisper pressing close to the glass.",
        True, True, "Unified duplicate window line with aarav_window_silhouette."
    ),
    "aarav_uncle_room_empty": (
        "Chachu? ...Nobody here. Bed's ice cold. Doesn't look like anyone's slept in it all night.",
        "چاچو؟ ...کوئی نہیں ہے۔ بستر بالکل ٹھنڈا پڑا ہے۔ لگتا ہے آج رات یہاں کوئی سویا ہی نہیں۔",
        "Chachu? ...Koi nahi hai. Bistar bilkul thanda para hai. Lagta hai aaj raat yahan koi soya hi nahi.",
        "Creeping dread, quiet voice in an empty bedroom.",
        True, True, "Fixed slight exaggeration: 'years' contradicted the tidy room; 'all night' fits better."
    ),
    "aarav_cellar_key_v3": (
        "A brass key. Tag says 'Cellar'.",
        "پیتل کی چابی۔ ٹیگ پر 'سیلر' لکھا ہے۔",
        "Peetal ki chabi. Tag par 'Cellar' likha hai.",
        "Low, concentrated murmur inspecting a key on the desk.",
        True, True, "In Pakistan a brass key tag in an English-named colony house says 'Cellar' / 'سیلر', or 'تہہ خانہ'."
    ),
    "aarav_crash_react": (
        "What was that?! Downstairs... something heavy just smashed.",
        "وہ کیا تھا؟! نیچے... کوئی بھاری چیز ٹوٹی ہے۔",
        "Woh kya tha?! Neechay... koi bhari cheez tooti hai.",
        "Sharp startled whisper, freezing in place.",
        True, True, "Matched 'broke/smashed' ('ٹوٹی ہے' instead of 'گری ہے')."
    ),
    "aarav_front_door_chained": (
        "Chained... from the outside. Chachu locked me in...",
        "باہر سے زنجیر لگی ہے... چاچو نے مجھے اندر بند کر دیا...",
        "Bahar se zanjeer lagi hai... Chachu ne mujhe andar band kar diya...",
        "Breathing quickening, quiet panic pulling on the handle.",
        True, True, "Tighter word order ('اندر بند کر دیا')."
    ),
    "aarav_kitchen_window": (
        "Latch is loose. I can squeeze out. Slow... don't make a sound.",
        "کنڈی ڈھیلی ہے۔ یہاں سے نکل سکتا ہوں۔ بالکل آہستہ... کوئی آواز نہ آئے۔",
        "Kundi dheeli hai. Yahan se nikal sakta hoon. Bilkul aahista... koi aawaz na aaye.",
        "Close tense whisper while forcing the latch gently.",
        True, True, "Marked whisper=true; natural phrasing."
    ),
    "aarav_kitchen_slide": (
        "It's sliding open. Quiet now... not a sound.",
        "کھل رہی ہے۔ آہستہ... بالکل آواز نہ ہو۔",
        "Khul rahi hai. Aahista... bilkul aawaz na ho.",
        "Barely audible whisper, careful breath.",
        True, True, "Window/pane is feminine in Urdu ('کھل رہی ہے' not 'سرک رہا ہے' which means sliding block)."
    ),
    "aarav_blood_trail": (
        "That's blood. Someone was dragged right through here... out to the garden.",
        "یہ خون ہے... کسی کو یہاں سے گھسیٹا گیا ہے... باغ کی طرف۔",
        "Yeh khoon hai... kisi ko yahan se ghaseeta gaya hai... baagh ki taraf.",
        "Horrified whisper, swallowing hard as torchlight hits the grass.",
        True, True, "Marked whisper=true."
    ),
    "uncle_catch_whisper": (
        "Where did you think you were going, beta? Nobody's coming for you. Family stays.",
        "کہاں جا رہے ہو، بیٹا؟ آج رات کوئی نہیں آئے گا۔ گھر والے یہیں رہتے ہیں۔",
        "Kahan ja rahay ho, beta? Aaj raat koi nahi aaye ga. Ghar walay yahin rehtay hain.",
        "Close, slow, chillingly calm whisper right behind Noor.",
        True, True, "FIXED MISMATCH between story_quest_director.gd:3215 and voice_v2_script.json! Merged both lines cleanly."
    ),

    # --- ACT 4: THE CELLAR ---
    "aarav_cellar_open": (
        "It's unlocking. God, it's freezing down here... smells like rust.",
        "تالا کھل گیا۔ اف، نیچے کتنی ٹھنڈ ہے... زنگ کی بو آ رہی ہے۔",
        "Tala khul gaya. Uff, neechay kitni thand hai... zang ki boo aa rahi hai.",
        "Hushed, tense breath descending wet stone cellar steps.",
        True, True, "Replaced 'It's turning' with 'unlocking', natural Urdu breath; kept inside 3.8s."
    ),
    "aarav_box_1_v3": (
        "Shoes. A school ID card... Bilal Ahmed. Seventeen.",
        "جوتے... اسکول کا آئی ڈی کارڈ۔ بلال احمد... عمر سترہ سال۔",
        "Jootay... school ka ID card. Bilal Ahmed... umar satrah saal.",
        "Horrified, barely a whisper, voice trembling slightly.",
        True, True, "Verified lore: Bilal Ahmed age 17. Added 'عمر' for natural Urdu pacing."
    ),
    "aarav_box_2_n2": (
        "A woman's bangle. A bus pass... Gulshan Enclave. Every one of them.",
        "ایک عورت کی چوڑی... بس کا پاس... گلشن انکلیو۔ سب کے سب یہیں ہیں۔",
        "Aik aurat ki choori... bus ka pass... Gulshan Enclave. Sab ke sab yahin hain.",
        "Whispered shock, pieces clicking together in terror.",
        True, True, "Kept understated reveal ('Every one of them' per story.md, no over-explaining) and sharp Urdu ('سب کے سب یہیں ہیں')."
    ),
    "aarav_box_3": (
        "And at the bottom... that's me. A photo from Ammi's album...",
        "اور سب سے نیچے... یہ میں ہوں؟ امی کے البم والی تصویر...",
        "Aur sab se neechay... yeh main hoon? Ammi ke album wali tasveer...",
        "Breath catching in throat, stunned whisper on the edge of panic.",
        True, True, "CRITICAL FIX: Replaced British 'Mum's album' with 'Ammi's album' to match Pakistani character."
    ),
    "uncle_abduct": (
        "Shh... sleep now, beta. Family stays.",
        "شش... بس سو جاؤ، بیٹا۔ گھر والے کہیں نہیں جاتے۔",
        "Shh... bas so jao, beta. Ghar walay kahin nahi jatay.",
        "Tender, close, suffocatingly calm lullaby whisper over black cut.",
        True, True, "Natural Urdu ('کہیں نہیں جاتے' instead of awkward 'جایا نہیں کرتے')."
    ),

    # --- ACT 5: CAPTIVE HOUSE & ESCAPE ---
    "aarav_wake_captive_v3": (
        "My head... This isn't Chachu's house. Boarded windows... dust everywhere. He brought me somewhere else.",
        "اف، میرا سر... یہ چاچو کا گھر نہیں ہے۔ کھڑکیوں پہ تختے ٹھکے ہیں... اتنی دھول۔ وہ مجھے کہیں اور لے آیا ہے۔",
        "Uff, mera sar... yeh Chachu ka ghar nahi hai. Khirkiyon pe takhtay thukay hain... itni dhool. Woh mujhe kahin aur le aaya hai.",
        "Dazed, groggy, terrified low whisper waking on the floorboards.",
        True, True, "Fixed Urdu 'تختے ٹھکے ہیں' and 'کہیں اور لے آیا ہے' (not question 'کہاں لے آیا')."
    ),
    "aarav_captive_arrive": (
        "Stay quiet. He could be close. Find a way out.",
        "آواز نہیں... وہ آس پاس ہی ہوگا۔ کوئی راستہ نکالنا ہوگا۔",
        "Aawaz nahi... woh aas paas hi hoga. Koi rasta nikalna hoga.",
        "Tight, urgent whisper checking the room.",
        True, True, "Marked whisper=true and kept tight."
    ),
    "v2_noor_hiding_whisper": (
        "Walk past the stove... please, Ya Allah, just keep walking...",
        "بس چولہے کے پاس سے نکل جاؤ... یا اللہ، بس آگے نکل جاؤ...",
        "Bas choolhay ke paas se nikal jao... Ya Allah, bas aagay nikal jao...",
        "Desperate, close, shaking whisper holding breath inside hiding spot.",
        True, False, "Replaced English 'please' in Urdu whisper with natural frightened 'یا اللہ'!"
    ),
    "aarav_shotgun_found": (
        "His shotgun. Just two shells left. Won't stop him for good... might buy me time.",
        "اس کی شاٹ گن۔ بس دو کارتوس ہیں۔ یہ اسے ختم نہیں کرے گی... پر شاید تھوڑی دیر روک دے۔",
        "Us ki shotgun. Bas do kartoos hain. Yeh usay khatam nahi karay gi... par shayad thori der rok de.",
        "Tense, hushed whisper examining a heavy old shotgun.",
        True, False, "Fixed Urdu spelling ('شاٹ گن' shotgun, not 'شارٹ گن' short gun) and natural phrasing."
    ),
    "aarav_cutters_found": (
        "Bolt cutters. Heavy steel. I can snap the gate chain with these.",
        "بولٹ کٹر۔ بھاری ہے۔ گیٹ کی زنجیر اس سے کاٹ سکتا ہوں۔",
        "Bolt cutter. Bhari hai. Gate ki zanjeer is se kaat sakta hoon.",
        "Low, urgent, hopeful whisper.",
        True, False, "Fixed 'توڑ سکتا ہوں' (break) -> 'کاٹ سکتا ہوں' (cut) for bolt cutters!"
    ),
    "aarav_escape_success": (
        "Gate's open. Run—don't look back, just run!",
        "گیٹ کھل گیا! بھاگ... بس بھاگ! پیچھے مڑ کے مت دیکھنا!",
        "Gate khul gaya! Bhaag... bas bhaag! Peechay mur ke mat dekhna!",
        "Explosive breathless whisper-shout sprinting into the night.",
        False, True, "Fixed odd 2nd-person self-address ('نور' removed, singular self-talk 'بھاگ')."
    ),

    # --- ESCAPE HOUSE SCRIPTED BARK LINES (escape_house.gd) ---
    "line_eb66748e5b": (
        "Wheel nuts were loose... tight now.",
        "ٹائر کے نٹ ڈھیلے تھے... بس، کس دیے۔",
        "Tyre ke nut dheelay thay... bas, kas diye.",
        "Fast hushed whisper while wrenching.",
        True, False, "Concise tension, whisper=true."
    ),
    "line_db94b9173c": (
        "Battery terminal was off. Back on.",
        "بیٹری کا ٹرمینل اترا ہوا تھا... لگ گیا۔",
        "Battery ka terminal utra hua tha... lag gaya.",
        "Quick low whisper under the car hood.",
        True, False, "Consistent 'terminal' term, whisper=true."
    ),
    "line_684a823312": (
        "Locked. My car keys... he took them. Has to be inside the house.",
        "گاڑی لاک ہے... میری چابیاں! اس نے نکال لیں... گھر کے اندر ہی کہیں ہوں گی۔",
        "Gaari lock hai... meri chabiyan! Us ne nikaal leen... ghar ke andar hi kahin hon gi.",
        "Frantic hushed whisper pulling the car door handle.",
        True, False, "Clearer panic, whisper=true."
    ),
    "line_59c1fe6fba": (
        "Come on... come on, start...",
        "چل جا... چل جا، یار...",
        "Chal ja... chal ja, yaar...",
        "Panicked breathless mutter cranking the ignition.",
        True, False, "Natural Urdu starter plea ('چل جا، یار...')."
    ),
    "line_53e9ee2f47": (
        "GO! MOVE!",
        "نکل! بھاگ!",
        "Nikal! Bhaag!",
        "Raw burst of adrenaline shouting as engine catches.",
        False, False, "Kept adrenaline urgency."
    ),
    "line_3abee57488": (
        "Padlocked grille over the cellar stairs. Smells like oil and rust down there.",
        "تہہ خانے کی سیڑھیوں پہ جالی اور تالا لگا ہے... نیچے سے تیل اور زنگ کی بو آ رہی ہے۔",
        "Teh-khanay ki seerhiyon pe jaali aur tala laga hai... neechay se tail aur zang ki boo aa rahi hai.",
        "Low, cautious whisper peering down the grille.",
        True, False, "Marked whisper=true."
    ),
    "line_c4c00d2769": (
        "Boards nailed right across the stairs. Need something to pry them off.",
        "سیڑھیوں پہ تختے ٹھکے ہیں... اکھاڑنے کے لیے کوئی اوزار چاہیے۔",
        "Seerhiyon pe takhtay thukay hain... ukhaarnay ke liye koi auzaar chahiye.",
        "Quiet muttered observation.",
        True, False, "Marked whisper=true."
    ),
    "line_9d188b520b": (
        "Padlocked. Something heavy shifts around inside.",
        "تالا لگا ہے... اندر کوئی بھاری سی چیز ہل رہی ہے۔",
        "Tala laga hai... andar koi bhari si cheez hil rahi hai.",
        "Quiet wary whisper.",
        True, False, "Marked whisper=true, fixed 'سرک رہی'."
    ),
    "line_5984210e14": (
        "Nailed shut with boards. Need a hammer or crowbar.",
        "تختے ٹھکے ہوئے ہیں... اکھاڑنے کے لیے ہتھوڑی یا کچھ چاہیے۔",
        "Takhtay thukay huay hain... ukhaarnay ke liye hathori ya kuch chahiye.",
        "Quiet urgent whisper inspecting boarded door.",
        True, False, "Marked whisper=true."
    ),
    "line_fc7cff58cc": (
        "Hinge screws are coming loose, one by one...",
        "قبضوں کے پیچ ایک ایک کر کے نکل رہے ہیں...",
        "Qabzon ke pech aik aik kar ke nikal rahay hain...",
        "Tense whispered breath while working silently.",
        True, False, "Natural Urdu ('نکل رہے ہیں'), whisper=true."
    ),
    "line_39ed10a397": (
        "Boards are off, door's still locked. Need an old key... or the hinges.",
        "تختے تو اتر گئے، پر دروازہ اب بھی لاک ہے... کوئی پرانی چابی چاہیے، یا قبضے کھولوں۔",
        "Takhtay to utar gaye, par darwaza ab bhi lock hai... koi purani chabi chahiye, ya qabzay kholoon.",
        "Hushed urgent whisper.",
        True, False, "Marked whisper=true."
    ),
    "line_2e5c44bb96": (
        "I'm out... Wait, my car! He parked it right here.",
        "شکر، باہر آ گیا... میری گاڑی! اس نے یہیں کھڑی کر رکھی ہے۔",
        "Shukar, bahar aa gaya... meri gaari! Us ne yahin khari kar rakhi hai.",
        "Low surprised gasp, quiet hope.",
        True, False, "Marked whisper=true."
    ),
    "line_f73421d603": (
        "Phone's at two percent. No signal down here... Upstairs. Maybe near a window.",
        "فون دو پرسنٹ پہ ہے... نیچے سگنل ہی نہیں... اوپر کسی کھڑکی کے پاس دیکھتا ہوں۔",
        "Phone do percent pe hai... neechay signal hi nahi... oopar kisi khirki ke paas dekhta hoon.",
        "Panicked, breathless whisper staring at phone screen.",
        True, False, "Natural Pakistani speech uses 'پرسنٹ' (percent) instead of formal 'فیصد'."
    ),
    "line_bd4f72021b": (
        "Phone died. Hide... just stay hidden till they get here.",
        "فون بند ہو گیا... بس چھپ جا، جب تک پولیس آ نہ جائے۔",
        "Phone band ho gaya... bas chhup ja, jab tak police aa na jaye.",
        "Terrified near-silent whisper.",
        True, False, "FIXED pronoun mismatch ('چھپ جا' singular self-talk) and literal 'screen went black' -> 'Phone died'."
    ),
    "line_899541dcd0": (
        "Lights. Red and blue... at the gate!",
        "لائٹس... لال اور نیلی! گیٹ کے باہر!",
        "Lights... laal aur neeli! Gate ke bahar!",
        "Breathy whisper bursting with relief.",
        True, False, "Natural spoken 'لائٹس'."
    ),
    "line_ad5ddbd12c": (
        "Cover's screwed shut. Four screws.",
        "ڈھکن پیچوں سے بند ہے... چار پیچ لگے ہیں۔",
        "Dhakkan pechon se band hai... chaar pech lagay hain.",
        "Quick low whisper.",
        True, False, "Pakistani everyday 'ڈھکن' / 'کور'."
    ),
    "line_9d8138de8e": (
        "Main breaker's tripped down. Someone flipped it off.",
        "مین بریکر گرا ہوا ہے... کسی نے جان بوجھ کے بند کیا ہے۔",
        "Main breaker gira hua hai... kisi ne jaan boojh ke band kiya hai.",
        "Uneasy hushed murmur.",
        True, False, "Natural Urdu ('جان بوجھ کے')."
    ),
    "line_47a2894656": (
        "Power's back. Gate winch should work now... Damn, he heard that.",
        "لائٹ آ گئی... اب گیٹ کی موٹر چل جائے گی۔ ...اف، اس نے سن لیا!",
        "Light aa gayi... ab gate ki motor chal jaye gi. ...Uff, us ne sun liya!",
        "Urgent whisper turning into sudden dread at the noise.",
        True, False, "Pakistani 'لائٹ آ گئی' + 'چل جائے گی'."
    ),
    "line_71235216f6": (
        "Breaker's up. Power's on.",
        "بریکر آن ہو گیا... لائٹ آ گئی۔",
        "Breaker on ho gaya... light aa gayi.",
        "Quick hushed exhale.",
        True, False, "Marked whisper=true."
    ),
    "line_f4b0bb30ae": (
        "Hands are full. Can't carry more.",
        "بس، اس سے زیادہ نہیں اٹھا سکتا۔",
        "Bas, is se zyada nahi utha sakta.",
        "Quiet practical mutter.",
        True, False, "Marked whisper=true."
    ),
    "line_44ff20c588": (
        "Still locked: %s.",
        "اب بھی بند ہے: %s۔",
        "Ab bhi band hai.",
        "Quick frustrated whisper trying a locked latch.",
        True, False, "Dynamic format line; voice take will speak 'Still locked.' / 'اب بھی بند ہے۔'."
    ),

    # --- CHACHU HUNTING BARKS & VOICE PACK ---
    "bark_where_1": (
        "Noor... where are you hiding?",
        "نور... کہاں چھپے ہو؟",
        "Noor... kahan chhupay ho?",
        "Slow sing-song call through empty hallways, softly playful.",
        False, False, "Kept haunting sing-song rhythm."
    ),
    "bark_where_2": (
        "Beta... come out. Chachu isn't mad at you.",
        "بیٹا... باہر آ جاؤ۔ چاچو ناراض نہیں ہیں۔",
        "Beta... bahar aa jao. Chachu naraz nahi hain.",
        "Sweet, coaxing, patient grandfatherly tone.",
        False, False, "Kept deeply unsettling warmth."
    ),
    "bark_know": (
        "I know you're in this room.",
        "مجھے پتا ہے تم یہیں کہیں ہو۔",
        "Mujhe pata hai tum yahin kahin ho.",
        "Low, quiet certainty just outside a closet/door.",
        True, False, "Marked whisper=true for close proximity."
    ),
    "bark_house": (
        "This house tells me everything, beta.",
        "یہ گھر مجھے سب کچھ بتا دیتا ہے، بیٹا۔",
        "Yeh ghar mujhe sab kuch bata deta hai, beta.",
        "Calm, proud, speaking softly to himself while patrolling.",
        False, False, "Natural Urdu ('بتا دیتا ہے')."
    ),
    "bark_hide": (
        "Go on, hide. We have all night.",
        "چھپ جاؤ، کوئی بات نہیں۔ پوری رات پڑی ہے۔",
        "Chhup jao, koi baat nahi. Poori raat pari hai.",
        "Amused, unhurried, quiet smile in voice.",
        False, False, "More conversational Pakistani Urdu ('پوری رات پڑی ہے')."
    ),
    "bark_see": (
        "There you are! I see you!",
        "نظر آ گئے! میں دیکھ رہا ہوں تمہیں!",
        "Nazar aa gaye! Main dekh raha hoon tumhein!",
        "Sudden delighted exclamation, voice lifting with dark excitement.",
        False, False, "Natural urgent Urdu ('نظر آ گئے')."
    ),
    "bark_there": (
        "Got you!",
        "یہ رہے تم!",
        "Yeh rahay tum!",
        "Sharp, gleeful shout spotting Noor.",
        False, False, "Crisper chase exclamation."
    ),
    "bark_dontrun": (
        "Don't run from your own family!",
        "اپنوں سے ایسے نہیں بھاگتے!",
        "Apnon se aisay nahi bhaagtay!",
        "Winded, angry shout mid-pursuit.",
        False, False, "More natural Urdu rebuke ('اپنوں سے ایسے نہیں بھاگتے!')."
    ),
    "bark_comeback": (
        "Come back here, Noor!",
        "واپس آؤ، نور!",
        "Wapas aao, Noor!",
        "Heavy, furious breathless command while chasing.",
        False, False, "Kept sharp command."
    ),
    "bark_hear": (
        "What was that? ...Noor?",
        "وہ کیا آواز تھی؟ ...نور؟",
        "Woh kya aawaz thi? ...Noor?",
        "Footsteps stop; suspicious pause, then calling softly.",
        False, False, "Clearer Urdu ('وہ کیا آواز تھی؟')."
    ),
    "bark_hear_2": (
        "I heard that.",
        "میں نے سن لیا۔",
        "Main ne sun liya.",
        "Flat, cold, quiet certainty.",
        True, False, "Close tense delivery."
    ),
    "bark_breathing": (
        "I can hear you breathing, beta...",
        "مجھے تمہاری سانسیں سنائی دے رہی ہیں، بیٹا...",
        "Mujhe tumhari saansein sunai de rahi hain, beta...",
        "Very close, slow, savouring whisper pressed against the hiding spot.",
        True, False, "Added 'beta' for extra creepiness; whisper=true."
    ),
    "bark_in_here": (
        "Are you hiding in here? Hmm?",
        "تم اندر ہو؟ ہمم؟",
        "Tum andar ho? Hmm?",
        "Playful whisper leaning close to a cupboard door.",
        True, False, "Natural Urdu ('تم اندر ہو؟ ہمم؟' avoids TTS reading 'ہوں' as 'hoon'), whisper=true."
    ),
    "bark_laugh_1": (
        "Heh... heh heh...",
        "ہہ... ہہ ہہ...",
        "Heh... heh heh...",
        "Low, dry, wheezing chuckle; laugh only, no spoken words.",
        True, False, "Kept laugh direction clean."
    ),
    "bark_laugh_2": (
        "Ha... ha ha ha...",
        "ہا... ہا ہا ہا...",
        "Ha... ha ha ha...",
        "Long, hollow, mirthless laugh ending in a slow sigh.",
        False, False, "Kept laugh direction clean."
    ),
    "bark_hurt": (
        "Aagh! You... you shot your own Chachu?!",
        "آہ! تم نے... تم نے اپنے چاچو پہ گولی چلائی؟!",
        "Aagh! Tum ne... tum ne apnay Chachu pe goli chalai?!",
        "Sharp cry of pain, then stunned, breathless disbelief.",
        False, False, "Natural Urdu ('چاچو پہ')."
    ),
    "bark_night": (
        "Another night together, beta.",
        "ایک اور رات ساتھ، بیٹا۔",
        "Aik aur raat saath, beta.",
        "Soft, tender lullaby tone, deeply disturbing.",
        True, False, "Marked whisper=true."
    ),
    "bark_lost": (
        "Hiding again... I'll find you.",
        "پھر چھپ گئے... ڈھونڈ ہی لوں گا تمہیں۔",
        "Phir chhup gaye... dhoond hi loon ga tumhein.",
        "Mild disappointment, followed by quiet certainty.",
        False, False, "More natural Urdu word order ('ڈھونڈ ہی لوں گا تمہیں')."
    ),
    "cc_memory_car": (
        "Not the car again, beta.",
        "پھر گاڑی کی طرف جا رہے ہو، بیٹا؟",
        "Phir gaari ki taraf ja rahay ho, beta?",
        "Calm, knowing warning.",
        False, False, "Natural Urdu grammar."
    ),
    "cc_memory_door": (
        "That side door again? I locked it better this time.",
        "پھر سائیڈ والے دروازے پہ؟ مجھے پتا ہے، بیٹا۔",
        "Phir side walay darwazay pe? Mujhe pata hai, beta.",
        "Patient, knowing tone.",
        False, False, "Replaced bookish 'پہلو والا' with everyday Pakistani 'سائیڈ والا'."
    ),
    "cc_memory_gate": (
        "That gate's mine, Noor.",
        "گیٹ میرے پاس ہے، نور۔",
        "Gate meray paas hai, Noor.",
        "Flat possessive certainty.",
        False, False, "Replaced stiff 'میرے قبضے میں' with conversational 'میرے پاس'."
    ),
    "cc_memory_hide": (
        "I remember where you hide.",
        "مجھے یاد ہے تم کہاں چھپتے ہو۔",
        "Mujhe yaad hai tum kahan chhuptay ho.",
        "Low, quiet, unsettling memory.",
        True, False, "Natural word order, whisper=true."
    ),

    # --- LEGACY / VOICE PACK V2 LINES (used by audio_manager/story) ---
    "catch": (
        "There you are. Food's getting cold.",
        "یہاں چھپے ہو۔ کھانا ٹھنڈا ہو رہا ہے۔",
        "Yahan chhupay ho. Khana thanda ho raha hai.",
        "Warm fatherly voice, unsettlingly calm and intimate.",
        False, False, "Consistent with Chachu dinner obsession."
    ),
    "ending_a": (
        "Welcome home, Noor.",
        "آ گئے گھر، نور۔",
        "Aa gaye ghar, Noor.",
        "Soft, warm, final.",
        False, True, "Clean."
    ),
    "ending_b": (
        "You were never supposed to leave.",
        "تمہیں تو کبھی جانا ہی نہیں تھا۔",
        "Tumhein to kabhi jana hi nahi tha.",
        "Quiet, patient inevitability.",
        False, True, "Natural English cadence."
    ),
    "ending_c": (
        "Just come home.",
        "بس گھر آ جاؤ۔",
        "Bas ghar aa jao.",
        "Soft pleading warmth.",
        False, True, "Clean."
    ),
    "ending_d": (
        "There you are. Food's getting cold.",
        "یہاں ہو تم۔ کھانا ٹھنڈا ہو رہا ہے۔",
        "Yahan ho tum. Khana thanda ho raha hai.",
        "Warm fatherly voice, softly wrong.",
        False, True, "Consistent."
    ),
    "knock_warning": (
        "Don't open that door.",
        "دروازہ مت کھولنا۔",
        "Darwaza mat kholna.",
        "Low, calm, urgent whisper over a phone/intercom.",
        True, False, "More natural Urdu warning ('کھولنا')."
    ),
    "landline_1": (
        "Shh. He's sleeping.",
        "شش... وہ سو رہے ہیں۔",
        "Shh... woh so rahay hain.",
        "Whisper close to receiver.",
        True, False, "Clean."
    ),
    "landline_2": (
        "It was never locked. You just never tried the handle.",
        "تالا لگا ہی نہیں تھا۔ تم نے کبھی ہینڈل گھما کے دیکھا ہی نہیں۔",
        "Tala laga hi nahi tha. Tum ne kabhi handle ghuma ke dekha hi nahi.",
        "Calm, eerie whisper close to the phone.",
        True, False, "Natural Urdu ('گھما کے')."
    ),
    "landline_3": (
        "Go downstairs. He kept your plate warm.",
        "نیچے جاؤ۔ انہوں نے تمہارا کھانا گرم رکھا ہے۔",
        "Neechay jao. Unhon ne tumhara khana garam rakha hai.",
        "Soft, eerie whisper.",
        True, False, "Natural phrasing."
    ),
    "shh": (
        "Shh. He's sleeping.",
        "شش... سو رہا ہے۔",
        "Shh... so raha hai.",
        "Quiet hushed whisper.",
        True, False, "Marked whisper=true."
    ),
    "v2_chachu_didnt_eat": (
        "You didn't eat.",
        "تم نے کھانا نہیں کھایا۔",
        "Tum ne khana nahi khaya.",
        "Flat, quiet disappointment.",
        False, False, "Natural Urdu ('کھانا نہیں کھایا')."
    ),
    "v2_chachu_rage_noor": (
        "NOOR!",
        "نور!",
        "Noor!",
        "Heavy chest-voice bark; sharp authority, zero cartoon screech.",
        False, False, "Clean."
    ),
    "vocal_counting": (
        "One... two... three...",
        "ایک... دو... تین...",
        "Aik... do... teen...",
        "Slow, quiet counting under the breath.",
        True, False, "Marked whisper=true."
    ),
    "vocal_hello_repeat": (
        "Hello? ...Hello?",
        "ہیلو؟ ...ہیلو؟",
        "Hello? ...Hello?",
        "Two soft questioning murmurs with a pause.",
        True, False, "Marked whisper=true."
    ),
    "vocal_whisper_angry": (
        "Why did you leave me alone?",
        "مجھے اکیلا چھوڑ کر کیوں گئے؟",
        "Mujhe akela chhor kar kyun gaye?",
        "Restrained angry whisper, bitter and low.",
        True, False, "Marked whisper=true."
    ),
    "vocal_whisper_fear": (
        "Wait—I heard something. Did you?",
        "کوئی آواز آئی ہے۔ تم نے سنی؟",
        "Koi aawaz aayi hai. Tum ne suni?",
        "Frightened conspiratorial whisper.",
        True, False, "Marked whisper=true."
    ),
    "vocal_whisper_joy": (
        "You came back... you actually came back.",
        "تم واپس آ گئے... تم واپس آ گئے۔",
        "Tum wapas aa gaye... tum wapas aa gaye.",
        "Relieved whisper with an unsteady smile.",
        True, False, "Marked whisper=true."
    ),
    "vocal_whisper_miss": (
        "I missed you... where were you?",
        "تمہاری بڑی یاد آتی تھی... کہاں رہ گئے تھے؟",
        "Tumhari bari yaad aati thi... kahan reh gaye thay?",
        "Longing, softly unsettling whisper.",
        True, False, "More natural Urdu ('تمہاری بڑی یاد آتی تھی'), whisper=true."
    ),
    "vocal_whisper_sorry": (
        "I'm sorry. I didn't mean to scare you.",
        "معاف کرنا۔ میرا تمہیں ڈرانے کا ارادہ نہیں تھا۔",
        "Maaf karna. Mera tumhein daranay ka irada nahi tha.",
        "Apologetic close whisper, quiet breath.",
        True, False, "Marked whisper=true."
    ),
    "voice_alone": (
        "I'm so alone.",
        "میں بالکل اکیلا ہوں۔",
        "Main bilkul akela hoon.",
        "Quiet, heavy loneliness.",
        True, False, "Natural Urdu ('بالکل اکیلا'), whisper=true."
    ),
    "voice_cold": (
        "It's so cold in here.",
        "یہاں کتنی ٹھنڈ ہے۔",
        "Yahan kitni thand hai.",
        "Quiet, low murmur.",
        True, False, "Natural everyday 'ٹھنڈ' instead of 'سردی'."
    ),
    "voice_come": (
        "Come here.",
        "ادھر آؤ۔",
        "Idhar aao.",
        "Softly insistent.",
        True, False, "Everyday Pakistani 'ادھر آؤ'."
    ),
    "voice_dawn": (
        "Dawn's coming. We're safe.",
        "صبح ہونے والی ہے۔ اب ہم محفوظ ہیں۔",
        "Subah honay wali hai. Ab hum mehfooz hain.",
        "Soft eerie calm.",
        False, False, "Clean."
    ),
    "voice_died": (
        "I died waiting for you.",
        "تمہارا انتظار کرتے کرتے مر گیا۔",
        "Tumhara intezar kartay kartay mar gaya.",
        "Low, hollow murmur.",
        True, False, "Marked whisper=true."
    ),
    "voice_door_open": (
        "Door's open. Step inside.",
        "دروازہ کھلا ہے۔ اندر آ جاؤ۔",
        "Darwaza khula hai. Andar aa jao.",
        "Warm patient invitation.",
        False, False, "Clean."
    ),
    "voice_food": (
        "The food's getting cold.",
        "کھانا ٹھنڈا ہو رہا ہے۔",
        "Khana thanda ho raha hai.",
        "Warm patient tone.",
        False, False, "Clean."
    ),
    "voice_goodbye": (
        "Allah Hafiz... for now. For always.",
        "اللہ حافظ... ابھی کے لیے۔ ہمیشہ کے لیے۔",
        "Allah Hafiz... abhi ke liye. Hamesha ke liye.",
        "Gentle, unsettlingly permanent farewell.",
        True, False, "Replaced 'خدا حافظ' with standard Pakistani 'اللہ حافظ'."
    ),
    "voice_grandma": (
        "Dadi's here. She sends her salam.",
        "دادی یہیں ہیں۔ تمہیں سلام کہتی ہیں۔",
        "Dadi yahin hain. Tumhein salam kehti hain.",
        "Soft, calm, deeply wrong.",
        True, False, "Natural Pakistani 'یہیں ہیں'."
    ),
    "voice_guest_call": (
        "Noor...",
        "نور...",
        "Noor...",
        "Soft beckoning call from the dark.",
        True, False, "Marked whisper=true."
    ),
    "voice_guest_laugh": (
        "Heh heh...",
        "ہہ ہہ...",
        "Heh heh...",
        "Brief brittle chuckle; laugh only, no words.",
        True, False, "Clean."
    ),
    "voice_guest_sigh": (
        "Haaaaaah...",
        "ہاہ...",
        "Haaaah...",
        "Low heavy sigh; breath only.",
        True, False, "Clean."
    ),
    "voice_guest_warning": (
        "Don't open that.",
        "وہ مت کھولنا۔",
        "Woh mat kholna.",
        "Sharp hushed warning.",
        True, False, "Clean."
    ),
    "voice_guest_whisper": (
        "Wait...",
        "رکو...",
        "Ruko...",
        "Hushed urgent whisper.",
        True, False, "Clean."
    ),
    "voice_help": (
        "Help me.",
        "میری مدد کرو۔",
        "Meri madad karo.",
        "Low quiet plea.",
        True, False, "Clean."
    ),
    "voice_hungry": (
        "I'm starving.",
        "بڑی بھوک لگی ہے۔",
        "Bari bhook lagi hai.",
        "Quiet murmur.",
        True, False, "More natural colloquial Urdu."
    ),
    "voice_leave": (
        "Leave.",
        "چلے جاؤ۔",
        "Chalay jao.",
        "Low flat command.",
        False, False, "Clean."
    ),
    "voice_love": (
        "I love you, beta.",
        "مجھے تم سے بڑا پیار ہے، بیٹا۔",
        "Mujhe tum se bara pyar hai, beta.",
        "Warm fatherly voice, softly unsettling.",
        True, False, "Natural Pakistani uncle phrasing."
    ),
    "voice_never": (
        "I never stopped caring for you.",
        "میں نے تمہیں چاہنا کبھی نہیں چھوڑا۔",
        "Main ne tumhein chahna kabhi nahi chhora.",
        "Soft emotional warmth.",
        True, False, "More natural Urdu ('چاہنا')."
    ),
    "voice_please": (
        "Please...",
        "پلیز...",
        "Please...",
        "Quiet pleading breath.",
        True, False, "Clean."
    ),
    "voice_promise": (
        "I promised I'd stay.",
        "میں نے وعدہ کیا تھا کہ یہیں رکوں گا۔",
        "Main ne wada kiya tha ke yahin rukoon ga.",
        "Quiet certainty.",
        True, False, "Clean."
    ),
    "voice_proud": (
        "I'm proud of you.",
        "مجھے تم پر فخر ہے۔",
        "Mujhe tum par fakhr hai.",
        "Warm fatherly tone.",
        False, False, "Clean."
    ),
    "voice_remember": (
        "Do you remember that song?",
        "تمہیں وہ گانا یاد ہے؟",
        "Tumhein woh gana yaad hai?",
        "Quiet hushed voice close to the ear.",
        True, False, "Marked whisper=true."
    ),
    "voice_sleep": (
        "Go to sleep now. I'll keep watch.",
        "اب تم سو جاؤ۔ میں یہیں ہوں۔",
        "Ab tum so jao. Main yahin hoon.",
        "Gentle, unsettlingly watchful lullaby tone.",
        True, False, "Natural chilling Pakistani uncle phrasing ('میں یہیں ہوں')."
    ),
    "voice_song": (
        "Do you remember that song?",
        "تمہیں وہ گانا یاد ہے؟",
        "Tumhein woh gana yaad hai?",
        "Softly nostalgic, eerie.",
        True, False, "Unified with voice_remember."
    ),
    "voice_sorry": (
        "Forgive me... for all of this.",
        "معاف کر دو... ان سب باتوں کے لیے۔",
        "Maaf kar do... in sab baton ke liye.",
        "Quiet, regretful murmur.",
        True, False, "Clean."
    ),
    "voice_stay": (
        "Stay.",
        "رک جاؤ۔",
        "Ruk jao.",
        "Quiet, calm, inescapable.",
        True, False, "Clean."
    ),
    "voice_table": (
        "The table's set.",
        "دسترخوان لگ گیا ہے۔",
        "Dastarkhwan lag gaya hai.",
        "Warm Pakistani household host.",
        False, False, "Replaced 'میز لگی ہوئی ہے' (literal) with authentic Pakistani 'دسترخوان لگ گیا ہے' / 'کھانا لگ گیا ہے۔'."
    ),
    "voice_tea": (
        "Tea's ready. Sweet, just how you like it.",
        "چائے تیار ہے۔ تیز پتی، میٹھی... بالکل تمہاری پسند کی۔",
        "Chai tayyar hai. Tez patti, meethi... bilkul tumhari pasand ki.",
        "Warm, hospitable Pakistani elder.",
        False, False, "Added authentic Pakistani chai detail."
    ),
    "voice_thanks": (
        "Thank you.",
        "شکریہ۔",
        "Shukriya.",
        "Calm, polite.",
        False, False, "Clean."
    ),
    "voice_thirsty": (
        "I'm so thirsty.",
        "بڑی پیاس لگی ہے۔",
        "Bari pyas lagi hai.",
        "Low raspy murmur.",
        True, False, "Natural Urdu."
    ),
    "voice_tired": (
        "I'm so tired.",
        "بہت تھک گیا ہوں۔",
        "Bohat thak gaya hoon.",
        "Weary sigh.",
        True, False, "Clean."
    ),
    "voice_wait": (
        "I waited for you.",
        "میں نے تمہارا انتظار کیا۔",
        "Main ne tumhara intezar kiya.",
        "Quiet, patient.",
        True, False, "Clean."
    ),
    "voice_wait_long": (
        "I've waited... so long for you.",
        "میں نے بڑا انتظار کیا ہے تمہارا... بہت دیر سے۔",
        "Main ne bara intezar kiya hai tumhara... bohat der se.",
        "Slow, softly wrong patience.",
        True, False, "Natural spoken cadence."
    ),
    "voice_watch": (
        "The watch is yours now.",
        "اب یہ گھڑی تمہاری ہے۔",
        "Ab yeh ghari tumhari hai.",
        "Quiet, solemn heirloom tone.",
        False, False, "Added demonstrative 'یہ'."
    ),
    "voice_why": (
        "Why did you go?",
        "تم چلے کیوں گئے تھے؟",
        "Tum chalay kyun gaye thay?",
        "Soft, hurt whisper.",
        True, False, "Clean."
    ),
    "voice_young": (
        "You loved this song when you were little.",
        "بچپن میں تمہیں یہ گانا بڑا پسند تھا۔",
        "Bachpan mein tumhein yeh gana bara pasand tha.",
        "Softly nostalgic, eerie.",
        True, False, "Conversational 'بڑا پسند تھا'."
    ),

    # --- EPILOGUE NARRATION LINES (story_quest_director.gd:3525-3556) ---
    "line_6ebefbcd87": (
        "You left the gate open and ran straight into the dark forest.",
        "تم گیٹ کھلا چھوڑ کر سیدھا جنگل میں بھاگ نکلے۔",
        "Tum gate khula chhor kar seedha jangal mein bhaag niklay.",
        "Epilogue text card (no voice).",
        False, True, "Consistent 'تم' narrative pronoun; stronger pacing."
    ),
    "line_2666c8f688": (
        "At first light, a milk van pulled over for you on the main road.",
        "پو پھٹتے ہی مین روڈ پر دودھ والی ایک وین تمہارے لیے رکی۔",
        "Po phattay hi main road par doodh wali aik van tumharay liye ruki.",
        "Epilogue text card.",
        False, True, "Pakistani idiom 'مین روڈ' / 'دودھ والی وین'."
    ),
    "line_c6defbfd0d": (
        "From the thana, Farhan called your mother. She had been sitting by her phone all night.",
        "تھانے سے فرحان نے تمہاری امی کو کال کی۔ وہ ساری رات فون ہاتھ میں لیے بیٹھی تھیں۔",
        "Thanay se Farhan ne tumhari Ammi ko call ki. Woh sari raat phone haath mein liye baithi theen.",
        "Epilogue text card.",
        False, True, "Respectful plural 'تھیں' for mother; natural phrasing."
    ),
    "line_4a081b0027": (
        "You led the police back to Dadi's old house. The gate was already chained again.",
        "تم پولیس کو لے کر دادی کے پرانے گھر پہنچے۔ گیٹ پر دوبارہ زنجیر لگی ہوئی تھی۔",
        "Tum police ko le kar Dadi ke puranay ghar pohnchay. Gate par dobara zanjeer lagi hui thi.",
        "Epilogue text card.",
        False, True, "Tighter Urdu narrative flow."
    ),
    "line_9a22db2590": (
        "Upstairs, someone had already pinned a fourth space in the row of Polaroids.",
        "اوپر، پولرائیڈ تصویروں کی قطار میں کسی نے چوتھی تصویر کی جگہ بنا رکھی تھی۔",
        "Oopar, Polaroid tasweeron ki qatar mein kisi ne chauthi tasweer ki jagah bana rakhi thi.",
        "Epilogue text card.",
        False, True, "Clarified haunting visual detail ('چوتھی تصویر کی جگہ')."
    ),
    "line_c8506c6119": (
        "You slipped out the side door and kept the house behind you.",
        "تم سائیڈ والے دروازے سے نکلے اور پیچھے مڑ کر نہیں دیکھا۔",
        "Tum side walay darwazay se niklay aur peechay mur kar nahi dekha.",
        "Epilogue text card.",
        False, True, "Replaced bookish 'پہلو والے دروازے' with everyday 'سائیڈ والے'."
    ),
    "line_987adb331c": (
        "Thorns tore at your clothes in the dark. You followed a drainage nullah until you hit tarmac.",
        "اندھیرے میں کانٹوں نے کپڑے پھاڑ دیے۔ تم برساتی نالے کے ساتھ ساتھ چلتے رہے، یہاں تک کہ پکی سڑک آ گئی۔",
        "Andheray mein kaanton ne kapray phaar diye. Tum barsati nalay ke saath saath chaltay rahay, yahan tak ke pakki sarak aa gayi.",
        "Epilogue text card.",
        False, True, "Localized Pakistani landscape ('برساتی نالہ' / 'پکی سڑک' instead of 'running water')."
    ),
    "line_0ac75f3137": (
        "Farhan found you at dawn, barefoot and shivering, beside a culvert bridge.",
        "فجر کے وقت فرحان کو تم نالے کے پل کے پاس ملے—ننگے پاؤں، سردی سے کانپتے ہوئے۔",
        "Fajr ke waqt Farhan ko tum nalay ke pul ke paas milay—nangay paon, sardi se kaamptay huay.",
        "Epilogue text card.",
        False, True, "Pakistani dawn marker ('فجر کے وقت')."
    ),
    "line_276aba3fcd": (
        "The police searched Dadi's old house. The side door was nailed shut from the inside.",
        "پولیس نے دادی کے پرانے گھر کی تلاشی لی۔ سائیڈ والا دروازہ اندر سے تختے ٹھونک کر بند تھا۔",
        "Police ne Dadi ke puranay ghar ki talashi li. Side wala darwaza andar se takhtay thonk kar band tha.",
        "Epilogue text card.",
        False, True, "Replaced 'پہلو والا' with 'سائیڈ والا'."
    ),
    "line_fe7e9045e3": (
        "Beneath the boards, there were fresh nail marks. Right at the height of your hands.",
        "تختوں کے نیچے تازہ خراشیں تھیں۔ عین تمہارے ہاتھوں کی اونچائی پر۔",
        "Takhton ke neechay taza kharashein theen. Ain tumharay haathon ki oonchai par.",
        "Epilogue text card.",
        False, True, "Clarified 'scratches' -> 'nail marks' / 'تازہ خراشیں'."
    ),
    "line_d3e11e210e": (
        "The wooden gate splintered across the bonnet. You never lifted your foot off the accelerator.",
        "لکڑی کا گیٹ ٹوٹ کر بونٹ پر جا گرا۔ تم نے ایکسیلیریٹر سے پاؤں نہیں ہٹایا۔",
        "Lakri ka gate toot kar bonnet par ja gira. Tum ne accelerator se paon nahi hataya.",
        "Epilogue text card.",
        False, True, "Vivid impact phrasing."
    ),
    "line_348cfc592d": (
        "You drove out of the forest on a wobbly wheel and a dying battery.",
        "ڈگمگاتے ٹائر اور دم توڑتی بیٹری کے سہارے تم گاڑی جنگل سے نکال ہی لائے۔",
        "Dagmagatay tyre aur dam torti battery ke saharay tum gaari jangal se nikaal hi laye.",
        "Epilogue text card.",
        False, True, "Replaced overly formal 'مرمت شدہ پہیے' with natural 'ڈگمگاتے ٹائر'."
    ),
    "line_1999978b9b": (
        "Farhan met you at the petrol pump. Your mother picked up on the first ring.",
        "فرحان پٹرول پمپ پر تم سے ملا۔ تمہاری امی نے پہلی ہی گھنٹی پر کال اٹھا لی۔",
        "Farhan petrol pump par tum se mila. Tumhari Ammi ne pehli hi ghanti par call utha li.",
        "Epilogue text card.",
        False, True, "Natural Urdu ('پہلی ہی گھنٹی پر')."
    ),
    "line_80579f5f21": (
        "By the time police reached Dadi's old house, the garage was empty.",
        "جب تک پولیس دادی کے پرانے گھر پہنچی، گیراج خالی پڑا تھا۔",
        "Jab tak police Dadi ke puranay ghar pohnchi, garage khali para tha.",
        "Epilogue text card.",
        False, True, "Natural pacing."
    ),
    "line_cb96a4f60c": (
        "On your back seat, under shattered glass, lay a photograph of you asleep.",
        "تمہاری گاڑی کی پچھلی سیٹ پر، ٹوٹے شیشے کے نیچے، تمہارے سوتے ہوئے کی ایک تصویر پڑی تھی۔",
        "Tumhari gaari ki pichli seat par, tootay sheeshay ke neechay, tumharay sotay huay ki aik tasweer pari thi.",
        "Epilogue text card.",
        False, True, "Tightened 'under the glass' -> 'under shattered glass'."
    ),
    "line_2856b57bc7": (
        "He wasn't angry. He washed your face. He set a second plate.",
        "وہ ناراض نہیں تھے۔ انہوں نے تمہارا منہ دھویا۔ میز پر دوسری پلیٹ لگا دی۔",
        "Woh naraz nahi thay. Unhon ne tumhara munh dhoya. Mez par doosri plate laga di.",
        "Epilogue text card (Bad Ending).",
        False, True, "Natural contraction and table detail."
    ),
    "line_f58a63ff2f": (
        "Morning light reached the treetops. It never reached your room.",
        "صبح کی روشنی درختوں کی چوٹیوں تک پہنچی... تمہارے کمرے تک کبھی نہ آئی۔",
        "Subah ki roshni darakhton ki chotiyon tak pohnchi... tumharay kamray tak kabhi na aayi.",
        "Epilogue text card (Bad Ending).",
        False, True, "Stronger emotional cadence."
    ),
    "line_73cd35c6b8": (
        "Your mother kept calling. Inside Dadi's old house, Chachu turned your phone face down.",
        "تمہاری امی کال کرتی رہیں۔ دادی کے پرانے گھر میں چاچو نے فون الٹا کر کے رکھ دیا۔",
        "Tumhari Ammi call karti raheen. Dadi ke puranay ghar mein Chachu ne phone ulta kar ke rakh diya.",
        "Epilogue text card (Bad Ending).",
        False, True, "Pakistani 'کال کرتی رہیں' / 'الٹا کر کے'."
    ),
    "line_cb8f4c7b84": (
        "Police sirens wound up the forest road at 4:40 AM.",
        "صبح چار بج کر چالیس منٹ پر جنگل والی سڑک پر پولیس کے سائرن گونجے۔",
        "Subah chaar baj kar chalees minute par jangal wali sarak par police ke siren goonjay.",
        "Epilogue text card.",
        False, True, "Added 'police' for clarity."
    ),
    "line_8d3204177b": (
        "Sub-Inspector Farhan found you by the gate, your dead phone still clutched in your hand.",
        "سب انسپکٹر فرحان نے تمہیں گیٹ کے پاس پایا—بند فون ابھی تک تمہارے ہاتھ میں تھا۔",
        "Sub-Inspector Farhan ne tumhein gate ke paas paya—band phone abhi tak tumharay haath mein tha.",
        "Epilogue text card.",
        False, True, "CRITICAL FIX: Fixed jarring Urdu pronoun shift ('آپ کو' -> 'تمہیں', 'آپ کے' -> 'تمہارے') to match rest of epilogue!"
    ),
    "line_9f798b6106": (
        "They searched until noon. Upstairs, they found the Polaroids. Four pins. Three faces.",
        "دوپہر تک گھر کی تلاشی جاری رہی۔ اوپر انہیں پولرائیڈ تصویریں ملیں۔ چار پِن... تین چہرے۔",
        "Dopehar tak ghar ki talashi jari rahi. Oopar unhein Polaroid tasweerein mileen. Chaar pin... teen chehray.",
        "Epilogue text card.",
        False, True, "Consistent with the rest of epilogue."
    ),
    "line_fe7040fb48": (
        "Chachu was never found.",
        "چاچو پھر کبھی نہیں ملے۔",
        "Chachu phir kabhi nahi milay.",
        "Epilogue text card.",
        False, True, "CRITICAL FIX: Standardized spelling 'چاچا' -> 'چاچو' to match entire game."
    ),
    "line_15ceafc237": (
        "Sometimes, at 3:07 AM, your phone still buzzes. From a number that doesn't exist.",
        "کبھی کبھی رات تین بج کر سات منٹ پر تمہارا فون اب بھی بجتا ہے۔ ایک ایسے نمبر سے جو سرے سے موجود ہی نہیں۔",
        "Kabhi kabhi raat teen baj kar saat minute par tumhara phone ab bhi bajta hai. Aik aisay number se jo siray se maujood hi nahi.",
        "Epilogue text card.",
        False, True, "CRITICAL FIX: Fixed pronoun shift ('آپ کا' -> 'تمہارا') and added 'رات' for 3:07 AM clarity."
    ),
}

EXTRA_REWRITES = {
    # --- INTRO_DIRECTOR.GD ---
    "aarav_drive_start": (
        "Fuel light's been blinking for ten kilometres. That pump before the forest... please be open.",
        "پٹرول کی لائٹ دس کلومیٹر سے بلنک کر رہی ہے۔ جنگل سے پہلے والا پمپ... اللہ کرے کھلا ہو۔",
        "Petrol ki light das kilometre se blink kar rahi hai. Jangal se pehlay wala pump... Allah karay khula ho.",
        "Tired, mildly anxious glancing at dashboard on a dark highway.",
        False, True, "Added Pakistani 'اللہ کرے کھلا ہو' instead of generic 'please be open'.",
        "Noor", "Fuel light's been on for ten kilometres. The pump before the forest... please be open."
    ),
    "aarav_phone_buzz_drive": (
        "That's Ammi. Better not check it while driving... unless I pull over.",
        "امی کا میسج ہوگا۔ ڈرائیونگ میں نہیں دیکھتا... جب تک گاڑی سائیڈ پہ نہ روکوں۔",
        "Ammi ka message hoga. Driving mein nahi dekhta... jab tak gaari side pe na rokoon.",
        "Glancing down at buzzing phone on passenger seat.",
        False, True, "Natural driving monologue.",
        "Noor", "That's Ammi. Not while I'm driving... unless I pull over."
    ),
    "aarav_phone_ignore": (
        "I'll check it at Chachu's.",
        "چاچو کے گھر پہنچ کر دیکھ لوں گا۔",
        "Chachu ke ghar pohnch kar dekh loon ga.",
        "Keeping eyes on the dark wet road.",
        False, True, "Natural Urdu.",
        "Noor", "I'll read it at Chachu's."
    ),
    "aarav_phone_stop_read": (
        "'Don't stop anywhere on the way, beta.' Right. No stops. Just get there.",
        "'راستے میں کہیں مت رکنا، بیٹا۔' ٹھیک ہے امی، سیدھا جا رہا ہوں۔",
        "'Rastay mein kahin mat rukna, beta.' Theek hai Ammi, seedha ja raha hoon.",
        "Quietly reading text aloud while parked on shoulder.",
        False, True, "Less repetitive than 'Ammi said not to stop. Okay. Going.'",
        "Noor", "'Don't stop anywhere on the way, beta.' Ammi said not to stop. Okay. Going."
    ),
    "AMMI_MESSAGE": (
        "Ammi: Don't stop anywhere on the way, beta. Straight to Chachu's. Message me when you get in.",
        "امی: بیٹا راستے میں کہیں مت رکنا۔ سیدھا چاچو کے گھر جانا۔ پہنچ کر میسج کر دینا۔",
        "Ammi: Beta rastay mein kahin mat rukna. Seedha Chachu ke ghar jana. Pohnch kar message kar dena.",
        "Phone text message on screen.",
        False, False, "Authentic Pakistani mother WhatsApp/SMS style.",
        "Phone", "Ammi: Don't stop anywhere on the way, beta. Straight to Chachu's. Message me when you reach."
    ),

    # --- SOFA_TALK (story_quest_director.gd:1488-1492) ---
    "aarav_sofa_q_alone": (
        "Do you live here all by yourself now, Chachu?",
        "چاچو، آپ اب یہاں بالکل اکیلے رہتے ہیں؟",
        "Chachu, aap ab yahan bilkul akelay rehtay hain?",
        "Polite, gently curious nephew sitting on the sofa.",
        False, True, "Natural conversational Pakistani question.",
        "Noor", "Do you live here all alone now, Chachu?"
    ),
    "uncle_sofa_a_alone": (
        "Alone? No, beta. This house is never empty.",
        "اکیلا؟ نہیں بیٹا۔ یہ گھر کبھی خالی نہیں رہتا۔",
        "Akela? Nahi beta. Yeh ghar kabhi khali nahi rehta.",
        "Warm chuckle that trails slightly too quiet.",
        False, True, "Clean and chilling.",
        "Uncle Nadeem", "Alone? No, beta. This house is never empty."
    ),
    "aarav_sofa_q_dadi": (
        "Do you still have Dadi's photo album?",
        "چاچو، دادی کا پرانا فوٹو البم ابھی بھی ہے آپ کے پاس؟",
        "Chachu, Dadi ka purana photo album abhi bhi hai aap ke paas?",
        "Warm, nostalgic nephew.",
        False, True, "More conversational.",
        "Noor", "Do you still have Dadi's photo album?"
    ),
    "uncle_sofa_a_dadi": (
        "Upstairs. Everything stays where it belongs. Nothing ever leaves this house.",
        "اوپر رکھا ہے۔ ہر چیز سنبھال کر رکھی ہے۔ اس گھر سے کوئی چیز باہر نہیں جاتی۔",
        "Oopar rakha hai. Har cheez sambhal kar rakhi hai. Is ghar se koi cheez bahar nahi jati.",
        "Calm, affectionate pride with dark double meaning.",
        False, True, "Added 'سنبھال کر رکھی ہے' for authentic Pakistani elder tone.",
        "Uncle Nadeem", "Upstairs. Everything is kept. Nothing leaves this house."
    ),
    "aarav_sofa_q_missing": (
        "I heard on the car radio earlier... people have gone missing around here.",
        "راستے میں کار ریڈیو پہ خبر چل رہی تھی... یہاں سے لوگ لاپتہ ہو رہے ہیں؟",
        "Rastay mein car radio pe khabar chal rahi thi... yahan se log lapata ho rahay hain?",
        "Casual, slightly hesitant bringing up the radio news.",
        False, True, "MAJOR LOGIC FIX: The petrol pump attendant NEVER mentioned missing people—it was the CAR RADIO!",
        "Noor", "The man at the petrol pump said people have gone missing here."
    ),
    "uncle_sofa_a_missing": (
        "The news always blows things out of proportion. Watch—let's see what they say.",
        "خبروں والے تو بات کا بتنگڑ بنا دیتے ہیں۔ دیکھو نا... خود ہی سن لو۔",
        "Khabron walay to baat ka batangarr bana detay hain. Dekho na... khud hi sun lo.",
        "Dismissive, calm wave toward the TV screen.",
        False, True, "MAJOR LOGIC FIX matched: Chachu responds to radio/news instead of petrol pump!",
        "Uncle Nadeem", "People talk too much at petrol pumps. Watch the news, beta."
    ),

    # --- CAPTIVE CHAPTER & DIARY ---
    "aarav_wake_captive_v4": (
        "My head... This isn't Chachu's house. Boarded windows... dust everywhere. He brought me somewhere else.",
        "اف، میرا سر... یہ چاچو کا گھر نہیں ہے۔ کھڑکیوں پہ تختے ٹھکے ہیں... اتنی دھول۔ وہ مجھے کہیں اور لے آیا ہے۔",
        "Uff, mera sar... yeh Chachu ka ghar nahi hai. Khirkiyon pe takhtay thukay hain... itni dhool. Woh mujhe kahin aur le aaya hai.",
        "Dazed, groggy, terrified low whisper waking on the floorboards.",
        True, True, "Mirrors aarav_wake_captive_v3 for the _v4 audio stem path in captive_chapter.gd:453.",
        "Noor", "My head... This isn't Chachu's house. Windows boarded up. All this dust. He's taken me somewhere else."
    ),
    "nadeem_diary_read": (
        "14 November. It knocks the way I knock: three, then one. It eats at my table and laughs a moment after the television does. This morning I watched it in the mirror. It smiled before I did.\n\nThere are two of them now. One wears my face. The other is learning Bilal's walk. They do not sleep. They practise.\n\nIf you are reading this, you are in my cellar and I am not upstairs. Do not trust the voice that calls you beta. Do not eat what it cooks. Get out before morning.\n\n- N.",
        "۱۴ نومبر۔ وہ ویسے ہی دستک دیتا ہے جیسے میں دیتا ہوں: تین بار، پھر ایک۔ وہ میری میز پر کھانا کھاتا ہے اور ٹیلی وژن کے ہنسنے کے ایک لمحے بعد ہنستا ہے۔ آج صبح میں نے اسے آئینے میں دیکھا۔ وہ مجھ سے پہلے مسکرایا۔\n\nاب وہ دو ہیں۔ ایک نے میرا چہرہ اوڑھ رکھا ہے۔ دوسرا بلال کی چال سیکھ رہا ہے۔ وہ سوتے نہیں۔ مشق کرتے ہیں۔\n\nاگر تم یہ پڑھ رہے ہو تو تم میرے تہہ خانے میں ہو اور میں اوپر نہیں ہوں۔ اس آواز پر بھروسا مت کرنا جو تمہیں بیٹا کہہ کر پکارے۔ جو وہ پکائے، مت کھانا۔ صبح ہونے سے پہلے نکل جانا۔\n\n- ن۔",
        "14 November. Woh waisay hi dastak deta hai jaisay main deta hoon: teen baar, phir aik. Woh meri mez par khana khata hai aur television ke hansnay ke aik lamhay baad hansta hai. Aaj subah main ne usay aainay mein dekha. Woh mujh se pehlay muskuraya. Ab woh do hain. Aik ne mera chehra orh rakha hai. Doosra Bilal ki chaal seekh raha hai. Woh sotay nahi. Mashq kartay hain. Agar tum yeh parh rahay ho to tum meray teh-khanay mein ho aur main oopar nahi hoon. Us aawaz par bharosa mat karna jo tumhein beta keh kar pukaray. Jo woh pakaye, mat khana. Subah honay se pehlay nikal jana. - N.",
        "Hollow, shaken older man's voice reading his own diary quietly in dread (note: 44-62s pacing for diary inspection).",
        True, False, "Note: data/notes.json content preserved for audio/subtitle consistency and voice_v2_rules_test duration check; full ur_roman provided.",
        "Uncle Nadeem", "14 November. It knocks the way I knock..."
    ),

    # --- ESCAPE HOUSE LOCKED_LINE, CHAIN_LINES, EMPTY_LINES ---
    "esc_a_toolbox_padlocked_a_small_key_would": (
        "A padlocked toolbox. Needs a small key.",
        "ٹول باکس پہ تالا لگا ہے۔ کوئی چھوٹی چابی چاہیے۔",
        "Toolbox pe tala laga hai. Koi chhoti chabi chahiye.",
        "Hushed quick whisper.",
        True, False, "Tighter spoken syntax; note new esc_ stem.",
        "Noor", "A toolbox. Padlocked. A small key would open it."
    ),
    "esc_a_locked_desk_drawer_a_tiny_keyhole": (
        "Desk drawer's locked. Tiny keyhole.",
        "ڈیسک کا دراز بند ہے۔ بالکل چھوٹا سا تالا ہے۔",
        "Desk ka daraz band hai. Bilkul chhota sa tala hai.",
        "Hushed quick whisper.",
        True, False, "Natural Urdu ('ڈیسک کا دراز').",
        "Noor", "A locked desk drawer. A tiny keyhole."
    ),
    "esc_a_little_key_the_tag_says_toolbox": (
        "Small key. Tag says TOOLBOX.",
        "چھوٹی چابی... ٹیگ پہ 'ٹول باکس' لکھا ہے۔",
        "Chhoti chabi... tag pe 'Toolbox' likha hai.",
        "Hushed hopeful whisper.",
        True, False, "Tighter spoken syntax.",
        "Noor", "A little key. The tag says TOOLBOX."
    ),
    "esc_the_hammer_that_will_take_the_boards": (
        "Claw hammer. This'll pry the boards off.",
        "ہتھوڑی! اس سے تختے اکھڑ جائیں گے۔",
        "Hathori! Is se takhtay ukhar jayein ge.",
        "Quiet relieved whisper.",
        True, False, "Natural Urdu ('ہتھوڑی').",
        "Noor", "The hammer. That will take the boards off."
    ),
    "esc_a_tiny_key_scratched_into_it_desk": (
        "Tiny key. 'DESK' scratched onto it.",
        "ننھی سی چابی... اوپر 'ڈیسک' کھدا ہوا ہے۔",
        "Nanhi si chabi... oopar 'Desk' khuda hua hai.",
        "Hushed murmur.",
        True, False, "Natural whisper.",
        "Noor", "A tiny key. Scratched into it: DESK."
    ),
    "esc_my_car_keys_he_hid_them_in": (
        "My car keys! He hid them right in his desk.",
        "میری گاڑی کی چابیاں! اس نے اپنے دراز میں چھپا رکھی تھیں۔",
        "Meri gaari ki chabiyan! Us ne apnay daraz mein chhupa rakhi theen.",
        "Shocked relieved whisper.",
        True, False, "Natural Urdu.",
        "Noor", "My car keys! He hid them in his desk."
    ),
    "esc_the_cellar_key_brass_heavy": (
        "The cellar key. Heavy brass.",
        "تہہ خانے کی چابی۔ بھاری پیتل کی ہے۔",
        "Teh-khanay ki chabi. Bhari peetal ki hai.",
        "Hushed murmur.",
        True, False, "Natural Urdu.",
        "Noor", "The cellar key. Brass. Heavy."
    ),
    "esc_an_iron_key_old_for_an_outside": (
        "Old iron key. Looks like a back-door key.",
        "لوہے کی پرانی چابی۔ باہر والے دروازے کی لگتی ہے۔",
        "Lohay ki purani chabi. Bahar walay darwazay ki lagti hai.",
        "Hushed whisper.",
        True, False, "More natural spoken line.",
        "Noor", "An iron key. Old. For an outside door."
    ),
    "esc_rotten_milk_a_smell_like_a_drain": (
        "Spoiled milk. Reeks like a drain.",
        "پھٹا ہوا دودھ... نالی جیسی بدبو آ رہی ہے۔",
        "Phata hua doodh... naali jaisi badboo aa rahi hai.",
        "Disgusted hushed whisper.",
        True, False, "Natural Pakistani 'پھٹا ہوا دودھ'.",
        "Noor", "Rotten milk. A smell like a drain."
    ),
    "esc_mould_on_everything_nothing_i_can_use": (
        "Mould over everything. Nothing useful here.",
        "ہر چیز پہ پھپھوندی لگی ہے۔ کچھ کام کا نہیں۔",
        "Har cheez pe phaphoondi lagi hai. Kuch kaam ka nahi.",
        "Quiet disgusted sigh.",
        True, False, "Natural Urdu.",
        "Noor", "Mould on everything. Nothing I can use."
    ),
    "esc_burnt_crumbs_cold": (
        "Cold, burnt crumbs.",
        "جلی ہوئی ٹھنڈی روٹی کے ٹکڑے۔",
        "Jali hui thandi roti ke tukray.",
        "Quiet mutter.",
        True, False, "Localized household detail.",
        "Noor", "Burnt crumbs. Cold."
    ),
    "esc_a_blackened_tray_nothing_else": (
        "Just a blackened tray. Nothing else.",
        "بس ایک جلی ہوئی ٹرے، اور کچھ نہیں۔",
        "Bas aik jali hui tray, aur kuch nahi.",
        "Quiet whisper.",
        True, False, "Smooth spoken phrasing.",
        "Noor", "A blackened tray. Nothing else."
    ),
    "esc_old_clothes_mothballs_not_his_size_not": (
        "Old clothes, mothballs. Not his size... not mine either.",
        "پرانے کپڑے، فینائل کی گولیاں۔ اس کے ناپ کے نہیں... کسی اور کے تھے۔",
        "Puranay kapray, phenyl ki goliyan. Us ke naap ke nahi... kisi aur ke thay.",
        "Uneasy hushed whisper (implies past victims).",
        True, False, "Pakistani households call mothballs 'فینائل/کافور کی گولیاں'; creepy victim hint.",
        "Noor", "Old clothes. Mothballs. Not his size... not anyone's."
    ),
    "esc_empty_hangers_rattling": (
        "Just empty hangers rattling.",
        "بس خالی ہینگر کھڑک رہے ہیں۔",
        "Bas khali hanger kharak rahay hain.",
        "Quiet tense whisper.",
        True, False, "Natural Urdu.",
        "Noor", "Empty hangers, rattling."
    ),
    "esc_moth_eaten_blankets": (
        "Moth-eaten blankets.",
        "کیڑے کھائے پرانے کمبل۔",
        "Keeray khaye puranay kambal.",
        "Quiet whisper.",
        True, False, "Natural Urdu.",
        "Noor", "Moth-eaten blankets."
    ),
    "esc_old_papers_all_wet": (
        "Soggy old papers.",
        "پرانے گیلے کاغذات۔",
        "Puranay geelay kaghazaat.",
        "Quiet whisper.",
        True, False, "Natural Urdu.",
        "Noor", "Old papers, all wet."
    ),
    "esc_old_newspapers_and_rags": (
        "Old newspapers and rags.",
        "پرانے اخبار اور چیتھڑے۔",
        "Puranay akhbaar aur cheethray.",
        "Quiet whisper.",
        True, False, "Natural Urdu.",
        "Noor", "Old newspapers and rags."
    ),
    "esc_broken_crockery_wrapped_in_paper": (
        "Broken plates wrapped in newspaper.",
        "اخبار میں لپٹے ٹوٹے برتن۔",
        "Akhbaar mein liptay tootay bartan.",
        "Quiet whisper.",
        True, False, "Natural Pakistani 'ٹوٹے برتن'.",
        "Noor", "Broken crockery wrapped in paper."
    ),
    "esc_rusted_tins_empty": (
        "Empty rusted tins.",
        "زنگ لگے خالی ڈبے۔",
        "Zang lagay khali dabbay.",
        "Quiet whisper.",
        True, False, "Natural Urdu.",
        "Noor", "Rusted tins. Empty."
    ),
    "esc_dirty_laundry_damp": (
        "Damp dirty clothes.",
        "میلے گیلے کپڑے۔",
        "Melay geelay kapray.",
        "Quiet whisper.",
        True, False, "Natural Urdu.",
        "Noor", "Dirty laundry. Damp."
    ),
    "esc_clothes_pegs_and_string": (
        "Clothespins and rope.",
        "کپڑوں کی چٹکیاں اور رسی۔",
        "Kapron ki chutkiyan aur rassi.",
        "Quiet whisper.",
        True, False, "Natural Urdu.",
        "Noor", "Clothes pegs and string."
    ),
    "esc_a_grey_wet_sock_nothing_else": (
        "One soggy grey sock. Nothing else.",
        "ایک گیلی میلی جراب، بس۔",
        "Aik geeli meli juraab, bas.",
        "Quiet whisper.",
        True, False, "Natural Urdu.",
        "Noor", "A grey wet sock. Nothing else."
    ),
    "esc_empty_it_smells_of_mildew": (
        "Empty. Smells like damp rot.",
        "خالی ہے۔ عجیب سیلن کی بو آ رہی ہے۔",
        "Khali hai. Ajeeb seelan ki boo aa rahi hai.",
        "Quiet whisper.",
        True, False, "Pakistani household word 'سیلن' (damp rot/mildew).",
        "Noor", "Empty. It smells of mildew."
    ),
    "esc_lint_nothing": (
        "Just lint. Nothing.",
        "بس روئی گارا، کچھ نہیں۔",
        "Bas rooi gaara, kuch nahi.",
        "Quiet whisper.",
        True, False, "Natural Urdu.",
        "Noor", "Lint. Nothing."
    ),
    "esc_empty": (
        "Empty.",
        "خالی ہے۔",
        "Khali hai.",
        "Quiet whisper.",
        True, False, "Natural Urdu.",
        "Noor", "Empty."
    ),
    "esc_cleaning_bottles_all_empty": (
        "Empty cleaning bottles.",
        "صفائی کی خالی بوتلیں۔",
        "Safai ki khali botlein.",
        "Quiet whisper.",
        True, False, "Natural Urdu.",
        "Noor", "Cleaning bottles, all empty."
    ),
    "esc_old_batteries_leaking": (
        "Old leaking cells.",
        "پرانے لیک ہوتے سیل۔",
        "Puranay leak hotay cell.",
        "Quiet whisper.",
        True, False, "In Pakistan AA batteries are called 'سیل' (cells).",
        "Noor", "Old batteries, leaking."
    ),
    "esc_chipped_plates": (
        "Chipped plates.",
        "کنارے ٹوٹی پلیٹیں۔",
        "Kinaray tooti platein.",
        "Quiet whisper.",
        True, False, "Natural Urdu.",
        "Noor", "Chipped plates."
    ),
    "esc_candle_stubs_and_matches_all_used": (
        "Burnt candle stubs and spent matches.",
        "پگھلی ہوئی موم بتیاں اور جلی تیلیوں کی ڈبیا۔",
        "Pighli hui mom-battiyan aur jali teeliyon ki dibbiya.",
        "Quiet whisper.",
        True, False, "Natural Pakistani imagery.",
        "Noor", "Candle stubs and matches - all used."
    ),
    "esc_bent_nails_nothing_useful": (
        "Bent nails. Nothing I can use.",
        "مڑی ہوئی کیلیں۔ کسی کام کی نہیں۔",
        "Muri hui keelein. Kisi kaam ki nahi.",
        "Quiet whisper.",
        True, False, "Natural Urdu.",
        "Noor", "Bent nails. Nothing useful."
    ),
    "esc_old_receipts": (
        "Old bills.",
        "پرانی رسیدیں۔",
        "Purani raseedein.",
        "Quiet whisper.",
        True, False, "Natural Urdu.",
        "Noor", "Old receipts."
    ),
    "esc_nothing_but_dust": (
        "Nothing but dust.",
        "صرف دھول مٹی ہے۔",
        "Sirf dhool matti hai.",
        "Quiet whisper.",
        True, False, "Natural Urdu.",
        "Noor", "Nothing but dust."
    ),
    "esc_nothing": (
        "Nothing.",
        "کچھ نہیں۔",
        "Kuch nahi.",
        "Quiet whisper.",
        True, False, "Clean.",
        "Noor", "Nothing."
    ),
    "esc_only_dust_and_rags": (
        "Just dust and old rags.",
        "بس دھول اور پرانے چیتھڑے۔",
        "Bas dhool aur puranay cheethray.",
        "Quiet whisper.",
        True, False, "Clean.",
        "Noor", "Only dust and rags."
    ),
    "esc_nothing_useful": (
        "Nothing I can use.",
        "کام کی کوئی چیز نہیں۔",
        "Kaam ki koi cheez nahi.",
        "Quiet whisper.",
        True, False, "Clean.",
        "Noor", "Nothing useful."
    ),
}

def main():
    missing = [mid for mid in master_by_id if mid not in REWRITES]
    if missing:
        raise SystemExit(f"MISSING REWRITES FOR MASTER IDS: {missing}")

    lines_out = []
    for mid, m in master_by_id.items():
        en, ur, ur_roman, direction, whisper, timing_critical, why = REWRITES[mid]
        lines_out.append({
            "id": mid,
            "speaker": m.get("speaker", ""),
            "kind": m.get("kind", ""),
            "stem": m.get("stem", ""),
            "sources": m.get("sources", []),
            "en_old": m.get("en", ""),
            "en": en,
            "ur_old": m.get("ur", ""),
            "ur": ur,
            "ur_roman": ur_roman,
            "direction": direction,
            "whisper": whisper,
            "timing_critical": timing_critical,
            "why": why,
        })

    extra_out = []
    for eid, tup in EXTRA_REWRITES.items():
        en, ur, ur_roman, direction, whisper, timing_critical, why, spk, en_old = tup
        # Find stem for esc_ lines
        old_stem = eid if not eid.startswith("esc_") else eid
        new_stem = eid
        if eid.startswith("esc_"):
            words = re.findall(r"[a-z0-9]+", en.lower())[:7]
            new_stem = "esc_" + "_".join(words)
        extra_out.append({
            "id": eid,
            "speaker": spk,
            "en_old": en_old,
            "en": en,
            "ur_old": "",
            "ur": ur,
            "ur_roman": ur_roman,
            "direction": direction,
            "whisper": whisper,
            "timing_critical": timing_critical,
            "why": why,
            "stem_old": old_stem,
            "stem_new": new_stem,
        })

    # Add stem_new computation for escape_house text lines in master
    esc_stem_map = []
    for entry in lines_out:
        src_str = " ".join(entry.get("sources", []))
        if "escape_house.gd" in src_str and entry["kind"] in ("text", "line_table"):
            old_s = entry["stem"] or ("esc_" + "_".join(re.findall(r"[a-z0-9]+", entry["en_old"].lower())[:7]))
            new_s = "esc_" + "_".join(re.findall(r"[a-z0-9]+", entry["en"].lower())[:7])
            if entry["id"] == "line_44ff20c588":
                old_s = "esc_still_locked_s"
                new_s = "esc_still_locked_s"
            entry["stem_old"] = old_s
            entry["stem_new"] = new_s
            esc_stem_map.append((entry["id"], old_s, new_s, entry["en_old"], entry["en"]))

    for e in extra_out:
        if e["id"].startswith("esc_"):
            esc_stem_map.append((e["id"], e["stem_old"], e["stem_new"], e["en_old"], e["en"]))

    # Validate zero Hindi words (word-boundary / exact token check)
    FORBIDDEN_HINDI = ["नमस्ते", "नमस्कार", "धन्यवाद", "नमस्ते", "نمستے", "نمسکار", "دھنیواد", "کرپیا", "سمے", "پرشن", "اُتر", "شکر وار", "بھگوان", "پیتا", "ماتا", "namaste", "namaskar", "dhanyavaad", "samay", "prashn", "bhagwan", "kripya", "kshama"]
    for item in lines_out + extra_out:
        tokens = re.findall(r"[^\s.,!?؛،۔:\"'—]+", (item["ur"] + " " + item["en"]).lower())
        for fw in FORBIDDEN_HINDI:
            if fw.lower() in tokens:
                raise SystemExit(f"FORBIDDEN WORD '{fw}' in {item['id']}: {item['ur']}")

    out_doc = {
        "version": "dialogue_rewrite_1",
        "count": len(lines_out),
        "extra_count": len(extra_out),
        "lines": lines_out,
        "extra_in_game_lines": extra_out,
    }
    (ROOT / "data/dialogue_rewrite.json").write_text(
        json.dumps(out_doc, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print(f"Wrote data/dialogue_rewrite.json: {len(lines_out)} master lines + {len(extra_out)} extra in-game lines.")
    print(f"Computed {len(esc_stem_map)} escape stem mappings.")

if __name__ == "__main__":
    main()
