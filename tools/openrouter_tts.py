#!/usr/bin/env python3
"""Generate THE UNCLE dialogue with OpenRouter's audio-output models (openai/gpt-audio-mini by default).

OpenRouter has no dedicated free TTS endpoint; audio comes from chat-completions with modalities=["text","audio"]
(streamed PCM16, 24 kHz). The API key is read from the OPENROUTER_API_KEY environment variable and is never written
to disk. Output goes to assets/audio/voice_or/<same file name as the original>.wav; the story director prefers a
voice_or/ file when one exists and falls back to the original voice/ file otherwise.

  OPENROUTER_API_KEY=sk-or-... python tools/openrouter_tts.py            # all lines in story_quest_director.gd
  OPENROUTER_API_KEY=sk-or-... python tools/openrouter_tts.py --only uncle_dinner_line1
"""
import argparse, base64, json, os, re, struct, sys, time, urllib.request, urllib.error, wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRCS = [os.path.join(ROOT, "scripts", "systems", "story_quest_director.gd"), os.path.join(ROOT, "scripts", "systems", "captive_chapter.gd")]
OUT = os.path.join(ROOT, "assets", "audio", "voice_or")
MODEL = "openai/gpt-audio-mini"

VOICES = {   # speaker -> (voice, delivery direction)
    "Uncle Nadeem": ("onyx", "an older South Asian man, warm and fatherly on the surface with a faint unsettling calm underneath; unhurried, soft, low"),
    "Arham": ("echo", "a tired young man in his twenties, natural and conversational, slightly wary"),
    "Sub-Inspector Farhan Ali": ("ash", "a calm, professional middle-aged police officer, clear and firm"),
    "TV Anchor": ("sage", "a neutral television news anchor, crisp broadcast delivery"),
    "Newsreader": ("sage", "a Pakistani radio newsreader on an evening bulletin, measured and formal, slightly hurried, AM-radio broadcast tone"),
    "Recorded Tape": ("fable", "a frightened whispering voice on an old cassette recording, trembling, urgent, hushed"),
}
DEFAULT = ("alloy", "natural, cinematic")


def extract_lines():
    src = chr(10).join(open(p, encoding="utf-8").read() for p in SRCS if os.path.exists(p))
    pat = re.compile(r'(?:_say|_play_voice_line)\(\s*"res://assets/audio/voice/([A-Za-z0-9_]+)\.wav"\s*,\s*"([^"]+)"\s*,\s*"((?:[^"\\]|\\.)*)"')
    lines = {}
    for m in pat.finditer(src):
        name, speaker, text = m.group(1), m.group(2), m.group(3).replace('\\"', '"')
        lines.setdefault(name, (speaker, text))
    # lines that live outside the story director (the intro car radio)
    lines.setdefault("radio_bulletin", ("Newsreader", "...Police continue searching for two residents who went missing near Gulshan Enclave earlier this week. Residents are advised to avoid isolated roads after dark."))
    return lines


def synth(text, speaker, key):
    voice, direction = VOICES.get(speaker, DEFAULT)
    body = {
        "model": MODEL,
        "modalities": ["text", "audio"],
        "audio": {"voice": voice, "format": "pcm16"},
        "stream": True,
        "messages": [
            {"role": "system", "content": "You are a voice-acting text-to-speech engine for a horror game. Speak ONLY the exact words the user sends, "
                                          "with no additions, no greeting, no commentary. Delivery: " + direction + "."},
            {"role": "user", "content": text},
        ],
    }
    req = urllib.request.Request("https://openrouter.ai/api/v1/chat/completions", data=json.dumps(body).encode(),
                                 headers={"Authorization": "Bearer " + key, "Content-Type": "application/json"})
    pcm = bytearray()
    with urllib.request.urlopen(req, timeout=120) as r:
        for raw in r:
            raw = raw.decode("utf-8", "ignore").strip()
            if not raw.startswith("data:") or raw.endswith("[DONE]"):
                continue
            try:
                ev = json.loads(raw[5:])
            except json.JSONDecodeError:
                continue
            for ch in ev.get("choices", []):
                a = (ch.get("delta") or {}).get("audio") or {}
                if a.get("data"):
                    pcm += base64.b64decode(a["data"])
            if "error" in ev:
                raise RuntimeError(ev["error"])
    return bytes(pcm)


def write_wav(path, pcm):
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(24000)
        w.writeframes(pcm)


def main():
    global MODEL
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", help="generate a single line by file stem")
    ap.add_argument("--force", action="store_true", help="regenerate existing files")
    ap.add_argument("--model", help="OpenRouter model id with audio output (default: %s)" % MODEL)
    args = ap.parse_args()
    if args.model:
        MODEL = args.model
    key = os.environ.get("OPENROUTER_API_KEY")
    if not key:
        sys.exit("set OPENROUTER_API_KEY")
    os.makedirs(OUT, exist_ok=True)
    lines = extract_lines()
    print("%d dialogue lines found" % len(lines))
    ok = fail = 0
    for name, (speaker, text) in lines.items():
        if args.only and name != args.only:
            continue
        path = os.path.join(OUT, name + ".wav")
        if os.path.exists(path) and not args.force:
            continue
        try:
            pcm = synth(text, speaker, key)
            if len(pcm) < 4800:
                raise RuntimeError("no audio returned")
            write_wav(path, pcm)
            print("OK   %-28s %-24s %.1fs" % (name, speaker, len(pcm) / 48000.0))
            ok += 1
        except (urllib.error.HTTPError, RuntimeError, urllib.error.URLError) as e:
            detail = e.read().decode("utf-8", "ignore")[:200] if isinstance(e, urllib.error.HTTPError) else str(e)
            print("FAIL %-28s %s" % (name, detail))
            fail += 1
            if isinstance(e, urllib.error.HTTPError) and e.code in (401, 402, 403):
                break
        time.sleep(0.4)
    print("done: %d generated, %d failed" % (ok, fail))


if __name__ == "__main__":
    main()
