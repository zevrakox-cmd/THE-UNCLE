"""Transcribe Hindi auditions and record diagnostic hard-gate measurements."""
import json
import os
import unicodedata
import urllib.request
from pathlib import Path

from revoice_v2 import ROOT, STAGE, wer, write_json

def words(text):
    # Retain Devanagari combining marks, which the older generic regex drops.
    out = []
    current = ''
    for char in unicodedata.normalize('NFC', text).casefold():
        if unicodedata.category(char)[0] in 'LNM':
            current += char
        elif current:
            out.append(current)
            current = ''
    if current:
        out.append(current)
    return out

def main():
    folder = STAGE / 'auditions/hindi_comparison_2026-11-15'
    for path in sorted(folder.glob('deepgram_flux-*.json')):
        record = json.loads(path.read_text(encoding='utf8'))
        if 'hindi_asr_qa' in record:
            continue
        audio = ROOT / record['output']
        request = urllib.request.Request(
            'https://api.deepgram.com/v1/listen?model=nova-3&language=hi&smart_format=false',
            data=audio.read_bytes(), headers={'Authorization': 'Token ' + os.environ['DEEPGRAM_API_KEY'], 'Content-Type': 'audio/ogg'})
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                result = json.load(response)
            transcript = result['results']['channels'][0]['alternatives'][0]['transcript']
        except Exception as exc:
            print(path.stem, 'ASR unavailable', type(exc).__name__, getattr(exc, 'code', ''), flush=True)
            continue
        reference, hypothesis = words(record['spoken_hindi']), words(transcript)
        error = wer(reference, hypothesis)
        m = record['signal_metrics']
        rate = len(reference) / max(.1, m['seconds'] - m['leading_silence'] - m['trailing_silence'])
        failures = []
        if error > .05: failures.append('WER > 5%')
        if not 2 <= rate <= 3.6: failures.append('speaking rate')
        if m['max_internal_silence'] > .9: failures.append('internal silence > 900ms')
        if abs(float(record['lufs']) + 18) > 1: failures.append('loudness')
        if float(record['true_peak_dbtp']) > -2: failures.append('true peak')
        if m['clipping_samples'] or abs(m['dc']) > .001: failures.append('clipping/DC')
        if m['repeated_audio_segments']: failures.append('possible repeated waveform')
        for width in (1, 2, 3):
            for i in range(len(hypothesis)-2*width+1):
                repeated = hypothesis[i:i+2*width]
                if repeated[:width] == repeated[width:] and not any(reference[j:j+2*width] == repeated for j in range(len(reference)-2*width+1)):
                    failures.append('possible repeated transcript phrase')
                    break
        record['hindi_asr_qa'] = {'engine': 'Deepgram Nova-3 Hindi; no hints',
            'transcript': transcript, 'reference_tokens': reference, 'transcript_tokens': hypothesis,
            'wer': error, 'words_per_second': rate, 'failures': sorted(set(failures)),
            'normalization': 'NFC, case, punctuation; retain combining marks, no synonym or word substitution',
            'limitations': 'ASR can be wrong. Native listening, boundary click and full human quality review pending.'}
        write_json(path, record)
        print(path.stem, 'WER', round(error, 3), 'rate', round(rate, 2), 'failures', sorted(set(failures)), flush=True)

if __name__ == '__main__':
    main()
