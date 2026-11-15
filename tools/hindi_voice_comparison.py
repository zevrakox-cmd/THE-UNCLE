"""Small staged Hindi comparison; no production publishing or time edits."""
import hashlib
import json
import os
import urllib.error
import urllib.request
from pathlib import Path

from revoice_v2 import ROOT, STAGE, REVIEW, finish, signal_metrics, write_json

TEXT = 'नूर, तुम आ गए। तुम बिल्कुल अपने अब्बू जैसे लगते हो। अंदर आओ। बैग दरवाज़े के पास रख दो।'
URDU_CAPTION = 'نور، تم آ گئے۔ تم بالکل اپنے ابو جیسے لگتے ہو۔ اندر آؤ۔ بیگ دروازے کے پاس رکھ دو۔'
FOLDER = STAGE / 'auditions/hindi_comparison_2026-11-15'
OUTPUT = REVIEW / 'samples/hi'

def save(label, raw, provider, model, voice):
    target = OUTPUT / (label + '.ogg')
    if target.exists() or (FOLDER / (label + '.json')).exists():
        raise RuntimeError('Refusing to overwrite an existing audition')
    stats = finish(raw, target, False)
    metrics = signal_metrics(target)
    write_json(FOLDER / (label + '.json'), {
        'provider': provider, 'model': model, 'voice': voice, 'spoken_hindi': TEXT,
        'proposed_urdu_script': URDU_CAPTION, 'original_wav': str(raw),
        'raw_sha256': hashlib.sha256(raw.read_bytes()).hexdigest(),
        'ogg_sha256': hashlib.sha256(target.read_bytes()).hexdigest(),
        'output': str(target.relative_to(ROOT)), 'lufs': stats['input_i'],
        'true_peak_dbtp': stats['input_tp'], 'signal_metrics': metrics,
        'asr_wer': 'NOT RUN; Hindi-specific transcription and validation required',
        'hard_gate_status': 'NOT PASSED — ASR, full QA and human listening pending',
    })
    print(label, 'saved; ASR and human review pending', flush=True)

def deepgram():
    FOLDER.mkdir(parents=True, exist_ok=True)
    # These are additional casting candidates, not claims of mature age.
    # Deepgram lists their gender but does not specify their apparent age.
    for voice in ('flux-arjun-hi', 'flux-rajesh-hi', 'flux-vikram-hi'):
        label = 'deepgram_' + voice
        raw = FOLDER / (label + '.wav')
        if raw.exists():
            print(label, 'already exists; skipped', flush=True)
            continue
        url = 'https://api.deepgram.com/v2/speak?model=' + voice + '&encoding=linear16&sample_rate=48000&container=wav'
        request = urllib.request.Request(url, data=json.dumps({'text': TEXT}, ensure_ascii=False).encode('utf8'),
            headers={'Authorization': 'Token ' + os.environ['DEEPGRAM_API_KEY'], 'Content-Type': 'application/json'})
        try:
            with urllib.request.urlopen(request, timeout=90) as response:
                data = response.read()
        except urllib.error.HTTPError as exc:
            print(label, 'HTTP', exc.code, flush=True)
            continue
        if not data.startswith(b'RIFF'):
            print(label, 'invalid WAV response', flush=True)
            continue
        raw.write_bytes(data)
        save(label, raw, 'Deepgram', 'Flux TTS', voice)

if __name__ == '__main__':
    deepgram()
