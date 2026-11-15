#!/usr/bin/env python3
"""Re-voice THE UNCLE with Gemini TTS, with real acting direction (approved by the developer, 2026-11-13).

The old takes stay untouched in TheUncle_Assets/voice_backup_<lang>/ (revert = run voice_pacing from them again).
New takes go to TheUncle_Assets/voice_gemini_<lang>/<stem>.wav (resumable: existing files are skipped).

    python tools/gemini_revoice.py --lang en            # every line the game plays (voice_final/en)
    python tools/gemini_revoice.py --lang ur
    python tools/gemini_revoice.py --barks              # Chacha's hunting voice (data/chacha_barks.json), both languages
    python tools/gemini_revoice.py --lang en --only uncle_tv_react
    python tools/gemini_revoice.py --lang ur --stems station_attendant_1   # new lines: no voice_final/<lang> file yet

Key: GEMINI_API_KEY from the environment (never written anywhere).
"""
import argparse, base64, csv, json, os, re, sys, time, urllib.error, urllib.request, wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
STAGE = ROOT.parent / "TheUncle_Assets"
# every TTS model this key can use (same prebuilt voices, so characters keep their identity); on a rate limit the
# script moves to the next one instead of waiting. Newest first; 2.5 Flash last (its free quota runs out first).
# Measured on one Urdu line (natural length ~7 s): 2.5 Flash ~7 s; 3.1 Flash 11.6 s; 3.8 Flash / 3.8 Lite 18-20 s (very
# slow, adds sighs and breaths, and READ the long director's note aloud) -> 3.x models get a one-line style prompt and
# every take is tightened (long pauses shortened, silent ends trimmed).
# The 3.8 models are left out: even with the short prompt they pad short lines and barks to 14-24 s with sighs and
# breaths (measured; a 2 s bark came back 17.7 s). Add them back here only with a duration check.
MODELS = ["gemini-2.5-flash-preview-tts", "gemini-3.1-flash-tts-preview", "gemini-2.5-pro-preview-tts"]
_model_i = 0
_key_i = 0
KEYS: list = []


def all_keys() -> list:
    """Every distinct Gemini key: this process's env, the user's saved env (registry; a key set after the terminal
    started), and GEMINI_API_KEY_2.. . Values are never printed."""
    found = []
    names = ["GEMINI_API_KEY"] + [f"GEMINI_API_KEY_{i}" for i in range(2, 10)]
    for n in names:
        v = os.environ.get(n, "")
        if v:
            found.append(v)
    try:
        import winreg
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as h:
            for n in names:
                try:
                    found.append(winreg.QueryValueEx(h, n)[0])
                except OSError:
                    pass
    except Exception:
        pass
    out = []
    for v in found:
        if v and v not in out:
            out.append(v)
    return out
MODEL = MODELS[0]


def api_url() -> str:
    return f"https://generativelanguage.googleapis.com/v1beta/models/{MODELS[_model_i]}:generateContent"
RATE = 24000

# voice + who they are (same voices as tools/gemini_tts.py so characters keep their identity)
CAST = {
    "Uncle Nadeem": ("Orus", "Chacha Nadeem, a Pakistani man in his late fifties. Heavy, warm, slow voice; a calm that feels wrong. "
                     "Real breaths between phrases, small hesitations, a faint smile in the voice. When he says something sinister "
                     "he drops almost to a whisper instead of getting louder."),
    "Arham": ("Achird", "Arham, a 24-year-old Pakistani man. Polite and tired, increasingly uneasy. Real breathing, hesitations, "
              "the voice tightening and going quiet when he is scared. Natural, never theatrical."),
    "Sub-Inspector Farhan Ali": ("Charon", "A Pakistani police sub-inspector on a night shift: tired, polite, careful; he suspects "
                                 "something and chooses his words. Natural breaths, a real person at a door."),
    "TV Anchor": ("Schedar", "A Pakistani TV news anchor: crisp broadcast delivery, restrained urgency."),
    "Newsreader": ("Rasalgethi", "A Pakistani AM radio newsreader: formal, measured, a little flat."),
    "Attendant": ("Algenib", "An old Pakistani petrol-pump attendant in his sixties on a night shift: gravelly, tired, kind, "
                  "unhurried; he goes quiet and uneasy when Nadeem's name comes up."),
}
DEFAULT = ("Achird", "A natural, restrained Pakistani voice.")
# one-line personas for the 3.x models (a long note gets read aloud by them)
SHORT = {"Uncle Nadeem": "an older Pakistani man, slow, warm and quietly unsettling",
         "Arham": "a tired, uneasy young Pakistani man",
         "Sub-Inspector Farhan Ali": "a tired, careful Pakistani police officer",
         "Attendant": "an old, tired, kind Pakistani petrol-pump attendant on a night shift"}

# line-level acting, by stem keyword (first match wins)
MOODS = [
    # petrol-station opening (before the generic keywords below: "station" lines must not hit them)
    (("station_attendant_2",), "a hesitant pause before the name, then quieter and uneasy"),
    (("station_attendant_4",), "lower voice, almost confiding, uneasy; a heavy pause before the second sentence, then a plain warning"),
    (("station_attendant",), "tired and kind, an ordinary night shift, unhurried"),
    (("station_after",), "puzzled and uneasy, half to himself"),
    (("station_phone",), "fond and a little weary, half to himself"),
    (("station_reply", "station_fill"), "tired from the long drive, plain and polite"),
    (("captive", "wake_captive"), "dazed and terrified, voice shaking, quiet so nobody hears"),
    (("escape", "run", "gate"), "breathless and desperate, urgent whisper-shouting"),
    (("startle", "scream", "hallway_startle"), "startled, a sharp breath first, then nervous laughter in the voice"),
    (("blood", "trail", "body", "box"), "horrified, barely above a whisper, swallowing"),
    (("catch", "abduct"), "a close, slow, tender whisper that is deeply menacing"),
    (("hungry", "fridge", "kitchen"), "sleepy, ordinary, a little bored"),
    (("door_greeting", "dinner"), "welcoming and warm on the surface, unhurried"),
    (("tv_react", "missing", "bedtime"), "matter-of-fact and soft, with a pause before the darkest words"),
]


def mood_for(stem: str) -> str:
    s = stem.lower()
    for keys, mood in MOODS:
        if any(k in s for k in keys):
            return mood
    return ""


def base_stem(stem: str) -> str:
    return re.sub(r"_(v\d+|n\d+)$", "", stem)


def load_lines():
    en, spk = {}, {}
    for r in csv.DictReader(open(ROOT / "docs/VOICE_LINES_FINAL.csv", encoding="utf-8")):
        en[r["stem"]] = r["english"]
        spk[r["stem"]] = r["speaker"]
    ur = json.load(open(ROOT / "data/i18n_ur.json", encoding="utf-8"))["dialogue"]
    return en, ur, spk


def prompt(speaker: str, lang: str, mood: str) -> str:
    who = CAST.get(speaker, DEFAULT)[1]
    lang_note = ("Speak natural Pakistani Urdu exactly as written in Urdu script, with Pakistani pronunciation; do not translate, "
                 "add words or switch to Hindi." if lang == "ur" else
                 "Speak English with a natural Pakistani accent, exactly the text given; add nothing.")
    act = f" Delivery for this line: {mood}." if mood else ""
    return (f"You are voice-acting a scene in a slow-burn horror game. {who}{act} {lang_note} "
            "Sound like a real person recorded in a quiet room, not an announcer: uneven pace, natural pauses at the "
            "punctuation, audible breath where a person would breathe.")


def synth(text: str, speaker: str, lang: str, mood: str, key: str) -> bytes:
    voice = CAST.get(speaker, DEFAULT)[0]
    if MODELS[_model_i].startswith("gemini-2.5"):
        said = prompt(speaker, lang, mood) + "\n\nText to speak:\n" + text
    else:
        tongue = "natural Pakistani Urdu" if lang == "ur" else "English with a natural Pakistani accent"
        said = f"Say in {tongue}, as {SHORT.get(speaker, 'a Pakistani man')}" + (f", {mood}" if mood else "") + \
               f". Speak only these words, then stop: {text}"
    body = {"contents": [{"parts": [{"text": said}]}],
            "generationConfig": {"responseModalities": ["AUDIO"],
                                 "speechConfig": {"voiceConfig": {"prebuiltVoiceConfig": {"voiceName": voice}}}}}
    req = urllib.request.Request(api_url(), data=json.dumps(body, ensure_ascii=False).encode("utf-8"),
                                 headers={"x-goog-api-key": key, "Content-Type": "application/json"}, method="POST")
    with urllib.request.urlopen(req, timeout=180) as r:
        payload = json.loads(r.read().decode("utf-8"))
    for part in payload.get("candidates", [{}])[0].get("content", {}).get("parts", []):
        inline = part.get("inlineData") or part.get("inline_data") or {}
        if inline.get("data"):
            data = base64.b64decode(inline["data"])
            if data[:4] == b"RIFF":   # the 3.8 models send a whole WAV file, the others raw 24 kHz PCM
                import io
                w = wave.open(io.BytesIO(data))
                data = w.readframes(w.getnframes())
            return tighten(data)
    raise RuntimeError("no audio in response")


def tighten(pcm: bytes) -> bytes:
    """Silent stretches (20 ms frames under -40 dBFS) longer than 0.55 s are cut to 0.4 s; the ends keep 0.12 s."""
    import array, math
    a = array.array("h", pcm)
    fr = RATE // 50
    n = len(a) // fr
    if n < 5:
        return pcm
    quiet = []
    for i in range(n):
        seg = a[i * fr:(i + 1) * fr]
        quiet.append(math.sqrt(sum(v * v for v in seg) / fr) < 327.0)   # -40 dBFS
    keep = [True] * n
    i = 0
    while i < n:
        if not quiet[i]:
            i += 1
            continue
        j = i
        while j < n and quiet[j]:
            j += 1
        if i == 0:
            drop = range(i, max(i, j - 6))           # 0.12 s of room before the first word
        elif j == n:
            drop = range(min(j, i + 6), j)           # and after the last
        elif j - i > 27:
            drop = range(i + 10, j - 10)             # a > 0.55 s pause mid-line -> 0.4 s
        else:
            drop = range(0)
        for k in drop:
            keep[k] = False
        i = j
    out = array.array("h")
    for k in range(n):
        if keep[k]:
            out.extend(a[k * fr:(k + 1) * fr])
    out.extend(a[n * fr:])
    return out.tobytes()


def write_wav(path: Path, pcm: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(pcm)


def run(jobs, key):
    global _model_i, _key_i
    ok = fail = skip = 0
    streak = 0   # consecutive rate-limit failures: the free tier's daily quota is gone -> stop, rerun later (resumable)
    for out, text, speaker, lang, mood in jobs:
        if streak >= 3:
            print("STOP: rate limit keeps refusing (daily quota?). Run again later; finished files are kept.", flush=True)
            break
        if out.exists():
            skip += 1
            continue
        for attempt in range(30):   # key and model switches use attempts too
            try:
                pcm = synth(text, speaker, lang, mood, KEYS[_key_i])
                if len(pcm) < RATE // 5:
                    raise RuntimeError("too short")
                write_wav(out, pcm)
                ok += 1
                streak = 0
                print(f"OK   {lang} {out.stem} ({len(pcm) / 2 / RATE:.1f}s) [{MODELS[_model_i]}]", flush=True)
                break
            except urllib.error.HTTPError as e:
                if e.code in (429, 404, 403) and _key_i < len(KEYS) - 1:
                    _key_i += 1     # same model on the next key first (keeps the voices consistent)
                    print(f"HTTP {e.code} {out.stem}: key {_key_i + 1}/{len(KEYS)} on {MODELS[_model_i]}", flush=True)
                    continue
                if e.code in (429, 404, 403) and _model_i < len(MODELS) - 1:
                    _model_i += 1   # every key is spent on this model: next model, back to the first key
                    _key_i = 0
                    print(f"HTTP {e.code} {out.stem}: switching to {MODELS[_model_i]}", flush=True)
                    continue
                wait = 30 * (attempt + 1) if e.code in (429, 500, 503) else 0
                print(f"HTTP {e.code} {out.stem}: retry in {wait}s" if wait else f"FAIL {out.stem}: HTTP {e.code}", flush=True)
                if not wait:
                    fail += 1
                    break
                time.sleep(wait)
            except Exception as e:  # network hiccups, empty audio
                print(f"ERR  {out.stem}: {e}", flush=True)
                time.sleep(5)
        else:
            fail += 1
            streak += 1
        time.sleep(22.0)   # free tier: ~3 requests a minute
    print(f"done: {ok} generated, {skip} skipped, {fail} failed")
    return fail


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--lang", choices=("en", "ur"))
    ap.add_argument("--only")
    ap.add_argument("--barks", action="store_true")
    ap.add_argument("--stems", help="comma list of stems to voice even without a voice_final/<lang> file yet")
    a = ap.parse_args()
    KEYS.extend(all_keys())
    print(f"{len(KEYS)} Gemini key(s)")
    key = KEYS[0] if KEYS else ""
    if not key:
        sys.exit("GEMINI_API_KEY is not set")
    jobs = []
    if a.barks:
        barks = json.load(open(ROOT / "data/chacha_barks.json", encoding="utf-8"))
        for stem, b in barks.items():
            if stem.startswith("_"):
                continue
            for lang in ("en", "ur"):
                jobs.append((STAGE / f"voice_gemini_{lang}" / "barks" / f"{stem}.wav", b[lang], "Uncle Nadeem", lang, b["mood"]))
    else:
        if not a.lang:
            sys.exit("--lang en|ur (or --barks)")
        en, ur, spk = load_lines()
        only = set(a.only.split(",")) if a.only else None
        stems = [f.stem for f in sorted((ROOT / "assets/audio/voice_final" / a.lang).glob("*.ogg"))]
        if a.stems:
            stems = a.stems.split(",")
        for stem in stems:
            if only and stem not in only:
                continue
            speaker = spk.get(stem) or next((v for k, v in spk.items() if base_stem(k) == base_stem(stem)), "")
            if a.lang == "en":
                text = en.get(stem) or next((v for k, v in en.items() if base_stem(k) == base_stem(stem)), "")
            else:
                text = ur.get(stem) or ur.get(base_stem(stem)) or next((v for k, v in ur.items() if base_stem(k) == base_stem(stem)), "")
            if not text:
                print(f"SKIP {stem}: no text")
                continue
            jobs.append((STAGE / f"voice_gemini_{a.lang}" / f"{stem}.wav", text, speaker, a.lang, mood_for(stem)))
    print(f"{', '.join(MODELS)}: {len(jobs)} job(s)")
    sys.exit(1 if run(jobs, key) else 0)


if __name__ == "__main__":
    main()
