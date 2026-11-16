"""Builds docs/HYDROGEN_LINES_2026-11-16.csv: every line Hydrogen must voice for the 16 Nov batch.
Escape barks (escape_house.gd _say) are voiced by stem esc_<slug>; the slug rule matches EscapeHouse._bark_stem()."""
import csv, re, pathlib
ROOT = pathlib.Path(__file__).resolve().parents[2]

def slug(text):
    words = re.sub(r"[^a-z0-9 ]+", " ", text.lower()).split()
    return "esc_" + "_".join(words[:7])

rows = []
# --- new story lines (stem, speaker, English, Urdu, direction)
NEW = [
 ("aarav_drive_start", "Noor", "Fuel light's been on for ten kilometres. The pump before the forest... please be open.", "دس کلومیٹر سے تیل کی بتی جل رہی ہے۔ جنگل سے پہلے والا پمپ... خدا کرے کھلا ہو۔", "alone in the car, rain on the roof; tired, half to himself"),
 ("aarav_phone_buzz_drive", "Noor", "That's Ammi. Not while I'm driving... unless I pull over.", "امی کا پیغام ہے۔ گاڑی چلاتے ہوئے نہیں... جب تک رکوں نہیں۔", "a glance at the phone, eyes back on the road"),
 ("aarav_phone_stop_read", "Noor", "'Don't stop anywhere on the way, beta.' Ammi said not to stop. Okay. Going.", "'راستے میں کہیں مت رکنا، بیٹا۔' امی نے کہا تھا مت رکنا۔ ٹھیک ہے۔ چلتا ہوں۔", "reads the message aloud quietly, then a small guilty breath"),
 ("aarav_phone_ignore", "Noor", "I'll read it at Chachu's.", "چاچو کے گھر جا کر پڑھ لوں گا۔", "light, dismissive, focused on driving"),
 ("uncle_stairs_coming", "Chachu Nadeem", "I'm coming, I'm coming. These stairs are older than you, beta.", "آ رہا ہوں، آ رہا ہوں۔ یہ سیڑھیاں تم سے بھی پرانی ہیں، بیٹا۔", "from upstairs then on the stairs, warm, slightly out of breath"),
 ("uncle_sofa_pat", "Chachu Nadeem", "Come, beta. Sit here, next to me. The news is on.", "آؤ بیٹا۔ یہاں بیٹھو، میرے پاس۔ خبریں لگی ہیں۔", "pats the cushion; warm, a little too insistent"),
 ("aarav_sofa_q_alone", "Noor", "Do you live here all alone now, Chachu?", "چاچو، آپ اب یہاں بالکل اکیلے رہتے ہیں؟", "polite, curious"),
 ("uncle_sofa_a_alone", "Chachu Nadeem", "Alone? No, beta. This house is never empty.", "اکیلا؟ نہیں بیٹا۔ یہ گھر کبھی خالی نہیں ہوتا۔", "smiling, eyes on Noor, a beat too long"),
 ("aarav_sofa_q_dadi", "Noor", "Do you still have Dadi's photo album?", "کیا آپ کے پاس اب بھی دادی کا فوٹو البم ہے؟", "softer, nostalgic"),
 ("uncle_sofa_a_dadi", "Chachu Nadeem", "Upstairs. Everything is kept. Nothing leaves this house.", "اوپر ہے۔ سب کچھ سنبھال کر رکھا ہے۔ اس گھر سے کچھ باہر نہیں جاتا۔", "calm, possessive"),
 ("aarav_sofa_q_missing", "Noor", "The man at the petrol pump said people have gone missing here.", "پیٹرول پمپ والے نے کہا یہاں سے لوگ غائب ہو رہے ہیں۔", "hesitant, testing"),
 ("uncle_sofa_a_missing", "Chachu Nadeem", "People talk too much at petrol pumps. Watch the news, beta.", "پیٹرول پمپوں پر لوگ بہت باتیں کرتے ہیں۔ خبریں دیکھو، بیٹا۔", "light laugh that stops too early"),
 ("aarav_kitchen_slide", "Noor", "It slides. Quietly now. Don't make a sound.", "یہ سرکتا ہے۔ آہستہ سے۔ کوئی آواز نہ ہو۔", "whisper, breath held"),
 ("nadeem_diary_read", "Nadeem (the real one)", "(data/notes.json, chachu-diary, text_en)", "(data/notes.json, chachu-diary, text_ur)", "the REAL Nadeem: older, frightened, worn out, whispering as he writes; must sound different from the Chachu who serves dinner"),
 ("aarav_window_look", "Noor", "Someone's at the gate. In the rain. Just standing there... watching the house.", "گیٹ پر کوئی ہے۔ بارش میں۔ بس کھڑا ہے... گھر کو دیکھ رہا ہے۔", "at the window, close to the glass, frozen"),
 ("aarav_wake_captive_v4", "Noor", "My head... This isn't Chachu's house. Windows boarded up. All this dust. He's taken me somewhere else.", "میرا سر... یہ چاچو کا گھر نہیں ہے۔ کھڑکیوں پر تختے لگے ہیں۔ اتنی دھول۔ وہ مجھے کہیں اور لے آیا ہے۔", "groggy, waking on the floor, panic rising slowly; replaces aarav_wake_captive_v3"),
 ("aarav_captive_arrive", "Noor", "Quiet. He could be anywhere. Find a way out.", "خاموش۔ وہ کہیں بھی ہو سکتا ہے۔ نکلنے کا راستہ ڈھونڈو۔", "whisper to himself"),
]
for r in NEW:
    rows.append(dict(stem=r[0], speaker=r[1], en=r[2], ur=r[3], direction=r[4], where="new (16 Nov)"))


# --- the new escape chain (escape_house.gd CHAIN_LINES): Noor, whispered
CHAIN = [
 "A little key. The tag says TOOLBOX.",
 "A toolbox. Padlocked. A small key would open it.",
 "The hammer. That will take the boards off.",
 "A tiny key. Scratched into it: DESK.",
 "A locked desk drawer. A tiny keyhole.",
 "My car keys! He hid them in his desk.",
 "The cellar key. Brass. Heavy.",
 "An iron key. Old. For an outside door.",
 "The power's back. Something upstairs clicked on.",
]
for b in CHAIN:
    rows.append(dict(stem=slug(b), speaker="Noor", en=b, ur="(translate: pure Urdu, natural, no Hindi words)", direction="captive house: whispered, scared, close mic", where="escape chain (new)"))

# --- escape barks: Noor, whispered unless the line says otherwise
src = (ROOT / "scripts/systems/escape_house.gd").read_text(encoding="utf-8")
seen = set()
barks = re.findall(r'_say\("([^"%]+)"\)', src)
for lst in re.findall(r'_say\(_pick\(\[([^\]]+)\]\)\)', src):
    barks += re.findall(r'"([^"]+)"', lst)
barks += re.findall(r'^\s*"([^"%]+)",\s*# ?bark', src, re.M)
for b in barks:
    st = slug(b)
    if st in seen or st in [r['stem'] for r in rows]:
        continue
    seen.add(st)
    rows.append(dict(stem=st, speaker="Noor", en=b, ur="(translate: pure Urdu, natural, no Hindi words)", direction="captive house: whispered, scared, close mic; louder only for GO / RUN", where="escape_house.gd"))

out = ROOT / "docs/HYDROGEN_LINES_2026-11-16.csv"
with out.open("w", newline="", encoding="utf-8") as f:
    w = csv.DictWriter(f, fieldnames=["stem", "speaker", "en", "ur", "direction", "where"])
    w.writeheader()
    w.writerows(rows)
print(len(rows), "rows ->", out)
