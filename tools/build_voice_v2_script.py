"""Build the authoritative stress-phased bilingual script (data/voice_v2_script.json).

Applies the horror dialogue audit:
- Removes ghost/generic cliches (knock_warning, voice_*, vocal_*, bark_laugh_1/2)
- Marks puzzle narration as HUD_SILENT_ONLY so environmental foley carries clues
- Fixes lore contradictions (Bilal Ahmed age 17 in aarav_box_1_v3)
- Assigns situational stress_tier, device_fx, and breath_note per line
- Pairs English, spoken Hindustani (hi_spoken), and matching Urdu captions (ur_caption)
"""
from __future__ import annotations

import csv
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

CUT_GHOST_PREFIXES = ("voice_", "vocal_")
CUT_GHOST_EXACT = {"knock_warning", "bark_laugh_1", "bark_laugh_2"}

HUD_SILENT_STEMS = {
    "aarav_arrive_3",
    "aarav_blackout_wake",
    "aarav_cellar_key_v3",
    "aarav_cutters_found",
    "aarav_flashlight_found",
    "aarav_hungry_v3",
    "aarav_kitchen_window",
    "aarav_light_switch_dead",
    "aarav_shotgun_found",
    "aarav_station_fill",
}

STRESS_OVERRIDES = {
    # Noor Tier 0: Calm / Tired / Polite
    "aarav_arrive_1": (0, "calm_tired", "sigh_soft_optional", "none"),
    "aarav_arrive_2": (0, "calm_recollecting", "none", "none"),
    "aarav_station_phone": (0, "tired_affectionate", "none", "none"),
    "aarav_station_reply": (0, "polite_tired", "none", "none"),
    "aarav_door_reply": (0, "polite_tired", "light_rain_breath", "none"),
    "aarav_dinner_line1": (0, "polite_warm", "none", "none"),
    # Noor Tier 1: Wary / Uneasy
    "aarav_comforting": (1, "dry_uneasy", "none", "none"),
    "aarav_station_after": (1, "confused_wary", "none", "none"),
    "aarav_police_reply": (1, "guarded_polite", "none", "none"),
    "aarav_police_thanks": (1, "uneasy_polite", "none", "none"),
    "aarav_hallway_startle_v3": (1, "startled_wary", "sharp_inhale", "none"),
    "aarav_window_silhouette": (1, "tense_whisper_low", "held_breath", "none"),
    "aarav_uncle_room_empty": (1, "unsettled_low", "none", "none"),
    # Noor Tier 2: Pressured / Shaken / Breathless
    "aarav_crash_react": (2, "startled_breathless", "gasp_tight", "none"),
    "aarav_front_door_chained": (2, "panicked_disbelief", "short_exhale", "none"),
    "aarav_blood_trail": (2, "shaken_horror", "tremor_pause", "none"),
    "aarav_cellar_open": (2, "dread_shaken", "cold_shiver", "none"),
    "aarav_box_1_v3": (2, "shaken_recognition", "tremor_pause", "none"),
    "aarav_box_2_n2": (2, "grief_dread", "tremor_pause", "none"),
    "aarav_box_3": (2, "horrified_realization", "held_breath", "none"),
    "aarav_wake_captive_v3": (2, "disoriented_pained", "groggy_inhale", "none"),
    # Noor Tier 3: Terrified / Hiding Whisper / Escape Adrenaline
    "aarav_escape_success": (3, "frantic_urgency", "heavy_exertion", "none"),
    # Chachu Nadeem emotional modes
    "uncle_knock_response": ("warm_control", "patient_warm_door", "none", "through_door"),
    "uncle_door_greeting_n2": ("warm_control", "affectionate_controlled", "none", "none"),
    "uncle_tv_line1": ("warm_control", "casual_host", "none", "none"),
    "uncle_dinner_ready": ("dinner_authority", "warm_measuring", "none", "none"),
    "uncle_dinner_line1": ("dinner_authority", "soft_probing", "none", "none"),
    "uncle_dinner_line2": ("dinner_authority", "unsettling_calm", "none", "none"),
    "uncle_dinner_line3": ("dinner_authority", "possessive_calm", "none", "none"),
    "uncle_dinner_finish": ("dinner_authority", "firm_patient", "none", "none"),
    "uncle_tv_react": ("dinner_authority", "detached_cold", "none", "none"),
    "uncle_bedtime_n2": ("cold_warning", "quiet_authority", "none", "none"),
    "uncle_hallway_reply_n2": ("cold_warning", "flat_creepy_calm", "none", "none"),
    "shh": ("cold_warning", "close_hush", "soft_shh", "none"),
    "uncle_abduct": ("heavy_capture", "heavy_possessive_close", "none", "none"),
    "uncle_catch_whisper": ("heavy_capture", "heavy_scary_authority", "none", "none"),
    "catch": ("heavy_capture", "cold_triumph_close", "none", "none"),
    "ending_a": ("heavy_capture", "cold_final_claim", "none", "none"),
    "ending_b": ("heavy_capture", "heavy_certainty", "none", "none"),
    "ending_c": ("heavy_capture", "phone_possessive_calm", "none", "phone_call"),
    "ending_d": ("heavy_capture", "cold_final_claim", "none", "none"),
    # Devices
    "radio_bulletin": ("neutral_broadcast", "calm_fm_news", "none", "car_radio"),
    "tv_news_bulletin_n2": ("neutral_broadcast", "serious_tv_anchor", "none", "tv_speaker"),
    "landline_1": ("uncanny_phone", "quiet_close_receiver", "none", "phone_call"),
    "landline_2": ("uncanny_phone", "quiet_close_receiver", "none", "phone_call"),
    "landline_3": ("uncanny_phone", "quiet_close_receiver", "none", "phone_call"),
}

# Verified spoken Hindustani & canonical Lore repairs on critical lines
LORE_AND_HI_REPAIRS = {
    "aarav_box_1_v3": {
        "en": "Shoes. A school ID. Bilal Ahmed... seventeen.",
        "hi_spoken": "जूते। स्कूल का आईडी कार्ड। बिलाल अहमद... सत्रह साल का।",
        "ur_caption": "جوتے۔ اسکول کا آئی ڈی کارڈ۔ بلال احمد... سترہ سال کا۔",
    },
    "uncle_catch_whisper": {
        "en": "I told you not to stay out here. Nobody is coming for you tonight.",
        "hi_spoken": "कहा था न मैंने, बाहर मत जाना। आज रात कोई नहीं आएगा।",
        "ur_caption": "کہا تھا نا میں نے، باہر مت جانا۔ آج رات کوئی نہیں آئے گا۔",
    },
    "uncle_door_greeting_n2": {
        "en": "Noor. You made it. Come inside, don't stand in the rain.",
        "hi_spoken": "नूर, आ गए? अंदर आओ, बाहर बहुत बारिश हो रही है।",
        "ur_caption": "نور، آ گئے؟ اندر آؤ، باہر بہت بارش ہو رہی ہے۔",
    },
}

HI_PILOT_MAP = {
    "aarav_door_reply": "माफ़ करना चाचू, देर हो गई। रात को ये सारी गलियाँ एक जैसी लगती हैं।",
    "aarav_kitchen_window": "",
    "police_farhan_greet": "शाम बख़ैर। सब-इंस्पेक्टर फ़रहान अली, कॉलोनी पेट्रोल। इतनी देर से आने के लिए माफ़ी चाहता हूँ।",
    "radio_bulletin": "सिटी एफ़एम न्यूज़। गुलशन एन्क्लेव के क़रीब लापता दो लोगों की तलाश जारी है। अंधेरा होने के बाद सुनसान रास्तों से बचें।",
    "bark_where_1": "नूर... कहाँ छुपे हो?",
    "bark_where_2": "बेटा... बाहर आओ। चाचू नाराज़ नहीं हैं।",
    "bark_know": "मुझे पता है तुम यहीं अंदर हो।",
    "bark_house": "ये घर मुझे सब बता देता है, बेटा।",
    "bark_hide": "छुप लो। मेरे पास पूरी रात है।",
    "bark_see": "देख लिया मैंने तुम्हें!",
    "bark_there": "मिल गए!",
    "bark_dontrun": "अपने घरवालों से मत भागो!",
    "bark_comeback": "वापस आओ, नूर!",
    "bark_hear": "क्या आवाज़ थी?... नूर?",
    "bark_hear_2": "मैंने सुन लिया।",
    "bark_breathing": "तुम्हारी साँसों की आवाज़ आ रही है...",
    "bark_in_here": "क्या तुम यहाँ अंदर हो?",
    "bark_hurt": "आह! तुमने... अपने चाचू पर गोली चलाई?!",
    "bark_night": "एक और रात साथ गुज़ारेंगे, बेटा।",
    "bark_lost": "फिर छुप गए... ढूँढ लूँगा।",
}


def main() -> None:
    csv_rows = list(csv.DictReader(open(ROOT / "docs/DIALOGUE_REWRITE.csv", encoding="utf-8-sig")))
    ur_data = json.loads((ROOT / "data/i18n_ur.json").read_text(encoding="utf-8-sig"))["dialogue"]

    entries = []
    counts = {"KEEP": 0, "FIX_LORE": 0, "HUD_SILENT_ONLY": 0, "CUT_GHOST_CLICHE": 0}

    for row in csv_rows:
        stem = row["stem"]
        speaker = row["speaker"]
        en_text = row["new_english"]
        ur_text = ur_data.get(stem, "")
        hi_text = HI_PILOT_MAP.get(stem, "")

        if stem.startswith(CUT_GHOST_PREFIXES) or stem in CUT_GHOST_EXACT:
            action = "CUT_GHOST_CLICHE"
        elif stem in HUD_SILENT_STEMS:
            action = "HUD_SILENT_ONLY"
        elif stem in LORE_AND_HI_REPAIRS:
            action = "FIX_LORE"
            rep = LORE_AND_HI_REPAIRS[stem]
            en_text = rep["en"]
            hi_text = rep["hi_spoken"]
            ur_text = rep["ur_caption"]
        else:
            action = "KEEP"

        counts[action] += 1

        if stem in STRESS_OVERRIDES:
            tier, mood_label, breath_note, device_fx = STRESS_OVERRIDES[stem]
        elif stem.startswith("bark_"):
            tier, mood_label, breath_note, device_fx = (
                "hunt_bark",
                "heavy_pursuit_authority",
                "none",
                "none",
            )
        elif speaker == "Sub-Inspector Farhan Ali":
            tier, mood_label, breath_note, device_fx = ("tired_authority", "cop_patrol_caution", "none", "none")
        elif speaker == "Attendant":
            tier, mood_label, breath_note, device_fx = ("ordinary_unease", "night_shift_matter_of_fact", "none", "none")
        else:
            tier, mood_label, breath_note, device_fx = ("default", row["delivery_direction"], "none", "none")

        entries.append(
            {
                "stem": stem,
                "speaker": speaker,
                "action": action,
                "stress_tier": tier,
                "mood_label": mood_label,
                "breath_note": breath_note,
                "device_fx": device_fx,
                "en": en_text,
                "hi_spoken": hi_text,
                "ur_caption": ur_text,
                "direction": row["delivery_direction"],
            }
        )

    # Include key new spoken unmatched lines discovered in inventory (situational stress lines)
    extra_spoken = [
        {
            "stem": "v2_porch_noor_knock",
            "speaker": "Noor",
            "action": "KEEP",
            "stress_tier": 0,
            "mood_label": "tired_polite_arrival",
            "breath_note": "none",
            "device_fx": "none",
            "en": "Chachu? It's Noor.",
            "hi_spoken": "चाचू? मैं नूर हूँ।",
            "ur_caption": "چاچو؟ میں نور ہوں۔",
            "direction": "Tired nephew knocking from outside in the rain; polite, low.",
        },
        {
            "stem": "v2_chachu_sit_with_me",
            "speaker": "Uncle Nadeem",
            "action": "KEEP",
            "stress_tier": "dinner_authority",
            "mood_label": "quiet_commanding_warmth",
            "breath_note": "none",
            "device_fx": "none",
            "en": "Noor. Sit with me.",
            "hi_spoken": "नूर। मेरे पास बैठो।",
            "ur_caption": "نور۔ میرے پاس بیٹھو۔",
            "direction": "Warm host mask with subtle inescapable expectation.",
        },
        {
            "stem": "v2_chachu_didnt_eat",
            "speaker": "Uncle Nadeem",
            "action": "KEEP",
            "stress_tier": "cold_warning",
            "mood_label": "cold_observation",
            "breath_note": "none",
            "device_fx": "none",
            "en": "You didn't eat.",
            "hi_spoken": "तुमने खाया नहीं।",
            "ur_caption": "تم نے کھایا نہیں۔",
            "direction": "Flat, heavy, unblinking disappointment.",
        },
        {
            "stem": "v2_chachu_rage_noor",
            "speaker": "Uncle Nadeem",
            "action": "KEEP",
            "stress_tier": "heavy_capture",
            "mood_label": "heavy_adult_rage",
            "breath_note": "none",
            "device_fx": "none",
            "en": "NOOR!",
            "hi_spoken": "नूर!",
            "ur_caption": "نور!",
            "direction": "Heavy chest-voice bark; zero screech or monster distortion.",
        },
        {
            "stem": "v2_noor_hiding_whisper",
            "speaker": "Noor",
            "action": "KEEP",
            "stress_tier": 3,
            "mood_label": "terrified_close_whisper",
            "breath_note": "held_breath",
            "device_fx": "none",
            "en": "Go past the stove, please, just walk past.",
            "hi_spoken": "बस चूल्हे के आगे से निकल जाओ, प्लीज़, बस निकल जाओ।",
            "ur_caption": "بس چولہے کے آگے سے نکل جاؤ، پلیز، بس نکل جاؤ۔",
            "direction": "Genuine close terrified whisper while hiding.",
        },
    ]

    payload = {
        "version": "voice_v2_2026-11-15",
        "canonical_facts": {
            "protagonist": "Noor (18-19 vocal casting target)",
            "antagonist": "Chachu Nadeem (45-50 strong heavy adult; zero monster filter or crying tone)",
            "victim_id": "Bilal Ahmed (age 17)",
            "police": "Sub-Inspector Farhan Ali",
            "location": "Gulshan Enclave, Briar Lane",
        },
        "counts": {**counts, "extra_spoken": len(extra_spoken)},
        "entries": entries + extra_spoken,
    }
    out = ROOT / "data/voice_v2_script.json"
    out.write_text(json.dumps(payload, indent=2, ensure_ascii=False), encoding="utf8")
    print("Wrote", out, payload["counts"])


if __name__ == "__main__":
    main()
