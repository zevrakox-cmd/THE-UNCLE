import json
import os
import urllib.error
import urllib.request
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def get_key(name: str) -> str:
    k = os.environ.get(name, "")
    if not k and sys.platform == "win32":
        import winreg
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as h:
                k = winreg.QueryValueEx(h, name)[0]
        except OSError:
            pass
    return k

print("=== 1. GEMINI ===")
gk = get_key("GEMINI_API_KEY") or get_key("GEMINI_API_KEY_2")
print("GEMINI key present:", bool(gk))
if gk:
    try:
        req = urllib.request.Request(
            "https://generativelanguage.googleapis.com/v1beta/models?pageSize=100",
            headers={"x-goog-api-key": gk},
        )
        with urllib.request.urlopen(req, timeout=20) as r:
            models = json.loads(r.read().decode("utf-8")).get("models", [])
            tts_models = [m["name"] for m in models if "tts" in m["name"].lower() or "audio" in m["name"].lower() or "2.5" in m["name"].lower()]
            print("Gemini relevant models:", tts_models[:20])
    except Exception as e:
        print("Gemini list error:", type(e).__name__, e)

print("\n=== 2. ELEVENLABS ===")
ek = get_key("ELEVENLABS_API_KEY")
print("ELEVENLABS key present:", bool(ek))
if ek:
    try:
        req = urllib.request.Request("https://api.elevenlabs.io/v1/user/subscription", headers={"xi-api-key": ek})
        with urllib.request.urlopen(req, timeout=20) as r:
            sub = json.loads(r.read().decode("utf-8"))
            print(f"Tier: {sub.get('tier')}, Char used/limit: {sub.get('character_count')}/{sub.get('character_limit')}")
    except Exception as e:
        print("ElevenLabs sub error:", type(e).__name__, e)
    try:
        req = urllib.request.Request("https://api.elevenlabs.io/v1/models", headers={"xi-api-key": ek})
        with urllib.request.urlopen(req, timeout=20) as r:
            mods = json.loads(r.read().decode("utf-8"))
            for m in mods:
                if m.get("can_do_text_to_speech"):
                    langs = [l.get("language_id") for l in m.get("languages", [])]
                    print(f"  Model: {m.get('model_id')} | ur={'ur' in langs} | hi={'hi' in langs} | en={'en' in langs}")
    except Exception as e:
        print("ElevenLabs models error:", type(e).__name__, e)

print("\n=== 3. DEEPGRAM ===")
dk = get_key("DEEPGRAM_API_KEY")
print("DEEPGRAM key present:", bool(dk))
if dk:
    for test_model in ["aura-2-draco-en", "aura-2-orion-en", "flux-general-en", "flux-conor-en", "flux-rajesh-hi", "flux-general-ur", "flux-raza-ur", "flux-bilal-ur"]:
        url = f"https://api.deepgram.com/v1/speak?model={test_model}&encoding=linear16&sample_rate=24000&container=wav"
        req = urllib.request.Request(url, data=json.dumps({"text": "Hello"}).encode("utf-8"),
                                     headers={"Authorization": "Token " + dk, "Content-Type": "application/json"}, method="POST")
        try:
            with urllib.request.urlopen(req, timeout=15) as r:
                print(f"  Deepgram {test_model}: OK ({len(r.read())} bytes)")
        except urllib.error.HTTPError as e:
            body = e.read().decode("utf-8", errors="replace")[:140]
            print(f"  Deepgram {test_model}: HTTP {e.code} -> {body}")
        except Exception as e:
            print(f"  Deepgram {test_model}: {type(e).__name__} {e}")
