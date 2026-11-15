"""Generate three staged English auditions; never publish game assets."""
import json
import os
import time
import urllib.error
import urllib.request
from pathlib import Path

from revoice_v2 import ROOT, STAGE, REVIEW, assess, asr, digest, finish, write_json

TAKES = [
    ('noor_porch', 'aarav_door_reply', 'Noor', 'aura-2-apollo-en',
     "Sorry I'm late, Chachu. All these streets look alike at night. I had trouble finding the house."),
    ('chachu_welcome', 'uncle_door_greeting_n2', 'Chachu Nadeem', 'aura-2-draco-en',
     'Noor. You made it. You look so much like your father. Come in. Leave your bag by the door.'),
    ('chachu_capture', 'uncle_catch_whisper', 'Chachu Nadeem', 'aura-2-draco-en',
     "There you are, beta. Where were you going? This is your family's house. Stay."),
]

def main():
    folder = STAGE / 'auditions/deepgram_revised_2026-11-15'
    out = REVIEW / 'samples/en'
    folder.mkdir(parents=True, exist_ok=True)
    for label, stem, speaker, voice, text in TAKES:
        raw = folder / (label + '.wav')
        target = out / ('deepgram_revised_' + label + '.ogg')
        metadata = folder / (label + '.json')
        if raw.exists() or target.exists() or metadata.exists():
            print(label, 'already exists: skipped to avoid overwrite', flush=True)
            continue
        body = {'text': text}
        request = urllib.request.Request(
            'https://api.deepgram.com/v1/speak?model=' + voice + '&encoding=linear16&sample_rate=48000&container=wav',
            data=json.dumps(body).encode(),
            headers={'Authorization': 'Token ' + os.environ['DEEPGRAM_API_KEY'], 'Content-Type': 'application/json'})
        try:
            with urllib.request.urlopen(request, timeout=90) as response:
                audio = response.read()
        except urllib.error.HTTPError as exc:
            print(label, 'generation failed HTTP', exc.code, flush=True)
            continue
        if not audio.startswith(b'RIFF'):
            print(label, 'generation failed: no WAV returned', flush=True)
            continue
        raw.write_bytes(audio)
        stats = finish(raw, target, whisper=False)
        row = dict(label=label, stem=stem, speaker=speaker, lang='en', text=text,
                   direction='ordinary close speech' if label == 'chachu_capture' else 'natural conversation')
        try:
            qa = assess(row, target, stats, asr(target, 'en'))
        except Exception as exc:
            qa = {'failures': ['ASR or QA did not complete: ' + type(exc).__name__]}
        write_json(metadata, dict(**row, engine='Deepgram Aura-2', voice=voice,
                   request=body, output=str(target.relative_to(ROOT)), sha256=digest(target),
                   raw=str(raw), raw_sha256=digest(raw), qa=qa,
                   human_listening='pending; not approved for production'))
        print(label, 'voice', voice, 'QA failures', qa.get('failures'), flush=True)

if __name__ == '__main__':
    main()
