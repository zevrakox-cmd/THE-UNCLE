import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
rw = json.loads((ROOT / "data/dialogue_rewrite.json").read_text(encoding="utf-8"))
all_entries = rw["lines"] + rw["extra_in_game_lines"]

def classify_scene(e):
    eid = e["id"]
    src = " ".join(e.get("sources", []))
    kind = e.get("kind", "")
    if any(k in eid for k in ["captive", "v2_noor_hiding", "shotgun", "cutters", "escape_success"]) or "escape_house" in src or eid.startswith("esc_"):
        return "9. Act 5 — Captive House & Escape"
    if kind == "phone_text" or eid == "AMMI_MESSAGE" or "arrive" in eid or "drive" in eid or "phone" in eid or "radio" in eid or "comforting" in eid:
        return "1. Act 1 — Car Drive, Radio & Phone"
    if "station" in eid or "attendant" in eid:
        return "2. Act 1 — Petrol Pump"
    if any(k in eid for k in ["porch", "knock_response", "stairs_coming", "door_greeting", "door_reply", "dinner_ready", "voice_welcome"]):
        return "3. Act 1 — Arrival at Briar Lane Porch"
    if "dinner" in eid:
        return "4. Act 1 — Dinner Table"
    if any(k in eid for k in ["sofa", "tv_", "bedtime", "sit_with_me"]):
        return "5. Act 1 — Living Room & TV News"
    if any(k in eid for k in ["hungry_v3", "police_", "farhan", "hallway"]):
        return "6. Act 2 — Late Night, Police Knock & Hallway"
    if any(k in eid for k in ["blackout", "flashlight", "light_switch", "window_", "uncle_room", "cellar_key", "crash_", "front_door", "kitchen_", "blood_trail", "catch_whisper"]):
        return "7. Act 3 — Blackout, Bedroom, Kitchen & Garden"
    if any(k in eid for k in ["cellar_open", "box_", "abduct", "diary"]):
        return "8. Act 4 — The Cellar & Belongings"
    if eid.startswith("bark_") or eid.startswith("cc_memory"):
        return "10. Act 5 — Chachu Hunting Barks"
    if kind == "epilogue_text":
        return "11. Endings — Epilogue Text Cards"
    return "12. Supplemental / Legacy Voice Bank Lines"

scenes = {}
for e in all_entries:
    sc = classify_scene(e)
    scenes.setdefault(sc, []).append(e)

md = [
    "# THE UNCLE — Dialogue Review Sheet (Old vs. New: English & Pakistani Urdu)",
    "",
    f"Prepared for native-speaker review. Covers all **{len(rw['lines'])}** entries from `data/dialogue_master.json` plus **{len(rw['extra_in_game_lines'])}** active in-game lines (`intro_director.gd`, `SOFA_TALK`, `escape_house.gd` container lines, `nadeem_diary_read`).",
    "",
    "**Key checks applied:**",
    "- Zero Hindi/Sanskrit loanwords (*namaste*, *dhanyavaad*, *samay*, *prashn*, *shukravaar*, *precinct*, *Mum*).",
    "- Consistent Pakistani family register (*Assalam-o-Alaikum*, *Allah Hafiz*, *Ammi*, *Abbu*, *Chachu*, *beta*, *Sir* for police).",
    "- Logic fixes (`aarav_sofa_q_missing` now references the car radio instead of the pump attendant; `uncle_door_greeting_n2` and `uncle_catch_whisper` script vs audio mismatches unified).",
    "- Consistent second-person `تم` across all epilogue ending cards (removed `آپ` pronoun jump).",
    "- `[W]` tag = `whisper: true` (a whispered `_whisper.ogg` variant is generated alongside the main take).",
    "",
]

def esc(s):
    return (s or "").replace("|", "\\|").replace("\n", " / ")

for sc in sorted(scenes.keys(), key=lambda x: int(x.split(".")[0])):
    rows = scenes[sc]
    md.append(f"## {sc} ({len(rows)} lines)")
    md.append("")
    md.append("| ID / Speaker | Old English | New English | Old Urdu | New Urdu (Nastaliq) | Roman Urdu | Direction & Reason |")
    md.append("|---|---|---|---|---|---|---|")
    for r in rows:
        wtag = " **[W]**" if r.get("whisper") else ""
        ttag = " **[T]**" if r.get("timing_critical") else ""
        id_col = f"`{r['id']}`<br>**{r['speaker']}**{wtag}{ttag}"
        notes = f"*{esc(r.get('direction', ''))}*<br>**Why:** {esc(r.get('why', ''))}"
        md.append(
            f"| {id_col} | {esc(r.get('en_old', ''))} | **{esc(r.get('en', ''))}** | {esc(r.get('ur_old', ''))} | **{esc(r.get('ur', ''))}** | `{esc(r.get('ur_roman', ''))}` | {notes} |"
        )
    md.append("")

(ROOT / "docs/DIALOGUE_REVIEW_SHEET.md").write_text("\n".join(md), encoding="utf-8")
print("Wrote docs/DIALOGUE_REVIEW_SHEET.md")
