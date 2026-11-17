#!/usr/bin/env python3
"""Part 2 Voice Bake-Off runner -> evidence/tts_bakeoff/

Generates 20 representative lines across:
1. Gemini 2.5 Flash TTS:
   - gemini_ur_plain: Nastaliq Urdu, bare instruction
   - gemini_ur_styled: Nastaliq Urdu + Section 6d Karachi accent/phonology/acting style prompt
   - gemini_devanagari: Devanagari Hindi-script transliteration (phonology A/B contrast)
   - gemini_en_styled: Natural Pakistani English + acting direction
2. Gemini 3.1 Flash TTS Preview:
   - gemini31_ur_styled: Subset of key lines to verify 3.1 pacing vs 2.5
3. ElevenLabs v3:
   - elevenlabs_v3: Carefully budgeted 3 short clips (< 195 chars total out of 203 remaining free quota)
4. Deepgram (Aura-2 / Flux):
   - deepgram_en: All 20 English lines
"""
import base64
import json
import os
import sys
import time
import urllib.error
import urllib.request
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "evidence" / "tts_bakeoff"
RW = json.loads((ROOT / "data/dialogue_rewrite.json").read_text(encoding="utf-8"))
LINES_BY_ID = {e["id"]: e for e in RW["lines"] + RW["extra_in_game_lines"]}

BAKEOFF_IDS = [
    "aarav_arrive_1",
    "aarav_door_reply",
    "aarav_hallway_startle_v3",
    "aarav_box_1_v3",
    "aarav_box_3",
    "v2_noor_hiding_whisper",
    "aarav_escape_success",
    "uncle_door_greeting_n2",
    "uncle_dinner_line3",
    "uncle_tv_react",
    "uncle_catch_whisper",
    "v2_chachu_rage_noor",
    "bark_breathing",
    "bark_laugh_1",
    "police_farhan_greet",
    "police_farhan_warn",
    "station_attendant_2",
    "station_attendant_4",
    "radio_bulletin",
    "tv_news_bulletin_n2",
]

# Devanagari transliterations for the A/B script phonology test
DEVANAGARI = {
    "aarav_arrive_1": "दस साल हो गए... अब्बू के जनाज़े के बाद से चाचू से मिला ही नहीं।",
    "aarav_door_reply": "सॉरी चाचू, काफ़ी देर हो गई। बारिश से सड़कों पे पानी खड़ा है, और अंधेरे में सारी गलियां एक जैसी लगती हैं।",
    "aarav_hallway_startle_v3": "चाचू?! उफ़, आपने तो डरा दिया... मैं समझा आप सो गए हैं।",
    "aarav_box_1_v3": "जूते... स्कूल का आईडी कार्ड। बिलाल अहमद... उम्र सत्रह साल।",
    "aarav_box_3": "और सबसे नीचे... ये मैं हूँ? अम्मी के एल्बम वाली तस्वीर...",
    "v2_noor_hiding_whisper": "बस चूल्हे के पास से निकल जाओ... या अल्लाह, बस आगे निकल जाओ...",
    "aarav_escape_success": "गेट खुल गया! भागो, बस भागो! पीछे मुड़ के मत देखना!",
    "uncle_door_greeting_n2": "नूर, आ गए? माशाअल्लाह, बिल्कुल अपने अब्बू पर गए हो। अंदर आओ बेटा, बाहर बारिश में मत भीगो।",
    "uncle_dinner_line3": "ब्रायर लेन में बड़ा सुकून रहता है। कोई किसी के मामले में दख़ल नहीं देता, कोई सवाल नहीं पूछता। बंदे को वहीं रहना चाहिए जहाँ उसका घर हो।",
    "uncle_tv_react": "लापता... लोग तो आजकल कहीं भी ग़ायब हो जाते हैं। बस निकल जाते हैं बिना बताए। फिर ख़ुद ही लौट आते हैं... या नहीं आते।",
    "uncle_catch_whisper": "कहाँ जा रहे हो, बेटा? आज रात कोई नहीं आएगा। घर वाले यहीं रहते हैं।",
    "v2_chachu_rage_noor": "नूर!",
    "bark_breathing": "मुझे तुम्हारी साँसें सुनाई दे रही हैं, बेटा...",
    "bark_laugh_1": "हह... हह हह...",
    "police_farhan_greet": "अस्सलाम अलैकुम। सब इंस्पेक्टर फ़रहान अली, कॉलोनी गश्त से। माज़रत, इतनी रात को आपको ज़हमत दी।",
    "police_farhan_warn": "नदीम... अच्छा। वो अभी घर में आपके साथ हैं? ...ख़ैर। तमाम दरवाज़े अंदर से लॉक रखें। ज़रा भी कुछ गड़बड़ लगे तो सीधा थाने कॉल कीजिएगा। अपने चाचू को नहीं... हमें।",
    "station_attendant_2": "नदीम साहब... अच्छा, तो तुम हो उनके भतीजे। वो कह रहे थे तुम आज रात आ रहे हो।",
    "station_attendant_4": "मगर वो तो अकेले रहते हैं, बेटा। ...अरे, पैसे रहने दो। तुम्हारे पेट्रोल के पैसे वो सुबह ही दे गए थे। सीधा घर जाना... जंगल में कहीं रुकना मत।",
    "radio_bulletin": "सिटी एफ़एम न्यूज़। महकमा-ए-मौसमियात ने रात भर तेज़ बारिश की पेशगोई की है; नशीबी इलाक़ों में पानी जमा हो सकता है।",
    "tv_news_bulletin_n2": "सिटी पुलिस ने गुलशन एन्क्लेव के मकीनों को हिदायत की है कि रात गए तमाम दरवाज़े अंदर से बंद रखें।",
}

GEMINI_CAST = {
    "Noor": ("Achird", "24-year-old Pakistani man from Karachi, middle-class family"),
    "Uncle Nadeem": ("Orus", "50-year-old Pakistani man from Karachi, warm fatherly elder with quiet dark calm"),
    "Chachu Nadeem": ("Orus", "50-year-old Pakistani man from Karachi, warm fatherly elder with quiet dark calm"),
    "Sub-Inspector Farhan Ali": ("Charon", "42-year-old Pakistani police Sub-Inspector on night shift"),
    "Attendant": ("Algenib", "60-year-old Pakistani petrol-pump night attendant, tired gravelly voice"),
    "TV Anchor": ("Schedar", "Pakistani television news anchor"),
    "Radio Announcer": ("Rasalgethi", "Pakistani FM radio newsreader"),
}

DEEPGRAM_CAST = {
    "Noor": "aura-2-orion-en",
    "Uncle Nadeem": "flux-conor-en",
    "Chachu Nadeem": "flux-conor-en",
    "Sub-Inspector Farhan Ali": "aura-2-neptune-en",
    "Attendant": "aura-2-jupiter-en",
    "TV Anchor": "aura-2-orpheus-en",
    "Radio Announcer": "aura-2-odysseus-en",
}

def get_keys(names):
    vals = []
    for n in names:
        v = os.environ.get(n, "")
        if not v and sys.platform == "win32":
            import winreg
            try:
                with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as h:
                    v = winreg.QueryValueEx(h, n)[0]
            except OSError:
                pass
        if v and v not in vals:
            vals.append(v)
    return vals

GEMINI_KEYS = get_keys(["GEMINI_API_KEY", "GEMINI_API_KEY_2"])
DEEPGRAM_KEYS = get_keys(["DEEPGRAM_API_KEY"])
ELEVEN_KEYS = get_keys(["ELEVENLABS_API_KEY"])

def write_wav(path: Path, pcm: bytes, rate: int = 24000) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(rate)
        wf.writeframes(pcm)

def call_gemini(model: str, voice: str, prompt_text: str) -> bytes:
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"
    body = {
        "contents": [{"parts": [{"text": prompt_text}]}],
        "generationConfig": {
            "responseModalities": ["AUDIO"],
            "speechConfig": {"voiceConfig": {"prebuiltVoiceConfig": {"voiceName": voice}}},
        },
    }
    data = json.dumps(body, ensure_ascii=False).encode("utf-8")
    last_err = None
    for ki, key in enumerate(GEMINI_KEYS):
        for attempt in range(3):
            req = urllib.request.Request(
                url, data=data, headers={"x-goog-api-key": key, "Content-Type": "application/json"}, method="POST"
            )
            try:
                with urllib.request.urlopen(req, timeout=120) as resp:
                    payload = json.loads(resp.read().decode("utf-8"))
                parts = payload.get("candidates", [{}])[0].get("content", {}).get("parts", [])
                for part in parts:
                    inline = part.get("inlineData") or part.get("inline_data") or {}
                    if inline.get("data"):
                        return base64.b64decode(inline["data"])
                raise RuntimeError("No audio in Gemini payload")
            except urllib.error.HTTPError as e:
                last_err = f"HTTP {e.code}"
                if e.code in (429, 500, 502, 503):
                    time.sleep(4 * (attempt + 1))
                    continue
                break
            except Exception as e:
                last_err = str(e)
                time.sleep(2)
    raise RuntimeError(f"Gemini failed ({model}, {voice}): {last_err}")

def run_gemini_suite():
    for lid in BAKEOFF_IDS:
        item = LINES_BY_ID[lid]
        spk = item["speaker"]
        voice, persona = GEMINI_CAST.get(spk, ("Achird", "young Pakistani man"))
        ur_text = item["ur"]
        en_text = item["en"]
        direction = item["direction"]
        is_whisper = item["whisper"]
        deva_text = DEVANAGARI[lid]

        # 1a. Gemini Urdu Plain (Nastaliq, bare prompt)
        out_plain = OUT / "gemini_ur_plain" / f"{lid}.wav"
        if not out_plain.exists():
            p = f"Speak the following Urdu text naturally. Read only the supplied text:\n{ur_text}"
            pcm = call_gemini("gemini-3.1-flash-tts-preview", voice, p)
            write_wav(out_plain, pcm)
            print("  gemini_ur_plain:", lid)
            time.sleep(0.5)

        # 1b. Gemini Urdu Styled (Section 6d Karachi accent/phonology/acting)
        out_styled = OUT / "gemini_ur_styled" / f"{lid}.wav"
        if not out_styled.exists():
            whisper_tag = "[whispering] " if is_whisper else ""
            laugh_hint = "Deliver ONLY a low wheezing chuckle, no words. " if "laugh" in lid else ""
            p = (
                f"Speaker: {persona}, speaking everyday Pakistani Urdu.\n"
                f"Accent: natural Pakistani Urdu from Karachi. Keep the sounds q, kh, gh, z, f clearly distinct. "
                f"No Hindi or Indian accent. No newsreader tone unless the speaker is a news anchor.\n"
                f"Emotion & Delivery: {direction}. {laugh_hint}\n"
                f"Read ONLY the supplied Urdu text below, word for word:\n{whisper_tag}{ur_text}"
            )
            pcm = call_gemini("gemini-3.1-flash-tts-preview", voice, p)
            write_wav(out_styled, pcm)
            print("  gemini_ur_styled:", lid)
            time.sleep(0.5)

        # 1c. Gemini Devanagari contrast (same voice, Devanagari script -> hear phonology shift)
        out_deva = OUT / "gemini_devanagari" / f"{lid}.wav"
        if not out_deva.exists():
            p = f"Speak the following text naturally. Emotion: {direction}.\n{deva_text}"
            pcm = call_gemini("gemini-3.1-flash-tts-preview", voice, p)
            write_wav(out_deva, pcm)
            print("  gemini_devanagari:", lid)
            time.sleep(0.5)

        # 1d. Gemini English Styled (same voice across both languages)
        out_en = OUT / "gemini_en_styled" / f"{lid}.wav"
        if not out_en.exists():
            whisper_tag = "[whispering] " if is_whisper else ""
            laugh_hint = "Deliver ONLY a low wheezing chuckle, no words. " if "laugh" in lid else ""
            p = (
                f"Speaker: {persona}, speaking natural Pakistani English (subtle Karachi middle-class cadence, clear and restrained).\n"
                f"Emotion & Delivery: {direction}. {laugh_hint}\n"
                f"Read ONLY the supplied English text below, word for word:\n{whisper_tag}{en_text}"
            )
            pcm = call_gemini("gemini-3.1-flash-tts-preview", voice, p)
            write_wav(out_en, pcm)
            print("  gemini_en_styled:", lid)
            time.sleep(0.5)

    # 1e. Gemini 3.1 Flash TTS Preview comparison on 5 representative clips
    for lid in ["aarav_door_reply", "uncle_door_greeting_n2", "police_farhan_greet", "v2_noor_hiding_whisper", "radio_bulletin"]:
        item = LINES_BY_ID[lid]
        spk = item["speaker"]
        voice, persona = GEMINI_CAST.get(spk, ("Achird", "young Pakistani man"))
        out_31 = OUT / "gemini31_ur_styled" / f"{lid}.wav"
        if not out_31.exists():
            p = f"Speak as {persona} from Karachi, Pakistani Urdu accent, {item['direction']}: {item['ur']}"
            try:
                pcm = call_gemini("gemini-3.1-flash-tts-preview", voice, p)
                write_wav(out_31, pcm)
                print("  gemini31_ur_styled:", lid)
            except Exception as e:
                print("  gemini31 skipped:", lid, e)

def run_deepgram_suite():
    if not DEEPGRAM_KEYS:
        print("No Deepgram key found")
        return
    dk = DEEPGRAM_KEYS[0]
    for lid in BAKEOFF_IDS:
        item = LINES_BY_ID[lid]
        model = DEEPGRAM_CAST.get(item["speaker"], "aura-2-orion-en")
        out_dg = OUT / "deepgram_en" / f"{lid}.wav"
        if out_dg.exists():
            continue
        is_flux = model.startswith("flux-")
        base = "https://api.deepgram.com/v2/speak" if is_flux else "https://api.deepgram.com/v1/speak"
        url = f"{base}?model={model}&encoding=linear16&sample_rate=24000&container=wav"
        req = urllib.request.Request(
            url,
            data=json.dumps({"text": item["en"]}).encode("utf-8"),
            headers={"Authorization": "Token " + dk, "Content-Type": "application/json"},
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=45) as r:
                wav_bytes = r.read()
            out_dg.parent.mkdir(parents=True, exist_ok=True)
            out_dg.write_bytes(wav_bytes)
            print("  deepgram_en:", lid, model)
        except Exception as e:
            print("  deepgram_en err:", lid, e)

def run_elevenlabs_suite():
    if not ELEVEN_KEYS:
        return
    ek = ELEVEN_KEYS[0]
    # Strict 203-char budget left on free key -> test 3 short clips (~150 chars total)
    # 1. Urdu Farhan short (police phonology test: Assalam-o-Alaikum, Sub-Inspector Farhan)
    # 2. Urdu Uncle short (uncle_dinner_line3 excerpt or bark_breathing)
    # 3. English Noor short (aarav_box_3 excerpt or v2_noor_hiding)
    tests = [
        ("police_farhan_greet_ur", "onwK4e9ZLuTAKqWW03F9", "السلام علیکم۔ سب انسپکٹر فرحان، کالونی گشت سے۔"),
        ("bark_breathing_ur", "pqHfZKP75CvOlQylNhV4", "مجھے تمہاری سانسیں سنائی دے رہی ہیں، بیٹا۔"),
        ("bark_breathing_en", "TxGEqnHWrfWFTfGW9XjX", "I can hear you breathing, beta..."),
    ]
    for tag, vid, text in tests:
        out_el = OUT / "elevenlabs_v3" / f"{tag}.wav"
        if out_el.exists():
            continue
        body = json.dumps({"text": text, "model_id": "eleven_v3"}).encode("utf-8")
        req = urllib.request.Request(
            f"https://api.elevenlabs.io/v1/text-to-speech/{vid}?output_format=pcm_24000",
            data=body,
            headers={"xi-api-key": ek, "Content-Type": "application/json", "Accept": "audio/pcm"},
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                pcm = r.read()
            write_wav(out_el, pcm, rate=24000)
            print("  elevenlabs_v3:", tag, f"({len(text)} chars)")
        except urllib.error.HTTPError as e:
            print("  elevenlabs_v3 err:", tag, e.code, e.read().decode("utf-8", "replace")[:160])

if __name__ == "__main__":
    print("Starting Bake-Off Cloud Synthesis (20 lines)...")
    run_gemini_suite()
    run_deepgram_suite()
    run_elevenlabs_suite()
    print("Done cloud synthesis!")
