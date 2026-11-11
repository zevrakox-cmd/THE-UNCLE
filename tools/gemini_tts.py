#!/usr/bin/env python3
"""Generate THE UNCLE dialogue with Google's Gemini TTS API.

Reads GEMINI_API_KEY from the environment, uses openrouter_tts.extract_lines() for the
English source dialogue, and writes 24 kHz mono PCM WAV. Existing game voice files are
never replaced unless --replace-existing is supplied; replaced files are first backed
up under evidence/gemini_tts_backup/.

Examples:
  python tools/gemini_tts.py --samples --lang en
  python tools/gemini_tts.py --samples --lang ur
  python tools/gemini_tts.py --only uncle_door_greeting --lang en
  python tools/gemini_tts.py --only uncle_door_greeting --lang ur --replace-existing
"""

import argparse
import base64
from datetime import date, datetime
import hashlib
import json
import os
import shutil
import sys
import time
import urllib.error
import urllib.request
import wave
from pathlib import Path

from openrouter_tts import extract_lines

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "audio" / "voice_or"
SAMPLE_OUT = ROOT / "evidence" / "gemini_tts_samples"
BACKUP = ROOT / "evidence" / "gemini_tts_backup"
LICENSES = ROOT / "docs" / "ASSET_LICENSES.md"
MODEL = "gemini-2.5-flash-preview-tts"
API_URL = f"https://generativelanguage.googleapis.com/v1beta/models/{MODEL}:generateContent"
RATE = 24000

# Reuse one voice per character across English and Urdu. Style stays in the prompt so
# language changes do not silently change the character's identity.
VOICES = {
    "Uncle Nadeem": ("Orus", "Older Pakistani man; warm, patient and fatherly, unhurried and low, with an unsettlingly calm undertone. Never threatening or cruel."),
    "Arham": ("Achird", "Young Pakistani man in his twenties; tired, restrained and conversational, with slight wariness. Do not sound theatrical."),
    "Sub-Inspector Farhan Ali": ("Charon", "Pakistani male police officer; professional, measured and clear, firm without shouting."),
    "TV Anchor": ("Schedar", "Pakistani television news anchor; neutral, crisp broadcast diction and restrained urgency."),
    "Newsreader": ("Rasalgethi", "Pakistani radio newsreader; formal, measured broadcast diction, slightly narrow AM-radio character."),
    "Recorded Tape": ("Enceladus", "Frightened adult voice on an old recording; hushed, breathy and urgent."),
}
DEFAULT_VOICE = ("Achird", "Natural, restrained Pakistani English delivery.")

EN_SAMPLE_STEMS = (
    "uncle_door_greeting_n2",  # Chacha Nadeem
    "aarav_door_reply",        # Arham
    "police_farhan_greet",     # Sub-Inspector Farhan Ali
    "tv_news_bulletin_n2",     # TV anchor
    "radio_bulletin",          # Radio newsreader
)
UR_SAMPLE_STEMS = (
    "uncle_door_greeting_n2",
    "aarav_door_reply",
    "tv_news_bulletin_n2",
)


def load_urdu_lines() -> dict[str, str]:
    path = ROOT / "data" / "i18n_ur.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    return data.get("dialogue", {})


def prompt_for(speaker: str, language: str) -> str:
    _voice, direction = VOICES.get(speaker, DEFAULT_VOICE)
    if language == "ur":
        language_note = (
            "Speak fluent, natural Pakistani Urdu (ur-PK) in Urdu script, with Pakistani pronunciation. "
            "Read only the supplied Urdu text exactly; do not translate, paraphrase, add words, or switch to Hindi."
        )
    else:
        language_note = (
            "Speak clear English with a natural Pakistani accent. Read only the supplied text exactly; "
            "do not add words, introductions, or commentary."
        )
    return f"{direction} {language_note} This is restrained psychological horror; avoid melodrama."


def synth(text: str, speaker: str, language: str, key: str) -> bytes:
    voice, _direction = VOICES.get(speaker, DEFAULT_VOICE)
    body = {
        "contents": [{"parts": [{"text": f"{prompt_for(speaker, language)}\n\nText to speak:\n{text}"}]}],
        "generationConfig": {
            "responseModalities": ["AUDIO"],
            "speechConfig": {
                "voiceConfig": {"prebuiltVoiceConfig": {"voiceName": voice}}
            },
        },
    }
    req = urllib.request.Request(
        API_URL,
        data=json.dumps(body, ensure_ascii=False).encode("utf-8"),
        headers={"x-goog-api-key": key, "Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=180) as response:
        payload = json.loads(response.read().decode("utf-8"))
    parts = payload.get("candidates", [{}])[0].get("content", {}).get("parts", [])
    for part in parts:
        inline = part.get("inlineData") or part.get("inline_data") or {}
        if inline.get("data"):
            return base64.b64decode(inline["data"])
    candidate_summaries = []
    for candidate in payload.get("candidates", []):
        content = candidate.get("content") or {}
        candidate_summaries.append({
            "finishReason": candidate.get("finishReason", candidate.get("finish_reason")),
            "parts": [sorted(part.keys()) for part in content.get("parts", [])],
        })
    prompt_feedback = payload.get("promptFeedback", payload.get("prompt_feedback", {}))
    raise RuntimeError("Gemini returned no audio data; " + json.dumps({
        "topLevelKeys": sorted(payload.keys()),
        "candidates": candidate_summaries,
        "promptFeedback": prompt_feedback,
    }, ensure_ascii=False))


def write_wav(path: Path, pcm: bytes) -> None:
    if len(pcm) < RATE // 5:
        raise RuntimeError("audio response is too short")
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(RATE)
        wav.writeframes(pcm)


def record_production_license(path: Path, stem: str, speaker: str, language: str) -> None:
    """Append the service/model/terms record, preserving a dated pre-edit copy."""
    content = LICENSES.read_text(encoding="utf-8") if LICENSES.exists() else ""
    asset_ref = path.relative_to(ROOT).as_posix()
    if asset_ref in content:
        return
    BACKUP.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now().strftime("%Y%m%d_%H%M%S_%f")
    backup_path = BACKUP / f"ASSET_LICENSES_{stamp}.md"
    if LICENSES.exists():
        shutil.copy2(LICENSES, backup_path)
        original_hash = hashlib.sha256(LICENSES.read_bytes()).hexdigest()
        backup_hash = hashlib.sha256(backup_path.read_bytes()).hexdigest()
        if original_hash != backup_hash:
            raise RuntimeError("licence-ledger backup hash mismatch; refusing to append")
    else:
        original_hash = backup_hash = "new file"
    with (BACKUP / f"ASSET_LICENSES_{stamp}.sha256.txt").open("w", encoding="utf-8") as manifest:
        manifest.write(f"original_sha256={original_hash}\nbackup_sha256={backup_hash}\nbackup={backup_path}\n")

    if "## Gemini TTS generated voices" not in content:
        section = (
            "\n\n## Gemini TTS generated voices\n\n"
            "| Asset | Source / model | Voice / language | Date generated | Terms / release status |\n"
            "|---|---|---|---|---|\n"
        )
        with LICENSES.open("a", encoding="utf-8") as ledger:
            ledger.write(section)
    voice, _direction = VOICES.get(speaker, DEFAULT_VOICE)
    row = (
        f"| `{asset_ref}` | Google Gemini API `{MODEL}`; "
        f"[TTS docs](https://ai.google.dev/gemini-api/docs/generate-content/speech-generation) | "
        f"{voice}; {language}; {speaker} | {date.today().isoformat()} | "
        "Google does not claim ownership of generated output; terms govern and developer must verify current account, "
        "audience and commercial-distribution fit before release — REVIEW REQUIRED |\n"
    )
    with LICENSES.open("a", encoding="utf-8") as ledger:
        ledger.write(row)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lang", choices=("en", "ur"), default="en", help="voice language")
    parser.add_argument("--only", help="one or more comma-separated dialogue stems")
    parser.add_argument("--samples", action="store_true", help="generate the curated listening sample set")
    parser.add_argument("--output-dir", type=Path, help="custom output folder; defaults to voice_or/")
    parser.add_argument("--replace-existing", action="store_true", help="back up then replace matching WAVs")
    parser.add_argument("--approved", action="store_true", help="developer approved production voice files for the game")
    parser.add_argument("--dry", action="store_true", help="list selected stems without calling Gemini")
    args = parser.parse_args()

    lines = extract_lines()
    if args.lang == "ur":
        translations = load_urdu_lines()
        lines = {
            stem: (speaker, translations.get(stem, text))
            for stem, (speaker, text) in lines.items()
            if stem in translations
        }

    if args.samples:
        stems = UR_SAMPLE_STEMS if args.lang == "ur" else EN_SAMPLE_STEMS
        if args.only:
            requested = [stem.strip() for stem in args.only.split(",") if stem.strip()]
            unknown = [stem for stem in requested if stem not in stems]
            if unknown:
                sys.exit("not in this language's sample set: " + ", ".join(unknown))
            stems = tuple(stem for stem in stems if stem in requested)
        lines = {stem: lines[stem] for stem in stems if stem in lines}
        if len(lines) != len(stems):
            missing = sorted(set(stems) - set(lines))
            sys.exit("sample stems missing from source/translation: " + ", ".join(missing))
        out_dir = SAMPLE_OUT / args.lang
    else:
        if args.only:
            requested = [stem.strip() for stem in args.only.split(",") if stem.strip()]
            missing = [stem for stem in requested if stem not in lines]
            if missing:
                sys.exit("unknown/untranslated stem(s): " + ", ".join(missing))
            lines = {stem: lines[stem] for stem in requested}
        out_dir = args.output_dir or OUT

    if args.dry:
        for stem, (speaker, _text) in lines.items():
            voice, _direction = VOICES.get(speaker, DEFAULT_VOICE)
            print(f"{stem}\t{speaker}\t{voice}\t{args.lang}")
        return 0

    if not args.samples and not args.approved:
        sys.exit("production output is disabled until the developer approves the voice samples; use --samples for previews")

    key = os.environ.get("GEMINI_API_KEY")
    if not key:
        sys.exit("GEMINI_API_KEY is not set in this process")

    print(f"Gemini TTS model {MODEL}; {len(lines)} {args.lang} line(s); output: {out_dir}")
    ok = skipped = failed = 0
    for stem, (speaker, text) in lines.items():
        destination = out_dir / f"{stem}.wav"
        if destination.exists():
            if not args.replace_existing:
                print(f"SKIP {stem}: file already exists; use a fresh sample folder or --replace-existing")
                skipped += 1
                continue
            backup = BACKUP / args.lang / f"{stem}.wav"
            backup.parent.mkdir(parents=True, exist_ok=True)
            if not backup.exists():
                shutil.copy2(destination, backup)
        try:
            for attempt in range(2):
                try:
                    pcm = synth(text, speaker, args.lang, key)
                    break
                except RuntimeError as error:
                    if "Gemini returned no audio data" not in str(error) or attempt > 0:
                        raise
                    print(f"RETRY {stem}: Gemini returned no audio part; retrying once in 2s")
                    time.sleep(2.0)
                except urllib.error.HTTPError as error:
                    if error.code != 429 or attempt > 0:
                        raise
                    retry_after = error.headers.get("Retry-After", "60") if error.headers else "60"
                    try:
                        delay = min(max(float(retry_after), 1.0), 120.0)
                    except ValueError:
                        delay = 60.0
                    print(f"WAIT {stem}: Gemini quota response; retrying once in {delay:g}s")
                    time.sleep(delay)
            write_wav(destination, pcm)
            if not args.samples:
                record_production_license(destination, stem, speaker, args.lang)
            print(f"OK   {stem:<28} {speaker:<26} {len(pcm) / (RATE * 2):.1f}s")
            ok += 1
        except (urllib.error.HTTPError, urllib.error.URLError, RuntimeError, ValueError, KeyError) as error:
            if isinstance(error, urllib.error.HTTPError):
                # Do not print request headers or environment values.
                detail = error.read().decode("utf-8", "replace")[:240]
            else:
                detail = str(error)
            print(f"FAIL {stem}: {detail}")
            failed += 1
            if isinstance(error, urllib.error.HTTPError) and error.code in (401, 403, 429):
                break
        time.sleep(0.25)

    print(f"done: {ok} generated, {skipped} skipped, {failed} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
