"""Build the local GPU pilot review, retaining every failed/provider audition.

No generation, uploads, game-file writes, or automatic performance acceptance.
Run with the private tts_local Python after zonos3_audition.py.
"""
import html
import json
import os
from pathlib import Path
import shutil

from revoice_v2 import BACKUP, ROOT, REVIEW, STAGE, cases, digest, write_json


def escape(value):
    return html.escape(str(value), quote=True)


def audio(path):
    relative = os.path.relpath(path, REVIEW).replace('\\', '/')
    return f'<audio controls preload="none" src="{escape(relative)}"></audio>'


def records():
    result = []
    for path in sorted((STAGE / 'auditions').rglob('*.json')):
        if path.name.endswith('.request.json'):
            continue
        row = json.loads(path.read_text(encoding='utf8'))
        if 'qa' not in row or 'engine' not in row:
            continue
        if row['engine'] == 'Urdu Matcha + Vocos':
            continue  # Spectral arrays were not PCM; these are invalid diagnostics.
        if digest(ROOT / row['file']) != row['sha256']:
            raise ValueError('Audition changed after QA: ' + row['file'])
        result.append(row)
    return result


def secondary(row):
    path = STAGE / 'secondary_asr' / (Path(row['file']).stem + '.json')
    return json.loads(path.read_text(encoding='utf8')) if path.exists() else None


def screening(row):
    path = STAGE / 'blind_listening' / (Path(row['file']).stem + '.json')
    return json.loads(path.read_text(encoding='utf8'))['review'] if path.exists() else None


def accent_hold(row):
    heard = str((screening(row) or {}).get('heard_accent', '')).lower()
    return row['lang'] == 'en' and any(word in heard for word in ['indian', 'south asian', 'pakistani', 'urdu'])


def rank(row):
    q = row['qa']
    cfg = json.loads((ROOT / 'data/voice_v2_directions.json').read_text(encoding='utf8'))
    variant = cfg.get('human_feedback', {}).get('current_noor_chachu_english_variant')
    old_cast = row['lang'] == 'en' and row['speaker'] in ['Noor', 'Uncle Nadeem'] and variant and not Path(row['file']).stem.endswith('__' + variant)
    return (bool(old_cast), accent_hold(row), not q['technical_pass'], len(q['failures']),
            min(q['wer'], (secondary(row) or {}).get('wer', 1)),
            abs(q['words_per_second'] - 2.4), row['file'])


def card(row):
    q = row['qa']
    supplemental = secondary(row)
    extra = ''
    heard = screening(row)
    screening_html = ''
    if heard:
        screening_html = ('<p>Blind automated screen heard: ' + escape(heard.get('heard_accent', 'uncertain'))
                          + '. ' + escape(heard.get('actual_delivery', ''))
                          + ' This screen can misclassify voices; listening confirmation is required.</p>')
    if accent_hold(row):
        screening_html += '<p class="fail">Accent hold: excluded from the English candidate set pending review.</p>'
    if row['lang'] == 'ur':
        screening_html += '<p class="fail">Developer rejected the current local Urdu voice as robotic. Technical metrics do not override this.</p>'
    if supplemental:
        extra = ('<p>Independent ' + escape(supplemental['engine']) + ': '
                 + f'{supplemental["wer"]:.1%} WER. Primary ASR result remains unchanged.</p>'
                 + '<p dir="auto">' + escape(supplemental['transcript']) + '</p>')
    status = ('Technical checks passed; acting and accent need listening.'
              if q['technical_pass'] else 'Technical rejection: ' + ', '.join(q['failures']))
    request = row.get('request', {})
    raw_controls = request.get('controls', {})
    accent = row.get('accent')
    if not accent:
        accent = ('British' if request.get('language') == 'en_gb' else
                  'American' if request.get('language') == 'en_us' else
                  'Native Urdu generation' if row['lang'] == 'ur' else 'See provider actor')
    return ('<article>'
            + '<h3>' + escape(row['voice']) + '</h3>'
            + '<p class="muted">' + escape(row['engine']) + ' · ' + escape(accent)
            + ' · ' + escape(Path(row['file']).stem) + '</p>'
            + audio(ROOT / row['file'])
            + '<p class="metrics">'
            + f'WER {q["wer"]:.1%} (raw {q.get("raw_wer", q["wer"]):.1%}) · '
            + f'{q["words_per_second"]:.2f} words/s · {q["lufs"]:.1f} LUFS · '
            + f'{q["true_peak_dbtp"]:.1f} dBTP · take index {row["takes_tried"]}</p>'
            + '<p class="' + ('pass' if q['technical_pass'] else 'fail') + '">'
            + escape(status) + '</p>' + screening_html
            + '<details><summary>Transcript, controls and measurement limits</summary>'
            + '<p dir="auto">' + escape(q['transcript']) + '</p>' + extra
            + '<p>' + escape(q.get('normalization', '')) + '</p>'
            + '<p>Accent listed above is the requested accent. ASR measures words, not accent or acting. '
            + 'A favorable automated critic is not acceptance.</p>'
            + '<pre>' + escape(json.dumps(raw_controls, ensure_ascii=False, indent=2)) + '</pre>'
            + '<p>SHA256: <code>' + escape(row['sha256']) + '</code></p>'
            + '</details></article>')


STYLE = '''
body{font:16px/1.6 system-ui,sans-serif;max-width:1100px;margin:32px auto;padding:0 20px;background:#191816;color:#ece6dc}
h1{font-size:30px;line-height:1.2}h2{font-size:24px}h3{font-size:18px;margin:0 0 8px}
a{color:#edd0aa}nav{display:flex;gap:12px;flex-wrap:wrap;margin:20px 0}
button{font:inherit;padding:10px 18px;color:inherit;border:1px solid #806d57;border-radius:4px;background:#302922;cursor:pointer;min-height:48px}
button[aria-pressed=true]{background:#5a4432}button:focus-visible,a:focus-visible,summary:focus-visible{outline:2px solid #f4d8b3;outline-offset:4px}
section{padding:24px 0;border-top:1px solid #665342}article{background:#292522;padding:18px;margin:12px 0;border:1px solid #594c40;border-radius:5px}
.pair{display:grid;grid-template-columns:1fr 2fr;gap:20px}.old{padding:18px;background:#211f1c;border-radius:5px;align-self:start}
audio{display:block;width:100%;margin:12px 0}blockquote{margin:18px 0;padding:0 16px;border-inline-start:3px solid #806d57;font-size:19px}
.pass{color:#c4dfb8}.fail{color:#ffb9ab}.muted{color:#c2b6a7;overflow-wrap:anywhere;font-size:14px}.metrics{font-variant-numeric:tabular-nums}
summary{cursor:pointer;padding:10px 0}pre{font-size:13px;overflow-x:auto}code{overflow-wrap:anywhere}.notice{padding:18px;border:1px solid #8d7252;background:#302820}
[hidden]{display:none!important}@media(max-width:750px){.pair{grid-template-columns:1fr}body{margin:20px auto;padding:0 14px}}
'''


def document(title, body):
    return ('<!doctype html><html lang="en"><head><meta charset="utf-8">'
            + '<meta name="viewport" content="width=device-width,initial-scale=1">'
            + '<title>' + escape(title) + '</title><style>' + STYLE + '</style></head>'
            + '<body>' + body + '''<script>
document.querySelectorAll('audio').forEach(a=>a.addEventListener('play',()=>document.querySelectorAll('audio').forEach(b=>{if(a!==b)b.pause()})));
document.querySelectorAll('[data-filter]').forEach(b=>b.addEventListener('click',()=>{
document.querySelectorAll('[data-filter]').forEach(x=>x.setAttribute('aria-pressed',String(x===b)));
document.querySelectorAll('section[data-lang]').forEach(s=>{s.hidden=b.dataset.filter!=='all'&&s.dataset.lang!==b.dataset.filter});
document.querySelectorAll('audio').forEach(a=>a.pause());}));
</script></body></html>''')


def main():
    if not (BACKUP / 'manifest.json').exists():
        raise RuntimeError('Verified external v1 backup required')
    cfg = json.loads((ROOT / 'data/voice_v2_directions.json').read_text(encoding='utf8'))
    rows = records()
    local = [r for r in rows if r['engine'] == 'ZONOS3-Mini local WebGPU']
    REVIEW.mkdir(parents=True, exist_ok=True)
    (REVIEW / '.gdignore').touch()
    write_json(REVIEW / 'local_audition_qa.json', local)
    body = ('<h1>THE UNCLE — local voice auditions</h1>'
            + '<div class="notice"><strong>Pilot only. No production voices replaced.</strong> '
            + 'The earlier Deepgram and Matcha examples were rejected as robotic. These local GPU takes '
            + 'need your listening judgement before the cast is generated. English naturalness was accepted, '
            + 'but the first casting was rejected: Noor must sound18–19 and Chachu like a big strong adult man. '
            + 'Revised English casting is shown first. Current local Urdu is rejected as robotic. English uses British or American '
            + 'references and conditioning; Urdu is generated separately in Urdu.</div>'
            + '<p>Listen for natural conversation, clear words, consistent character identity and a true whisper. '
            + 'Urdu casting and several pronunciations remain unresolved. A technically passing take can still '
            + 'have the wrong performance. No time stretch, pitch shift or phrase tightening is used.</p>'
            + '<p>Model: <a href="https://huggingface.co/Zyphra/ZONOS3-Mini">ZONOS3-Mini</a>, '
            + 'Apache 2.0 weights, MIT runtime. Full-quality decoder on a hardware AMD WebGPU adapter. '
            + 'The model runs outside the game and is not included in the APK. '
            + '<a href="provider_archive.html">Earlier provider auditions and rejections</a>.</p>'
            + '<nav aria-label="Audition language"><button data-filter="all" aria-pressed="true">Both languages</button>'
            + '<button data-filter="en" aria-pressed="false">English</button>'
            + '<button data-filter="ur" aria-pressed="false">Urdu</button></nav>')
    for case in cases():
        candidates = sorted([r for r in local if (r['lang'], r['label']) == (case['lang'], case['label'])], key=rank)
        if not candidates:
            continue
        scene = cfg['scenes'][case['label']]
        old = BACKUP / 'assets/audio/voice_final' / case['lang'] / (case['stem'] + '.ogg')
        original = '<p>No v1 reference at this stem.</p>'
        if old.exists():
            destination = REVIEW / 'old' / case['lang'] / old.name
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(old, destination)
            original = audio(destination)
        old_heading = '<div class="old"><h3>Old game voice — rejected v1</h3>' + original + '</div>'
        candidate_heading = ('Held sample for comparison — no eligible English candidate'
                             if all(accent_hold(row) for row in candidates) else 'Candidate for listening')
        body += ('<section data-lang="' + case['lang'] + '"><h2>'
                 + escape(case['label'].replace('_', ' ').title()) + ' · ' + case['lang'].upper()
                 + '</h2><p>' + escape(scene['context']) + '</p><p><strong>Delivery: </strong>'
                 + escape(scene['intent']) + '</p><blockquote dir="auto">' + escape(case['text'])
                 + '</blockquote><div class="pair">' + old_heading + '<div><h3>' + candidate_heading + '</h3>'
                 + card(candidates[0]) + '</div></div>')
        if len(candidates) > 1:
            body += '<details><summary>All other local takes, including failures (' + str(len(candidates)-1) + ')</summary>'
            body += ''.join(card(row) for row in candidates[1:]) + '</details>'
        body += '</section>'
    (REVIEW / 'index.html').write_text(document('THE UNCLE — local voice auditions', body), encoding='utf8')
    archive = ('<h1>Earlier provider auditions</h1><p><a href="index.html">Back to current local GPU auditions</a>.</p>'
               + '<p>Deepgram and Matcha were rejected by the developer as robotic. Smol Urdu failed transcription. '
               + 'These are retained for comparison, regardless of automated scores. Pre-fix Matcha spectral-array '
               + 'diagnostics were not valid audio and are excluded. Nothing here is accepted for the game.</p>')
    archive += ''.join(card(row) for row in rows if row not in local)
    (REVIEW / 'provider_archive.html').write_text(document('THE UNCLE — rejected provider archive', archive), encoding='utf8')
    print('Local review:', len(local), 'takes;', sum(row['qa']['technical_pass'] for row in local),
          'technical passes; human performance acceptance pending.')


if __name__ == '__main__':
    main()
