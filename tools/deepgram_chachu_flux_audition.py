"""Stage a pair of same-voice English Chachu auditions; no game publishing."""
import argparse
import json
import os
import urllib.error
import urllib.request

from revoice_v2 import ROOT, STAGE, REVIEW, assess, asr, digest, finish, write_json

LINES = (
    ('welcome', 'uncle_door_greeting_n2', 'Noor. You made it. You look so much like your father. Come in. Leave your bag by the door.'),
    ('capture', 'uncle_catch_whisper', "There you are, beta. Where were you going? This is your family's house. Stay."),
)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('voice', choices=['flux-cliff-en', 'flux-conor-en'])
    parser.add_argument('--speed', type=float, default=1.0, choices=[0.85, 0.9, 1.0])
    parser.add_argument('--expressivity', type=int, default=0, choices=[-1, 0, 1])
    parser.add_argument('--scene', choices=['welcome', 'capture'])
    args = parser.parse_args()
    folder = STAGE / 'auditions/deepgram_chachu_flux'
    folder.mkdir(parents=True, exist_ok=True)
    for scene, stem, text in LINES:
        if args.scene and scene != args.scene:
            continue
        suffix = '' if args.speed == 1.0 else '__speed_' + str(args.speed).replace('.', '_')
        if args.expressivity:
            suffix += '__expressivity_' + ('minus_1' if args.expressivity < 0 else 'plus_1')
        label = args.voice + '__' + scene + suffix
        raw = folder / (label + '.wav')
        meta = folder / (label + '.json')
        target = REVIEW / 'samples/en' / ('deepgram_' + label + '.ogg')
        if raw.exists() or meta.exists() or target.exists():
            print(label, 'exists; refusing overwrite', flush=True)
            continue
        body = {'text': text}
        url = 'https://api.deepgram.com/v2/speak?model=' + args.voice + '&encoding=linear16&sample_rate=48000&container=wav&speed=' + str(args.speed) + '&expressivity=' + str(args.expressivity)
        req = urllib.request.Request(url, data=json.dumps(body).encode(), headers={
            'Authorization': 'Token ' + os.environ['DEEPGRAM_API_KEY'], 'Content-Type': 'application/json'})
        try:
            with urllib.request.urlopen(req, timeout=90) as response:
                audio = response.read()
        except urllib.error.HTTPError as exc:
            print(label, 'HTTP', exc.code, flush=True)
            continue
        if not audio.startswith(b'RIFF'):
            print(label, 'invalid WAV response', flush=True)
            continue
        raw.write_bytes(audio)
        stats = finish(raw, target, whisper=False)
        row = {'label': label, 'stem': stem, 'speaker': 'Chachu Nadeem', 'lang': 'en',
               'text': text, 'direction': 'normal close speech'}
        try:
            qa = assess(row, target, stats, asr(target, 'en'))
        except Exception as exc:
            qa = {'failures': ['ASR or QA incomplete: ' + type(exc).__name__]}
        write_json(meta, dict(**row, engine='Deepgram Flux TTS', voice=args.voice,
                   request=body, native_speed=args.speed, expressivity=args.expressivity, original_wav=str(raw), raw_sha256=digest(raw),
                   output=str(target.relative_to(ROOT)), sha256=digest(target), qa=qa,
                   note='Native synthesis speed and expressivity; expressivity is not a pitch control. No post-generation time manipulation. Human listening pending.'))
        print(label, 'QA failures:', qa.get('failures'), flush=True)

if __name__ == '__main__':
    main()
